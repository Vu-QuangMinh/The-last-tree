extends RefCounted

const N := 100
var _bot = preload("res://tools/act1_sim_impl.gd").new()


func _fight1_ids(r: MarblesRun) -> Array:
	return [StageFight.LINGS[r.rng.randi() % StageFight.LINGS.size()]]  # (the run's first fight: one spirit alone, RunState.marble_ids)


func _fight2_ids(r: MarblesRun) -> Array:
	var plan: Array = EnemyDefs.roll_fight_plan(1, r.rng, MarblesRun.simple)
	var ids: Array = (plan[1].ids as Array).duplicate()
	if ids.size() == 1 and String(ids[0]) in StageFight.LINGS:  # (spirits come two at a time)
		var others: Array = StageFight.LINGS.filter(func(x): return x != ids[0])
		ids.append(others[r.rng.randi() % others.size()])
	return ids


func _attack_pool() -> Array:
	return MarbleCards.DAMAGE_CARDS.filter(func(id): return MarbleCards.C.has(id) and not (id in MarblesRun.NEVER_OFFERED) and not (id in MarbleCards.START) and id != "whim_of_the_pianist")


func run(_t: SceneTree) -> void:
	print("mana hungry test on: ", MarblesFight.mana_hungry_1)
	# ---- fight 1: the starting cards
	var w1 := 0
	var turns1 := 0
	var lost1 := 0
	var by1 := {}
	var worst1 := 0
	for k in N:
		var r := MarblesRun.new()
		r.setup(5000 + k)
		var ids := _fight1_ids(r)
		var res: Dictionary = _bot._fight(r, ids)
		var key := " + ".join(ids)
		if not by1.has(key):
			by1[key] = [0, 0]
		by1[key][1] += 1
		worst1 = maxi(worst1, int(res.dmg))
		if res.won:
			w1 += 1
			by1[key][0] += 1
			turns1 += int(res.turns)
			lost1 += int(res.dmg)
	print("FIGHT 1 (starting cards: %s): won %d / %d" % [", ".join(MarbleCards.START), w1, N])
	if w1 > 0:
		print("   wins took %.1f turns and %.1f HP on average, %d HP at worst" % [float(turns1) / w1, float(lost1) / w1, worst1])
	for key in by1:
		print("   %s: %d / %d" % [key, by1[key][0], by1[key][1]])
	# ---- fight 2: fight 1 won first (HP carried), then one random attack card
	var pool := _attack_pool()
	var w2 := 0
	var turns2 := 0
	var hp_in := 0
	var by2 := {}
	var by_card := {}
	var played := 0
	var lost2 := 0
	var worst2 := 0
	var seed_v := 9000
	while played < N:
		seed_v += 1
		var r := MarblesRun.new()
		r.setup(seed_v)
		var res1: Dictionary = _bot._fight(r, _fight1_ids(r))
		if not res1.won:
			continue
		var card: String = pool[r.rng.randi() % pool.size()]
		r.take_card(card)
		hp_in += r.hp
		var ids := _fight2_ids(r)
		var res: Dictionary = _bot._fight(r, ids)
		played += 1
		var key := " + ".join(ids)
		if not by2.has(key):
			by2[key] = [0, 0]
		by2[key][1] += 1
		if not by_card.has(card):
			by_card[card] = [0, 0]
		by_card[card][1] += 1
		lost2 += int(res.dmg)
		worst2 = maxi(worst2, int(res.dmg))
		if res.won:
			w2 += 1
			by2[key][0] += 1
			by_card[card][0] += 1
			turns2 += int(res.turns)
	print("FIGHT 2 (starting cards + 1 random attack card, HP carried from fight 1: %.1f on average): won %d / %d" % [float(hp_in) / N, w2, N])
	if w2 > 0:
		print("   wins took %.1f turns on average; HP lost %.1f on average, %d at worst" % [float(turns2) / w2, float(lost2) / N, worst2])
	for key in by2:
		print("   %s: %d / %d" % [key, by2[key][0], by2[key][1]])
	print("   by card added:")
	for c in by_card:
		print("     %s: %d / %d" % [c, by_card[c][0], by_card[c][1]])
