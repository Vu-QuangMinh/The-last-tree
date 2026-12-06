class_name MarbleDamage
extends RefCounted
## Damage, hit resolution, burn, debuff, shield, and cleanse math for MarblesFight.


static func power_now(mf: MarblesFight) -> int:
	var n := mf.my_power + mf.pact
	if mf.run.has_artifact("magician_hat"):
		n += maxi(0, mf.mrun.slots - mf.run.cards.size())
		for ci in mf.run.cards.size():
			if int(mf.durab.get(ci, -1)) == 0 or int(mf.hammered.get(ci, 0)) >= StageFight.HAMMER_BREAKS:
				n += 1
	if mf.powers.has("hot_blood") and mf.run.max_hp > 0:
		var step := int(MarbleCards.card("hot_blood", int(mf.powers.hot_blood)).p.x)
		var missing := 100 * (mf.run.max_hp - mf.run.hp) / mf.run.max_hp
		n += missing / step
	return n


static func card_damage(mf: MarblesFight, base: int) -> int:
	var x := float(base + power_now(mf) * (2 if mf._hail else 1) + (1 if mf.run.has_artifact("whetstone") else 0))
	for op in mf.dmg_ops:
		if op[0] == "add":
			x += float(op[1]) * (2.0 if mf._hail else 1.0)
		else:
			x *= (1.0 + (float(op[1]) - 1.0) * (2.0 if mf._hail else 1.0))
	if mf.powers.has("all_out"):
		x *= 1.0 + float(MarbleCards.card("all_out", int(mf.powers.all_out)).p.x) / 100.0
	if mf.hammer > 0 and mf.run.has_artifact("hammer"):
		x *= 1.0 + 0.3 * mf.hammer
	if mf.mono:
		x *= 1.5
	return int(floor(x))


static func deal(mf: MarblesFight, t: StageFight.Foe, base: int, hits := 1) -> void:
	for k in hits:
		if t == null or t.dead() or mf.over:
			return
		if CombatLog.on:
			var steps := "spell number %d + Might %d%s%s" % [base, power_now(mf) * (2 if mf._hail else 1), " + Whetstone 1" if mf.run.has_artifact("whetstone") else "", " (Hail: Might and engravings doubled)" if mf._hail else ""]
			for op in mf.dmg_ops:
				steps += " then %s %s" % ["+" if op[0] == "add" else "x", str(op[1])]
			if mf.powers.has("all_out"):
				steps += " then All-Out x%s" % str(1.0 + float(MarbleCards.card("all_out", int(mf.powers.all_out)).p.x) / 100.0)
			CombatLog.line("    damage %d/%d on %s: %s = %d (this is the number a spell text shows, before enemy/weak modifiers)" % [k + 1, hits, mf._fname(t), steps, card_damage(mf, base)])
		mf._hit_this_turn = true
		hit(mf, t, card_damage(mf, base))


static func hit_value(mf: MarblesFight, f: StageFight.Foe, n: int) -> Dictionary:
	var how := "in %d" % n
	if mf.powers.has("heed_my_call") and not mf._no_heed:
		var heed := int(MarbleCards.card("heed_my_call", int(mf.powers.heed_my_call)).p.x)
		n += heed
		how += " + Heed My Call %d = %d" % [heed, n]
	if mf.weak > 0:
		n = n / 2
		how += " -> YOU are Weakened (%d): halved = %d" % [mf.weak, n]
	var own := n
	var fly := false
	if f != null:
		var plus := f.expose * (2 if mf._hail else 1) - f.armor
		n += plus
		if plus != 0:
			how += " -> foe Expose %d%s - Armor %d = %+d: %d" % [f.expose, " x2 (Hail)" if mf._hail else "", f.armor, plus, n]
		n = maxi(0, n)
		if f.vulnerable > 0:
			var before_v := n
			n = n + (n if mf._hail else n / 2)
			how += " -> foe Vulnerable (%d): %d %s = %d" % [f.vulnerable, before_v, "x2 (Hail)" if mf._hail else "+50%", n]
		if f.id in MarblesFight.MARBLE_FLYERS and f.es.flying and n > 0:
			how += " -> foe is FLYING: any hit counts as 1 (was %d)" % n
			n = 1
			fly = true
	return {"n": n, "own": own, "how": how, "fly": fly}


static func hit(mf: MarblesFight, f: StageFight.Foe, n: int) -> void:
	if f == null or f.dead():
		return
	if f.ethereal > 0 or f.shielded():
		CombatLog.line("    -> NO DAMAGE: %s is %s" % [mf._fname(f), "Ethereal" if f.ethereal > 0 else "behind her hedges"])
		mf._ev({"type": "immune", "foe": mf.foes.find(f), "why": "Ethereal" if f.ethereal > 0 else "Behind her hedges"})
		return
	if f.dodge > 0:
		CombatLog.line("    -> NO DAMAGE: %s Dodges (Dodge %d -> %d)" % [mf._fname(f), f.dodge, f.dodge - 1])
		f.dodge -= 1
		mf._ev({"type": "immune", "foe": mf.foes.find(f), "why": "Dodged"})
		return
	var r := hit_value(mf, f, n)
	var shown: int = r.own
	var how: String = r.how
	n = r.n
	if r.fly:
		f.fly_hits += 1
		if f.fly_hits >= StageFight.FLY_HITS:
			f.es.flying = false
			f.landed = true
			f.fly_hits = 0
			f.stun += 1
			f.power += 1
			mf._ev({"type": "foe_falls", "foe": mf.foes.find(f)})
	if f.deflect:
		CombatLog.line("    -> %s | foe DEFLECTS: %d goes back at YOU" % [how, n])
		f.deflect = false
		mf._ev({"type": "deflected", "foe": mf.foes.find(f), "n": n})
		mf._hurt_player(n)
		return
	var soak := mini(f.block, n)
	CombatLog.line("    -> HIT %s: %s | final %d%s | its Block %d soaks %d | HP %d -> %d (lost %d)%s" % [
		mf._fname(f), how, n, "  [CHECK: spell said %d, final is %d]" % [shown, n] if n != shown else "", f.block, soak, f.hp, maxi(0, f.hp - (n - soak)), n - soak,
		"  [CHECK: Block soaked part of the damage]" if soak > 0 else ""])
	f.block -= soak
	f.hp = maxi(0, f.hp - (n - soak))
	mf.dealt_turn += n
	if n > 0:
		mf._damaged[f] = true
	mf._ev({"type": "hit", "foe": mf.foes.find(f), "n": n - soak, "blocked": soak})
	if f.dead():
		mf._on_death(f)
		if mf.run.has_artifact("dark_heart") and f.dead():
			mf._art_ev("dark_heart", "+3 HP")
			mf._heal(3)
	if n > 0 and mf.run.has_artifact("kunai") and not mf.kunai_busy and not mf.over:
		mf.kunai_n += 1
		if mf.kunai_n % 3 == 0:
			var kt: StageFight.Foe = f if not f.dead() else mf._random_foe()
			if kt != null:
				mf.kunai_busy = true
				mf._art_ev("kunai", "+1", mf.foes.find(kt))
				hit(mf, kt, 1 + power_now(mf))
				mf.kunai_busy = false


static func apply_burn(mf: MarblesFight, t: StageFight.Foe, n: int, from_card := true) -> void:
	if t == null or t.dead() or n <= 0:
		return
	var given := n
	if from_card and mf._casting in MarbleCards.BURN_CARDS:
		n += mf.air_bonus
	if mf.powers.has("adams_awakening"):
		n += power_now(mf)
	CombatLog.line("    burn on %s: spell number %d + Air %d + Adam's Awakening %d = %d (then x burn multiplier %d)" % [mf._fname(t), given, mf.air_bonus if from_card and mf._casting in MarbleCards.BURN_CARDS else 0, power_now(mf) if mf.powers.has("adams_awakening") else 0, n, mf._burn_mult])
	if mf.mono and from_card:
		n = int(floor(n * 1.5))
	mf._burn(t, n)
	if mf.run.has_artifact("coal_heart") and not mf.coal_busy:
		mf.coal_busy = true
		mf._art_ev("coal_heart", "+2 HP")
		mf._heal(2)
		mf.coal_busy = false
	if mf.triggers.has("adams_fist") and not t.dead():
		mf._hit_plain(t, int(MarbleCards.card("adams_fist", int(mf.triggers.adams_fist)).p.x))


static func debuff(mf: MarblesFight, t: StageFight.Foe, kind: String, n: int) -> void:
	if t == null or t.dead() or n <= 0:
		return
	match kind:
		"weak":
			mf._weaken(t, n)
		"vuln":
			mf._vulnerable(t, n)
		"expose":
			if not mf._takes_status(t):
				return
			CombatLog.line("      status: %s Expose %d -> %d (each hit on it deals +Expose)" % [mf._fname(t), t.expose, t.expose + n])
			t.expose += n
			mf._ev({"type": "foe_expose", "foe": mf.foes.find(t), "n": n})
		"stun":
			if int(t.get_meta("stun_free", -1)) >= mf.turn:
				mf._ev({"type": "immune", "foe": mf.foes.find(t), "why": "Stun immune"})
				return
			mf._stun(t, n)
			t.set_meta("stun_free", mf.turn + 1)
	if mf.triggers.has("sadistic_nature"):
		mf._heal(n)


static func card_shield_value(mf: MarblesFight, n: int) -> int:
	var x := float(n + (power_now(mf) if n > 0 else 0))
	if mf.mono and n > 0:
		x *= 1.5
	for op in mf.shield_ops:
		x = x + float(op[1]) if op[0] == "add" else x * float(op[1])
	return int(floor(x))


static func card_shield(mf: MarblesFight, n: int, t: StageFight.Foe) -> void:
	var s := card_shield_value(mf, n)
	CombatLog.line("    spell Shield: number %d with engravings %s = %d%s" % [n, str(mf.shield_ops), s, " -> All-Out turns it into damage" if mf.powers.has("all_out") and s > 0 else ""])
	if s <= 0:
		return
	if mf.powers.has("all_out"):
		mf._hit_plain(t if t != null else mf._random_foe(), s)
		return
	mf._shield(s)


static func cleanse(mf: MarblesFight) -> int:
	var n := 0
	for on in [mf.weak > 0, mf.vulnerable > 0, mf.expose > 0, mf.burn > 0, mf.stunned > 0, not mf.silenced.is_empty(), not mf.ignited.is_empty(), not mf._ignite_next.is_empty(), mf.freeze_next > 0, mf.confuse_next or mf.confuse_fight]:
		if on:
			n += 1
	mf.weak = 0
	mf.vulnerable = 0
	mf.expose = 0
	mf.burn = 0
	mf.stunned = 0
	mf.silenced.clear()
	mf.ignited.clear()
	mf._ignite_next.clear()
	mf.freeze_next = 0
	mf.confuse_next = false
	mf.confuse_fight = false
	for m in mf.hand:
		m.frozen = false
		m.hidden = false
	mf._ev({"type": "cleanse", "n": n})
	return n
