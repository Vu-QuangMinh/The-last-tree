class_name MarbleCardFx
extends RefCounted
## Marble card visual-effect mapping and card effect execution (extracted from marbles_fight.gd).

const CARD_FX := {
	"freeze": ["stun", "all"],
	"wave": ["shield", "you"], "knivels_innocence": ["shield", "you"], "still_lake": ["shield", "you"],
	"fire_storm": ["burn", "foe"], "stoke_the_fire": ["stoke", "foe"], "borrowed_warmth": ["siphon", "foe"],
	"steam_engine": ["passive", "you"], "primitive_engine": ["passive", "you"], "over_exertion": ["passive", "you"],
	"energize": ["passive", "you"], "refreshing_wind": ["cleanse", "you"], "alchemy": ["cleanse", "you"],
	"water_gun": ["strike", "foe"], "set_fire_to_the_rain": ["passive", "you"], "air": ["passive", "you"],
	"aoles_magic": ["infuse", "chant"], "aoles_grace": ["self_repaint", "chant"], "ludwigs_inspiration": ["transmute", "chant"],
}


static func fx_of(c: Dictionary) -> Dictionary:
	var p: Dictionary = c.get("p", {})
	if bool(c.get("power", false)):
		return {}
	if CARD_FX.has(String(c.get("id", ""))):
		var cf: Array = CARD_FX[String(c.id)]
		return {"op": String(cf[0]), "to": String(cf[1]), "n": int(p.get("x", 1))}
	var all := bool(p.get("all", false))
	if c.has("parts") and not c.parts.is_empty():
		return fx_of(MarbleCards.card(String(c.parts[0][0]), int(c.parts[0][1])))
	for pair in [["d", "strike"], ["burn", "burn"], ["stun", "stun"], ["weak", "weak"], ["expose", "expose"], ["vuln", "expose"]]:
		if p.has(pair[0]):
			return {"op": pair[1], "to": "all" if all else "foe", "n": int(p[pair[0]])}
	for pair in [["shield", "shield"], ["heal", "heal"], ["thorns", "thorns"], ["dodge", "aegis"], ["power", "thorns"]]:
		if p.has(pair[0]):
			return {"op": pair[1], "to": "you", "n": int(p[pair[0]])}
	if p.has("next"):
		return {"op": "draw", "to": "you", "n": int(p.next)}
	if bool(c.get("t", false)):
		return {"op": "strike", "to": "foe", "n": 1}
	return {"op": "passive", "to": "you", "n": 1}


static func effect_body(mf: MarblesFight, c: Dictionary, ci: int, target: int) -> void:
	if c.has("parts"):
		for part in c.parts:
			if mf.over:
				return
			mf._effect(MarbleCards.card(String(part[0]), int(part[1])), ci, target)
		return
	var p: Dictionary = c.p
	var id := String(c.id)
	var t: StageFight.Foe = mf._tgt(target) if bool(c.t) else null
	var all := bool(p.get("all", false))
	match id:
		"steam_gun":
			mf._deal(t, int(p.x) * mf.mrun.count_marbles("A"))
		"wave":
			var wv := int(mf.grow.get(ci, 1))
			mf._card_shield(wv, t)
			mf.grow[ci] = wv + int(p.x)
		"steam_engine", "primitive_engine":
			var to := ci + 1 if id == "steam_engine" else ci - 1
			for k in int(p.x):
				mf._activate(to, target)
		"fire_storm":
			var fs := int(mf.grow.get(ci, int(p.x)))
			mf._apply_burn(t, fs)
			mf.grow[ci] = fs + int(p.x)
		"geyser", "elizes_hesitation":
			mf._add_charge(ci, 1, target)
		"pressure_cooker":
			mf._deal(t, int(p.d) * (2 if t != null and t.burn > 0 else 1))
		"chosen_one":
			var others := 0
			for k in mf.run.cards.size():
				if k != ci and String(mf.card(k).get("id", "")) in MarbleCards.DAMAGE_CARDS:
					others += 1
			mf._deal(t, int(p.d) * (int(p.x) if others == 0 else 1))
		"cyclone":
			mf._card_shield(int(p.x) * mf.water_casts, t)
			mf._deal(t, int(p.x) * mf.water_casts)
		"water_gun":
			mf._deal(t, int(p.x) + int(p.x) * maxi(0, mf.water_casts - 1))
		"set_fire_to_the_rain", "pyrophiliac", "adams_fist", "sadistic_nature":
			mf.triggers[id] = int(c.level)
			if id == "pyrophiliac":
				mf._heal(int(p.heal))
			elif id == "adams_fist":
				mf._apply_burn(t, int(p.burn))
			elif id == "sadistic_nature":
				for f in (mf._all() if all else [t]):
					mf._debuff(f, "vuln", int(p.vuln))
		"rain":
			mf._cleanse()
			mf._card_shield(int(p.shield), t)
		"hail":
			mf._hail = true
			mf._deal(t, int(p.d))
			mf._hail = false
		"forest_fire":
			mf._apply_burn(t, int(p.burn))
			if t != null:
				for f: StageFight.Foe in mf._all():
					if f != t:
						mf._burn(f, t.burn)
		"circle_of_life":
			var was := t != null and not t.dead()
			mf._deal(t, int(p.d) + int(mf.mrun.perm.get("circle_of_life", 0)))
			if was and t.dead():
				mf.mrun.perm["circle_of_life"] = int(mf.mrun.perm.get("circle_of_life", 0)) + 5
		"backdraft":
			if t != null and t.burn > 0:
				var b := t.burn
				t.burn = 0
				mf._deal(t, int(p.x) * b)
		"stream":
			var s := int(mf.grow.get(ci, int(p.x)))
			mf._card_shield(s, t)
			mf._deal(t, s)
			mf.grow[ci] = s * 2
		"snuffing_the_candle":
			mf._deal(t, int(p.d))
			if t != null and not t.dead() and t.hp <= int(p.x):
				t.hp = 0
				mf._ev({"type": "execute", "foe": mf.foes.find(t)})
				mf._on_death(t)
		"refreshing_wind":
			for to in ([ci - 1] if int(p.x) == 1 else [ci - 1, ci + 1]):
				if to >= 0 and to < mf.run.cards.size() and mf.card(to).p.has("dur"):
					mf.durab[to] = mf.durability_left(to) + 1
					mf._ev({"type": "boost", "from": "card", "src": ci, "to": "card", "ci": to, "col": "other"})
		"burn_them_all":
			for f: StageFight.Foe in mf._all():
				mf._apply_burn(f, int(p.burn))
				f.burn *= 2
		"stick_and_carrot":
			mf._deal(t, int(p.d) + mf.block)
		"desperate_drop":
			var n := mf._cleanse()
			for f: StageFight.Foe in mf._all():
				mf._apply_burn(f, int(p.burn) * n)
		"implosion":
			mf._deal(t, int(p.x) * mf.mrun.bag.size())
		"carrot_and_stick":
			mf._card_shield(int(p.shield) + mf.dealt_turn / 2, t)
		"stoke_the_fire":
			if t != null:
				t.burn *= int(p.x)
				mf._ev({"type": "foe_burn", "foe": mf.foes.find(t), "n": t.burn})
		"curse_of_the_night":
			for to in [ci - 1, ci + 1]:
				if to >= 0 and to < mf.run.cards.size():
					mf.bites[to] = int(c.level)
		"adams_finger":
			mf.finger = t
		"glass_half_full":
			mf._deal(t, int(p.d))
			if mf.mrun.rng.randf() < 0.5:
				mf._self_damage(int(p.self))
		"air":
			mf.air_bonus += int(p.x)
			for to in mf.run.cards.size():
				if to != ci and mf.card(to).p.has("burn"):
					mf._ev({"type": "boost", "from": "card", "src": ci, "to": "card", "ci": to, "col": "dmg"})
		"warm_up":
			mf._deal(t, int(mf.grow.get(ci, 0)))
			mf.grow[ci] = 0
		"energize":
			var tos := []
			if int(p.get("y", 0)) > 0:
				tos = range(mf.run.cards.size())
			else:
				tos = [ci - 1, ci + 1]
			for to in tos:
				if to != ci and to >= 0 and to < mf.run.cards.size() and mf.card(to).p.has("at"):
					mf._ev({"type": "boost", "from": "card", "src": ci, "to": "card", "ci": to, "col": "other"})
					mf._add_charge(to, int(p.x), -1)
		"freeze":
			for f: StageFight.Foe in mf._all():
				mf._debuff(f, "stun", int(p.stun))
			if int(p.get("y", 0)) > 0:
				mf.stunned = 1
				mf._ev({"type": "you_stunned_self"})
		"aoles_magic":
			mf._infuse(int(p.x))
		"rain_of_pain":
			mf._deal(t, int(p.d), int(p.hits) + int(p.x) * mf.chant_letters().count("F"))
		"might_of_the_first_apostle":
			mf._apply_burn(t, int(p.burn))
			if not mf.cast_any:
				mf.my_power += int(p.power)
		"glass_cannon":
			mf._deal(t, int(p.x) * mf.chant.size())
			for m in mf.chant:
				m["exiled"] = true
		"ludwigs_inspiration":
			var pool := []
			for k in mf.chant.size():
				if String(mf.chant[k].sym) == "":
					pool.append(k)
			mf._shuffle(pool)
			for k in mini(int(p.x), pool.size()):
				var m: Dictionary = mf.chant[pool[k]]
				var sym := String(mf.mrun.random_marble_symbol())
				m.sym = sym
				if int(m.src) >= 0:
					mf.mrun.bag[int(m.src)].sym = sym
			mf._recount()
		"alchemy", "random_things_go":
			if id == "alchemy":
				var got := []
				for k in int(p.x):
					if mf.mrun.tickets.size() < Tickets.SLOTS:
						var tid := Tickets.random(mf.mrun.rng)
						mf.mrun.tickets.append(tid)
						got.append(tid)
				if got.is_empty():
					mf._ev({"type": "bottle", "name": "Ticket slots full"})
				else:
					mf._ev({"type": "forgery", "tickets": got})
			if mf.mrun.backpack.size() > 0:
				mf.pending_replace = ci
		"over_exertion":
			for to in [ci - 1, ci + 1]:
				if to >= 0 and to < mf.run.cards.size():
					mf._activate(to, target)
					mf.silenced[to] = int(p.x) + 1
		"a_daughters_secret":
			mf.hp_loan += int(p.x)
			mf.run.max_hp -= int(p.x)
			mf.run.hp = mini(mf.run.hp, mf.run.max_hp)
			if mf.run.max_hp <= 0 or mf.run.hp <= 0:
				mf.run.hp = 0
				mf.over = true
				mf.won = false
				return
			mf._debuff(t, "stun", int(p.stun))
		"borrowed_warmth":
			if t != null and t.burn > 0:
				var b := t.burn
				t.burn = 0
				mf._heal(b * int(p.x) / 100)
		"iron_maiden":
			mf.my_thorns += int(p.thorns)
			mf._card_shield(int(p.x) * mf.my_thorns, t)
		"insight_of_the_pianist":
			mf.pending_infuse += int(p.x)
		"nilas_blades":
			mf._deal(t, int(p.d), 1 + int(p.x) * mf.dodges_gained)
		"knivels_innocence":
			var v := int(mf.mrun.perm.get("knivels_innocence", 0)) + 1
			mf._card_shield(v, null)
			mf.mrun.perm["knivels_innocence"] = v
		"heat_center":
			if t != null:
				var total := mf.burn
				mf.burn = 0
				for f: StageFight.Foe in mf.alive():
					if f != t:
						total += f.burn
						f.burn = 0
				mf._burn(t, total)
		"moth_to_flame":
			if int(p.get("burn", 0)) > 0:
				mf._apply_burn(t, int(p.burn))
			if t != null and t.burn > 0:
				mf.moth = t
				mf._ev({"type": "moth", "foe": mf.foes.find(t)})
		"still_lake":
			var n := 0
			for to in [ci - 1, ci + 1]:
				if to >= 0 and to < mf.run.cards.size():
					mf.silenced[to] = 2
					mf.charges.erase(to)
					n += 1
			mf._card_shield(int(p.x) * n, null)
			mf._heal(int(p.x) * n)
		"aoles_grace":
			var pool := []
			for k in mf.chant.size():
				if String(mf.chant[k].sym) != "star":
					pool.append(k)
			mf._shuffle(pool)
			for k in mini(int(p.x), pool.size()):
				mf.chant[pool[k]] = (mf.chant[pool[k]] as Dictionary).duplicate()
				mf.chant[pool[k]].sym = "star"
			mf._recount()
		"focus_fire":
			for k in mf.focus_hits():
				if k > 0:
					if t == null or t.dead() or mf.over:
						break
					mf._ev({"type": "fx_again", "ci": ci})
				mf._debuff(t, "expose", int(p.expose))
				mf._deal(t, int(p.d))
		"whim_of_the_pianist":
			mf._deal(t, int(p.x) * mf.mrun.count_marbles("", true))
		_:
			plain(mf, c, t, all)


static func plain(mf: MarblesFight, c: Dictionary, t: StageFight.Foe, all: bool) -> void:
	var p: Dictionary = c.p
	if bool(c.power) and String(c.id) in ["adams_awakening", "fervor_of_the_first_apostle", "flagellum_of_the_first_apostle", "adams_resolve", "aoles_last_wish"]:
		return
	var targets_now: Array = mf._all() if all else ([t] if t != null else [])
	if p.has("d"):
		for f in targets_now:
			mf._deal(f, int(p.d), int(p.get("hits", 1)))
	if p.has("burn"):
		for f in targets_now:
			mf._apply_burn(f, int(p.burn))
	for k in ["weak", "vuln", "expose", "stun"]:
		if p.has(k):
			for f in targets_now:
				mf._debuff(f, k, int(p[k]))
	if p.has("shield"):
		mf._card_shield(int(p.shield), t)
	if p.has("heal"):
		mf._heal(int(p.heal))
	if p.has("power") and not bool(c.power):
		mf.my_power += int(p.power)
	if p.has("dodge"):
		mf._gain_dodge(int(p.dodge))
	if p.has("thorns") and not bool(c.power):
		mf.my_thorns += int(p.thorns)
	if p.has("self"):
		mf._self_damage(int(p.self))
	if p.has("lose"):
		mf._self_damage(int(p.lose), true)
	if p.has("sburn"):
		mf.burn += int(p.sburn)
	if p.has("svuln"):
		mf.vulnerable = maxi(mf.vulnerable, int(p.svuln) + 1)
	if p.has("sweak"):
		mf.weak = maxi(mf.weak, int(p.sweak) + 1)  # (+1 like svuln: it ticks down after this turn's enemy phase)
	if p.has("next"):
		mf.next_extra += int(p.next)
