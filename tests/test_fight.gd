extends TestCase
## Fight resolution order and enemy tricks.

var db := SpellDB.load_from("res://data/spells.json")


func _fight(enemy_ids: Array, spells: Array, stock: String) -> Fight:
	var f := Fight.new(db, PlayerState.new())
	f.rng.seed = 7
	f.loadout = spells.map(func(id): return db.get_spell(id))
	f.start(enemy_ids, 1, 1)
	f.player.stock.clear()
	for ch in stock:
		f.player.add_element(ch)
	return f


func _set_hp(e: EnemyState, hp: String) -> void:
	e.elements.clear()
	for ch in hp:
		e.elements.append(ch)
	e.armor.resize(e.elements.size())
	e.armor.fill(false)
	e.lit.clear()


func _all(n: int) -> Array:
	return range(n)


func test_chant_strikes_before_spells() -> void:
	# Fire Ball (FF): remove the rightmost element. Chant FF on FFWA: strike takes FF, then the ball takes A.
	var f := _fight(["ashling"], ["fire_ball"], "FF")
	_set_hp(f.enemies[0], "FFWA")
	f.cast(_all(2))
	assert_eq(f.enemies[0].hp_text(), "W")


func test_spell_fires_once_per_turn() -> void:
	var f := _fight(["ashling", "ashling"], ["fire_ball"], "FFWFF")
	_set_hp(f.enemies[0], "AAAAA")
	_set_hp(f.enemies[1], "AAAAA")
	var chosen := []
	f.chooser = func(_s, cands): chosen.append(cands[0]); return cands[0]
	f.cast(_all(5))
	assert_eq(f.preview("FFWFF").spells.get("fire_ball", 0), 1, "FF twice in the chant, but a spell triggers once")
	assert_eq(f.enemies[0].size(), 4, "one Fire Ball")


func test_power_leaves_row_for_the_fight() -> void:
	var f := _fight(["ashling"], ["kindle"], "F")
	_set_hp(f.enemies[0], "WWWWWW")
	var sp := db.get_spell("kindle")
	f.player.stock.clear()
	for ch in sp.pattern:
		f.player.add_element(ch)
	f.cast(_all(sp.pattern.length()))
	assert_true(f.player.used_powers.has("kindle"), "power is used")
	assert_true(f.usable_spells().is_empty(), "slot stays empty")

func test_trinity_spells_cant_be_fused() -> void:
	var run := RunState.new()
	run.setup(db, [], [], 4)
	for id in ["trinity", "trinity_first", "trinity_second", "trinity_third"]:
		run.learn_spell(id)
		assert_true(not run.can_fuse(id), "%s can't be fused" % id)


func test_steal_adds_to_enemy_hp() -> void:
	var f := _fight(["pickpocket_imp"], [], "W")
	var e: EnemyState = f.enemies[0]
	_set_hp(e, "AAAAAA")
	f.player.hp = 99
	f.player.max_hp = 99
	f.pass_turn()  # imp's first move is steal 1
	assert_eq(e.hp_text(), "AAAAAAW")


func test_lock_blocks_until_broken() -> void:
	var f := _fight(["ashling"], ["fire_ball"], "FFWA")
	_set_hp(f.enemies[0], "AAAAAAAA")
	f.player.locks["fire_ball"] = "WA"
	assert_true(f.usable_spells().is_empty())
	f.cast(_all(4))  # FFWA: lock broken first (WA), then fire ball fires
	assert_true(not f.player.locks.has("fire_ball"))
	assert_eq(f.enemies[0].size(), 6, "chant can't strike (no leading W... A matches 1), ball takes 1")


func test_warded_ignores_short_chants() -> void:
	var f := _fight(["warded_golem"], [], "FFW")
	f.cast(_all(3))
	assert_eq(f.enemies[0].size(), 6)


func test_burn_takes_its_burning_essence_once_then_is_gone() -> void:
	var f := _fight(["ashling"], [], "")
	var e: EnemyState = f.enemies[0]
	_set_hp(e, "FWAWFAAW")
	assert_eq(e.ignite(2, f.rng), 2)
	assert_eq(e.burn, 2)
	f.player.hp = 99
	f.pass_turn()  # its turn: the 2 burning Essence are lost, then the Burn is gone
	assert_eq(e.size(), 6)
	assert_eq(e.burn, 0)
	var left := e.hp_text()
	f.pass_turn()
	assert_eq(e.hp_text(), left, "nothing more burns")


func test_burned_out_enemy_never_attacks() -> void:
	var f := _fight(["ashling"], [], "")
	var e: EnemyState = f.enemies[0]
	_set_hp(e, "FW")
	e.burn = 2  # all of it is burning
	f.player.hp = 30.0
	f.pass_turn()
	assert_true(f.won, "burned away at the start of its turn")
	assert_eq(f.player.hp, 30.0, "so it never got to attack")


func test_damage_taken_counts_hp_lost_not_blocked_or_healed() -> void:
	var p := PlayerState.new()
	p.reset_fight()
	p.shield = 5.0
	p.take_attack(4.0)  # fully blocked
	assert_eq(p.damage_taken, 0.0, "blocked hits don't count")
	p.take_effect(2.0)
	p.heal(2.0)
	assert_eq(p.damage_taken, 2.0, "healing doesn't undo it")
	p.reset_fight()
	assert_eq(p.damage_taken, 0.0, "a new fight starts clean")


func test_upgraded_artifact_uses_its_plus_number() -> void:
	var run := RunState.new()
	run.setup(db, [], [], 4)
	run.gain_artifact("rain_chalice")
	assert_eq(run.make_fight(["ashling"]).player.lasting, 4.0)
	run.upgrade_artifact("rain_chalice")
	assert_eq(run.make_fight(["ashling"]).player.lasting, 6.0, "Rain Chalice+ gives 6 Lasting Shield")
	assert_eq(Artifacts.view("rain_chalice", true).name, "Rain Chalice+")


func test_prefight_essence_matches_the_fight() -> void:
	for sd in [3, 11, 29]:
		var run := RunState.new()
		run.setup(db, [], [], sd)
		run.act = 2  # deeper: enemies get extra random Essence
		var ids := run.encounter_ids()
		var shown := []
		for i in ids.size():
			shown.append("".join(run.encounter_hp(i)))
		var f := run.make_fight(ids)
		var real := f.enemies.map(func(e): return e.hp_text())
		assert_eq(real, shown, "seed %d: what the preview shows is what you fight" % sd)


func test_withered_idol_gives_2_elements_and_a_curse() -> void:
	var run := RunState.new()
	run.setup(db, [], [], 4)
	var slots := run.active_slots()
	run.gain_artifact("withered_idol")
	assert_eq(run.active_slots(), slots, "no slot lost any more: a curse instead")
	assert_eq(run.pending_curses.size(), 1)
	var f := run.make_fight(["ashling"])
	assert_eq(f.player.next_draw.size(), PlayerState.BASE_DRAW + 2)


func test_annihilate_wipes_one_element_and_is_fleeting() -> void:
	var f := _fight(["ashling", "gale_sprite"], ["annihilate"], "FWAAWF")
	_set_hp(f.enemies[0], "FWFAWF")
	_set_hp(f.enemies[1], "AFAW")
	f.element_chooser = func(_s, counts):
		assert_eq(counts, {"F": 4, "W": 3, "A": 3})
		return "F"
	f.cast_chant(_all(6))
	assert_eq(f.charges.get("annihilate", 0), 1, "F W A (any) W F")
	f.resolve_spell("annihilate")
	assert_eq(f.enemies[0].hp_text() + "|" + f.enemies[1].hp_text(), "WAW|AAW", "every Fire is gone")
	assert_true(not f.active_spells().any(func(s): return s.id == "annihilate"), "Fleeting: gone for the fight")
	assert_true(SpellText.card_text(db.get_spell("annihilate")).begins_with("Annihilate 1 kind of Essence on all enemies"))

func test_bottles_work_like_tiny_spells() -> void:
	var f := _fight(["ashling"], [], "")
	_set_hp(f.enemies[0], "FWAWFA")
	f.player.bottles = ["liquid_fire", "fire_flask", "grimoire_ink"]
	f.use_bottle(0, 0)
	assert_eq(f.enemies[0].burn, 3)
	var fires := f.player.stock.filter(func(s): return s.el == "F").size()
	f.use_bottle(0)  # the Fire Flask is now first
	assert_eq(f.player.stock.filter(func(s): return s.el == "F").size(), fires + 2)
	f.spellbook = [db.get_spell("meteor")]
	f.use_bottle(0)
	assert_true(f.loadout.any(func(s): return s.id == "meteor"), "Grimoire Ink adds a spellbook spell")
	assert_true(f.player.bottles.is_empty(), "each bottle is used up")


func test_arcane_barrage_removes_3_random_essence() -> void:
	var f := _fight(["ashling", "gale_sprite"], ["arcane_barrage"], "WFA")
	_set_hp(f.enemies[0], "FFFF")
	_set_hp(f.enemies[1], "WWWW")
	f.cast_chant(_all(3))
	f.resolve_spell("arcane_barrage")
	assert_eq(f.enemies[0].size() + f.enemies[1].size(), 5, "3 of the 8 gone")
	assert_eq(SpellText.card_text(db.get_spell("arcane_barrage")), "Randomly deal 1 damage 3 times.")


func test_seals_shorten_a_spell_down_to_one_marble() -> void:
	var run := RunState.new()
	run.setup(db, [], [], 4)
	run.seal_spell("fire_ball", 1)
	assert_eq(run.spell("fire_ball").pattern, "F")
	assert_eq(run.spell("fire_ball").full_pattern, "FF")
	assert_eq(run.spell("fire_ball").name, "Fire Ball", "the name doesn't change")
	run.seal_spell("fire_ball", 0)
	assert_eq(run.spell("fire_ball").pattern, "F", "a 1-marble spell takes no wax (the user, 2026-11-28)")
	assert_true(not ("fire_ball" in run.upgradable()), "nothing left to seal")


func test_absorb_heals_only_when_it_defeats() -> void:
	var f := _fight(["ashling"], ["leech"], "FAW")
	assert_eq(db.get_spell("leech").name, "Absorb")
	f.player.hp = 20
	_set_hp(f.enemies[0], "WWWWWW")
	f.cast_chant(_all(3))
	f.resolve_spell("leech")
	assert_eq(f.player.hp, 20.0, "2 of 6 removed: it lives, no heal")
	var g := _fight(["ashling"], ["leech"], "FAW")
	g.player.hp = 20
	_set_hp(g.enemies[0], "WW")
	g.cast_chant(_all(3))
	g.resolve_spell("leech")
	assert_eq(g.player.hp, 25.0, "it's defeated: heal 5")
	# the upgraded one too, and no heal animation is even played when nothing is defeated
	var h := _fight(["ashling"], [], "FAW")
	h.loadout = [SpellDB.upgrade(db.get_spell("leech"))]
	var events := []
	h.anim = func(ev): events.append(ev.get("op", ev.type))
	h.player.hp = 20
	_set_hp(h.enemies[0], "WWWWWW")
	h.cast_chant(_all(3))
	h.resolve_spell("leech")
	assert_eq(h.player.hp, 20.0, "Absorb+: it lives, no heal")
	assert_true(not ("heal" in events), "no heal animation either: %s" % [events])


func test_act1_enemies_keep_their_designed_essence() -> void:
	var f := _fight(["yeti", "tomato_knight", "ashling"], [], "")
	assert_eq(f.enemies.map(func(e): return e.size()), [12, 15, 3], "exactly the HP of the roster, no extra Essence")


func test_bramble_back_thorns_prick_your_release() -> void:
	var f := _fight(["bramble_back"], [], "FA")
	f.player.shield = 99.0  # (its attack on the enemy turn is blocked: only the thorns get through)
	var hp0 := f.player.hp
	f.cast(_all(2))
	assert_eq(f.player.hp, hp0 - 2.0, "Thorns 2: hitting it with the Release costs 2 HP")


func test_cinder_hound_is_fireproof() -> void:
	var f := _fight(["cinder_hound"], [], "")
	f.enemies[0].ignite(3)
	assert_eq(f.enemies[0].burn, 0)


func test_winged_tortoise_armours_the_next_essence() -> void:
	var f := _fight(["winged_tortoise"], [], "")
	var e: EnemyState = f.enemies[0]
	f._do_move(e, {"kind": "armor", "pos": -1})
	f._do_move(e, {"kind": "armor", "pos": -1})
	assert_eq(e.armor.slice(0, 3), [true, true, false], "one more Essence behind the shell each time")


func test_giant_slime_bursts_into_two_different_slimes() -> void:
	var f := _fight(["giant_slime"], [], "F")
	_set_hp(f.enemies[0], "F")
	f.cast(_all(1))
	var ids: Array = f.enemies.map(func(e): return e.id)
	assert_eq(ids.size(), 2)
	assert_true(ids[0] != ids[1] and ids.all(func(id): return id.ends_with("_slime")), str(ids))
	assert_eq(f.enemies[0].size(), 5)


func test_tomato_knight_drops_its_shield_at_half() -> void:
	var f := _fight(["tomato_knight"], [], "FFWFFAFF")
	var e: EnemyState = f.enemies[0]
	e.set_armor(14)
	f.cast(_all(8))  # 15 -> 7 Essence: half or less
	assert_eq(e.size(), 7)
	assert_eq(e.phase, 2)
	assert_true(not e.armor.has(true), "the shield is gone")
	assert_eq(e.intent.kind, "attack")
	assert_eq(e.intent.get("hits", 1), 2, "it attacks twice from now on")


func test_rolling_bear_gains_power_every_turn() -> void:
	var f := _fight(["rolling_bear"], [], "")
	f.player.hp = 999
	f.end_player_turn()
	f.end_player_turn()
	assert_eq(f.enemies[0].dmg_bonus, 4, "+2 after every attack")


func test_fight_plans_follow_the_pools_and_never_repeat_the_last_two() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for act in EnemyDefs.POOLS:
		for pool in EnemyDefs.POOLS[act]:
			for enc in EnemyDefs.POOLS[act][pool]:
				for id in enc.ids:
					assert_true(EnemyDefs.E.has(id), id)
	for act in [1, 2]:
		var easy: Array = EnemyDefs.POOLS[act].easy.map(func(e): return e.name)
		var medium: Array = EnemyDefs.POOLS[act].medium.map(func(e): return e.name)
		var hard: Array = EnemyDefs.POOLS[act].hard.map(func(e): return e.name)
		if hard.size() < 3:
			hard = hard + medium  # (too few yet)
		for run_no in 200:
			var plan := EnemyDefs.roll_fight_plan(act, rng)
			assert_eq(plan.size(), EnemyDefs.PLAN_LENGTH)
			for i in plan.size():
				assert_true(plan[i].name in (easy if i < 2 else (medium if i < 4 else hard)), "fight %d is from its pool" % i)
				if i >= 1:
					assert_true(plan[i].name != plan[i - 1].name, "no repeat")
				if i >= 2:
					assert_true(plan[i].name != plan[i - 2].name, "no repeat of the last two")
			for at in [2, 4]:
				var share: bool = plan[at].ids.any(func(id): return id in plan[at - 1].ids)
				var could: bool = (medium if at == 2 else hard).size() > 0
				assert_true(not share or not could or act == 1 and at == 4, "the pool changes: nothing alike right after")
	var slimes: Array = EnemyDefs.POOLS[1].hard.filter(func(e): return e.name == "The Slime Trio")
	assert_eq(slimes[0].ids, ["purple_slime", "green_slime", "yellow_slime"], "always the same three")


func test_the_same_room_gives_the_same_fight_and_the_next_room_the_next() -> void:
	var run := RunState.new()
	run.setup(db, ["fire_ball"], [], 3)
	run.first_run = false
	run.act = 1
	run.row = 0
	run.col = 0
	var a := run.encounter_ids()
	assert_eq(run.encounter_ids(), a, "asked again: the same fight")
	assert_eq(a, run.fight_plan[0].ids)
	run.row = 5
	assert_eq(run.encounter_ids(), run.fight_plan[1].ids, "the 2nd fight is the 2nd on the list, whatever the row")


func test_kindling_stone_burns_on_every_third_spell() -> void:
	var f := _fight(["ashling"], ["water_wall"], "")
	f.artifacts = ["kindling_stone"]
	var e: EnemyState = f.enemies[0]
	f.player.hp = 99
	var burns := []
	for i in 3:
		_set_hp(e, "AAAAAAAAAA")
		e.burn = 0
		f.player.stock.clear()
		for ch in "WW":
			f.player.add_element(ch)
		f.cast_chant(_all(2))
		f.resolve_spell("water_wall")
		burns.append(e.burn)
		f.finish_turn()
	assert_eq(burns, [0, 0, 1], "the 3rd spell cast puts 1 Burn on a random enemy")
	assert_eq(f.player.kindling_chants, 0, "and the count starts over")

func test_lens_refunds_about_a_quarter_of_its_element() -> void:
	var f := _fight(["ashling"], [], "")
	f.artifacts = ["flame_lens"]
	var fire := 0
	var water := 0
	for i in 200:
		for el in f._lens_refunds(["F", "F", "W", "F", "A", "F"]):
			if el == "F":
				fire += 1
			else:
				water += 1
	assert_eq(water, 0, "only Fire comes back")
	assert_true(fire > 140 and fire < 260, "about 25%% of 800 Fire: got %d" % fire)


func test_every_fight_starts_with_one_of_each_element() -> void:
	for sd in 40:
		var f := Fight.new(db, PlayerState.new())
		f.rng.seed = sd
		f.loadout = [db.get_spell("fire_ball")]
		f.start(["ashling"], 1, 1)
		var els: Array = f.player.stock.map(func(s): return s.el)
		assert_eq(els.size(), PlayerState.START_ELEMENTS)
		for el in ["F", "W", "A"]:
			assert_true(el in els, "seed %d: start hand %s has no %s" % [sd, "".join(els), el])


func test_early_enemies_have_three_essence() -> void:
	for id in ["ashling", "puddle_slime", "gale_sprite", "frost_hex"]:
		assert_true(EnemyDefs.get_def(id).hp.length() >= 3, "%s has only 2 Essence" % id)


func test_emblems_give_three_on_turn_three() -> void:
	var f := Fight.new(db, PlayerState.new())
	f.rng.seed = 3
	f.artifacts = ["fire_emblem", "wind_emblem"]
	f.start(["warded_golem"], 1, 1)
	f.player.hp = 999
	f.player.max_hp = 999
	var fire_next := func(): return f.player.next_draw.filter(func(d): return d.el == "F").size()
	var wind_next := func(): return f.player.next_draw.filter(func(d): return d.el == "A").size()
	assert_eq(f.player.next_draw.size(), 3, "turn 2 draw is normal")
	f.pass_turn()
	assert_eq(f.turn, 2)
	assert_eq(f.player.next_draw.size(), 9, "turn 3 draw shows 3 + 3 Fire + 3 Wind in Coming next")
	assert_true(fire_next.call() >= 3 and wind_next.call() >= 3)
	var before := f.player.stock.size()
	f.pass_turn()
	assert_eq(f.player.stock.size() - before, 9, "all of it arrives on turn 3")
	f.pass_turn()
	assert_eq(f.player.next_draw.size(), 3, "only once per fight")


func test_spells_wait_for_the_player_after_the_chant() -> void:
	var f := _fight(["ashling"], ["fire_ball", "flare"], "FF")
	_set_hp(f.enemies[0], "WWWWWW")
	f.cast_chant(_all(2))
	assert_eq(f.charges.size(), 2, "two spells alive, nothing resolved yet")
	assert_eq(f.enemies[0].size(), 6)
	f.resolve_spell("fire_ball", 0)
	assert_eq(f.enemies[0].size(), 5)
	assert_eq(f.charges.get("fire_ball", 0), 0)
	assert_eq(f.charges.get("flare", 0), 1)
	f.player.hp = 99
	f.end_player_turn()
	assert_true(f.charges.is_empty(), "leftover charges fizzle at end of turn")
	assert_eq(f.enemies[0].size(), 5)


func test_move_lets_you_place_an_element() -> void:
	var f := _fight(["ashling"], ["updraft"], "A")
	_set_hp(f.enemies[0], "FWAWW")
	var moves := [[2, 0, 0, 0], [4, 1, 0, 0]]  # pick up the A, put it first; then the last W goes second
	f.mover = func(_s, _e): return moves.pop_front()
	f.cast_chant([0])
	f.resolve_spell("updraft", 0)
	assert_eq(f.enemies[0].hp_text(), "AWFWW", "Updraft: Rearrange 2")


func test_rearrange_can_move_onto_another_enemy() -> void:
	var f := _fight(["ashling", "iceling"], ["updraft"], "A")
	_set_hp(f.enemies[0], "FW")
	_set_hp(f.enemies[1], "AAA")
	var moves := [[1, 0, 0, 1], [0, 4, 0, 1]]  # its W goes to the front of the other's row; then its last Essence to the end
	f.mover = func(_s, _e): return moves.pop_front()
	f.cast_chant([0])
	var first: EnemyState = f.enemies[0]
	var second: EnemyState = f.enemies[1]
	f.resolve_spell("updraft", 0)
	assert_eq(second.hp_text(), "WAAAF", "both moved onto the second enemy")
	assert_true(first.is_dead(), "taking an enemy's last Essence defeats it")
	assert_eq(f.db.get_spell("dustdevil").effects.size(), 1, "Dustdevil: Rearrange 2 only")


func test_spells_resolve_before_the_damage_step() -> void:
	# a WW spell that paints 2 Essence Any (Repaint 2); with spells first, this turn's chant already hits them
	var f := _fight(["ashling"], ["soak"], "WW")
	f.loadout[0] = f.loadout[0].duplicate(true)
	f.loadout[0].effects = [{"op": "expose", "n": 2}]
	var e: EnemyState = f.enemies[0]
	_set_hp(e, "AAWWF")
	f.player.hp = 99
	f.painter = func(_s):
		var i: int = e.elements.find_custom(func(x): return x != "?")
		return [0, i]
	f.cast_chant(_all(2))
	assert_eq(e.size(), 5, "nothing struck before the spells")
	f.resolve_spell("soak", 0)
	assert_eq(e.hp_text(), "??WWF", "the two leftmost were painted Any")
	f.finish_turn()
	assert_eq(e.hp_text(), "WWF", "WW hits the two Any Essence")


func test_expose_paints_anywhere_and_upgrades_add_one() -> void:
	var f := _fight(["ashling", "ashling"], ["ember_gust"], "AF")
	var a: EnemyState = f.enemies[0]
	var b: EnemyState = f.enemies[1]
	_set_hp(a, "FFF")
	_set_hp(b, "FFF")
	var picks := [[0, 2], [1, 1]]
	f.painter = func(_s): return picks.pop_front()
	f.cast_chant(_all(2))
	f.resolve_spell("ember_gust")
	assert_eq(a.hp_text(), "FF?", "one on the first enemy, at the end")
	assert_eq(b.hp_text(), "FFF", "Spatter paints only 1")
	var up := SpellDB.upgrade(f.db.get_spell("ember_gust"))
	assert_eq(up.effects[0].n, 2, "Spatter+ paints 2")


func test_remove_a_kind_lets_you_choose_which() -> void:
	# "remove up to 3 Fire" / "steal up to 2 Water": you pick which of that kind (the picker only gets that kind)
	var f := _fight(["ashling"], ["fire_ball"], "FF")
	var e: EnemyState = f.enemies[0]
	_set_hp(e, "FWFAF")
	var asked := []
	f.picker = func(_s, _en):
		asked.append(f.pick_el)
		return 4 if asked.size() == 1 else 0
	f._apply({"op": "purge", "el": "F", "n": 2, "target": "target"}, f.loadout[0], {"target": e})
	assert_eq(e.hp_text(), "WFA", "the last Fire, then the first")
	assert_eq(asked, ["F", "F"], "only Fire could be picked")
	f.picker = func(_s, _en): return 0  # (a Water isn't Fire: it takes a Fire instead)
	f._apply({"op": "purge", "el": "F", "n": 1, "target": "target"}, f.loadout[0], {"target": e})
	assert_eq(e.hp_text(), "WA")


func test_soul_siphon_deep_freeze_pyromancy() -> void:
	var f := _fight(["ashling"], ["soul_siphon", "deep_freeze", "pyromancy"], "AFAA")  # (A F A, anything)
	var e: EnemyState = f.enemies[0]
	_set_hp(e, "FWAW")
	f.picker = func(_s, _en): return 2
	f.cast_chant(_all(4))
	var bag := f.player.stock.size()
	f.resolve_spell("soul_siphon")
	assert_eq(e.hp_text(), "FW", "Devil's Hand: Steal 2 (its Air, then a Water)")
	assert_eq(f.player.stock.size(), bag + 2, "into the bag")
	assert_eq(Fight.base_durability(f.db.get_spell("soul_siphon")), 3, "Devil's Hand: Durability 3")
	var df: Dictionary = f.db.get_spell("deep_freeze")
	assert_eq(Fight.base_durability(df), 1, "Durability 1 (was Fleeting)")
	f._apply(df.effects[1], df, {})
	assert_eq(f.player.lasting, 10.0, "10 Lasting Shield")
	var py: Dictionary = f.db.get_spell("pyromancy")
	assert_eq(py.effects[0].op, "each_turn")
	assert_eq([py.effects[0].effects[0].op, int(py.effects[0].effects[0].n), py.effects[0].effects[0].target], ["burn", 1, "random"])


func test_repaint_and_self_repaint() -> void:
	# Repaint to a colour: the brush skips Essence already that colour
	var f := _fight(["ashling"], ["fire_ball"], "FF")
	var e: EnemyState = f.enemies[0]
	_set_hp(e, "WFA")
	f._apply({"op": "expose", "n": 1, "to": "F"}, f.loadout[0], {})
	assert_eq(e.hp_text(), "FFA", "the first Essence that isn't Fire turns Fire")
	assert_eq(SpellText.describe_op({"op": "expose", "n": 2}), "Repaint 2 Random", "Any: the tri-colour orb")
	assert_eq(SpellText.describe_op({"op": "expose", "n": 1, "to": "W"}), "Repaint 1 Water")
	# Self-Repaint: an Any Essence in the chant fits every spot of a pattern, and wakes spells (retroactively)
	var g := _fight(["ashling"], ["fire_ball", "tempest"], "FWAAA")
	_set_hp(g.enemies[0], "WWWWWWWW")
	g.cast_chant(_all(5))
	assert_true(not g.charges.has("fire_ball"), "F W: no FF")
	g.chant_picker = func(_s): return 1
	g.current_eff = {"op": "self_repaint", "n": 1, "to": "?"}
	g._apply({"op": "self_repaint", "n": 1, "to": "?"}, g.loadout[1], {})
	assert_eq(g.chant_string(), "F?AAA")
	await g._recount()
	assert_eq(g.charges.get("fire_ball", 0), 1, "F + Any = FF: Fire Ball wakes")
	assert_eq(Chant.prefix_match(["W", "A"], "F?A"), 2, "an Any in the chant hits any enemy Essence")
	assert_eq(SpellText.describe_op({"op": "self_repaint", "n": 1, "to": "?"}), "Self-Repaint 1 Random")


func test_wild_keywords_and_instant_steal() -> void:
	var f := _fight(["ashling"], ["fire_ball", "tempest"], "FWAAA")
	var e: EnemyState = f.enemies[0]
	_set_hp(e, "WFAW")
	f.cast_chant(_all(5))
	# Wild Rearrange: a chant move, then an enemy move
	var moves := [[1, 4], [0, 3, 0]]
	f.wild_arranger = func(_s): return moves.pop_front()
	f._apply({"op": "wild_move", "n": 2}, f.loadout[1], {})
	assert_eq(f.chant_string(), "FAAAW", "the chant's W went to the end")
	assert_eq(e.hp_text(), "FAWW", "the enemy's first W went to the end")
	# Wild Repaint: one in the chant, one on the enemy
	var paints := [["chant", 1], ["enemy", 0, 0]]
	f.wild_painter = func(_s): return paints.pop_front()
	f._apply({"op": "wild_repaint", "n": 2, "to": "F"}, f.loadout[1], {})
	assert_eq(f.chant_string(), "FFAAW")
	assert_eq(e.hp_text(), "FAWW", "already Fire: nothing to paint")
	# Instant Steal: the stolen Essence goes into the chant, where you put it
	f.picker = func(_s, _en): return 1
	f.placer = func(_s, _el): return 0
	var bag := f.player.stock.size()
	f._apply({"op": "steal", "n": 1, "el": "any", "into": "chant", "target": "target"}, f.loadout[1], {"target": e})
	assert_eq(f.chant_string(), "FFAAWA", "its Air, onto the end of the chant (like a Steal into the bag)")
	assert_eq(f.player.stock.size(), bag, "not into the bag")
	assert_eq(SpellText.describe_op({"op": "steal", "n": 2, "into": "chant"}), "Instant Steal 2")
	assert_eq(SpellText.describe_op({"op": "wild_move", "n": 1}), "Wild Rearrange 1")
	assert_eq(SpellText.describe_op({"op": "wild_repaint", "n": 1}), "Wild Repaint 1 Random")


func test_note_to_self_swaps_through_the_save() -> void:
	var sm := NoteBox.new()  # (stands in for the save file, which keeps the note between runs)
	var ev := MapEvents.get_event("note_to_self")
	assert_eq(ev.options[0].do, "note_swap")
	var run := RunState.new()
	run.setup(db, ["fire_ball", "water_wall", "tailwind"], [], 3)
	run.note_store = sm
	run.spellbook = ["fire_ball", "water_wall"]
	run.loadout = ["fire_ball", "water_wall"]
	assert_eq(run.note_spell_id(), "trade_winds", "the very first note holds Aole's Blessing")
	assert_true(run.can_choose(ev.options[0]))
	assert_eq(run.note_swap("water_wall"), "trade_winds")
	assert_true("trade_winds" in run.spellbook and not ("water_wall" in run.spellbook) and not ("water_wall" in run.loadout))
	assert_eq(sm.note_spell(), "water_wall", "kept in the save for a later run")
	var later := RunState.new()
	later.setup(db, ["fire_ball"], [], 4)
	later.note_store = sm
	assert_eq(later.note_spell_id(), "water_wall")


class NoteBox extends RefCounted:
	var held := "trade_winds"
	var best := 0  # (Skipping Stones' record)

	func skip_record() -> int:
		return best

	func set_skip_record(n: int) -> void:
		best = n

	func note_spell() -> String:
		return held

	func set_note_spell(id: String) -> void:
		held = id


func _ev_opt(id: String, label: String) -> Dictionary:
	for o in MapEvents.get_event(id).options:
		if o.label == label:
			return o
	return {}


func test_rewritten_events() -> void:
	var run := RunState.new()
	run.setup(db, ["fire_ball", "water_wall", "tailwind"], [], 3)
	# Act 2 only has its own events and the every-act ones; the Act 1 ones never come
	run.act = 2
	run.map = [[{"type": "unknown"}]]
	run.row = 0
	run.col = 0
	for k in 20:
		run.current_node().erase("event")
		if run.resolve_unknown() == "event":
			assert_true(2 in MapEvents.get_event(run.current_node().event).acts, "only events made for Act 2 (or every act)")
	run.act = 1
	# the Whispering Well (rewritten 2026-12-05): 2 coins clear the water (heal 10, greyed out without them)
	var pay := _ev_opt("well", "Drop 2 coins in the well")
	run.amber = 1
	assert_true(not run.can_choose(pay))
	run.amber = 3
	run.player.hp = 20
	run.event_outcome(pay)
	assert_eq(run.amber, 1)
	assert_eq(run.player.hp, 30.0, "the cleared water heals 10")
	# drink it as it is: heal 10, and Weakened for 3 turns in your next fight (told again in the reward scene)
	run.player.hp = 20
	var drink := run.event_outcome(_ev_opt("well", "Drink from the well"))
	assert_eq(run.player.hp, 30.0)
	assert_eq(int(run.marble_start.get("weak", 0)), 3, "Weakened 3 waits for the next fight")
	assert_true(String(drink.get("banner", "")).contains("Weakened"), "the reward scene says it")
	var mr := run.marble_run()
	var mf := MarblesFight.new()
	mf.setup(mr, ["ashling"])
	assert_eq(mf.weak, 3, "the fight starts with you Weakened for 3 turns")
	# jump in: the Ghost of the Well, in your active row at once, bound there
	var jump := run.event_outcome(_ev_opt("well", "Jump in"))
	assert_eq(String(jump.get("bound", "")), "ghost_of_the_well")
	assert_true("ghost_of_the_well" in run.loadout, "it takes a slot in the active row")
	assert_true("binding" in run.curses.get("ghost_of_the_well", []), "with the Curse of Binding")
	assert_true(not run.drop_spell("ghost_of_the_well", false), "it can't leave the row")
	assert_true("ghost_of_the_well" in run.loadout)
	assert_true(String(jump.get("banner", "")).contains("ghost"))
	# walk away: it ends there, nothing given
	assert_true(_ev_opt("well", "Walk away").get("leave", false))
	# the Lost Sprite: an elite of this act, and 2 Air to start it with
	var help := run.event_outcome(_ev_opt("lost_sprite", "Help her"))
	assert_eq(help.fight.kind, "elite")
	var g := run.make_fight(["ashling"])
	assert_eq(g.player.stock.filter(func(s): return s.el == "A").size() >= 2, true)
	assert_true(run.fight_gift.is_empty())
	# the Hollow Stump: reaching in always finds the marble ticket and costs 3-5 HP; a marble thrown in comes back carved
	var hp0 := run.player.hp
	var reach := run.event_outcome(_ev_opt("hollow_stump", "Reach in"))
	assert_eq(String(reach.get("ticket", "")), "marble")
	assert_true(hp0 - run.player.hp >= 3.0 and hp0 - run.player.hp <= 5.0)
	var throw := _ev_opt("hollow_stump", "Throw in a marble")
	run.marble_bag = []
	assert_true(not run.can_choose(throw), "no marbles: greyed out")
	run.marble_bag = [{"c": "F", "sym": "sword"}, {"c": "F", "sym": ""}, {"c": "W", "sym": ""}]
	assert_true(run.can_choose(throw))
	assert_true(run.stump_trade("A").is_empty(), "no Wind marble to throw")
	var back := run.stump_trade("F")
	assert_eq(String(back.c), "F")
	assert_true(String(back.sym) != "", "it comes back engraved")
	assert_eq(run.marble_bag.size(), 3)
	assert_true(run.marble_bag.any(func(m): return String(m.c) == "F" and String(m.sym) == "sword"), "the plain one went in, not the engraved one")
	assert_true(not ("broken_bottle" in Bottles.random(run.rng, 30)), "broken bottles are never offered")
	# the Bard: "Can I have it?" opens a second page; the lute, once you have it, keeps the Bard away
	var ask := _ev_opt("bard", "Can I have it?")
	assert_eq(ask.next.options.size(), 2)
	run.amber = 10
	run.event_outcome(ask.next.options[0])
	assert_true("nice_lute" in run.artifacts and run.amber == 0)
	assert_eq(Artifacts.get_def("nice_lute").tier, "common")


func test_run_test_jumps_to_a_fight_winning_the_ones_on_the_way() -> void:
	var run := RunState.new()
	run.setup(db, ["fire_ball"], [], 7)
	run.new_map()
	var tg := RunSkip.targets(run)
	assert_true(not tg.is_empty(), "fights ahead can be jumped to")
	var far: Vector2i = tg[0]
	for v in tg:
		if v.x > far.x and String(run.map[v.x][v.y].type) != "boss":
			far = v
	var path := RunSkip.path_to(run, far.x, far.y)
	assert_eq(path.size(), far.x + 1, "one room a floor, from the first floor")
	assert_eq(path[-1], far)
	var fights := path.slice(0, path.size() - 1).filter(func(p): return String(run.map[p.x][p.y].type) in ["fight", "elite"]).size()
	var coins := run.amber
	var said := RunSkip.walk_to(run, far.x, far.y)
	assert_eq([run.row + 1, far.y in run.choices()], [far.x, true], "you stand just before it, one step away")
	assert_eq(said.filter(func(l): return String(l).contains(" won: ")).size(), fights)
	assert_eq(run.kills > 0, fights > 0)
	assert_true(run.amber >= coins + fights, "the fights on the way paid their coins")
	assert_eq(run.player.hp, run.player.max_hp, "no damage on the way")
	assert_eq(RunSkip.path_to(run, run.row, run.col), [], "nothing behind you")


func test_farmers_farm_pays_per_head() -> void:
	var ev := MapEvents.get_event("farmer_farm")
	assert_eq(ev.options[0].next.options[0].minigame, "farm", "Ask him why -> Of course starts the game")
	var run := RunState.new()
	run.setup(db, ["fire_ball"], [], 3)
	run.amber = 5
	var res := run.farm_reward(30, 4, 1)  # 30 + 5 x 4 - 2 x 1 = 48 sacks, a coin per 20 (2026-12-06: half of before)
	assert_eq([res.total, run.amber], [2, 7])
	assert_true(String(res.text).contains("30 goblins (30 sacks)") and String(res.text).contains("48 sacks"), "the farmer shows his sums")
	assert_eq(run.farm_reward(5, 0, 0).total, 1, "a little help still earns a coin")
	run.amber = 0
	run.farm_reward(0, 0, 3)
	assert_eq(run.amber, 0, "fairies can cost Leaves, but never below 0")


func test_climate_change_rewards_follow_the_water() -> void:
	var ev := MapEvents.get_event("shrinking_pond")
	var give: Dictionary = ev.options[0]
	var run := RunState.new()
	run.setup(db, ["fire_ball", "water_wall", "tailwind"], [], 3)
	run.spellbook = ["fire_ball", "water_wall", "tailwind"]
	run.amber = 0
	run.event_outcome(give, -1, "fire_ball")  # FF: no Water
	assert_true("ever_thirsting" in run.artifacts and not ("fire_ball" in run.spellbook), "an insult, the curse, and the spell is gone")
	var ww := String(db.get_spell("water_wall").pattern).count("W")
	var before := run.artifacts.size()
	run.event_outcome(give, -1, "water_wall")
	if ww == 1:
		assert_eq(run.amber, 5)
	elif ww == 2:
		assert_eq(run.artifacts.size(), before + 1, "2 Water: a common artifact")
		assert_eq(Artifacts.get_def(run.artifacts[-1]).tier, "common")
	assert_true(Artifacts.is_curse("ever_thirsting") and Artifacts.get_def("ever_thirsting").pool == "none", "found nowhere else")
	# Ever Thirsting: no Water lost any more; picking it up curses a spell instead (see test_curses)


## Your Burn is blocked by your Shield (the user 2026-12-05): it bites before last turn's Shield goes.
func test_your_burn_hits_shield_first() -> void:
	var run := RunState.new()
	run.setup(db, ["fire_ball"], [], 3)
	var mf := MarblesFight.new()
	mf.setup(run.marble_run(), ["ashling"])
	var hp := mf.run.hp
	mf.burn = 3
	mf.block = 2
	mf.vulnerable = 2
	mf._start_turn()
	assert_eq(mf.run.hp, hp - 1, "Shield 2 takes 2 of Burn 3, and Vulnerable doesn't add to it")
	assert_eq(mf.burn, 2)


## The Mushroom Ring (the user 2026-12-05): green / red / blue 30% each, golden 10%.
func test_mushroom_ring_colours() -> void:
	var eat := _ev_opt("mushroom_ring", "Eat a mushroom")
	var outs: Array = eat.outcomes
	assert_eq(outs.map(func(o): return o.chance), [0.3, 0.3, 0.3, 0.1])
	var run := RunState.new()
	run.setup(db, ["fire_ball"], [], 3)
	var one := func(k: int) -> Dictionary: return run.event_outcome({"label": "Eat a mushroom", "outcomes": [outs[k].merged({"chance": 1.0}, true)]})
	run.player.max_hp = 40
	run.player.hp = 40
	one.call(0)
	assert_eq([run.player.hp, run.player.max_hp], [35.0, 45.0], "green: 40/40 becomes 35/45")
	one.call(1)
	assert_eq(int(run.marble_start.get("might", 0)), 1, "red: 1 Might next fight")
	assert_eq(run.burn_next, 3, "red: and 3 Burn")
	run.player.hp = 30
	one.call(2)
	assert_eq(run.player.hp, 35.0, "blue: heal 5")
	run.amber = 7
	var g: Dictionary = one.call(3)
	assert_eq(run.amber, 14, "golden: coins doubled")
	assert_true(String(g.text).contains("+7 coins"))


func test_church_of_aole() -> void:
	var ev := MapEvents.get_event("church_of_aole")
	var run := RunState.new()
	run.setup(db, ["fire_ball"], [], 3)
	run.spellbook = ["fire_ball"]
	# walking away (or any wrong answer): 1 extra random Essence in the next fight
	run.event_outcome(ev.options[1])
	assert_eq(run.fight_gift, ["random"])
	var f := run.make_fight(["ashling"])
	var g := RunState.new()
	g.setup(db, ["fire_ball"], [], 3)
	var plain := g.make_fight(["ashling"])
	assert_eq(f.player.stock.size(), plain.player.stock.size() + 1)
	# listen, then the three right answers
	var page: Dictionary = ev.options[0].next.options[0].next.options[0].next  # (the story's two pages, then the first question)
	page = page.options[0].next  # Our lord and saviour
	page = page.options[1].next  # To save this world
	var right: Dictionary = page.options[1]  # Show others kindness
	var res := run.event_outcome(right)
	assert_true("trade_winds" in run.spellbook and res.spell == "trade_winds", "Aole's Blessing")
	run.player.hp = 10
	res = run.event_outcome(right)
	assert_eq(run.player.hp, run.player.max_hp, "already have it: healed to full")
	assert_true(String(res.text).contains("already have"))
	assert_eq(Artifacts.get_def("wind_chime").name, "Aole's Charm")


func test_the_flying_turtle_falls_three_events_later() -> void:
	var run := RunState.new()
	run.setup(db, ["fire_ball"], [], 3)
	run.event_outcome(MapEvents.get_event("flying_turtle").options[1])  # walk away
	assert_eq(run.due_events, {"turtle_falls": 3})
	run.act = 2  # (any act: he finds you)
	run.map = [[{"type": "unknown"}]]
	run.row = 0
	run.col = 0
	var events := 0
	var guard := 0
	while guard < 500:
		guard += 1
		run.current_node().clear()
		run.current_node()["type"] = "unknown"
		var due := int(run.due_events.get("turtle_falls", 0))
		run.resolve_unknown()
		if run.current_node().get("event", "") == "turtle_falls":
			break
		if int(run.due_events.get("turtle_falls", 0)) < due:
			events += 1  # (a room that rolled an event, but wasn't him yet: in Act 2 it turns into a fight)
	assert_eq(events, 2, "the third event is the turtle")
	run.player.hp = 30
	run.event_outcome(MapEvents.get_event("turtle_falls").options[0])
	assert_eq(run.player.hp, 20.0)
	assert_true(MapEvents.get_event("turtle_falls").get("hidden", false), "never met by chance")


func test_mystery_shack_and_summoning_bill() -> void:
	var ev := MapEvents.get_event("mystery_shack")
	var run := RunState.new()
	run.setup(db, ["fire_ball"], [], 3)
	run.note_store = NoteBox.new()  # (no save file here: unlocking the book is skipped)
	run.event_outcome(ev.options[0])
	run.event_outcome(ev.options[1])
	assert_true("dollar_bill" in run.artifacts and "half_eaten_candy" in run.artifacts, "the boy's bill, the girl's candy")
	var full := RunState.new()
	full.setup(db, ["fire_ball"], [], 9)
	var cheap := RunState.new()
	cheap.setup(db, ["fire_ball"], [], 9)
	cheap.artifacts.append("dollar_bill")
	assert_eq(cheap.shop_stock()[-1].price, int(round(full.shop_stock()[-1].price * 0.8)), "the Dollar Bill: 20% off")
	# the new toy: one of your artifacts (not a curse) for a Mystery Book; books stack, +1 spell slot each
	var toy: Dictionary = ev.options[2]
	run.artifacts = ["seed_of_life", "kindling_stone"]
	assert_true(not run.can_choose(toy), "two toys needed")
	run.artifacts = ["seed_of_life", "kindling_stone", "lucky_acorn", "heartwood_seed", "rain_chalice", "ward_stone", "iron_bark"]
	var slots := run.active_slots()
	run.event_outcome(toy, -1, "kindling_stone,lucky_acorn")
	assert_true(not ("kindling_stone" in run.artifacts) and not ("lucky_acorn" in run.artifacts) and run.artifacts.count("mystery_book") == 1)
	assert_eq(run.active_slots(), slots + 1)
	run.event_outcome(toy, -1, "heartwood_seed,rain_chalice")
	assert_true(not ("summoning_bill" in run.spellbook))
	var res := run.event_outcome(toy, -1, "ward_stone,iron_bark")
	assert_eq(run.artifacts.count("mystery_book"), 3)
	assert_true("summoning_bill" in run.spellbook and res.spell == "summoning_bill", "three books: Summoning Bill")
	# Summoning Bill: awake after any chant, costs nothing, and you die without fail
	var f := _fight(["ashling"], ["summoning_bill"], "F")
	f.player.shield = 99
	f.player.aegis = 3
	f.cast_chant(_all(1))
	assert_eq(f.charges.get("summoning_bill", 0), 1, "free: awake after any chant")
	f.resolve_spell("summoning_bill")
	assert_true(f.player.is_dead() and f.over and not f.won)
	assert_eq(f.player.death_note, "You summoned Bill to this world. He took over, killing everything.")
	assert_true(db.get_spell("summoning_bill").get("hidden", false), "never offered or for sale")


func test_wax_witch_takes_a_fifth_of_your_max_hp_per_drop() -> void:
	var ev := MapEvents.get_event("wax_witch")
	assert_eq(ev.acts, [1, 2, 3], "every act")
	var run := RunState.new()
	run.setup(db, ["fire_ball"], [], 3)
	run.player.max_hp = 50
	run.player.hp = 50
	var res := run.event_outcome(ev.options[0].next.options[1])  # two drops: 10, then 8
	assert_eq([run.player.max_hp, run.player.hp], [32.0, 32.0])
	assert_true(String(res.text).contains("18 max HP"))
	run.spellbook = []
	assert_true(not run.can_choose(ev.options[0].next.options[0]), "nothing to seal: greyed out")


func test_the_recycler_trades_like_for_like() -> void:
	var ev := MapEvents.get_event("recycler")
	assert_eq(ev.acts, [1, 2, 3])
	var run := RunState.new()
	run.setup(db, db.all_spells.map(func(x): return x.id), Artifacts.ALL.map(func(a): return a.id), 3)
	run.spellbook = ["fire_ball", "water_wall"]
	var offer := run.recycle_offer("spell", "fire_ball")
	assert_eq(offer.size(), 3)
	assert_true(offer.all(func(x): return db.get_spell(x).rarity == db.get_spell("fire_ball").rarity and not (x in run.spellbook)))
	run.recycle("spell", "fire_ball", offer[0])
	assert_true(not ("fire_ball" in run.spellbook) and offer[0] in run.spellbook)
	run.artifacts = ["kindling_stone"]
	var arts := run.recycle_offer("artifact", "kindling_stone")
	assert_true(arts.size() == 3 and arts.all(func(x): return Artifacts.get_def(x).tier == "common"))
	run.recycle("artifact", "kindling_stone", arts[1])
	assert_eq(run.artifacts, [arts[1]])
	run.player.bottles = ["fire_flask"]
	var bot := run.recycle_offer("bottle", "fire_flask")
	assert_true(bot.size() == 3 and bot.all(func(b): return RunState.bottle_band(b) == RunState.bottle_band("fire_flask")))
	run.recycle("bottle", "fire_flask", bot[2])
	assert_eq(run.player.bottles, [bot[2]])
	run.player.bottles = []
	assert_true(not run.can_choose(ev.options[2]), "no bottle: greyed out")
	# tickets (2026-12-06): any other ticket, one of three
	assert_eq(ev.options[3].label, "Give him a ticket")
	assert_true(not run.can_choose(ev.options[3]), "no ticket: no button")
	run.tickets = ["health", "marble"]
	var tk := run.recycle_offer("ticket", "health")
	assert_true(tk.size() == 3 and not ("health" in tk), "three other tickets")
	run.recycle("ticket", "health", tk[0])
	assert_eq(run.tickets, [tk[0], "marble"], "it takes the given one's slot")


func test_abandoned_camp() -> void:
	var ev := MapEvents.get_event("lost_camp")
	assert_eq(ev.acts, [1, 2, 3])
	var run := RunState.new()
	run.setup(db, ["fire_ball"], [], 3)
	run.player.max_hp = 50
	run.player.hp = 10
	var res := run.event_outcome(ev.options[1])
	assert_eq(run.player.hp, 10.0 + floorf(50 * RunState.REST_HEAL * 0.5), "half a campfire's rest")
	assert_true(not String(res.text).contains("{n}"))
	run.spellbook = ["fire_ball"]
	assert_true(not run.can_choose(ev.options[0]), "studying needs a spell that can still go up a level")
	run.spellbook = ["spark"]
	assert_true(run.can_choose(ev.options[0]))
	var up := run.event_outcome(ev.options[0], -1, "spark")
	assert_eq(int(run.card_levels.get("spark", 0)), 1, "studying by the fire upgrades the spell you picked")
	assert_true(not String(up.text).contains("{spell}"))


func test_rolling_bear_event() -> void:
	var run := RunState.new()
	run.setup(db, ["fire_ball"], [], 3)
	run.amber = 0
	run.player.hp = 30
	run.bear_choice("stop")
	assert_eq([run.amber, run.player.hp], [5, 25.0])
	run.bear_choice("away")
	assert_eq(run.due_events, {"bear_revenge": 3})
	assert_true(MapEvents.get_event("bear_revenge").get("hidden", false) and 3 in MapEvents.get_event("bear_revenge").acts)
	# the revenge fight: you start it Stunned
	run.stun_next = 1
	var f := run.make_fight(["enraged_bear"])
	assert_eq(f.player.stun_turns, 1)
	assert_eq(run.stun_next, 0)


func test_overgrown_vine_follows_the_spell_category() -> void:
	var cast: Dictionary = MapEvents.get_event("overgrown_vine").options[0]
	var run := RunState.new()
	run.setup(db, ["fire_ball", "water_wall", "tailwind"], [], 3)
	run.spellbook = ["fire_ball", "water_wall", "tailwind"]
	run.amber = 0
	run.player.hp = 20
	var r1 := run.event_outcome(cast, -1, "fire_ball")  # Offensive: Fire Ball is FF
	assert_eq(run.amber, 2, "1 coin for each of its 2 Essence")
	assert_true(String(r1.text).contains("2 coins"))
	run.event_outcome(cast, -1, "water_wall")  # Defensive: Water Wall is WW
	assert_eq(run.player.hp, 24.0, "2 HP for each of its 2 Essence")
	var res := run.event_outcome(cast, -1, "tailwind")  # Utility
	assert_true(String(res.text).contains("disappointed"))
	assert_eq(run.spellbook.size(), 3, "you keep the spell you cast")


func test_elemental_fishing_pays_per_fish() -> void:
	var ev := MapEvents.get_event("elemental_fishing")
	assert_eq(ev.acts, [2])
	assert_eq(ev.options[0].next.options[0].minigame, "fish")
	var run := RunState.new()
	run.setup(db, ["fire_ball"], [], 3)
	run.amber = 0
	var res := run.fish_reward(1, 2, 3, 5 + 6 + 3)  # (big 5 points, medium 3, small 1)
	assert_eq([res.total, run.amber], [3, 3])  # (a coin for every 5 points: 14 -> 3)
	assert_true(String(res.text).contains("1 big fish,"))


func test_mausoleum() -> void:
	var ev := MapEvents.get_event("mausoleum")
	assert_eq(ev.acts, [2])
	var run := RunState.new()
	run.setup(db, ["fire_ball"], [], 3)
	run.player.max_hp = 52
	run.player.hp = 40
	var res := run.event_outcome(ev.options[0])
	assert_eq([run.player.max_hp, run.player.hp], [57.0, 45.0], "red: +5 max HP first, then heal 5")
	assert_true(String(res.text).contains("+5 max HP"))
	run.event_outcome(ev.options[1])
	run.event_outcome(ev.options[2])
	var plain := RunState.new()
	plain.setup(db, ["fire_ball"], [], 3)
	var f := run.make_fight(["ashling"])
	var g := plain.make_fight(["ashling"])
	assert_eq(f.player.lasting - g.player.lasting, 10.0)
	assert_eq(f.player.stock.size() - g.player.stock.size(), 2)


func test_watchtower_boss_keeps_the_act() -> void:
	var ev := MapEvents.get_event("watchtower")
	var run := RunState.new()
	run.setup(db, ["fire_ball"], [], 3)
	assert_eq(run.event_outcome(ev.options[2]).room, "lost_camp")  # Go East
	assert_eq(run.event_outcome(ev.options[0]).room, "shop")  # Go West
	assert_eq(run.event_outcome(ev.options[1]).room, "boss")  # Go North
	run.act = 2
	run.map = [[{"type": "unknown", "as": "boss", "no_advance": true}]]
	run.row = 0
	run.col = 0
	run.no_talk_next = true
	var f := run.make_fight(["invoker"])
	assert_eq(f.talk_id, "", "no talk first")
	f.won = true
	run.player.hp = 10
	run.finish_fight(f)
	assert_eq(run.act, 2, "the act goes on")
	assert_true(run.player.hp > 10.0, "a boss's heal")


func test_skipping_stones() -> void:
	var ev := MapEvents.get_event("skipping_stones")
	var run := RunState.new()
	run.setup(db, ["fire_ball"], [], 3)
	var box := NoteBox.new()
	box.best = 5
	run.note_store = box  # (the record: kept in the save, here in the box)
	var throws := 0
	var res := {}
	while throws < 500:
		throws += 1
		var prev := box.best
		res = run.event_outcome(ev.options[0])
		assert_eq(String(res.text).ends_with("A new personal record!"), _skips_of(String(res.text)) > prev, "only a throw past the record says so")
		if not res.get("again", false):
			break
		assert_true(String(res.text).begins_with("Your stone skips"))
	assert_true(not res.has("artifact"), "no artifact any more")
	assert_eq(res.marbles.size(), 3, "20 or more: three enchanted marbles to choose from")
	assert_true(res.marbles.all(func(mb): return String(mb.sym) != ""), "all of them engraved")


func test_broken_bridge() -> void:
	var ev := MapEvents.get_event("broken_bridge")
	var jump: Array = ev.options[0].outcomes
	var run := RunState.new()
	run.setup(db, ["fire_ball"], [], 3)
	var hp := run.player.hp
	var fell := run.event_outcome({"label": "Jump over it", "outcomes": [jump[1]]})
	assert_eq(run.player.hp, hp - 5.0, "the fall hurts your knee: 5 HP")
	assert_eq(fell.marbles.size(), 3, "three marbles in the stream")
	assert_true(fell.marbles.all(func(mb): return String(mb.sym) == ""), "all of them plain (unengraved)")
	run.event_outcome({"label": "Jump over it", "outcomes": [jump[0]]})
	assert_eq(int(run.marble_start.get("might", 0)), 1, "a clean jump: 1 Might next fight")
	run.player.hp = 20
	run.event_outcome(ev.options[1])
	assert_eq(run.player.hp, 15.0, "round through the thorns: 5 HP")


func _skips_of(text: String) -> int:
	return int(text.trim_prefix("Your stone skips ").get_slice(" ", 0))


func test_act2_tier1_les_miserables() -> void:
	var f := _fight(["mob_pitchfork", "mob_slingshot", "mob_torch"], ["fire_ball"], "")
	assert_eq(f.enemies.map(func(e): return e.size()), [5, 5, 5])
	f.player.stock.clear()
	f.player.hp = 40
	await f._do_move(f.enemies[0], f.enemies[0].def.moves[0])
	assert_eq([f.player.hp, f.player.burn], [38.0, 2], "2 damage and Burn 2")
	await f.begin_player_turn()
	assert_eq([f.player.hp, f.player.burn], [36.0, 1], "Burn bites at the start of your turn")
	await f._do_move(f.enemies[2], f.enemies[2].def.moves[0])
	assert_true(f.player.ignite_hit.has("fire_ball"), "the torch lights a spell until it is cast")
	f.player.shield = 3.0
	f.player.hp = 40
	f.charges["fire_ball"] = 1
	await f.resolve_spell("fire_ball", 0)
	assert_eq(f.player.hp, 38.0, "5 damage, 3 of it stopped by Shield")
	assert_true(not f.player.ignited.has("fire_ball"), "cast: the fire is out")


func test_act2_tier1_undying_duo() -> void:
	var f := _fight(["shield_bearer", "necromancer"], ["fire_ball"], "")
	var wall: EnemyState = f.enemies[0]
	var necro: EnemyState = f.enemies[1]
	f._cleanup()
	assert_eq([wall.size(), necro.size()], [11, 3])
	assert_true(not wall.armor.has(true), "no armour")
	assert_eq(f.target_candidates(), [0], "the Necromancer can't be targeted")
	assert_true(necro.behind)
	await f._strike("FAW")
	assert_eq(necro.size(), 3, "the Release can't reach him either")
	while wall.size() > 1:
		wall.remove_right(1)
	f._cleanup()
	assert_eq([wall.intent.kind, wall.intent.n], ["attack", 1], "his last Essence: he swings")
	wall.remove_right(1)
	f._cleanup()
	assert_true(wall.knocked and wall in f.enemies, "fallen, he lies there")
	assert_true(not necro.behind and f.enemies.find(necro) in f.target_candidates(), "the skeleton is down: he can be hit")
	assert_true(not f.over)
	await f._do_move(necro, necro.def.moves[1])
	assert_eq([wall.size(), necro.size()], [0, 3], "nobody to mend: nothing happens")
	await f.end_player_turn()
	assert_eq(necro.intent.kind, "resurrect", "raising him comes first")
	f.player.hp = 40
	await f.end_player_turn()
	assert_true(not wall.knocked and wall.size() == 3, "back up, with 3 Essence")
	assert_true(necro.behind, "and the Necromancer is hidden again")
	var g := _fight(["shield_bearer", "necromancer"], ["fire_ball"], "")
	g.enemies[0].remove_right(3)
	await g._do_move(g.enemies[1], g.enemies[1].def.moves[1])
	assert_eq(g.enemies[0].size(), 11, "he heals his skeleton 3, back to its 11")
	var h := _fight(["shield_bearer", "necromancer"], ["fire_ball"], "")
	h.enemies[0].remove_right(11)
	h._cleanup()
	h.enemies[1].remove_right(3)
	h._cleanup()
	h._check_end()
	assert_true(h.over, "the Necromancer dead: the bones stay down, the fight is won")


func test_act2_easy_pool_without_the_orphans() -> void:
	var names: Array = EnemyDefs.POOLS[2].easy.map(func(x): return x.name)
	assert_true("Starving Mobs" in names and not ("The Orphans" in names))
	assert_true(not EnemyDefs.E.has("orphan_bush"), "the Orphans are gone")


func test_act2_tier15_maddened_soldier() -> void:
	var f := _fight(["mad_soldier"], ["fire_ball", "water_wall"], "")
	var e: EnemyState = f.enemies[0]
	assert_eq(e.size(), 12)
	f.player.hp = 40
	await f.end_player_turn()
	assert_eq(f.player.hp, 38.0, "one hit for 2")
	await f._strike("F")
	assert_eq(e.intent.get("hits", 1), 1, "the chant doesn't count")
	for id in ["fire_ball", "water_wall"]:
		f.charges[id] = 1
		await f.resolve_spell(id, 0)
	assert_eq(e.intent.hits, 3, "two spells cast: two more hits, shown at once")
	f.player.shield = 0
	f.player.lasting = 0
	f.player.hp = 40
	await f.end_player_turn()
	assert_eq(f.player.hp, 34.0, "three hits of 2")
	assert_eq(e.intent.get("hits", 1), 1, "and back to one next turn")


func test_act2_tier15_tree_dwellers() -> void:
	var f := _fight(["tree_dweller"], ["fire_ball"], "")
	assert_eq(f.enemies.map(func(x): return x.size()), [12])
	await f.end_player_turn()
	assert_eq(f.player.burn, 3, "4 Poison (2 from each of the two), and the new turn has already ticked it down by 1")
	f.enemies[0].remove_right(12)
	f._cleanup()
	assert_true(f.alive().is_empty(), "one tree, one set of Essence")
	assert_eq(EnemyDefs.POOLS[2].easy.size(), 4, "(the Orphans are gone)")


func test_act2_tier2_headless_horseman() -> void:
	var f := _fight(["headless_horseman"], ["fire_ball", "water_wall"], "")
	var e: EnemyState = f.enemies[0]
	assert_eq(e.size(), 16)
	f.player.hp = 40
	await f.end_player_turn()
	assert_eq(f.player.hp, 28.0, "6 twice")
	await f.end_player_turn()
	assert_eq(f.player.hp, 24.0, "the scream: 4 damage")
	assert_eq(f.player.silenced.size(), 1, "and one spell silenced")
	f.player.silenced.clear()
	e.remove_right(6)
	f._cleanup()
	assert_true(e.intent.get("head", false), "at 10: the head is his next move")
	await f.end_player_turn()
	assert_eq(f.player.silenced.size(), 2, "every spell silenced")
	for k in 3:
		assert_eq([e.intent.n, e.intent.hits], [6, 2], "only the one move from now on")
		await f.end_player_turn()


func test_act2_tier2_scavengers_and_flying() -> void:
	var f := _fight(["scav_rat", "scav_hyena", "scav_vulture", "scav_beetle"], ["fire_ball"], "")
	var rat: EnemyState = f.enemies[0]
	var vulture: EnemyState = f.enemies[2]
	var beetle: EnemyState = f.enemies[3]
	assert_eq(f.enemies.map(func(x): return x.size()), [6, 6, 6, 6])
	assert_true(vulture.flying and beetle.armor[0])
	await f._strike("AFW")
	assert_eq(vulture.size(), 6, "the chant can't reach a flyer")
	assert_true(2 in f.target_candidates(), "a spell can")
	vulture.remove_right(1)
	f._cleanup()
	assert_true(not vulture.flying and vulture.grounded == 1, "hit: down, and stunned")
	f.player.hp = 40
	await f.end_player_turn()
	assert_eq(rat.power, 1, "the Hyena's howl")
	assert_eq(f.player.hp, 33.0, "rat 1x3, then the howl, then the beetle 3 + 1 Power; the vulture lies stunned")
	assert_eq(vulture.grounded, 0)
	assert_eq(vulture.intent.kind, "take_off", "next it means to fly back up")
	await f._strike("AFW")
	assert_true(vulture.size() < 5, "on the ground the chant reaches it")
	if not vulture.is_dead():
		f.player.hp = 99
		await f.end_player_turn()
		assert_true(vulture.flying, "it took off: flying again")
		assert_eq(vulture.fly_size, vulture.size(), "any Essence it loses from here brings it down again")
		assert_true(vulture.intent.kind != "take_off", "and back to its own moves")


func test_act2_tier2_sentinel() -> void:
	var f := _fight(["sentinel"], ["fire_ball"], "")
	var e: EnemyState = f.enemies[0]
	assert_eq(e.size(), 16)
	assert_eq(e.name, "Red Sentinel")
	f.player.hp = 100
	for k in 3:
		assert_eq(e.intent.kind, "dormant")
		await f.end_player_turn()
	assert_eq(f.player.hp, 100.0, "three turns of nothing")
	await f.end_player_turn()
	assert_eq(f.player.hp, 97.0, "then 3 once")
	await f.end_player_turn()
	assert_eq(f.player.hp, 91.0, "3 twice")
	await f.end_player_turn()
	assert_eq(f.player.hp, 79.0, "3 four times")
	await f.end_player_turn()
	assert_eq(f.player.hp, 79.0, "it stuns itself")
	await f.end_player_turn()
	assert_eq(f.player.hp, 76.0, "and starts over")
	var g := _fight(["sentinel"], ["fire_ball"], "")
	g.player.hp = 100
	g.enemies[0].remove_right(3)
	g._cleanup()
	assert_eq(g.enemies[0].intent.kind, "dormant", "13 left: still asleep")
	g.enemies[0].remove_right(1)
	g._cleanup()
	assert_eq(g.enemies[0].intent.kind, "attack", "at 12 Essence it wakes at once")
	await g.end_player_turn()
	assert_eq(g.player.hp, 97.0)


func test_act1_flyers() -> void:
	for id in ["leech_bat", "hush_moth", "winged_tortoise"]:
		var f := _fight([id], ["fire_ball"], "")
		assert_true(f.enemies[0].flying, id + " flies")


## The Hush Moth in the marble fight (the user, 2026-11-27): its normal HP (20, 14 after the Act 1 cut), flying (its flying picture), knocked down after
## FLY_HITS hits (then its fallen picture, stunned).
func test_hush_moth_marble_flyer() -> void:
	var r := MarblesRun.new()
	r.setup(3)
	r.act = 1
	r.cards = ["spark"]
	var f := MarblesFight.new()
	f.setup(r, ["hush_moth"])
	assert_eq(f.foes[0].max_hp, roundi(roundi(14 * ManaHungry.HP_MULT) * MarblesFight.ACT1_HP_MULT) if MarblesFight.mana_hungry_1 else roundi(14 * MarblesFight.ACT1_HP_MULT), "its normal HP: 20, less the Act 1 30% (and the mana hungry_1 test's +20%), then Act 1's +50% (2026-12-03)")
	assert_true(f.foes[0].es.flying, "it flies")
	for k in StageFight.FLY_HITS:
		f._hit(f.foes[0], 1)
	assert_true(not f.foes[0].es.flying, "knocked down")
	assert_true(f.foes[0].stun > 0, "and stunned")


## Test "mana hungry_1" (the user, 2026-11-29): every enemy move is an anti-spell with a fixed pattern of 3-5 marbles;
## chanting it cancels the move. Only while MarblesFight.mana_hungry_1 is on.
func _mh_chant(f: MarblesFight, orbs: String) -> void:
	f.chant.clear()
	for ch in orbs:
		f.chant.append({"c": ch, "sym": "", "uid": -1, "src": -1})
	f.do_chant()


func test_mana_hungry_normal_moves_plain() -> void:
	if not MarblesFight.mana_hungry_1:
		return
	var r := MarblesRun.new()
	r.setup(3)
	r.act = 1
	r.cards = ["spark"]
	var f := MarblesFight.new()
	f.setup(r, ["ashling"])
	assert_eq(String(f.foes[0].intent.get("orbs", "")), "", "a normal move has no anti-spell (only the big moves do)")
	assert_eq(f.snap().foes[0].anti.size(), 0, "no spell for an enemy that isn't significant")


## The significant enemies' big move: it charges for its turns, then goes off; chanting its 5 marbles cancels it.
func test_mana_hungry_big_move() -> void:
	if not MarblesFight.mana_hungry_1:
		return
	var r := MarblesRun.new()
	r.setup(3)
	r.act = 1
	r.max_hp = 999
	r.hp = 999
	r.cards = ["spark"]
	var f := MarblesFight.new()
	f.setup(r, ["rolling_bear"])
	var bear: StageFight.Foe = f.foes[0]
	assert_true(f.bigs.has(bear), "the Rolling Bear (hard pool) has a big move")
	var st: Dictionary = f.bigs[bear]
	assert_eq(String(st.b.orbs).length(), 3, "Avalanche's pattern is 3 long (an ordinary enemy: 2-3, the user 2026-12-03)")
	assert_eq(int(st.left), int(st.b.turns), "it is charging from the start")
	assert_eq(f.snap().foes[0].anti.size(), 1, "one spell: its big move")
	assert_eq(String(bear.intent.kind), "hold", "charging, it has no other intent")
	var turns := int(st.b.turns)
	for k in turns:
		f.events.clear()
		f.end_turn()
	assert_true(f.events.any(func(e): return String(e.type) == "casts" and String(e.name) == String(st.b.name)), "it goes off after its turns")
	assert_eq(int(st.left), 0, "and stops charging")
	var f2 := MarblesFight.new()
	f2.setup(r, ["rolling_bear"])
	var st2: Dictionary = f2.bigs[f2.foes[0]]
	_mh_chant(f2, String(st2.b.orbs))
	assert_eq(int(st2.left), 0, "chanted: cancelled")
	assert_eq(int(st2.cd), ManaHungry.BIG_REST, "it rests before charging again")


## No heal with everyone at full HP (the user, 2026-11-29): the Ripple Sprite's first move is its heal, so it attacks.
func test_mana_hungry_no_heal_at_full_hp() -> void:
	if not MarblesFight.mana_hungry_1:
		return
	var r := MarblesRun.new()
	r.setup(3)
	r.act = 1
	r.cards = ["spark"]
	var f := MarblesFight.new()
	f.setup(r, ["triplet_water"])
	assert_eq(String(f.foes[0].intent.kind), "attack", "nobody hurt: no heal")
	f.bigs.erase(f.foes[0])  # (its moves only, not its Tidal Wave charging)
	f.foes[0].hp -= 3
	f._plan(f.foes[0])
	f._plan(f.foes[0])
	assert_true(String(f.foes[0].intent.kind) in ["heal", "attack"], "hurt: its moves as usual")


## The Slimelord (was the Greenseer, the user 2026-11-29): alone, he calls a slime only when there is none; each try
## is one marble shorter (5, 4, 3, down to 2).
func test_mana_hungry_slimelord() -> void:
	if not MarblesFight.mana_hungry_1:
		return
	var r := MarblesRun.new()
	r.setup(3)
	r.act = 1
	r.max_hp = 999
	r.hp = 999
	r.cards = ["spark"]
	var f := MarblesFight.new()
	f.setup(r, ["greenseer"])
	var lord: StageFight.Foe = f.foes[0]
	assert_eq(lord.max_hp, roundi(30 * MarblesFight.ACT1_HP_MULT), "his 30 HP, then Act 1's +50% (2026-12-03)")
	var st: Dictionary = f.bigs[lord]
	assert_eq(String(st.b.orbs).length(), 3, "his first call: 3 marbles (an ordinary enemy, the user 2026-12-03)")
	for k in 2:
		f.end_turn()
	assert_true(f.alive().any(func(x): return x.id in ManaHungry.SLIMES), "a slime comes")
	for k in 4:
		f.end_turn()
	assert_eq(int(st.left), 0, "with a slime about, he doesn't call another")
	for x in f.alive():
		if x.id in ManaHungry.SLIMES:
			x.hp = 0
	f.end_turn()
	assert_eq(String(st.b.orbs).length(), 2, "his next call is a marble shorter")


## The Bramble Matron's Overgrowth (test mana hungry_1): 2 of your cards locked; a lock breaks when the chant holds its
## 2 marbles, and the card can be cast in that same chant.
func test_mana_hungry_overgrowth_locks() -> void:
	if not MarblesFight.mana_hungry_1:
		return
	var r := MarblesRun.new()
	r.setup(5)
	r.max_hp = 999
	r.hp = 999
	r.cards = ["spark", "splash", "paper_cut"]
	var f := MarblesFight.new()
	f.setup(r, ["bramble_matron"])
	var her: StageFight.Foe = f.foes.filter(func(x): return x.id == "bramble_matron")[0]
	assert_eq(int(f.bigs[her].left), 1, "Overgrowth: one turn")
	f.end_turn()
	assert_eq(f.locks.size(), 2, "2 spells locked")
	var ci: int = f.locks.keys()[0]
	assert_true(not f.usable(ci), "a locked spell can't be cast")
	_mh_chant(f, String(f.locks[ci]))
	assert_true(not f.locks.has(ci), "chanting its 2 marbles breaks the lock")


## The Bramble Matron in the marble fight (the user, 2026-11-27): her hedges don't attack; while one stands she can't be
## hit and gives them Thorns and Shield in turn; with both down she calls them back on her next turn.
func test_bramble_matron_marble() -> void:
	var r := MarblesRun.new()
	r.setup(5)
	r.cards = ["spark"]
	var f := MarblesFight.new()
	f.setup(r, ["bramble_matron"])
	var her: StageFight.Foe = f.foes.filter(func(x): return x.id == "bramble_matron")[0]
	f.bigs.erase(her)  # (her hedges' turns only: while she charges a big move (test mana hungry_1) she does nothing else)
	assert_eq(her.hedges.size(), 2)
	for h in her.hedges:
		assert_eq(String(h.intent.get("kind", "")), "hold", "the hedges don't attack")
	assert_true(her.shielded(), "she stands behind them")
	var kinds := []
	for k in 2:
		f._plan(her)
		kinds.append(String(her.intent.kind))
	assert_true("thorns_team" in kinds and "block_team" in kinds, "Thorns and Shield in turn")
	f._act(her, {"kind": "block_team", "n": 5})
	assert_eq(her.hedges[0].block, 5)
	for h in her.hedges:
		h.hp = 0
	f._plan(her)
	assert_eq(String(her.intent.kind), "summon_hedges", "both down: she will call them back")
	assert_true(not her.shielded())
	f._act(her, her.intent)
	assert_true(her.hedges.all(func(h): return h.hp == h.max_hp), "whole again")
	assert_true(her.shielded())


func test_rot_snake() -> void:
	var f := _fight(["rot_snake"], ["fire_ball"], "")
	assert_eq(f.enemies[0].size(), 10)
	f.player.hp = 40
	await f.end_player_turn()
	assert_eq([f.player.hp, f.player.burn], [35.0, 4], "Poison 5 bites and drops by 1 as your turn starts")
	await f.end_player_turn()
	assert_eq(f.player.burn, 4, "the bite adds 1, the new turn takes 1")
	assert_eq(f.player.hp, 25.0, "the bite for 5, then Poison 5 ticks")
	assert_true(EnemyDefs.POOLS[2].hard.any(func(x): return x.ids == ["headless_horseman"]), "the Horseman is hard now")


func test_blue_sentinel_and_the_twins() -> void:
	var f := _fight(["blue_sentinel"], ["fire_ball"], "FWA")
	var e: EnemyState = f.enemies[0]
	assert_eq([e.size(), e.intent.kind], [16, "dormant"])
	f.player.hp = 100
	e.remove_right(4)
	f._cleanup()
	assert_eq(e.intent.kind, "freeze", "at 12 it wakes")
	await f.end_player_turn()
	assert_eq(f.player.hp, 98.0, "freeze 1, 2 damage")
	await f.end_player_turn()
	assert_eq(f.player.hp, 94.0, "freeze 2, 4 damage")
	await f.end_player_turn()
	assert_eq(f.player.hp, 90.0, "freeze 4, 4 damage")
	await f.end_player_turn()
	assert_eq(f.player.hp, 88.0, "and round again")
	assert_true("twin_sentinels" in EnemyDefs.elites(2))
	assert_eq(EnemyDefs.ids_of("twin_sentinels"), ["sentinel", "blue_sentinel"])
	assert_true(EnemyDefs.POOLS[2].medium.any(func(x): return x.ids == ["blue_sentinel"]), "alone it is a normal fight")


func test_freeze_stacks_on_essence() -> void:
	var f := _fight(["ashling"], ["fire_ball"], "FW")
	await f._do_move(f.enemies[0], {"kind": "freeze", "n": 4})
	var total := 0
	for s in f.player.stock:
		assert_true(s.frozen)
		total += s.freeze_n
	assert_eq(total, 4, "2 Essence, 4 stacks")
	var s0: Dictionary = f.player.stock[0]
	s0.freeze_n = 2
	f.player.stock[1].freeze_n = 1
	await f.end_player_turn()
	assert_true(s0.frozen and s0.freeze_n == 1, "a stack wears off each turn")
	assert_true(not f.player.stock[1].frozen)


func test_ignite_stacks_and_shows_what_it_burns() -> void:
	var f := _fight(["ashling"], ["fire_ball"], "")
	var m := {"kind": "ignite_spell", "n": 1, "turns": 9999, "until_cast": true}
	await f._do_move(f.enemies[0], m)
	assert_eq(f.ignite_damage("fire_ball"), 5)
	await f._do_move(f.enemies[0], m)
	assert_eq(f.ignite_damage("fire_ball"), 10, "lit again: 5 more")
	f.player.hp = 40
	f.charges["fire_ball"] = 1
	await f.resolve_spell("fire_ball", 0)
	assert_eq(f.player.hp, 30.0)
	assert_true(not f.player.ignited.has("fire_ball"))
	assert_eq(f.ignite_damage("fire_ball"), 5, "cast: the fire is out")


func test_act2_tier1_bog_lantern() -> void:
	var f := _fight(["bog_fish"], ["fire_ball"], "")
	var fish: EnemyState = f.enemies[0]
	assert_eq(f.enemies.size(), 1, "the lamp is part of the fish: one enemy")
	assert_eq(fish.size(), 12)
	assert_true(fish.intent.kind != "stun", "turn 1: one of its usual moves")
	f.player.stun_turns = 0
	await f.end_player_turn()
	assert_true(fish.intent.kind != "stun", "turn 2: still its usual moves")
	await f.end_player_turn()
	assert_eq(fish.intent.kind, "stun", "turn 3: the lamp flashes")
	f.player.stun_turns = 0
	await f.end_player_turn()
	assert_eq(f.player.stun_turns, 1, "and you are Stunned for a turn")
	assert_true(fish.intent.kind != "stun", "then the clock starts over")


func test_act2_tier1_bug_hunter() -> void:
	var f := _fight(["bug_hunter"], ["fire_ball"], "")
	var bot: EnemyState = f.enemies[0]
	assert_eq(bot.size(), 9)
	f.player.hp = 100
	for k in 3:
		assert_eq([bot.intent.kind, bot.intent.also.kind, bot.intent.also.n], ["attack", "summon_clock", 3 - k], "the laser, and the clock")
		await f.end_player_turn()
	assert_eq(f.player.hp, 85.0, "5 a turn")
	assert_eq(bot.intent.also.kind, "summon", "the 4th turn: the call")
	await f.end_player_turn()
	assert_eq(f.alive().size(), 2, "a Sentinel has come")
	assert_true(f.alive()[1].id in ["sentinel", "blue_sentinel"])
	assert_true(not bot.intent.has("also") and bot.intent.kind == "attack", "only once: from now on just the laser")
	await f.end_player_turn()
	assert_eq(f.alive().size(), 2, "no second Sentinel")
	bot.remove_right(9)
	f._cleanup()
	assert_true(bot.is_dead(), "no reboot, no explosion")


func test_act2_pool_keeps_summons_out() -> void:
	var pool := EnemyDefs.normals(2)
	for id in ["spiderling_a", "spiderling_b", "spider_cocoon", "mob_torch", "necromancer"]:
		assert_true(not (id in pool), id + " is not a random Act 2 enemy")


func test_the_flying_turtle_pays_you_back_next_fight() -> void:
	var run := RunState.new()
	run.setup(db, ["fire_ball"], [], 3)
	var ev := MapEvents.get_event("flying_turtle")
	run.event_outcome(ev.options[1])
	assert_eq(run.marble_start.get("turtle", 0), 0, "walking away: no visit")
	run.event_outcome(ev.options[0])
	assert_eq(run.marble_start.get("turtle", 0), 10, "helped him up: he comes, and knocks one enemy for 10")
	assert_eq(run.marble_run().start.get("turtle", 0), 10, "the next fight takes it")


func test_cactus_maze() -> void:
	var run := RunState.new()
	run.setup(db, ["fire_ball", "water_wall", "tailwind"], [], 3)
	run.spellbook = ["fire_ball", "water_wall"]
	run.loadout = ["fire_ball", "water_wall"]
	var ev := MapEvents.get_event("cactus_maze")
	# cast a spell (you keep it): offensive -> 10 damage, defensive -> nothing, utility -> 2 random Essence next fight
	assert_eq(ev.options[1].label, "Use a spell")
	run.player.hp = 40
	var res := run.event_outcome(ev.options[1], -1, "fire_ball")
	assert_eq([run.player.hp, run.marble_start.get("might", 0)], [30.0, 1], "10 HP, and the rage: 1 Might next fight")
	run.event_outcome(ev.options[1], -1, "water_wall")
	assert_eq(run.marble_start.get("expose", 0), 2, "ripped breeches: 2 Expose next fight")
	var mr := run.marble_run()
	assert_eq([mr.start.get("might", 0), mr.start.get("expose", 0)], [1, 2], "the next fight takes them")
	run.event_outcome(ev.options[1], -1, "tailwind")
	assert_eq(run.fight_gift.size(), 2)
	assert_true("water_wall" in run.spellbook)
	# follow the voice three times: 1-5 damage each time, the same three choices again, then the Cactus Heart
	var opt: Dictionary = ev.options[2]
	for k in 3:
		run.player.hp = 40
		res = run.event_outcome(opt)
		assert_true(run.player.hp >= 37.0 and run.player.hp <= 39.0, "1 to 3 damage")
		assert_true(not String(res.text).contains("{n}"))
		if k < 2:
			assert_eq(res.then.options.size(), 3, "the same three choices again")
			opt = res.then.options[2]
	assert_true("cactus_heart" in run.artifacts and not res.has("then"))


func test_thorns_are_left_damage_and_the_cactus_heart_heals() -> void:
	var f := _fight(["ashling"], ["fire_ball"], "")
	f.artifacts = ["cactus_heart"]
	var e: EnemyState = f.enemies[0]
	_set_hp(e, "FWAFW")
	f.player.passives["thorns"] = 1
	f.player.hp = 20
	f.player.shield = 0
	f._do_move(e, {"kind": "attack", "n": 2, "hits": 2})
	assert_eq(e.hp_text(), "AFW", "each hit: its leftmost Essence")
	assert_eq(f.player.hp, 20.0 - 2 * (2 + e.dmg_bonus) + 10, "5 HP back per Essence the Thorns took")


func test_nice_lute_weakens_every_10th_spell() -> void:
	var f := _fight(["ashling"], ["fire_ball"], "FF")
	f.artifacts = ["nice_lute"]
	f.player.lute_casts = 9
	f.cast_chant(_all(2))
	f.resolve_spell("fire_ball", 0)
	assert_true(f.enemies.is_empty() or f.enemies[0].weak_turns >= 1 or f.over, "the 10th spell: Weaken on all")
	assert_eq(f.player.lute_casts, 10)


func test_new_commons() -> void:
	# Flare: Burn 1 per 2 Fire in the chant (FFFF: Burn 2)
	var g := _fight(["ashling"], ["flare"], "FFFF")
	g.cast_chant(_all(4))
	g.resolve_spell("flare", 0)
	assert_eq(g.enemies[0].burn, 2)
	# Chill: 3 Shield per Armour broken
	var h := _fight(["ashling"], ["chill"], "WW")
	h.enemies[0].armor[0] = true
	h.enemies[0].armor[1] = true
	h.cast_chant(_all(2))
	h.resolve_spell("chill", 0)
	assert_eq(h.player.shield, 6.0)
	# Unbind: 2 HP per debuff cured
	var u := _fight(["ashling"], ["unbind"], "AW")
	u.player.hp = 30
	u.player.silenced = {"x": 2}
	u.player.ignited = {"y": 1}
	u.cast_chant(_all(2))
	u.resolve_spell("unbind", 0)
	assert_eq(u.player.hp, 34.0)
	assert_true(u.player.silenced.is_empty() and u.player.ignited.is_empty())
	assert_eq(SpellText.card_text(db.get_spell("updraft_lance")), "Deal 1 Right damage to 2 random enemies.")


func test_durability_and_the_handyman_power() -> void:
	# Durability 2: two casts, then it's gone; the Handyman Power gives it (and every such spell) 1 more
	var f := _fight(["ashling"], ["fire_ball", "handyman_power"], "FWFF")
	_set_hp(f.enemies[0], "WWWWWWWWWWWW")
	f.loadout[0] = f.loadout[0].duplicate(true)  # (not the shared one)
	var fb: Dictionary = f.loadout[0]
	fb.durability = 2
	assert_eq(f.durability_left(fb), 2)
	f.cast_chant(_all(4))
	f.resolve_spell("fire_ball", 0)
	assert_eq(f.durability_left(fb), 1)
	f.resolve_spell("handyman_power")
	assert_eq(f.durability_left(fb), 2, "the Handyman: +1 Durability")
	assert_true(SpellText.card_text(fb).contains("Durability"))
	var hp: Dictionary = db.get_spell("handyman_power")
	assert_eq([hp.pattern, hp.rarity, hp.power, hp.get("unlock_by", "")], ["FW", "rare", true, "handyman"])
	# worn out: gone for the fight
	f.player.durability[fb.id] = 1
	f._wear(fb)
	assert_true(f.broken.has(fb.id) and not f.active_spells().has(fb), "Durability 0: broken")
	assert_true(f.shown_spells().has(fb), "it stays in the row, cracked")
	# Tinker's Glue: mended, with 1 Durability
	f.mend_spell(fb.id)
	assert_true(not f.broken.has(fb.id))
	assert_eq(f.durability_left(fb), 1)


func test_refund_disturbance_and_the_pool() -> void:
	# Refund 2: the two chant Essence you pick come back after the Release
	var f := _fight(["ashling"], ["fire_ball"], "FWA")
	_set_hp(f.enemies[0], "WWWWWWWW")
	var picks := [0, 2]
	f.chant_picker = func(_s): return picks.pop_front()
	f.cast_chant(_all(3))
	f._apply({"op": "retain", "n": 2}, f.loadout[0], {}, f.turn_ctx)
	f.finish_turn()
	var els := f.player.stock.map(func(s): return s.el)
	assert_true("F" in els and "A" in els, "the F and the A came back")
	assert_eq(SpellText.describe_op({"op": "retain", "n": 2}), "Refund 2")
	# Disturbance: an Essence added to the chant knocks the same one off a random enemy
	var g := _fight(["ashling"], ["fire_ball"], "FF")
	_set_hp(g.enemies[0], "WFW")
	g.player.passives["disturbance"] = 1
	g.cast_chant(_all(2))
	g.placer = func(_s, _el): return 0
	g._apply({"op": "infuse", "el": "F", "n": 1}, g.loadout[0], {})
	assert_eq(g.enemies[0].hp_text(), "WW", "its only Fire")
	var d: Dictionary = db.get_spell("disturbance")
	assert_eq([d.pattern, d.rarity, d.power], ["FWA", "legendary", true])


func test_rare_batch() -> void:
	# Exhaust: gone from the fight and the spellbook
	var run := RunState.new()
	run.setup(db, ["storm_sermon", "fire_ball", "water_wall"], [], 5)
	run.spellbook = ["storm_sermon", "fire_ball"]
	run.loadout = ["storm_sermon", "fire_ball"]
	var g := run.make_fight(["ashling"])
	g.player.stock.clear()
	for el in "AWWWA":  # (Storm Sermon: A ? W ? A)
		g.player.add_element(el)
	g.cast_chant([0, 1, 2, 3, 4])
	g.resolve_spell("storm_sermon")
	assert_true("storm_sermon" in g.exhausted)
	assert_true(not g.loadout.any(func(s): return s.id == "storm_sermon"))
	g.won = true
	run.finish_fight(g)
	assert_true(not ("storm_sermon" in run.spellbook), "gone for the run")
	# All In: next turn's Essence go into this chant now
	var h := _fight(["ashling"], ["phase_shift"], "F")
	_set_hp(h.enemies[0], "WWWWWWWWWW")
	h.player.next_draw = [{"el": "W", "temp": false}, {"el": "A", "temp": false}]
	h.cast_chant(_all(1))
	h.resolve_spell("phase_shift")
	assert_eq(h.chant_string(), "FWA")
	assert_true(h.player.next_draw.is_empty(), "not again next turn")
	# Water Prison: the chant holds at most 6
	h.player.passives["chant_max"] = 6
	assert_eq(h.player.chant_slots(), 6)


func test_perpetual_motion() -> void:
	# Daedalus's Perpetual Motion: Snipe 1 at the start of each of your turns; its badge shines when it does
	var f := _fight(["ashling"], ["perpetual_motion"], "FAAF")
	_set_hp(f.enemies[0], "WWWWWWWW")
	f.enemies[0].def.moves = [{"kind": "mend", "n": 0, "el": "W"}]
	var procs := []
	f.anim = func(ev): if ev.type == "power_proc": procs.append(ev.id)
	f.cast_chant(_all(4))
	f.resolve_spell("perpetual_motion")
	var before: int = f.enemies[0].size()
	f.begin_player_turn()
	assert_eq(f.enemies[0].size(), before - 1, "sniped 1")
	assert_true("perpetual_motion" in procs, "its badge shone")
	var pm: Dictionary = db.get_spell("perpetual_motion")
	assert_eq([pm.pattern.length(), pm.rarity, pm.power], [4, "legendary", true])


func test_desperate_measure() -> void:
	var f := _fight(["ashling"], ["desperate_measure", "water_wall"], "AFAWW")
	_set_hp(f.enemies[0], "WWWWWWWWWW")
	f.player.hp = 20
	var mhp: float = f.player.max_hp
	f.cast_chant(_all(5))
	f.resolve_spell("desperate_measure", 0)
	assert_eq(f.enemies[0].burn, 6)
	assert_eq(f.player.max_hp, mhp + 6)
	assert_eq(f.player.hp, 32.0, "heal 6, and the 6 new max HP")
	var ww: Dictionary = f.loadout[1]
	assert_eq(f.durability_left(ww), 1, "Water Wall had no Durability: now 1")
	f.resolve_spell("water_wall")
	assert_true(f.broken.has("water_wall"), "one cast and it breaks")


func test_legendary_batch() -> void:
	# Braum's Resolve: all your Shield is Lasting
	var f := _fight(["ashling"], ["braums_resolve", "water_wall"], "AAAWW")
	_set_hp(f.enemies[0], "FFFFFFFFFF")
	f.cast_chant(_all(5))
	f.resolve_spell("braums_resolve")
	f.resolve_spell("water_wall")
	assert_eq([f.player.shield, f.player.lasting], [0.0, 4.0], "Water Wall's 4 Shield is Lasting")
	# Steam Engine: 2 Shield for each Burn you apply
	var g := _fight(["ashling", "ashling"], ["steam_engine", "wildfire"], "FWFWFA")
	g.cast_chant(_all(6))
	g.resolve_spell("steam_engine")
	g.resolve_spell("wildfire")
	assert_eq(g.player.shield, 4.0, "Burn on 2 enemies: 4 Shield")
	# The Flood: every Fire of an enemy
	var h := _fight(["ashling"], ["supernova"], "WWWWW")
	_set_hp(h.enemies[0], "FWFAFW")
	h.cast_chant(_all(5))
	h.resolve_spell("supernova", 0)
	assert_eq(h.enemies[0].hp_text(), "WAW")
	var br: Dictionary = db.get_spell("braums_resolve")
	assert_eq([br.name, br.pattern, br.rarity, br.power], ["Braum's Resolve", "AAA", "rare", true])


func test_every_spell_triggers_once_per_turn() -> void:
	var f := _fight(["ashling"], ["water_wall", "droplet"], "WWWWWW")
	f.cast_chant(_all(6))
	assert_eq(f.charges.get("water_wall", 0), 1, "WW x3 in the chant, but it triggers once")
	assert_eq(f.charges.get("droplet", 0), 1)


func test_infuse_is_retroactive() -> void:
	# Spark Word (WA) puts a Fire into the chant; placed first, FWA becomes FFWA and Fire Ball (FF) comes alive
	var f := _fight(["ashling"], ["spark_word", "fire_ball"], "FWA")
	_set_hp(f.enemies[0], "WWWWWWWW")
	f.placer = func(_s, _el): return 0  # FWA -> F FWA = FFWA
	f.cast_chant(_all(3))
	assert_true(not f.charges.has("fire_ball"), "no FF yet")
	f.resolve_spell("spark_word")
	assert_eq(f.chant_string(), "FFWA")
	assert_eq(f.charges.get("fire_ball", 0), 1, "the new FF brings Fire Ball to life")


func test_rearrange_moves_a_chant_element_and_recounts() -> void:
	# Tempest (AAA): FWFA has no FF; moving the second F next to the first makes FFWA and wakes Fire Ball (FF)
	var f := _fight(["ashling"], ["tempest", "fire_ball"], "AAAFWF")
	_set_hp(f.enemies[0], "WWWWWWWW")
	f.arranger = func(_s): return [5, 4]  # AAAFWF -> AAAFFW
	f.cast_chant(_all(6))
	assert_true(not f.charges.has("fire_ball"), "no FF yet")
	f.resolve_spell("tempest")
	assert_eq(f.chant_string(), "AAAFFW")
	assert_eq(f.charges.get("fire_ball", 0), 1, "the new FF brings Fire Ball to life")
	assert_eq(SpellText.card_text(db.get_spell("tempest")), "Gain 2 Random next turn.\nSelf-Rearrange 1.")


func test_changing_the_chant_never_puts_a_live_spell_to_sleep() -> void:
	# Tempest (AAA) and Fire Ball (FF) both wake on AAAFF; moving the last F to the front (FAAAF) breaks up FF,
	# but Fire Ball stays alive
	var f := _fight(["ashling"], ["tempest", "fire_ball"], "AAAFF")
	_set_hp(f.enemies[0], "WWWWWWWW")
	f.arranger = func(_s): return [4, 0]  # AAAFF -> FAAAF
	f.cast_chant(_all(5))
	assert_eq(f.charges.get("fire_ball", 0), 1)
	f.resolve_spell("tempest")
	assert_eq(f.chant_string(), "FAAAF")
	assert_eq(f.charges.get("fire_ball", 0), 1, "Fire Ball keeps its charge")
	assert_true(not f.charges.has("tempest"), "the spell just cast is used up")


func test_duplicate_copies_an_element_in_the_chant() -> void:
	var f := _fight(["ashling"], ["resonance"], "AFW")
	f.chant_picker = func(_s): return 1  # the F
	f.cast_chant(_all(3))
	f.resolve_spell("resonance")
	assert_eq(f.chant_string(), "AFFW")


func test_strike_steps_left_to_right() -> void:
	var f := _fight(["ashling"], [], "WFFW")
	_set_hp(f.enemies[0], "FFWAAA")
	f.player.hp = 99
	var steps := []
	f.anim = func(ev):
		if ev.type == "chant_step":
			steps.append([ev.pos, ev.hits.map(func(h): return h[1])])
	f.cast(_all(4))
	# FFW is found at chant positions 1-3: HP element 0 falls at step 1, 1 at step 2, 2 at step 3
	assert_eq(steps, [[0, []], [1, [0]], [2, [1]], [3, [2]]])


func test_grimoire_adds_two_spells() -> void:
	var f := _fight(["ashling"], ["grimoire"], "WFWA")
	f.spellbook = [db.get_spell("fire_ball"), db.get_spell("water_wall"), db.get_spell("tailwind"), db.get_spell("grimoire")]
	f.cast_chant(_all(4))
	f.resolve_spell("grimoire")
	assert_eq(f.loadout.size(), 4, "Grimoire + 2 spells, and a third takes the Power's place")
	assert_eq(f.active_spells().size(), 3, "the Power left the row, and its place was filled")


func test_rewards_follow_rarity() -> void:
	var run := RunState.new()
	var all: Array = db.all_spells.map(func(s): return s.id)
	run.setup(db, all, [], 9)
	for s in run.spell_offer(3, "boss"):
		assert_eq(s.rarity, "legendary")
	var with_rare := 0
	var elite_better := 0
	for i in 600:
		if run.spell_offer(3, "fight").any(func(s): return s.rarity == "rare"):
			with_rare += 1
		for s in run.spell_offer(3, "elite"):
			if s.rarity != "common":
				elite_better += 1
	# (2026-11-22, the user: about 1 offer in 5 has a Rare; an elite's cards are a little better: more Legendaries)
	assert_true(with_rare > 80 and with_rare < 170, "about 20%% of offers have a Rare, got %d of 600" % with_rare)
	assert_true(elite_better > 110 and elite_better < 260, "elites: about 1 spell in 10 Rare or better, got %d of 1800" % elite_better)


func test_reward_offers_mix_kinds() -> void:
	var run := RunState.new()
	var all: Array = db.all_spells.map(func(s): return s.id)
	run.setup(db, all, [], 5)
	for i in 60:
		var offer := run.spell_offer(3)
		var kinds := {}
		for s in offer:
			kinds[s.kind] = true
		assert_true(kinds.size() >= 2, "offer %d has kinds %s" % [i, kinds.keys()])


func test_gust_plucks_the_chosen_element() -> void:
	var f := _fight(["ashling"], ["gust"], "AF")
	_set_hp(f.enemies[0], "WWFAW")
	f.picker = func(_s, _e): return 3  # the Wind in the middle
	f.cast_chant(_all(2))
	f.resolve_spell("gust", 0)
	assert_eq(f.enemies[0].hp_text(), "WWF", "Snipe 2: the Wind, then the W that took its place")
	assert_eq(f.player.vulnerable, 2, "and you're Vulnerable 2")


func test_keywords_colour_words_and_numbers() -> void:
	var s := Keywords.colorize("Burn 2 on the target; gain 3 Shield.")
	assert_true(s.contains("[b]Burn[/b]") and s.contains("[b]2[/b]") and s.contains("[b]Shield[/b]"), s)
	assert_eq(Keywords.glossary("Burn 2 and Burn 1").size(), 1, "each keyword explained once")


func test_steal_any_puts_the_chosen_element_in_your_bag() -> void:
	var f := _fight(["ashling"], ["thieving_wind"], "AAA")  # (A A, anything)
	_set_hp(f.enemies[0], "FFAWF")
	f.picker = func(_s, _e): return 2  # the A
	f.cast_chant(_all(3))
	var before := f.player.stock.size()
	f.resolve_spell("thieving_wind", 0)
	assert_eq(f.enemies[0].hp_text(), "FFWF")
	assert_eq(f.player.stock.size(), before + 1)
	assert_eq(f.player.stock[-1].el, "A", "stolen into the bag, not the chant")
	assert_eq(f.chant_string(), "AAA")


func test_a_stolen_repainted_essence_is_any_in_your_bag() -> void:
	var f := _fight(["ashling"], ["ember_gust", "thieving_wind"], "AFAAA")
	var e: EnemyState = f.enemies[0]
	_set_hp(e, "FWFWF")
	f.painter = func(_s): return [0, 3]
	f.cast_chant(_all(5))
	f.resolve_spell("ember_gust")
	assert_eq(e.hp_text(), "FWF?F")
	e.rotate_right()  # (the painted mark moves with its Essence)
	assert_true(e.is_painted(4) and not e.is_painted(3))
	f.picker = func(_s, _e): return 4
	f.resolve_spell("thieving_wind", 0)
	assert_eq(e.hp_text(), "FFWF")
	assert_eq(f.player.stock[-1].el, "?", "a repainted Essence comes to you as Any")
	e.elements[0] = "W"
	e.convert("first", "A")
	assert_true(not e.is_painted(0))
	assert_eq(Chant.occurrences("FWA", "F?A"), [0], "an Any in the chant fits every element")
	assert_true(Chant.breaks_lock("WW", "A?W"), "and it can break a lock")


func test_steal_a_specific_element() -> void:
	var f := _fight(["ashling"], ["undercurrent"], "WW")
	_set_hp(f.enemies[0], "FWFWF")
	f.cast_chant(_all(2))
	f.resolve_spell("undercurrent", 0)
	assert_eq(f.enemies[0].hp_text(), "FFF", "up to 2 Water")
	assert_eq(f.player.stock.filter(func(s): return s.el == "W").size(), 2)
	assert_eq(Fight.base_durability(f.db.get_spell("undercurrent")), 1, "Undercurrent: Durability 1")


func test_sirens_call_steals_any_two() -> void:
	var f := _fight(["ashling"], ["sirens_call"], "WAAAW")  # (W A, anything, A W)
	_set_hp(f.enemies[0], "FWFAF")
	f.picker = func(_s, _e): return 2
	f.cast_chant(_all(5))
	var before := f.player.stock.size()
	f.resolve_spell("sirens_call", 0)
	assert_eq(f.enemies[0].hp_text(), "FWF", "the F, then the A")
	assert_eq(f.player.stock.size(), before + 2)


func test_spell_slots_start_at_5_and_cap_at_8() -> void:
	var run := RunState.new()
	run.setup(db, [], [], 3)
	assert_eq(run.active_slots(), 5)
	assert_eq(run.loadout.size(), 3, "Fire Ball, Water Wall, Tailwind")
	assert_true(not ("gust" in run.loadout), "Gust is not a starter")
	for a in ["spell_satchel", "broken_crown", "tangled_grimoire"]:
		run.gain_artifact(a)
	assert_eq(run.active_slots(), 8, "5 + 1 + 1 + 1")
	for a in Artifacts.ALL:
		if a.id in ["spell_satchel", "broken_crown", "tangled_grimoire"]:
			assert_eq(a.tier, "legendary", a.id)
			assert_eq(a.aspect, "Cursed", "%s: a spell slot always comes with a curse" % a.id)


func test_artifact_tiers() -> void:
	for a in Artifacts.ALL:
		assert_true(a.has("tier"), a.id)
		if a.tier == "legendary" and a.pool != "none":  # (the retired ones are never offered)
			assert_eq(a.pool, "boss", "%s: legendaries only drop from bosses" % a.id)
		if a.aspect == "Spell slots" or a.id in ["broken_crown", "spell_satchel", "tangled_grimoire"]:
			assert_true(a.tier in ["rare", "legendary"], "%s adds slots, so it can't be common" % a.id)
	var rng := RandomNumberGenerator.new()
	for i in 20:
		for k in Artifacts.keepsakes(rng, 3):
			assert_eq(k.tier, "common")


func test_fuse_keeps_every_element_first_card_first() -> void:
	var run := RunState.new()
	run.setup(db, [], [], 4)
	run.learn_spell("inferno")  # F?F
	var prev := run.fuse_preview("water_wall", "inferno")  # WW then F?F
	assert_eq(prev.pattern, "WWF?F", "the first spell's pattern, then all of the second's")
	assert_eq(prev.size, 5)
	assert_eq(prev.effects.size(), 2, "does both spells' effects")
	var other := run.fuse_preview("inferno", "water_wall")
	assert_eq(other.pattern, "F?FWW", "the order sets the pattern")
	assert_eq(other.name, prev.name, "but not the name")
	assert_true(not prev.name.contains("+"), "a real name: " + prev.name)
	var shot := run.fuse_preview("water_wall", "inferno", 2)
	assert_eq(shot.pattern, "WW?F", "the shot Essence is gone and the rest close up")
	assert_eq(shot.size, 4)
	run.fuse_commit(prev, "water_wall", "inferno")
	assert_true(not ("water_wall" in run.spellbook) and not ("inferno" in run.spellbook), "both used up")
	assert_true(prev.id in run.spellbook)
	assert_true(not run.can_fuse(prev.id), "fused spells can't be fused again")
	assert_true(not prev.has("durability"), "no Durability on either: none on the fusion")


func test_fusing_keeps_the_lowest_durability() -> void:
	var run := RunState.new()
	run.setup(db, [], [], 4)
	run.learn_spell("mist_veil")  # Durability 1
	var f := run.fuse_preview("water_wall", "mist_veil")
	assert_eq(int(f.durability), 1, "the lowest Durability carries over")


func test_thermal_burst_hits_two_different_enemies() -> void:
	var f := _fight(["ashling", "gale_sprite", "puddle_slime"], ["thermal_burst"], "FFWF")
	for i in 3:
		_set_hp(f.enemies[i], "WWWWW")
	var asked := []
	f.chooser = func(_s, cands): asked.append(cands.duplicate()); return cands[-1]
	f.cast_chant(_all(4))
	f.resolve_spell("thermal_burst", 0)
	assert_eq(f.enemies[0].size(), 3, "first target: -2 from the front")
	assert_eq(f.enemies[2].size(), 3, "second target: a different enemy")
	assert_eq(f.enemies[1].size(), 5)
	assert_true(not (0 in asked[0]), "the second pick can't be the first target again")
	assert_eq(SpellText.card_text(db.get_spell("thermal_burst")), "Deal 2 Left damage to 2 different enemies.")


func test_anti_spell_comes_alive_unless_its_pattern_is_chanted() -> void:
	var f := _fight(["ashling"], ["calm_waters"], "")  # Calm Waters: W anti-spell (10 Shield, Aegis 1, heal 4)
	_set_hp(f.enemies[0], "AAAAAAAA")
	f.player.hp = 30
	f.player.stock.clear()
	f.player.add_element("F")
	f.cast_chant([0])  # F: no W, so it comes alive like any spell
	assert_eq(f.charges.get("calm_waters", 0), 1, "alive after the chant")
	f.resolve_all()
	assert_eq(f.player.lasting, 5.0, "cast like a spell (5 Lasting Shield)")
	var g := _fight(["ashling"], ["calm_waters"], "")
	_set_hp(g.enemies[0], "AAAAAAAA")
	g.player.stock.clear()
	g.player.add_element("W")
	g.cast_chant([0])  # W: breaks it
	assert_true(g.anti_broken.has("calm_waters"))
	assert_true(not g.charges.has("calm_waters"), "broken: no charge")
	var h := _fight(["ashling"], ["calm_waters"], "")
	_set_hp(h.enemies[0], "AAAAAAAA")
	h.player.hp = 30
	h.pass_turn()  # no chant at all: it still goes off at the end of the turn
	assert_true(h.lines.any(func(l): return l.contains("Calm Waters takes effect")))


func test_conjure_splits_into_ephemeral_spells_that_merge_back() -> void:
	var f := _fight(["ashling"], ["summoning_word"], "A")  # Summoning Word: A, Conjure 1
	_set_hp(f.enemies[0], "AAAAAAAAAAAA")
	f.player.hp = 99
	f.cast_chant([0])
	f.resolve_spell("summoning_word")
	var eph := f.loadout.filter(func(s): return s.get("ephemeral", false))
	assert_eq(eph.size(), 1, "it appears right away")
	assert_true(f.conjuring.has("summoning_word"), "the conjuring spell turned into it")
	assert_true(not f.shown_spells().any(func(s): return s.id == "summoning_word"), "and is gone from the row")
	var sp: Dictionary = eph[0]
	assert_eq(sp.expires_turn, f.turn + 1, "it lasts until the end of next turn")
	# casting it (the last of its group) merges it back into Summoning Word
	f.charges[sp.id] = 1
	f.resolve_spell(sp.id, 0)
	assert_true(not f.loadout.any(func(s): return s.id == sp.id), "gone once cast")
	assert_true(not f.conjuring.has("summoning_word"), "and Summoning Word is back")
	assert_true(f.shown_spells().any(func(s): return s.id == "summoning_word"))
	# uncast ones expire at the end of the NEXT turn
	var g := _fight(["ashling"], ["summoning_word"], "A")
	_set_hp(g.enemies[0], "AAAAAAAAAAAA")
	g.player.hp = 99
	g.cast_chant([0])
	g.resolve_spell("summoning_word")
	g.finish_turn()  # end of this turn: still here
	assert_eq(g.loadout.filter(func(s): return s.get("ephemeral", false)).size(), 1, "survives the first turn's end")
	g.pass_turn()  # end of the next turn: it expires and merges back
	assert_eq(g.loadout.filter(func(s): return s.get("ephemeral", false)).size(), 0, "expired")
	assert_true(not g.conjuring.has("summoning_word"))


func test_seed_of_life_restores_the_fight_start_and_breaks() -> void:
	var run := RunState.new()
	run.setup(db, [], [], 4)
	run.gain_artifact("seed_of_life")
	run.player.hp = 33.0
	run.player.bottles = ["fire_flask"]
	var f := run.make_fight(["ashling"])
	f.player.hp = 0.0
	f.player.bottles.clear()
	assert_true(run.can_revive())
	run.revive()
	assert_eq(run.player.hp, 33.0, "HP as it was going in")
	assert_eq(run.player.bottles, ["fire_flask"], "bottles as they were")
	assert_true("broken_seed_of_life" in run.artifacts and not ("seed_of_life" in run.artifacts))
	assert_true(not run.can_revive(), "only once")
	assert_true(run.shop_stock().any(func(it): return it.kind == "mend_seed" and it.price == RunState.SEED_MEND_PRICE))
	run.mend_seed()
	assert_true("seed_of_life" in run.artifacts)


func test_fusing_keeps_wax_seals_in_place() -> void:
	var run := RunState.new()
	run.setup(db, [], [], 4)
	run.learn_spell("inferno")  # F?F
	run.seal_spell("water_wall", 1)  # W[W]
	var prev := run.fuse_preview("water_wall", "inferno")
	assert_eq(prev.pattern, "WF?F", "the sealed W is still not needed")
	assert_eq(prev.full_pattern, "WWF?F")
	assert_eq(prev.seals, [1], "the seal stays on the second W")
	var shot := run.fuse_preview("water_wall", "inferno", 0)  # shoot the first W
	assert_eq(shot.full_pattern, "WF?F")
	assert_eq(shot.seals, [0], "the seal slides left with its Essence")
	assert_eq(shot.pattern, "F?F")
	run.fuse_commit(shot, "water_wall", "inferno")
	var s := run.spell(shot.id)
	assert_eq(s.pattern, "F?F")
	assert_eq(s.full_pattern, "WF?F")
	assert_eq(s.seals, [0])


func test_saved_run_comes_back_the_same() -> void:
	var run := RunState.new()
	run.setup(db, [], [], 9)
	run.learn_spell("inferno")
	run.seal_spell("water_wall", 1)
	run.gain_artifact("rain_chalice")
	run.player.hp = 33.0
	run.player.bottles = ["fire_flask"]
	run.amber = 77
	run.move_to(run.map[0].find_custom(func(n): return n != null))
	var text := var_to_str(run.to_save())  # what goes in the file
	var back := RunState.from_save(str_to_var(text), db)
	assert_eq(back.spellbook, run.spellbook)
	assert_eq(back.seals, run.seals)
	assert_eq(back.artifacts, run.artifacts)
	assert_eq(back.player.hp, 33.0)
	assert_eq(back.player.bottles, ["fire_flask"])
	assert_eq(back.amber, 77)
	assert_eq(back.row, run.row)
	assert_eq(back.col, run.col)
	assert_true(back.map == run.map, "the same map")
	assert_eq(back.rng.randi(), run.rng.randi(), "the dice pick up where they left off")


func test_fused_anti_spell_breaks_on_either_pattern() -> void:
	var run := RunState.new()
	run.setup(db, ["silent_tide", "heat_haze"], [], 4)
	run.learn_spell("silent_tide")  # WFW
	run.learn_spell("heat_haze")  # FA
	assert_true(not run.can_fuse_pair("silent_tide", "fire_ball"), "an anti-spell can't fuse with a spell")
	assert_true(not run.can_fuse("silent_tide") and not run.can_fuse_pair("silent_tide", "heat_haze"), "anti-spells can't be fused at all")
	assert_true(not ("silent_tide" in run.fusable()))
	# (an old fused anti-spell, made before that rule, still works)
	var fz := run.fuse_preview("silent_tide", "heat_haze", 0)
	assert_true(fz.get("anti", false))
	assert_eq(fz.patterns, ["WFW", "FA"], "both patterns kept whole (nothing shot out)")
	assert_eq(fz.effects.size(), 2, "both spells' effects")
	var f := _fight(["ashling"], [], "")
	f.loadout = [fz]
	assert_eq(f._occ(fz, "AFA"), [0], "the second pattern alone breaks it")
	assert_eq(f._occ(fz, "WFW"), [0], "the first pattern alone breaks it")
	assert_eq(f._occ(fz, "AAWW"), [], "neither: it stays whole")


func test_undo_restores_the_fight_before_a_spell() -> void:
	var f := _fight(["ashling", "gale_sprite"], ["fire_ball", "water_wall"], "FFWW")
	_set_hp(f.enemies[0], "FWAF")
	_set_hp(f.enemies[1], "W")
	f.cast_chant(_all(4))
	var hp0: String = f.enemies[0].hp_text()
	var snap := f.snapshot()
	f.resolve_spell("fire_ball", 1)  # kills the Gale Sprite (its only Essence)
	f.resolve_spell("water_wall")
	assert_eq(f.enemies.size(), 1, "the Gale Sprite is gone")
	assert_eq(f.player.shield, 4.0)
	f.restore(snap)
	assert_eq(f.enemies.size(), 2, "undo brings it back")
	assert_eq(f.enemies[1].hp_text(), "W")
	assert_eq(f.enemies[0].hp_text(), hp0)
	assert_eq(f.player.shield, 0.0, "and the Shield is gone again")
	assert_eq(f.charges.get("fire_ball", 0), 1, "the spell is awake again")
	assert_eq(f.charges.get("water_wall", 0), 1)


func test_fusion_wax_seals_one_essence_of_the_new_spell() -> void:
	var run := RunState.new()
	run.setup(db, [], [], 4)
	var ids: Array = run.fusable()
	assert_true(ids.size() >= 2, "the starters can be fused")
	var fz := run.fuse_preview(ids[0], ids[1])
	assert_eq(fz.pattern, run.spell(ids[0]).pattern + run.spell(ids[1]).pattern, "the whole of both patterns")
	run.fuse_commit(fz, ids[0], ids[1])
	assert_true(fz.id in run.upgradable(), "the new spell can take the fusion's wax")
	var n: int = String(run.spell(fz.id).pattern).length()
	run.seal_spell(fz.id, run.sealable(fz.id)[1])  # the drop lands on its 2nd Essence
	assert_eq(String(run.spell(fz.id).pattern).length(), n - 1, "one Essence less to chant")
	assert_eq(run.spell(fz.id).seals, [1], "shown under a wax seal")
	assert_true(not ("resin" in run), "no purple resin any more")
	var back := RunState.from_save(str_to_var(var_to_str(run.to_save())), db)
	assert_eq(back.spell(fz.id).seals, [1], "the seal is saved with the run")



func test_newcomers_show_their_intent_before_acting() -> void:
	var f := _fight(["giant_slime"], [], "F")
	_set_hp(f.enemies[0], "F")
	f.player.hp = 99
	f.cast(_all(1))  # the Release kills it: two slimes pop out, then it's the enemies' turn
	assert_eq(f.enemies.size(), 2)
	assert_eq(f.player.hp, 99.0, "the new slimes only show their intent this turn")
	assert_true(f.enemies.all(func(e): return e.intent.kind == "attack"), "and that intent is still shown")
	f.end_player_turn()
	assert_eq(f.player.hp, 99.0 - 8.0, "next turn they attack (4 each)")


func test_loadout_drag_and_drop_switches_spells() -> void:
	var run := RunState.new()
	run.setup(db, [], [], 4)
	run.learn_spell("inferno")
	run.learn_spell("tidecaller")
	run.toggle_active("tidecaller")  # (new spells go straight into the row while there's room: put one back)
	var row: Array = run.loadout.duplicate()
	var book: Array = run.spellbook.filter(func(id): return not (id in run.loadout))
	assert_true(run.drop_spell(row[0], true, row[1]))
	assert_eq(run.loadout.slice(0, 2), [row[1], row[0]], "two active spells switch places")
	assert_true(run.drop_spell(book[0], true, row[0]))
	assert_true(book[0] in run.loadout and not (row[0] in run.loadout), "a spellbook spell dropped on an active one takes its place")
	assert_true(run.drop_spell(book[0], false))
	assert_true(not (book[0] in run.loadout), "dragged down into the spellbook: out of the row")
	while run.loadout.size() < run.active_slots() and run.spellbook.any(func(id): return not (id in run.loadout)):
		run.toggle_active(run.spellbook.filter(func(id): return not (id in run.loadout))[0])
	var spare: Array = run.spellbook.filter(func(id): return not (id in run.loadout))
	if not spare.is_empty() and run.loadout.size() == run.active_slots():
		assert_true(not run.drop_spell(spare[0], true), "a full row has no empty space to drop into")


func test_shield_is_gone_next_turn_and_brittle_shrinks_it() -> void:
	var f := _fight(["ashling"], ["water_wall"], "WW")
	f.player.hp = 99
	f.enemies[0].def.moves = [{"kind": "mend", "el": "F", "n": 1, "who": "self"}]  # (it never attacks here)
	f.enemies[0].move_index = 0
	f._plan(f.enemies[0])
	f.cast_chant(_all(2))
	f.resolve_spell("water_wall")
	assert_eq(f.player.shield, 4.0)
	f.end_player_turn()
	assert_eq(f.player.shield, 0.0, "Shield is gone when your next turn starts")
	f.player.brittle_turns = 2
	assert_eq(f.player.gain_shield(4.0), 2.0, "Brittle: 50% less Shield")


func test_slot_artifacts_bring_their_curses() -> void:
	var run := RunState.new()
	run.setup(db, [], [], 6)
	for id in ["inferno", "tidecaller", "searing_brand", "frost_nova"]:
		run.learn_spell(id)
	var n := run.spellbook.size()
	var hp := run.player.max_hp
	for a in ["spell_satchel", "broken_crown", "tangled_grimoire"]:
		run.gain_artifact(a)
		assert_true(run.curse_note.begins_with("Curse of"), run.curse_note)
	assert_true(run.spellbook.size() >= n - 2 and run.player.max_hp == hp, "no spells eaten, no max HP lost (Separation may tear a fusion apart)")
	assert_eq(run.pending_curses.size(), 3, "three curses instead")
	assert_eq(run.active_slots(), 8)


func test_bramble_matron_walls() -> void:
	var f := _fight(["bramble_matron"], [], "")
	var e: EnemyState = f.enemies[0]
	assert_eq(e.size(), 13, "3 + 7 + 3")
	assert_eq([e.parts.count("L"), e.parts.count(""), e.parts.count("R")], [3, 7, 3])
	assert_eq(e.walls_standing(), 2)
	# rightmost effects take the right end of her row: the right wall, then (once it's down) her own Essence
	e.remove_right(5)
	assert_eq([e.parts.count("L"), e.parts.count(""), e.parts.count("R")], [3, 5, 0])
	assert_eq(e.walls_standing(), 1)
	# a wall down: her next intent is to regrow it (shown first), and on her turn she does
	f._plan(e)
	assert_eq(e.intent, {"kind": "regrow", "side": "R"})
	var bonus := e.dmg_bonus
	f._do_move(e, e.intent)
	assert_eq(e.parts.count("R"), 3, "the right wall grows back")
	# both walls up: she sings (Power +1), or attacks
	f._do_move(e, {"kind": "sing"})
	assert_eq(e.dmg_bonus, bonus + 1)
	assert_eq(e.power, 1)
	assert_true(e.describe_statuses().any(func(t): return t.begins_with("Might 1")), "Might (was Power) shows as a status")
	# each standing wall attacks
	f.player.hp = 99
	f.player.shield = 0
	e.wall_step = {"L": 1, "R": 1}  # both walls on their 2nd move: 1 damage, 2 hits
	f._wall_turns(e)
	assert_eq(f.player.hp, 99.0 - 4.0 * (1 + e.dmg_bonus), "each wall attacks on its own: 2 walls x 2 hits")
	assert_eq(e.wall_step, {"L": 2, "R": 2})
	# her own Essence gone: she dies and the walls fall with her
	var own := []
	for i in e.size():
		if e.parts[i] == "":
			own.append(i)
	own.reverse()
	for i in own:
		e.pluck(i)
	assert_true(e.is_dead(), "dead with her walls still up")
	f._cleanup()
	assert_true(f.won, "the fight is over")


func test_all_enemy_spells_hit_each_part_of_the_matron() -> void:
	var f := _fight(["bramble_matron"], ["inferno"], "")
	var e: EnemyState = f.enemies[0]
	f._apply({"op": "strike", "from": "right", "n": 1, "target": "all"}, db.get_spell("inferno"), {})
	assert_eq([e.parts.count("L"), e.parts.count(""), e.parts.count("R")], [2, 6, 2], "the left wall, she and the right wall each lose 1")
	f._apply({"op": "random_hit", "n": 1, "target": "all"}, db.get_spell("inferno"), {})
	assert_eq([e.parts.count("L"), e.parts.count(""), e.parts.count("R")], [1, 5, 1], "random hits on every enemy: 1 from each part")


func test_matron_regrows_one_wall_per_turn() -> void:
	var f := _fight(["bramble_matron"], [], "")
	var e: EnemyState = f.enemies[0]
	e.remove_right(3)
	e.remove_left(3)
	assert_eq(e.walls_standing(), 0)
	f._plan(e)
	assert_eq(e.intent, {"kind": "regrow", "side": "L"}, "turn 1: the left wall")
	f._do_move(e, e.intent)
	assert_eq(e.walls_standing(), 1, "only one wall a turn")
	f._plan(e)
	assert_eq(e.intent, {"kind": "regrow", "side": "R"}, "turn 2: the right wall")
	f._do_move(e, e.intent)
	assert_eq(e.walls_standing(), 2)


func test_shield_of_silence_shields_a_silent_turn() -> void:
	var f := _fight(["ashling"], [], "F")
	f.artifacts = ["shield_of_silence"]
	f.enemies[0].def.moves = [{"kind": "attack", "n": 4}]
	f.enemies[0].dmg_bonus = 0
	f._plan(f.enemies[0])
	f.player.hp = 50
	f.pass_turn()
	assert_eq(f.player.hp, 50.0, "passed without chanting: +5 Shield, and it takes the 4")
	assert_eq(f.player.shield, 0.0, "(gone again once your next turn starts)")

func test_storm_crown_refunds_an_air_each_chant() -> void:
	var f := _fight(["ashling"], [], "F")
	_set_hp(f.enemies[0], "WWWWWWWWWW")
	f.player.hp = 99
	f.player.passives["refund_air"] = 1
	f.cast(_all(1))  # chant the F: after the Release, an Air comes back
	assert_true(f.player.stock.any(func(s): return s.el == "A" and not s.temp), "an Air in the bag")
	assert_eq(db.get_spell("storm_crown").effects[0].key, "steal_each_chant", "(Storm Crown is Jaeler's Knife now)")


func test_the_triplet() -> void:
	assert_true("the_triplet" in EnemyDefs.elites(1), "a mini boss of act 1")
	assert_eq(EnemyDefs.ids_of("the_triplet"), ["triplet_fire", "triplet_water", "triplet_air"])
	assert_true(not ("triplet_fire" in EnemyDefs.elites(1)), "its members never come alone")
	var f := _fight(["triplet_fire", "triplet_water", "triplet_air"], ["water_wall", "tailwind"], "FFWWAA")
	for e in f.enemies:
		assert_eq(e.size(), 5)
	# out of step: on the first turn each one shows a different kind of move
	var kinds := f.enemies.map(func(e): return e.intent.kind)
	assert_eq(kinds, ["ignite_spell", "mend", "armor"])
	assert_true(f.enemies.all(func(e): return e.def.moves.size() == 2 and e.def.moves.all(func(m): return m.also == {"kind": "attack", "n": 2})), "two moves each, and 2 damage every turn")
	var fire: EnemyState = f.enemies[0]
	var water: EnemyState = f.enemies[1]
	var air: EnemyState = f.enemies[2]
	# the water one heals 1 on a hurt one (its own element), never past 5
	var heal: Dictionary = water.def.moves[1]
	f._do_move(water, heal)
	assert_eq([fire.size(), water.size(), air.size()], [5, 5, 5], "nobody hurt: nothing")
	air.pluck(0)
	f._do_move(water, heal)
	assert_eq(air.size(), 5, "the only hurt one gets it")
	assert_eq(air.elements[-1], "A", "of its own element")
	# Power and Armour land on one of the three at random
	var total_power := 0
	var armoured := 0
	for i in 5:
		f._do_move(fire, fire.def.moves[1])
		f._do_move(air, air.def.moves[1])
	for e in f.enemies:
		total_power += e.power
		armoured += e.armor.count(true)
	assert_eq(total_power, 5, "5 Power handed out")
	assert_true(f.enemies.filter(func(e): return e.power > 0).size() >= 2, "spread across them, not always itself")
	assert_eq(armoured, 5, "(5 can always fit: each has 5 Essence)")


func test_an_ignited_spell_burns_you_when_cast() -> void:
	var f := _fight(["triplet_fire"], ["water_wall"], "WW")
	var e: EnemyState = f.enemies[0]
	f._do_move(e, {"kind": "ignite_spell", "turns": 1})
	assert_true(f.player.ignited.has("water_wall"))
	f.player.hp = 50
	f.cast_chant(_all(2))
	f.resolve_spell("water_wall")
	assert_eq(f.player.hp, 45.0, "casting it burns you for 5, Shield or not")
	assert_eq(f.player.shield, 4.0, "the spell still works")


func test_enraged_bear() -> void:
	var f := _fight(["enraged_bear"], ["water_wall", "tailwind"], "WWWW")
	var e: EnemyState = f.enemies[0]
	assert_eq(e.size(), 12)
	assert_true("enraged_bear" in EnemyDefs.elites(1))
	# it just attacks
	f.player.hp = 50
	f._do_move(e, e.def.moves[0])
	assert_eq(f.player.hp, 50.0 - 4 - e.dmg_bonus)
	assert_eq(f.player.brittle_turns, 0, "no Brittle")
	# every separate Shield gain: Power +1
	var p0 := e.power
	f._apply({"op": "shield", "n": 4}, db.get_spell("water_wall"), {})
	f._apply({"op": "shield", "n": 3}, db.get_spell("water_wall"), {})
	assert_eq(e.power, p0 + 2, "two separate Shields: Power +2")


func test_attunement_gives_the_picked_essence_every_turn() -> void:
	var f := _fight(["ashling"], ["attunement"], "FWA")
	f.attune_chooser = func(_s): return "W"
	var before := f.player.next_draw.size()
	f.cast_chant(_all(3))
	f.resolve_spell("attunement")
	assert_eq(f.player.passives.get("attune_el", ""), "W", "the one you picked")
	assert_eq(f.player.next_draw.size(), before + 1, "it joins next turn's draw right away")
	assert_eq(f.player.next_draw[-1].el, "W")
	assert_true(SpellText.describe(db.get_spell("attunement")).contains("Gain 1 of that Essence each turn"))


func test_yin_yang_beast() -> void:
	var f := _fight(["yin_yang_beast"], ["fire_ball", "water_wall", "tailwind", "smolder"], "")
	var e: EnemyState = f.enemies[0]
	assert_true("yin_yang_beast" in EnemyDefs.BOSSES[1])
	# it enters black, 12 Essence, and has already inverted 3 of your spells (before any turn)
	assert_eq([e.yin, e.size()], ["black", 12])
	var flipped := 0
	for s in f.loadout:
		if s.get("anti", false) != db.get_spell(s.id).get("anti", false):
			flipped += 1
	assert_eq(flipped, 3, "3 spells flipped as it enters")
	assert_true(not db.get_spell("fire_ball").get("anti", false), "the spell itself (outside the fight) is untouched")
	# Roar, then a 3 x 3 attack, and round again
	assert_eq(e.intent.kind, "silence")
	f.player.hp = 99
	f._do_move(e, e.intent)
	assert_eq(f.player.silenced.size(), 2)
	assert_eq(f.player.silenced.values(), [1, 1], "for your next turn only")
	assert_eq(f.player.hp, 99.0 - 5 - e.dmg_bonus)
	f._plan(e)
	assert_eq([e.intent.kind, e.intent.n, e.intent.hits], ["attack", 3, 3])
	# black: each anti-spell you cast is +1 Power; a normal spell does nothing
	var base := e.dmg_bonus
	f._charge_react({})
	assert_eq(e.power, 0)
	f._charge_react({"anti": true})
	f._charge_react({"anti": true})
	assert_eq([e.power, e.dmg_bonus], [2, base + 2])
	# 0 Essence the first time: it rises again as the white one, 12 new Essence, Power gone, and inverts 3 more
	var anti_before := f.loadout.filter(func(s): return s.get("anti", false)).size()
	e.elements.clear()
	f._cleanup()
	assert_eq(f.alive(), [e], "no cubs yet")
	assert_eq([e.yin, e.size(), e.phase, e.power], ["white", 12, 2, 0])
	assert_true(f.loadout.filter(func(s): return s.get("anti", false)).size() != anti_before or f.loadout.size() < 3, "it inverted again")
	f._charge_react({})
	assert_eq(e.power, 1, "white: your normal spells feed it")
	# 0 again: two cubs (10 each), each inverts 1 at once; one attacks 2 x 2 while the other silences
	e.elements.clear()
	f._cleanup()
	var cubs := f.alive()
	assert_eq(cubs.map(func(c): return c.yin), ["white", "black"])
	assert_eq(cubs.map(func(c): return c.hp_text()), ["FFWWAAFFWW", "AWFAWFAWFA"], "two different rows of 10")
	assert_eq(Chant.prefix_match(cubs[1].elements, "FFWWAAFFWW"), 1, "a chant for the white one takes just 1 off the black one")
	assert_eq(cubs.map(func(c): return c.intent.kind), ["attack", "silence"], "out of step")
	assert_eq([cubs[0].intent.n, cubs[0].intent.hits], [2, 2])
	for c in cubs:
		f._plan(c)
	assert_eq(cubs.map(func(c): return c.intent.kind), ["silence", "attack"], "and they swap")
	f._charge_react({})
	assert_eq(cubs.map(func(c): return c.power), [1, 0], "the white cub grows on spells")
	f._charge_react({"anti": true})
	assert_eq(cubs.map(func(c): return c.power), [1, 1], "the black one on anti-spells")
func test_invoker() -> void:
	var f := _fight(["invoker"], ["fire_ball"], "")
	var e: EnemyState = f.enemies[0]
	assert_eq(e.size(), 20)
	assert_true("invoker" in EnemyDefs.BOSSES[1] and not ("woodcutter" in EnemyDefs.BOSSES[1]), "the Woodcutter is out for now")
	# his three, always the same, in this order, 3 Essence each
	assert_eq(e.conjured.map(func(s): return s.name), ["Ice Wall", "Forge Spirit", "Deafening Blast"])
	assert_eq(e.conjured.map(func(s): return s.pattern), ["WWF", "FFW", "WAF"])
	assert_eq(e.intent.kind, "invoke")
	assert_eq(e.intent.spell, e.conjured[e.invoke_next].name, "his intent names the spell he chose")
	# what your chant contains goes off too
	e.invoke_next = -1
	assert_eq(f.invoke_picks(e, ""), [], "no pick, no chant: nothing")
	assert_eq(f.invoke_picks(e, "AFFW"), [1], "Forge Spirit's FFW is in the chant")
	assert_eq(f.invoke_picks(e, "WWFWAF"), [0, 2], "Ice Wall and Deafening Blast")
	e.invoke_next = 2
	assert_eq(f.invoke_picks(e, ""), [2], "his own pick, whatever you chant")
	# his Power shows on the cards
	assert_eq(Fight.invoker_desc(e.conjured[2], e), "Deal %d damage to you and Silence 1 of your spells." % (5 + e.dmg_bonus))
	# his turn: Deafening Blast (his pick), then the first Essence of each becomes Any; the cast card stays
	f.player.hp = 50
	f.heard = ""
	f._do_move(e, e.intent)
	assert_eq(f.player.hp, 45.0 - e.dmg_bonus)
	assert_eq(e.conjured.size(), 3, "a cast spell stays over him")
	assert_eq(e.conjured.map(func(s): return s.pattern), ["?WF", "?FW", "WAF"], "the cast one stays whole")
	e.invoke_next = 0
	f._do_move(e, e.intent)
	assert_eq(e.conjured.map(func(s): return s.pattern), ["WWF", "??W", "?AF"], "one more each turn; a cast one back to native")
	# second wind at 0 Essence: 15 more, a turn to speak, then Ghost Walk and Chaos Meteor join his three (all whole)
	e.elements.clear()
	f._cleanup()
	assert_eq(f.alive().size(), 1, "not dead yet")
	assert_eq(e.phase, 2)
	assert_eq(e.size(), 15, "phase 2: 15 Essence")
	var hp0 := f.player.hp
	f._do_move(e, e.intent)
	assert_eq(f.player.hp, hp0, "no spell on the turn he rises")
	f._plan(e)
	assert_eq(e.conjured.map(func(s): return s.name), ["Ice Wall", "Forge Spirit", "Deafening Blast", "Ghost Walk", "Chaos Meteor"])
	assert_eq(e.conjured.map(func(s): return s.pattern), ["WWF", "FFW", "WAF", "WWA", "FFA"], "whole again")


func test_invoker_spells_stay_once_cast() -> void:
	var f := _fight(["invoker"], ["fire_ball"], "")
	var e: EnemyState = f.enemies[0]
	f.player.hp = 999
	e.invoke_next = -1
	f.heard = "WWFFFWWAF"
	f._do_move(e, e.intent)
	assert_eq(f.alive().size(), 3, "all three went off (two Forge Spirits)")
	f._plan(e)
	assert_eq(e.conjured.map(func(s): return s.name), ["Ice Wall", "Forge Spirit", "Deafening Blast"], "still there")


func test_summons_fall_with_their_summoner() -> void:
	var f := _fight(["greenseer"], ["fire_ball"], "")
	var g: EnemyState = f.enemies[0]
	f._do_move(g, {"kind": "summon", "ids": ["purple_slime"], "n": 1})
	assert_eq(f.alive().size(), 2)
	g.elements.clear()
	f._cleanup()
	assert_eq(f.alive().size(), 0, "the slime it summoned goes down with the Greenseer")
	f._check_end()
	assert_true(f.over and f.won)
	# the Invoker rising again is not a death: his Forge Spirits stay
	var h := _fight(["invoker"], ["fire_ball"], "")
	var w: EnemyState = h.enemies[0]
	h._do_move(w, {"kind": "summon", "list": ["forge_spirit", "forge_spirit_b"], "n": 2, "flank": true})
	assert_eq(h.alive().size(), 3)
	w.elements.clear()
	h._cleanup()
	assert_eq(w.phase, 2)
	assert_eq(h.alive().size(), 3, "his spirits stay while he rises")


func test_invoker_spell_effects() -> void:
	var f := _fight(["invoker"], ["fire_ball", "water_wall", "tailwind"], "FFWWAA")
	var e: EnemyState = f.enemies[0]
	f.player.hp = 99
	var sp := EnemyDefs.INVOKER_SPELLS
	f._do_move(e, sp[2].cast)  # Deafening Blast
	assert_eq(f.player.silenced.size(), 1, "Deafening Blast silences 1")
	f.player.silenced.clear()
	f._do_move(e, sp[4].cast)  # Chaos Meteor
	assert_eq(f.player.ignited.size(), 3)
	var frozen := func() -> int: return f.player.stock.filter(func(s): return s.frozen).size()
	f._do_move(e, sp[0].cast)  # Ice Wall
	assert_eq(e.armor.count(true), 1, "Ice Wall: Armour 1")
	assert_eq(frozen.call(), 1, "and Freeze 1")
	f._do_move(e, sp[3].cast)  # Ghost Walk
	assert_eq(e.impervious, 1, "Ghost Walk: Impervious through your next turn")
	f.end_player_turn()
	assert_eq(e.impervious, 0, "gone after it")


func test_no_spell_poisons_enemies() -> void:
	for sp in db.all_spells:
		for x in sp.get("effects", []):
			assert_true(not (String(x.op) in ["poison", "poison_retort"]), sp.id + " still poisons")


func test_enemy_burn_hurts_you_then_drops() -> void:
	var f := _fight(["ashling"], [], "FFF")
	f.player.hp = 30.0
	f._do_move(f.enemies[0], {"kind": "burn", "n": 3})
	assert_eq(f.player.burn, 3)
	f.begin_player_turn()  # (the start of your next turn)
	assert_eq([f.player.hp, f.player.burn], [27.0, 2], "lose 3 HP, then Poison 2")
	f.begin_player_turn()
	assert_eq([f.player.hp, f.player.burn], [25.0, 1])


func test_cooldown_spells() -> void:
	for id in ["frostbite", "frozen_tomb"]:
		assert_true(int(db.get_spell(id).get("cooldown", 0)) > 0, id + " has a cooldown")
	assert_true(SpellText.card_text(db.get_spell("gust_front")).contains("Cooldown 1"))
	# Sulfuric Pit (Cooldown 1): cast this turn, not the next, then again
	var f := _fight(["ashling"], ["gust_front"], "AFAF")
	_set_hp(f.enemies[0], "WWWWWWWWWW")
	f.cast_chant(_all(4))
	f.resolve_spell("gust_front", 0)
	f.end_player_turn()
	assert_true(f.player.cooldowns.has("gust_front"), "still cooling down on the next turn")
	assert_true(not f.usable_spells().any(func(sp): return sp.id == "gust_front"))
	f.end_player_turn()
	assert_true(not f.player.cooldowns.has("gust_front"), "ready again the turn after")


func test_an_uncast_spell_goes_back_to_sleep() -> void:
	var f := _fight(["ashling"], ["water_wall", "fire_ball"], "WWFF")
	_set_hp(f.enemies[0], "AAWAAWAA")  # (it survives the turn)
	f.enemies[0].def.moves = [{"kind": "mend", "el": "F", "n": 1, "who": "self"}]  # (it never attacks here)
	f.enemies[0].move_index = 0
	f._plan(f.enemies[0])
	f.player.hp = 99
	f.cast_chant(_all(4))
	f.resolve_spell("fire_ball", 0)
	f.finish_turn()  # Released with Water Wall still alive
	f.player.stock.clear()
	for ch in "AA":
		f.player.add_element(ch)
	f.cast_chant(_all(2))
	assert_eq(f.charges.get("water_wall", 0), 0, "not kept: A A doesn't wake it")


func test_lasting_shield_stays_until_broken() -> void:
	var f := _fight(["ashling"], ["water_wall"], "WW")
	f.enemies[0].def.moves = [{"kind": "attack", "n": 5}]
	f.enemies[0].dmg_bonus = 0
	f._plan(f.enemies[0])
	f.player.hp = 50
	f.player.lasting = 6
	f.cast_chant(_all(2))
	f.resolve_spell("water_wall")  # 4 Shield
	f.finish_turn()  # the 5 hit: 4 from the Shield, 1 from the Lasting Shield
	assert_eq(f.player.hp, 50.0)
	assert_eq(f.player.shield, 0.0, "ordinary Shield gone")
	assert_eq(f.player.lasting, 5.0, "Lasting Shield stays, minus what it blocked")
	assert_eq(f.player.gain_shield(4.0, true), 4.0)
	assert_eq(f.player.lasting, 9.0)


func _knock(f: Fight, e: EnemyState) -> void:
	e.elements.clear()
	f._cleanup()


func test_handyman() -> void:
	var f := _fight(["handyman"], ["fire_ball", "water_wall", "tailwind"], "")
	assert_eq(f.enemies.map(func(e): return e.id), ["hand_sword", "hand_tweezer"], "he starts as two hands")
	assert_true("handyman" in EnemyDefs.BOSSES[1])
	var sword: EnemyState = f.enemies[0]
	assert_eq(sword.size(), 10, "each hand has 10 Essence")
	# a knocked-out hand isn't killed: no win; it drops and lies on the floor, and the next hand of its side grows
	_knock(f, sword)
	assert_true(not f.over, "not won: the hand is only knocked off")
	assert_true(sword in f.enemies and sword.knocked and sword.fallen)
	assert_eq(f.alive().map(func(e): return e.id), ["hand_tweezer", "hand_crossbow"], "two hands at a time, one on each side")
	# the crossbow: 1, then it fires
	var bow: EnemyState = f.enemies.filter(func(e): return e.id == "hand_crossbow")[0]
	assert_eq(bow.size(), 10)
	assert_eq(bow.intent.kind, "charge")
	assert_eq(bow.intent.left, 1)
	f._do_move(bow, bow.intent)
	f._plan(bow)
	assert_eq(bow.intent.left, 0)
	assert_true(bow.intent.get("hit", false), "it fires next")
	# the tweezer falls: the hammer grows on the right
	_knock(f, f.enemies.filter(func(e): return e.id == "hand_tweezer")[0])
	var hammer: EnemyState = f.enemies.filter(func(e): return e.id == "hand_hammer")[0]
	assert_eq(hammer.size(), 10)
	# the hammer goes for the most-cast spell, and sticks to it: 3 hits break it
	f.cast_counts = {"water_wall": 3, "fire_ball": 1}
	f._do_move(hammer, {"kind": "hammer_spell"})
	assert_eq(f.hammer_target, "water_wall")
	f.cast_counts["fire_ball"] = 9
	f._do_move(hammer, {"kind": "hammer_spell"})
	assert_eq(f.hammer_target, "water_wall", "it sticks to its target")
	f._do_move(hammer, {"kind": "hammer_spell"})
	assert_true(f.broken.has("water_wall"), "3 hits: broken")
	assert_true(not f.active_spells().any(func(s): return s.id == "water_wall"), "gone for the fight")
	assert_true(not f.shown_spells().any(func(s): return s.id == "water_wall"), "and it leaves the row")
	# a Fleeting spell breaks at once
	f.loadout[0] = f.loadout[0].duplicate(true)
	f.loadout[0].fleeting = true
	f._do_move(hammer, {"kind": "hammer_spell"})
	assert_true(f.broken.has("fire_ball"), "Fleeting: first hit")
	# the crossbow falls: the spear grows on the left (left: sword, crossbow, spear), and the hammer's fall brings the shield
	_knock(f, bow)
	_knock(f, hammer)
	assert_eq(f.alive().map(func(e): return e.id), ["hand_spear", "hand_shield"])
	assert_eq(f.alive().size(), 2, "still only two hands at a time")
	assert_eq(f.hm.phase, 1)
	assert_eq(f.enemies.size(), 6)
	# the last two fall: all six lie on the floor, and he pulls them up for his last stand (2 Essence each, 1 for him)
	_knock(f, f.enemies.filter(func(e): return e.id == "hand_shield")[0])
	assert_eq(f.hm.phase, 1, "the spear is still up")
	_knock(f, f.enemies.filter(func(e): return e.id == "hand_spear")[0])
	assert_eq(f.hm.phase, 2)
	assert_eq(f.alive().size(), 6)
	for e in f.enemies.filter(func(x): return x.id != "handyman"):
		assert_eq(e.size(), 2)
		assert_true(not e.knocked and not e.fallen)
	assert_eq(f.alive().size(), 6, "he is not out yet: only the six hands")
	# the last stand: a hand out of Essence is gone for good; with none left he shows himself (1 Essence, 999)
	for e in f.enemies.filter(func(x): return x.has_passive("hand")):
		assert_true(not f.over)
		_knock(f, e)
	assert_eq(f.hm.phase, 3)
	assert_eq(f.enemies.size(), 1, "only him")
	var body: EnemyState = f.alive()[0]
	assert_eq(body.id, "handyman")
	assert_eq(body.size(), 1)
	assert_eq(body.intent.n, 999)
	assert_true(body.fresh, "he shows his intent first: you get a turn to finish him")
	assert_true(not f.over)
	body.elements.clear()
	f._cleanup()
	assert_true(f.won, "and that's the fight")


func test_ashen_veil_leaves_you_vulnerable() -> void:
	var f := _fight(["ashling"], ["ashen_veil"], "FAA")
	_set_hp(f.enemies[0], "WWWWWW")  # (it survives)
	f.enemies[0].def.moves = [{"kind": "attack", "n": 4}]
	f.enemies[0].dmg_bonus = 0
	f._plan(f.enemies[0])
	f.player.hp = 50
	assert_true(SpellText.card_text(db.get_spell("ashen_veil")).contains("Gain 2 Vulnerable"))
	f.cast_chant(_all(3))
	f.resolve_spell("ashen_veil")
	assert_eq(f.player.vulnerable, 2)
	f.finish_turn()  # smoke: the 4 can't touch you
	assert_eq(f.player.hp, 50.0)
	assert_eq(f.player.vulnerable, 1)
	f.pass_turn()  # Vulnerable: 4 -> 6
	assert_eq(f.player.hp, 44.0)
	assert_eq(f.player.vulnerable, 0)


func test_iron_bark_gives_lasting_shield_every_turn() -> void:
	var f := _fight(["ashling"], [], "")
	f.artifacts = ["iron_bark"]
	f.player.lasting = 0
	f.enemies[0].def.moves = [{"kind": "mend", "el": "F", "n": 1, "who": "self"}]  # (no attacks)
	f._plan(f.enemies[0])
	f.pass_turn()
	assert_eq(f.player.lasting, 1.0, "+1 at the start of the turn")
	f.pass_turn()
	assert_eq(f.player.lasting, 2.0, "and it builds up")


func test_reward_odds_follow_slay_the_spire() -> void:
	var run := RunState.new()
	run.setup(db, db.all_spells.map(func(x): return x.id), [], 5)
	var counts := {"common": 0, "rare": 0, "legendary": 0}
	for i in 4000:
		counts[run._roll_rarity("fight")] += 1
	# flat odds (2026-11-22): 7.2% Rare, 1.7% Legendary a card, the rest Common
	assert_true(counts.rare > 200 and counts.rare < 380, str(counts))
	assert_true(counts.legendary > 30 and counts.legendary < 120, str(counts))
	assert_true(counts.common > 3500, str(counts))
	assert_eq(run._roll_rarity("boss"), "legendary")
	# no pity any more: a Common shown doesn't raise the Legendary chance
	run.legendary_offset = 0.0
	run.rng.seed = 3
	var before := run.legendary_offset
	var r := run._roll_rarity("fight")
	if r == "common":
		assert_eq(snappedf(run.legendary_offset - before, 0.001), 0.0)
	run.legendary_offset = 0.9
	assert_eq(run._roll_rarity("elite"), "legendary", "a big offset all but guarantees it")
	assert_eq(run.legendary_offset, RunState.LEGENDARY_OFFSET_START, "and it resets")
	# the Rare chance stays flat: it doesn't rise after a card that isn't Rare
	assert_eq(RunState.new().rare_chance, RunState.RARE_CHANCE_START)
	run.legendary_offset = -1.0
	run.rare_chance = 0.0
	assert_eq(run._roll_rarity("fight"), "common")
	assert_eq(snappedf(run.rare_chance, 0.001), 0.0)
	run.rare_chance = 1.0
	assert_eq(run._roll_rarity("fight"), "rare", "a long dry spell all but guarantees one")
	assert_eq(run.rare_chance, RunState.RARE_CHANCE_START, "and it resets")


func test_talking_to_the_handyman() -> void:
	# (the conversations themselves are being rewritten: the talk's logic is tested on its own)
	var f := _fight(["handyman"], ["water_wall"], "FWAWF")
	f.talk_id = "handyman"
	# options cost Essence from your bag; you can't pay what you don't have
	assert_true(f.talk_pay("W"))
	assert_eq(f.player.stock.size(), 4)
	assert_true(f.talk_pay("W"))
	assert_true(not f.can_talk_pay("W"), "no Water left")
	assert_true(not f.talk_pay("W"))
	# the tree: a tick only once a whole branch is explored
	var who := {"id": "hm_who", "options": [{"id": "a", "options": [{"id": "a1"}]}, {"id": "b"}]}
	assert_true(not BossTalk.exhausted(who, ["hm_who"]))
	var all_ids := ["hm_who"]
	for o in who.options:
		all_ids.append(o.id)
		for o2 in o.get("options", []):
			all_ids.append(o2.id)
	assert_true(BossTalk.exhausted(who, all_ids))


func test_talking_to_the_invoker() -> void:
	var f := _fight(["invoker"], ["water_wall"], "FFWA")
	f.talk_id = "invoker"
	assert_true(f.can_talk_pay("FF") and not f.can_talk_pay("WW"), "two of one Essence")
	f.talk_pay("FF")
	assert_eq(f.player.stock.size(), 2)


func test_anxious_armadillo() -> void:
	# never in the normal pools; on the first run he is Act 2's second fight (and only then)
	assert_true(not ("anxious_armadillo" in EnemyDefs.normals(2)))
	var run := RunState.new()
	run.setup(db, [], [], 7)
	run.first_run = true
	run.act = 2
	run.map = []
	for r in 3:
		var row := []
		row.resize(7)
		row[0] = {"type": "fight", "next": [], "col": 0}
		run.map.append(row)
	run.col = 0
	run.row = 0
	assert_true(not ("anxious_armadillo" in run.encounter_ids()), "fight 1: not yet")
	run.encounter_ids()  # (the same room again: still fight 1)
	run.row = 1
	assert_eq(run.encounter_ids(), ["anxious_armadillo"], "fight 2 of Act 2")
	run.first_run = false
	run.row = 2
	assert_true(not ("anxious_armadillo" in run.encounter_ids()), "never again")
	# 16 Essence, he never attacks: +2 Thorns a turn, and your Release hitting him hurts you that much
	var f := _fight(["anxious_armadillo"], ["fire_ball"], "WFA")
	var e: EnemyState = f.enemies[0]
	assert_eq(e.size(), 16)
	f.player.hp = 50
	f._do_move(e, e.intent)
	f._do_move(e, e.intent)
	assert_eq(e.thorns, 4)
	assert_eq(f.player.hp, 50.0, "no attack")
	f.cast(_all(3))  # W F A: his row starts W F A
	assert_true(f.player.hp <= 46.0, "his 4 Thorns pricked you")


func test_handyman_talk_and_the_mysterious_hand() -> void:
	var f := _fight(["handyman"], ["water_wall"], "FWAWF")
	assert_eq(f.talk_id, "handyman", "he talks again")
	var tree := BossTalk.tree_for("handyman")
	var deep: Dictionary = tree.options[2].options[1].options[1]
	assert_eq(deep.id, "hm_why_chance_hands")
	assert_eq(tree.options[2].cost + tree.options[2].options[1].cost + deep.cost, "FAW", "one of each Essence to get there")
	for fx in deep.effects:
		if fx != "engage":
			f.talk_effect(fx)
	assert_eq(f.talk_rewards, ["mysterious_hand"], "promised: yours if you win")
	assert_eq(Artifacts.get_def("mysterious_hand").get("unlock_by", ""), "handyman_talk", "never offered until earned")
	# the Hand: a random enemy Essence into your bag at the start of each fight
	var run := RunState.new()
	run.setup(db, ["fire_ball"], [], 3)
	run.gain_artifact("mysterious_hand")
	var g := run.make_fight(["ashling"])
	var before: int = EnemyDefs.get_def("ashling").hp.length()
	assert_true(g.enemies[0].size() < before + 3, "it lost one (extra Essence aside)")
	assert_true(g.lines.any(func(l): return l.contains("Mysterious Hand")))


func test_ol_wiz_talk_and_the_magic_box() -> void:
	assert_eq(EnemyDefs.name_of("invoker"), "Good Ol' Wizard")
	var tree := BossTalk.tree_for("invoker")
	var find: Dictionary = tree.options[1].options[1].options[1]
	assert_eq(find.id, "wiz_find")
	assert_eq(tree.options[1].cost + tree.options[1].options[1].cost + find.cost, "FAW")
	assert_true("artifact:magic_box" in find.effects)
	assert_eq(Artifacts.get_def("magic_box").get("unlock_by", ""), "invoker_talk")
	# every 6th spell: its pattern comes back to your bag after the Release
	var run := RunState.new()
	run.setup(db, ["fire_ball"], [], 3)
	run.gain_artifact("magic_box")
	var f := run.make_fight(["ashling"])
	_set_hp(f.enemies[0], "WWWWWWWWWWWWWWWW")
	f.player.box_casts = 5
	f.player.stock.clear()
	for el in "FF":
		f.player.add_element(el)
	f.cast_chant([0, 1])
	f.resolve_spell("fire_ball", 0)
	assert_eq(f.player.box_casts, 6)
	f.finish_turn()
	assert_true(f.player.stock.filter(func(x): return x.el == "F").size() >= 2, "Fire Ball's F F came back")


func test_trinity_fragments_combine_when_all_cast_in_one_turn() -> void:
	var f := _fight(["ashling"], ["trinity_first", "trinity_second", "trinity_third"], "FFWWAAFWA")
	_set_hp(f.enemies[0], "WWWWWWWW")
	f.picker = func(_s, _en): return 0
	f.player.hp = 30.0
	f.cast_chant(_all(9))
	f.resolve_spell("trinity_third", 0)
	f.resolve_spell("trinity_first", 0)
	assert_true(not f.trinity_formed, "two of three: not yet")
	f.resolve_spell("trinity_second", 0)
	assert_true(f.trinity_formed, "all three, in any order")
	assert_eq(f.loadout.map(func(s): return s.id), ["trinity"], "one spell in their place")
	assert_eq([f.player.hp, f.enemies[0].size()], [31.0, 7], "the Fragments still did their own effects")
	f._recount()
	assert_true(not f.charges.has("trinity"), "asleep until next turn, even with FWA in the chant")
	var t := db.get_spell("trinity")
	assert_eq([t.rarity, t.pattern, t.get("hidden", false)], ["legendary", "FWA", true])


func test_trinity_fragments_over_two_turns_dont_combine() -> void:
	var f := _fight(["ashling"], ["trinity_first", "trinity_second", "trinity_third"], "FFWW")
	_set_hp(f.enemies[0], "WWWWWWWW")
	f.picker = func(_s, _en): return 0
	f.cast_chant(_all(4))
	f.resolve_spell("trinity_first", 0)
	f.resolve_spell("trinity_second", 0)
	f.end_player_turn()
	assert_true(f.trinity_cast.is_empty(), "a new turn starts the count again")
	assert_true(not f.trinity_formed)


func test_the_run_keeps_trinity() -> void:
	var run := RunState.new()
	run.setup(db, [], [], 4)
	for id in Fight.TRINITY_PARTS:
		run.learn_spell(id)
	run.form_trinity()
	assert_true("trinity" in run.spellbook and not Fight.TRINITY_PARTS.any(func(id): return id in run.spellbook))


func test_veiled_eyes_venom_veil_theft_and_brood() -> void:
	var f := _fight(["veiled_eyes"], ["fire_ball", "water_wall", "tailwind"], "")
	var e: EnemyState = f.enemies[0]
	assert_eq(e.size(), 15, "phase 1: exactly 15 Essence (no act bonus)")
	assert_eq(e.dmg_bonus, 0, "and no act attack bonus")
	assert_true(not e.def.get("hidden_intent", false), "its intent is shown")
	assert_eq(e.name, "Violet Eyes")
	assert_eq(String(e.intent.get("eyes", "")), "both", "it opens with the laser: both eyes light up")
	# Envenomed: a hit that takes HP gives you Burn; one your Shield stops entirely doesn't
	f.player.burn = 0
	f.player.shield = 0
	f._do_move(e, {"kind": "attack", "n": 1, "hits": 3})
	assert_eq(f.player.burn, 3, "three hits that took HP: Poison 3")
	f.player.burn = 0
	f.player.shield = 10
	f._do_move(e, {"kind": "attack", "n": 1, "hits": 3})
	assert_eq(f.player.burn, 0, "all stopped by Shield: no Poison")
	# the veil falls at 0 Essence: 20 more, and the theft comes first
	e.elements.clear()
	e.armor.clear()
	f._cleanup()
	assert_true(not f.over, "the fight isn't over")
	assert_eq(e.phase, 2)
	assert_eq(e.size(), 20, "phase 2: 20 Essence")
	assert_eq(e.intent.kind, "steal_spell", "it opens phase 2 with the theft")
	f._plan(e)
	assert_eq(e.intent.kind, "steal_spell", "still the theft until it happens")
	var before := f.loadout.size()
	f._do_move(e, e.intent)
	assert_eq(f.loadout.size(), before - 1, "a spell was taken")
	var cocoon: EnemyState = null
	for x in f.enemies:
		if x.id == "spider_cocoon":
			cocoon = x
	assert_true(cocoon != null, "a cocoon appeared")
	assert_eq(cocoon.size(), 3, "3 Essence")
	var held: Dictionary = cocoon.get_meta("held").spell
	f._plan(e)
	assert_eq(e.intent.kind, "burn", "then it counts on: 2 dots, Burn 5")
	assert_eq(int(e.intent.eyes), 2)
	cocoon.elements.clear()
	cocoon.armor.clear()
	f._cleanup()
	assert_eq(f.loadout.size(), before, "breaking the cocoon gives the spell back")
	assert_true(held in f.loadout)
	# the spiderlings: two of them, 5 Essence each, Envenomed
	f._do_move(e, {"kind": "summon", "list": ["spiderling_a", "spiderling_b"], "n": 2})
	var lings := f.enemies.filter(func(x): return x.id.begins_with("spiderling"))
	assert_eq(lings.size(), 2, "two spiderlings")
	assert_true(lings.all(func(x): return x.size() == 5 and x.has_passive("envenomed")), "5 Essence each, Envenomed")
	# another theft, then the spider dies: its brood scatters, the spell comes back, the fight is won
	f._do_move(e, {"kind": "steal_spell"})
	assert_eq(f.loadout.size(), before - 1)
	e.elements.clear()
	e.armor.clear()
	f._cleanup()
	assert_eq(f.loadout.size(), before, "the spell comes back when the spider dies")
	assert_true(f.over and f.won, "its brood scatters: the fight is won")


func test_samurai_and_retainer() -> void:
	var f := _fight(["samurai_retainer", "samurai"], [], "")
	var r: EnemyState = f.enemies[0]
	var s: EnemyState = f.enemies[1]
	assert_eq([r.size(), s.size()], [7, 15], "exactly 7 and 15 Essence")
	assert_eq(s.dmg_bonus, 0, "no act attack bonus: his slash is exactly 10")
	assert_true(EnemyDefs.elites(2).has("samurai_pair"), "a mini boss of Act 2")
	# Deflect: on the turn he shows it, the Release can't touch either of them
	s.intent = s.def.moves[1]
	var hit: Array = await f._strike(r.hp_text() + s.hp_text())
	assert_true(hit.is_empty(), "nothing lands")
	assert_eq([r.size(), s.size()], [7, 15])
	s.intent = s.def.moves[2]
	hit = await f._strike("AW")
	assert_eq([hit, r.size()], [[r], 5], "only while Deflect is his intent")
	# the bottle: cleansed and Impervious (no status sticks) through one turn of yours
	s.weak_turns = 2
	f._do_move(r, {"kind": "bottle", "who": "samurai"})
	assert_eq([s.weak_turns, s.impervious], [0, 1])
	assert_eq(s.ignite(3), 0, "no Burn on him")
	# the gong and the fan
	f._do_move(r, {"kind": "empower", "n": 1, "who": "samurai"})
	assert_eq([s.power, r.power], [1, 0], "the gong is for the Samurai")
	s.remove_right(4)
	f._do_move(r, {"kind": "mend", "el": "random", "n": 2, "who": "samurai", "cap": 15})
	assert_eq(s.size(), 13, "the fan: Mend 2 on him")


func test_samurai_falls_first_and_the_retainer_yields() -> void:
	var f := _fight(["samurai_retainer", "samurai"], [], "")
	var r: EnemyState = f.enemies[0]
	var s: EnemyState = f.enemies[1]
	s.elements.clear()
	s.armor.clear()
	f._cleanup()
	assert_true(r.has_meta("yielded"), "I yield")
	assert_true(f.over and f.won, "the fight is over")


func test_retainer_falls_first_and_the_samurai_swears_revenge() -> void:
	var f := _fight(["samurai_retainer", "samurai"], [], "")
	var r: EnemyState = f.enemies[0]
	var s: EnemyState = f.enemies[1]
	r.elements.clear()
	r.armor.clear()
	f._cleanup()
	assert_eq(s.power, 5, "+5 Power at once")
	assert_true(not f.over)


func test_fire_dragon_wing_covers_one_part() -> void:
	var f := _fight(["dragon_tail", "dragon_head"], ["fire_ball"], "FF")
	var tail: EnemyState = f.enemies[0]
	var head: EnemyState = f.enemies[1]
	assert_eq([tail.def.dragon, head.def.dragon], ["tail", "head"], "tail on the left, head on the right")
	assert_eq(tail.size(), 20)
	assert_eq(head.size(), 20)
	assert_true(f.wing_fold in ["head", "tail"], "the wing is folded from the first turn")
	assert_true(tail.winged != head.winged, "exactly one part is under the wing")
	# fold it over the head: the chant and the spells can only reach the tail
	f.wing_fold = "head"
	head.winged = true
	tail.winged = false
	_set_hp(tail, "FFW")
	_set_hp(head, "FFW")
	var pv := f.preview("FF")
	assert_true(pv.removed.has(tail) and not pv.removed.has(head), "the chant can't touch the part under the wing")
	assert_eq(f.target_candidates(), [0], "a spell can't aim at it either")
	assert_eq(f.hittable(), [tail])


func test_fire_dragon_moves() -> void:
	var f := _fight(["dragon_tail", "dragon_head"], ["fire_ball", "water_wall"], "FF")
	var tail: EnemyState = f.enemies[0]
	var head: EnemyState = f.enemies[1]
	# Thrash: 2 damage and you are stunned: no chant, no spell
	var hp := f.player.hp
	f._do_move(tail, tail.def.moves[1])
	assert_eq(f.player.hp, hp - 2.0)
	assert_eq(f.player.stun_turns, 1)
	f.cast_chant(_all(2))
	assert_eq(f.player.stock.size(), 2, "stunned: the chant isn't spoken")
	f.player.stun_turns = 0
	# Fireball: it hangs between the tail and the head, then bursts and Ignites ALL your spells
	f._do_move(head, head.def.moves[2])
	assert_eq(f.enemies.size(), 3)
	var ball: EnemyState = f.enemies[1]
	assert_eq(ball.def.dragon, "fireball", "between tail and head")
	assert_eq(ball.size(), 5)
	assert_true(ball.fresh, "it shows its intent at once and acts a turn later")
	f._plan(head)
	assert_true(head.intent.kind != "summon", "no second fireball while one hangs there")
	f._do_move(ball, ball.intent)
	assert_true(f.player.ignited.has("fire_ball") and f.player.ignited.has("water_wall"), "every spell is on fire")
	assert_true(ball.is_dead(), "the fireball is spent")


func test_fire_dragon_needs_both_parts_down() -> void:
	var f := _fight(["dragon_tail", "dragon_head"], [], "")
	var tail: EnemyState = f.enemies[0]
	var head: EnemyState = f.enemies[1]
	f._do_move(head, head.def.moves[2])
	_set_hp(tail, "")
	f._check_end()
	assert_true(not f.over, "one part down is not enough")
	_set_hp(head, "")
	f._check_end()
	assert_true(f.over and f.won, "both down: won, and its fireball fizzles out with it")
	assert_true(not ("fire_dragon" in EnemyDefs.elites(3)), "hidden: the Winter Wyvern took its place")
	assert_eq(EnemyDefs.ids_of("fire_dragon"), ["dragon_tail", "dragon_head"])


func test_winter_wyvern_uses_fire_dragon_mechanics() -> void:
	assert_true("winter_wyvern" in EnemyDefs.elites(3))
	assert_eq(EnemyDefs.ids_of("winter_wyvern"), ["wyvern_head", "wyvern_tail"])
	var f := _fight(["wyvern_head", "wyvern_tail"], ["fire_ball"], "FF")
	var head: EnemyState = f.enemies[0]
	var tail: EnemyState = f.enemies[1]
	assert_true(f.wing_fold in ["head", "tail"] and tail.winged != head.winged, "the wing covers exactly one part")
	f._do_move(head, head.def.moves[2])
	var ball: EnemyState = f.enemies[1]
	assert_eq(ball.def.dragon, "fireball", "the Fireball hangs between head and tail")
	assert_eq(f.enemies[2], tail, "the head faces left: head, Fireball, tail")
	f._do_move(ball, ball.intent)
	assert_true(f.player.ignited.has("fire_ball"), "it Ignites your spells")
	_set_hp(tail, "")
	_set_hp(head, "")
	f._check_end()
	assert_true(f.over and f.won, "both parts down: won")


func test_samurai_rig_data_is_consistent() -> void:
	for seq in SamuraiRig.SEQ:
		var frames: Array = SamuraiRig.SEQ[seq]
		for fr in frames:
			assert_true(SamuraiLayout.FRAMES.has(fr), "frame %s is in the layout" % fr)
		assert_eq(SamuraiRig.STEP[seq].size(), frames.size() - 1, "%s: one duration per step" % seq)
		assert_true(SamuraiRig.READY[seq] < frames.size(), "%s: the ready frame exists" % seq)
		for h in SamuraiRig.HITS.get(seq, []):
			assert_true(h >= SamuraiRig.READY[seq] and h < frames.size(), "%s: a blow lands after the stance is ready" % seq)
	assert_eq(SamuraiRig.HITS.sha_no_kamae.size(), EnemyDefs.E.samurai.moves[2].hits, "one hit frame per blow of the Iai charge")
	assert_eq(EnemyDefs.ids_of("samurai_pair"), ["samurai", "samurai_retainer"], "the Samurai on the left, his Retainer on the right")


func test_merchant_quests_one_favour_a_visit() -> void:
	var q := {"done": 0, "open": false}
	assert_eq(MerchantQuests.mark(q, [], false), "!", "a favour to ask")
	MerchantQuests.accept(q)
	assert_eq(MerchantQuests.mode(q, ["blanket"], true), "later", "asked this visit: nothing more until the next")
	assert_eq(MerchantQuests.mode(q, [], false), "remind")
	assert_eq(MerchantQuests.mark(q, ["blanket"], false), "?", "next visit, with the blanket: hand it over")
	var run := RunState.new()
	run.setup(db, [], [], 4)
	run.gain_artifact("blanket")
	var stock := run.shop_stock()
	run.merchant_reward(MerchantQuests.complete(q), stock)
	assert_true(not ("blanket" in run.artifacts), "the blanket is his now")
	var sp := {"kind": "spell", "price": 45}
	assert_eq(run.shop_price(sp), 0, "the next spell is free")
	assert_eq(MerchantQuests.mode(q, [], false), "ask", "the second favour")
	q.done = 3
	MerchantQuests.visit(q)
	assert_eq(MerchantQuests.mode(q, [], false), "drunk", "drunk from the visit after the third favour")
	var cheap := run.shop_stock(MerchantQuests.DISCOUNT)
	assert_eq(cheap.filter(func(it): return it.kind == "heal")[0].price, roundi(RunState.PRICES.heal * 0.9), "10% off")


func test_matron_and_retainer_drop_the_quest_items() -> void:
	var f := _fight(["samurai", "samurai_retainer"], [], "")
	var sam: EnemyState = f.enemies.filter(func(x): return x.id == "samurai")[0]
	sam.elements.clear()
	f._cleanup()
	assert_true("sake_bottle" in f.drops, "the Samurai fell first: the Retainer's sake")
	var g := _fight(["samurai", "samurai_retainer"], [], "")
	g.enemies.filter(func(x): return x.id == "samurai_retainer")[0].elements.clear()
	g._cleanup()
	assert_true(not ("sake_bottle" in g.drops), "the Retainer fell first: no sake")
	var m := _fight(["bramble_matron"], [], "")
	m.enemies[0].elements.clear()
	m._cleanup()
	assert_true("blanket" in m.drops)


func test_blanket_and_sake_bottle() -> void:
	var f := _fight(["yeti"], [], "FFWW")
	f.artifacts = ["blanket", "sake_bottle"]
	f._do_move(f.enemies[0], {"kind": "freeze", "n": 2})
	assert_true(not f.player.stock.any(func(s): return s.frozen), "the Blanket: no freeze")
	f.player.hp = 10
	f.player.bottles = ["fire_flask"]
	f.use_bottle(0)
	assert_eq(int(f.player.hp), 15, "the Sake Bottle heals 5 on every bottle")


func test_mirror_fairy_deflects_half_the_aimed_spells() -> void:
	var f := _fight(["mirror_fairy"], [], "")
	var aimed: Dictionary = db.all_spells.filter(func(s): return SpellDB._needs_target(s.get("effects", [])))[0]
	var plain: Dictionary = db.all_spells.filter(func(s): return not s.get("effects", []).is_empty() and not SpellDB._needs_target(s.effects))[0]
	var n := 0
	for k in 200:
		if await f._mirrored(aimed, f.enemies[0]):
			n += 1
		assert_true(not await f._mirrored(plain, f.enemies[0]), "a spell not aimed at her is never turned away")
	assert_true(n > 70 and n < 130, "about half (%d / 200)" % n)


func test_corrector() -> void:
	var f := _fight(["corrector"], ["water_wall", "fire_ball", "tailwind"], "")
	var e: EnemyState = f.enemies[0]
	assert_eq(e.size(), 16)
	assert_true(e.id in EnemyDefs.BOSSES[2])
	e.move_index = 0
	f._plan(e)
	assert_eq(String(e.intent.name), "Syntax Error", "full: Patch (Mend 3) would be wasted, so it is skipped")
	f._do_move(e, e.intent)
	assert_eq(f.player.burn, 3, "Burn 3")
	assert_eq(f.player.locks.size(), 1, "and a Lock")
	e.remove_right(3)
	e.move_index = 0
	f._plan(e)
	assert_eq([String(e.intent.kind), int(e.intent.n)], ["mend", 3], "missing 3: Patch")
	assert_true(e.intent2.is_empty(), "one screen before the reboot")
	# at 0 he reboots: 16 more, and the small screen joins in
	e.elements.clear()
	e.armor.clear()
	f._cleanup()
	assert_eq([e.size(), e.phase], [16, 2])
	assert_true(not f.over)
	assert_true(not e.intent2.is_empty(), "two things every turn now")
	e.move_index2 = 0
	f._plan(e)
	assert_eq([String(e.intent2.kind), int(e.intent2.n)], ["attack", 3], "the small screen: weaker")

func test_frail_hex_and_ethereal_are_gone() -> void:
	for id in EnemyDefs.E:
		for key in ["moves", "moves2"]:
			for m in EnemyDefs.E[id].get(key, []):
				assert_true(not (String(m.kind) in ["frail", "hex", "ethereal"]), "%s still uses %s" % [id, m.kind])
				if m.has("also"):
					assert_true(not (String(m.also.kind) in ["frail", "hex", "ethereal"]), "%s still uses %s" % [id, m.also.kind])


func test_vulnerable_from_an_enemy() -> void:
	var f := _fight(["ashling"], [], "")
	f._do_move(f.enemies[0], {"kind": "vulnerable", "n": 1})
	assert_eq(f.player.vulnerable, 1)

func test_burden_caps_the_chant_at_five() -> void:
	var f := _fight(["ashling"], [], "")
	f._do_move(f.enemies[0], {"kind": "toll"})
	assert_eq(f.player.chant_slots(), 5)


func test_storm_imp_deflects_on_the_turn_it_shows_it() -> void:
	var f := _fight(["storm_imp"], [], "")
	var e: EnemyState = f.enemies[0]
	e.intent = {"kind": "deflect"}
	var hp := e.hp_text()
	var hit: Array = await f._strike(hp)
	assert_true(hit.is_empty() and e.hp_text() == hp, "the Release bounces off")

func test_the_pianist() -> void:
	var f := _fight(["pianist"], [], "")
	var e: EnemyState = f.enemies[0]
	assert_eq([e.size(), e.def.pages.size()], [10, 5], "50 Essence, as five pages of 10")
	assert_true(e.id in EnemyDefs.BOSSES[2] and not ("blightmother" in EnemyDefs.E))
	# a page cleared: the next one, every status gone, and he turns the page on his turn
	for k in 4:
		e.burn = 2
		e.power = 3
		e.elements.clear()
		e.armor.clear()
		f._cleanup()
		assert_eq([e.page, e.size(), e.burn, e.power], [k + 2, 10, 0, 0], "page %d" % (k + 2))
		assert_true(f.page_turn_pending and not f.over)
		f._do_move(e, e.intent)
		assert_true(not f.page_turn_pending, "he turned the page")
	e.elements.clear()
	e.armor.clear()
	f._cleanup()
	assert_true(f.over and f.won, "the fifth page cleared: he is beaten")
	f = _fight(["pianist"], [], "")
	e = f.enemies[0]
	f.player.hp = 40.0
	f._do_move(e, e.intent)
	assert_eq(f.player.hp, 40.0, "he never attacks")
	assert_eq(f.song, "turkish_march")
	f.talk_effect("song:fur_elise")
	assert_eq(f.song, "fur_elise", "the Mysterious Hand given back: Fur Elise")
	f.song_ends()
	assert_true(f.over and not f.won, "the piece is over: you die")


func test_pianist_notes_follow_the_music() -> void:
	var s := PianistSong.make("turkish_march")
	assert_true(s.length > 200.0, "the whole piece")
	var hl: Array = s.hands_at(5.0)
	assert_true(hl[0] >= hl[1] and hl[1] >= PianistSong.LOW - 10, "hand on the top note, foot on the bottom one")
	s.free()


func test_the_pianists_scores_play_along_with_extensions() -> void:
	var f := _fight(["ashling"], [], "")
	f.artifacts = ["turkish_march", "fur_elise"]
	f.player.hp = 30.0
	f._score_extension()
	assert_eq([f.enemies[0].burn, f.player.hp], [1, 32.0], "Turkish March: Burn 1; Für Elise: heal 2")


func test_curses() -> void:
	var run := RunState.new()
	run.setup(db, [], [], 9)
	for id in ["inferno", "tidecaller", "searing_brand", "frost_nova", "water_wall", "fire_ball", "tailwind"]:
		run.learn_spell(id)
	run.loadout = ["inferno", "tidecaller", "fire_ball"]
	# each kind does what it says
	var c := run.curse("burden")
	assert_eq(String(run.spell(c.spell).pattern).length(), String(db.get_spell(c.spell).pattern).length() + 1, "Burden: 1 more Essence")
	c = run.curse("fragility")
	var d0 := db.get_spell(c.spell)
	assert_eq(int(run.spell(c.spell).durability), (int(d0.durability) - 1) if d0.has("durability") else 3, "Fragility: 1 less, or 3")
	c = run.curse("pain")
	assert_eq(int(run.spell(c.spell).pain), 3)
	c = run.curse("hesitation")
	assert_eq(int(run.spell(c.spell).get("cooldown", 0)), int(db.get_spell(c.spell).get("cooldown", 0)) + 1)
	c = run.curse("betrayal")
	assert_true(run.spell(c.spell).betrayal)
	c = run.curse("binding")
	assert_true(c.spell in run.loadout, "Binding: forced into the row")
	assert_true(not run.toggle_active(c.spell) and run.refusal.begins_with("Curse of Binding"), "and it can't leave")
	c = run.curse("void")
	assert_true(not (c.spell in run.loadout), "the Void: out of the row")
	assert_true(not run.toggle_active(c.spell) and run.refusal.begins_with("Curse of the Void"), "and it can't come back")
	# Separation: a fused spell is torn back into its two spells, which can't be fused again
	assert_true(run.curse("separation").is_empty(), "no fusion: Separation can't land")
	var f := run.fuse_preview("water_wall", "tailwind")
	run.fuse_commit(f, "water_wall", "tailwind")
	c = run.curse("separation")
	assert_true(not (f.id in run.spellbook) and "water_wall" in run.spellbook and "tailwind" in run.spellbook, "back to the two spells")
	assert_true(not run.can_fuse("water_wall") and not run.can_fuse("tailwind"), "they can't be fused again")


func test_curse_of_pain_and_betrayal_in_a_fight() -> void:
	var f := _fight(["ashling"], ["water_wall"], "WW")
	f.loadout[0] = f.loadout[0].duplicate(true)
	f.loadout[0].pain = 3
	f.player.hp = 30.0
	f.cast_chant(_all(2))
	f.resolve_spell("water_wall")
	assert_eq(f.player.hp, 27.0, "Pain: 3 damage for casting it")
	var fizzles := 0
	for k in 40:
		var g := _fight(["ashling"], ["water_wall"], "WW")
		g.rng.seed = k
		g.loadout[0] = g.loadout[0].duplicate(true)
		g.loadout[0].betrayal = true
		g.cast_chant(_all(2))
		g.resolve_spell("water_wall")
		if g.player.shield == 0.0:
			fizzles += 1
	assert_true(fizzles > 8 and fizzles < 32, "Betrayal: about half the casts fizzle (%d of 40)" % fizzles)


func test_a_run_saved_on_the_old_curtain_map_gets_a_classic_map() -> void:
	var run := RunState.new()
	run.setup(db, ["fire_ball"], [], 7)
	var d := run.to_save()
	d["map_style"] = "curtain"
	d["map"] = [[{"type": "fight", "next": [], "col": 0, "lane": 3, "x": 0.0}], [{"type": "boss", "next": [], "col": 0}]]
	d["row"] = 0
	var back := RunState.from_save(str_to_var(var_to_str(d)), db)
	assert_eq(back.map.size(), MapGen.FLOORS + 1, "a classic map again")
	assert_eq(back.row, -1, "from the start of the act")

func test_blind_hides_the_slot_machine_and_wears_off() -> void:
	# Blind (Confuse merged into it, 2026-11-21): the Mirror Fairy's lasts the fight, a plain one its turns
	var f := _fight(["mirror_fairy"], ["fire_ball"], "FF")
	f._do_move(f.enemies[0], {"kind": "blind", "fight": true})
	assert_true(f.player.blind_turns > 100, "the Mirror Fairy's Blind: the whole fight")
	var g := _fight(["ashling"], ["fire_ball"], "FF")
	g._do_move(g.enemies[0], {"kind": "blind", "turns": 1})
	assert_eq(g.player.blind_turns, 1)
	g._cleanse("blind")
	assert_eq(g.player.blind_turns, 0, "Clear Sight cures it")
	g._do_move(g.enemies[0], {"kind": "burn", "n": 2})
	assert_eq(g.player.burn, 2, "an enemy's Burn on you")
	g._cleanse("burn")
	assert_eq(g.player.burn, 0, "Bandage cures it")


func test_campfire_upgrades_a_card() -> void:
	var run := RunState.new()
	run.setup(db, ["fire_ball"], [], 3)
	run.spellbook = ["spark"]
	assert_eq(run.upgradable_cards(), ["spark"])
	run.upgrade_card("spark")
	run.upgrade_card("spark")
	assert_eq(int(run.card_levels.get("spark", 0)), 2)
	assert_true(run.upgradable_cards().is_empty(), "at its last level: the campfire's Upgrade is greyed out")


func test_shorten_upgrade_cracks_an_orb_away() -> void:
	var run := RunState.new()
	run.setup(db, ["fire_ball"], [], 3)
	run.spellbook = ["primitive_engine"]
	run.loadout = ["primitive_engine"]
	assert_eq(String(run.spell("primitive_engine").pattern), "FFFW")
	assert_true(run.shorten_pending().is_empty())
	run.upgrade_card("primitive_engine")
	assert_eq(run.shorten_pending(), ["primitive_engine"], "upgraded: it waits for the orb to crack")
	assert_eq(String(run.spell("primitive_engine").desc), String(MarbleCards.card("primitive_engine", 0).text), "its words don't change")
	run.shorten("primitive_engine", 3)  # the W
	assert_eq(String(run.spell("primitive_engine").pattern), "FFF")
	assert_true(run.shorten_pending().is_empty())
	run.upgrade_card("primitive_engine")
	run.shorten("primitive_engine", 0)
	assert_eq(String(run.spell("primitive_engine").pattern), "FF")
	assert_eq(String(run.marble_run().patterns.get("primitive_engine", "")), "FF", "the fight uses the shortened pattern")
