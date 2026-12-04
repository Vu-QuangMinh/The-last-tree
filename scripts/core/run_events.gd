class_name RunEvents
extends RefCounted
## ?-room resolution, Recycler, Note to Yourself, minigame tallies, and event option execution for RunState.


static func resolve_unknown(run: RunState) -> String:
	var n := run.current_node()
	if n.get("forced", false) and String(n.get("event", "")) != "":
		n["as"] = "event"
		run.seen_events.append(String(n.event))
		return "event"
	var r := run.rng.randf()
	var kind := "event"
	for k in RunState.UNKNOWN_ODDS:
		if r < RunState.UNKNOWN_ODDS[k]:
			kind = k
			break
		r -= RunState.UNKNOWN_ODDS[k]
	if kind == "event" and not run.due_events.is_empty():
		var now := ""
		for id in run.due_events.keys():
			run.due_events[id] = int(run.due_events[id]) - 1
			if int(run.due_events[id]) <= 0 and now == "":
				now = id
		if now != "":
			run.due_events.erase(now)
			for id in run.due_events:
				run.due_events[id] = maxi(1, int(run.due_events[id]))
			n["as"] = "event"
			n["event"] = now
			return "event"
	var can_meet := MapEvents.ALL.filter(func(e): return run.act in e.get("acts", [1, 2, 3]) and not e.get("hidden", false) and not (String(e.get("unless_artifact", "")) in run.artifacts))
	if kind == "event" and run.matador_met == 0 and run.act >= 2:
		run.matador_met += 1
		n["as"] = "event"
		n["event"] = "crowned_matador"
		return "event"
	if kind == "event" and can_meet.is_empty():
		kind = "fight"
	n["as"] = kind
	if kind == "event":
		var pool := can_meet.filter(func(e): return not (e.id in run.seen_events) or e.get("repeatable", false))
		if pool.is_empty():
			pool = can_meet
		var total := 0.0
		for e in pool:
			total += float(e.get("weight", 1.0))
		var r2 := run.rng.randf() * total
		var ev: Dictionary = pool[-1]
		for e in pool:
			r2 -= float(e.get("weight", 1.0))
			if r2 < 0.0:
				ev = e
				break
		run.seen_events.append(ev.id)
		if ev.id == "crowned_matador":
			run.matador_met += 1
		n["event"] = ev.id
	return kind


static func can_choose(run: RunState, opt: Dictionary) -> bool:
	if opt.has("outcomes") or opt.has("next") or opt.has("minigame") or opt.has("by_water") or opt.has("by_kind") or opt.has("recycle") or opt.has("fuse"):
		if opt.has("recycle"):
			return not recyclable(run, String(opt.recycle)).is_empty()
		if opt.has("fuse"):
			return run.fusable().size() >= 2
		if waxable_spots(run) < int(opt.get("wax", 0)):
			return false
		if giftable_artifacts(run).size() < int(opt.get("pick_artifact", 0)):
			return false
		return run.amber >= int(opt.get("amber", 0)) and (not opt.get("pick_bottle", false) or not run.player.bottles.is_empty()) \
			and (not opt.get("pick_spell", false) or run.spellbook.size() > 1 or opt.get("keep_spell", false))
	if opt.get("do", "") == "note_swap" and (run.storable_spells().is_empty() or run.db.get_spell(run.note_spell_id()).is_empty()):
		return false
	if run.spellbook.size() <= opt.get("lose_spells", 0):
		return false
	return run.amber >= opt.get("amber", 0) and run.player.hp > opt.get("hp", 0) and run.player.max_hp > opt.get("max_hp", 0) + 5


static func recyclable(run: RunState, kind: String) -> Array:
	var have: Array
	match kind:
		"spell":
			have = run.spellbook.filter(func(id): return not run.fused.has(id))
		"artifact":
			have = run.artifacts.filter(func(id): return not Artifacts.is_curse(id) and not (id in ["seed_of_life", "broken_seed_of_life"]))
		_:
			have = run.player.bottles.duplicate()
	var out := []
	for id in have:
		if not (id in out) and recycle_offer(run, kind, id, true).size() >= 3:
			out.append(id)
	return out


static func bottle_band(id: String) -> int:
	var price := int(Bottles.get_def(id).get("price", 0))
	return 0 if price < 30 else (1 if price < 45 else 2)


static func recycle_offer(run: RunState, kind: String, id: String, all := false) -> Array:
	var pool: Array
	match kind:
		"spell":
			var rarity: String = run.spell(id).get("rarity", "common")
			pool = run.unlocked_spells.filter(func(x): return not (x in run.spellbook) and not run.db.get_spell(x).get("starter", false) \
				and not run.db.get_spell(x).get("hidden", false) and run.db.get_spell(x).get("rarity", "") == rarity)
		"artifact":
			var a := Artifacts.get_def(id)
			pool = Artifacts.ALL.filter(func(x): return x.pool == a.pool and x.tier == a.tier and x.id != id and (x.id in run.unlocked_artifacts or x.starter) \
				and (not (x.id in run.artifacts) or x.get("stack", false))).map(func(x): return x.id)
		_:
			var band := bottle_band(id)
			pool = Bottles.ALL.filter(func(b): return not b.get("no_offer", false) and b.id != id and bottle_band(b.id) == band).map(func(b): return b.id)
	if all:
		return pool
	var out := []
	pool = pool.duplicate()
	while out.size() < 3 and not pool.is_empty():
		out.append(pool.pop_at(run.rng.randi() % pool.size()))
	return out


static func recycle(run: RunState, kind: String, give: String, take: String) -> void:
	match kind:
		"spell":
			run.spellbook.erase(give)
			run.loadout.erase(give)
			run.seals.erase(give)
			run.burdens.erase(give)
			run.inverted.erase(give)
			run.learn_spell(take)
		"artifact":
			run.remove_artifact(give)
			run.gain_artifact(take)
		_:
			var at := run.player.bottles.find(give)
			if at >= 0:
				run.player.bottles[at] = take


static func waxable_spells(run: RunState) -> Array:
	return run.upgradable().filter(func(id): return not run.sealable(id).is_empty())


static func waxable_spots(run: RunState) -> int:
	var n := 0
	for id in waxable_spells(run):
		n += maxi(0, String(run.spell(id).pattern).length() - RunState.MIN_WAX_COST)
	return n


static func giftable_artifacts(run: RunState) -> Array:
	return run.artifacts.filter(func(id): return not Artifacts.is_curse(id) and not (id in ["seed_of_life", "broken_seed_of_life"]))


static func event_outcome(run: RunState, opt: Dictionary, bottle_at := -1, spell_id := "") -> Dictionary:
	var waived := run._discount_event(opt)
	run.amber -= int(opt.get("amber", 0)) / (2 if waived != "" else 1)
	if opt.get("pick_bottle", false) and bottle_at >= 0 and bottle_at < run.player.bottles.size():
		run.player.bottles.remove_at(bottle_at)
	var outs: Array = opt.get("outcomes", [])
	var out: Dictionary = outs[-1] if not outs.is_empty() else {}
	if opt.has("by_kind"):
		out = opt.by_kind.get(String(run.spell(spell_id).get("kind", "utility")), opt.by_kind.utility)
	elif opt.has("by_water"):
		var sp := run.spell(spell_id)
		var waters := String(sp.get("full_pattern", sp.get("pattern", ""))).count("W")
		out = opt.by_water[mini(waters, opt.by_water.size() - 1)]
	else:
		var r := run.rng.randf()
		for o in outs:
			r -= float(o.get("chance", 1.0))
			if r < 0.0:
				out = o
				break
	var res := {"text": String(out.text), "overflow": [], "ok": String(out.get("ok", "")), "curse_card": out.get("curse_card", false)}
	if waived != "":
		res.text = waived + "\n\n" + String(res.text)
		res.curse_card = false
	if out.has("then"):
		res.then = out.then
	for d in out.get("do", []):
		if waived != "" and String(d.op) in RunState.PRICE_OPS:
			continue
		match String(d.op):
			"lose_spell":
				res.text = String(res.text).replace("{spell}", run.spell(spell_id).get("name", "Your spell"))
				run.spellbook.erase(spell_id)
				run.loadout.erase(spell_id)
				run.seals.erase(spell_id)
				run.burdens.erase(spell_id)
				run.inverted.erase(spell_id)
			"ticket":
				res.ticket = String(d.id)
			"bottles", "bottle_ids":
				var ids: Array = Bottles.random(run.rng, int(d.n)) if d.op == "bottles" else d.ids
				for b in ids:
					if not run.gain_bottle(b):
						res.overflow.append(b)
			"burn_next":
				run.burn_next += int(d.n)
			"grudge":
				run.due_events[String(d.event)] = int(d.n)
			"soak":
				var c := run.curse("burden", "W")
				if c.get("blocked", false):
					res.text = String(res.text).replace("{spell}", run.spell(String(c.spell)).get("name", "a spell")) + "\n\nBut your Halo shines, and the water rolls off: no curse."
				elif not c.is_empty():
					var wet: String = c.spell
					res.soaked = wet
					res.text = String(res.text).replace("{spell}", run.spell(wet).name)
					res.spell = wet
				else:
					res.text = String(res.text).replace("{spell}", "a spell")
			"max_hp_pct":
				var more := int(floor(run.player.max_hp * float(d.pct)))
				run.player.max_hp += more
				run.player.heal(more)
				res.text = String(res.text).replace("{n}", str(more))
			"lasting_next":
				run.lasting_next += int(d.n)
			"skip_stone":
				var n := run.rng.randi_range(1, 21)
				if run.rng.randf() < 0.05:
					n = 22
					while run.rng.randf() < 0.8696 and n < 101:
						n += 1
				if n >= 20:
					res.ok = "Thank you, lake spirit!"
					res.text = "Your stone skips %d times, all the way to the far shore! Your stone skipping was so great that it impressed the spirit of the lake. A hand of clear water rises from the surface, and offers you a gift." % n
					var pool := Artifacts.ALL.filter(func(x): return x.pool == "normal" and x.tier == "common" and (x.id in run.unlocked_artifacts or x.starter) and not (x.id in run.artifacts))
					if not pool.is_empty():
						var pick: Dictionary = pool[run.rng.randi() % pool.size()]
						run.gain_artifact(pick.id)
						res.artifact = pick.id
				else:
					var how := "Plip. It sinks at once." if n == 1 else ("Not bad at all." if n >= 12 else ("A decent throw." if n >= 6 else "A little sad, really."))
					res.text = "Your stone skips %d time%s across the water before it sinks. %s" % [n, "" if n == 1 else "s", how]
					res.again = true
				var sm := run._notes()
				if sm != null and sm.has_method("skip_record"):
					var best := int(sm.call("skip_record"))
					if n > best:
						sm.call("set_skip_record", n)
						if best > 0:
							res.text += " A new personal record!"
			"room":
				res.room = String(d.kind)
			"rest_half":
				var healed := run.player.heal(floorf(run.player.max_hp * RunState.REST_HEAL * 0.5))
				res.text = String(res.text).replace("{n}", str(int(healed)))
			"blood":
				var lost := 0
				for k in int(d.n):
					var drop := int(floor(run.player.max_hp * 0.2))
					run.player.max_hp = maxf(1.0, run.player.max_hp - drop)
					lost += drop
				run.player.hp = minf(run.player.hp, run.player.max_hp)
				res.text = String(res.text).replace("{n}", str(lost))
			"mystery_book":
				for toy in spell_id.split(",", false):
					run.remove_artifact(toy)
				run.gain_artifact("mystery_book")
				res.artifact = "mystery_book"
				run._unlock_found("mystery_book")
				if "summoning_bill" in run.spellbook and run.artifacts.count("mystery_book") == 3:
					res.text = String(res.text) + "\n\nAs the third Mystery Book touches the other two, their pages begin to glow, and a spell writes itself into your mind: Summoning Bill."
					res.spell = "summoning_bill"
			"damage":
				var hurt := int(d.n) if d.has("n") else run.rng.randi_range(int(d.min), int(d.max))
				run.player.take_effect(float(hurt))
				res.text = String(res.text).replace("{n}", str(hurt))
			"heal":
				var hn := _per_element(run, d, spell_id)
				run.player.heal(float(hn))
				res.text = String(res.text).replace("{n}", str(hn))
			"max_hp":
				run.player.max_hp += float(d.n)
				run.player.heal(float(d.n))
			"amber":
				var an := _per_element(run, d, spell_id)
				run.amber += an
				res.text = String(res.text).replace("{n}", str(an))
			"artifact":
				var cursed := String(d.get("pool", "normal")) == "curse"
				var a := Artifacts.offer(run.unlocked_artifacts, run.artifacts, run.rng, 1, "normal" if cursed else String(d.get("pool", "normal")))
				if not a.is_empty():
					run.gain_artifact(a[0].id)
					res.artifact = a[0].id
				if cursed:
					var cz := run.curse()
					if not cz.is_empty() and not cz.get("blocked", false):
						run.curse_note = "%s on %s." % [RunState.CURSE_NAMES[cz.kind], run.spell(String(cz.spell)).get("name", cz.spell) if cz.kind != "separation" else String(cz.fused.name)]
			"gift":
				run.fight_gift.append_array(d.els)
			"learn_spell":
				var sid := run._resolve_spell_id(String(d.id))
				if sid in run.spellbook and d.get("else", "") == "heal_full":
					run.player.heal(run.player.max_hp)
					res.text = String(out.get("text_if_owned", res.text))
				else:
					run.learn_spell(sid)
					res.spell = sid
			"artifact_tier":
				var pool := Artifacts.ALL.filter(func(x): return x.pool == "normal" and (x.id in run.unlocked_artifacts or x.starter) and not (x.id in run.artifacts))
				var of_tier := pool.filter(func(x): return x.tier == String(d.tier))
				if of_tier.is_empty():
					of_tier = pool
				if not of_tier.is_empty():
					var pick: Dictionary = of_tier[run.rng.randi() % of_tier.size()]
					run.gain_artifact(pick.id)
					res.artifact = pick.id
			"artifact_id":
				if not (String(d.id) in run.artifacts):
					run.gain_artifact(String(d.id))
					res.artifact = String(d.id)
					run._unlock_found(String(d.id))
			"fight":
				res.fight = {"kind": String(d.get("kind", "fight")), "ids": d.get("ids", [])}
				run.fight_gift.append_array(d.get("gift", []))
	return res


static func _per_element(run: RunState, d: Dictionary, spell_id: String) -> int:
	if not d.has("per_element"):
		return int(d.n)
	var sp := run.spell(spell_id) if spell_id != "" else {}
	return int(d.per_element) * String(sp.get("full_pattern", sp.get("pattern", ""))).length()


static func bear_choice(run: RunState, what: String) -> void:
	if what == "stop":
		run.amber += 50
		run.player.take_effect(5.0)
	elif what == "away":
		run.due_events["bear_revenge"] = 3


static func fish_reward(run: RunState, big: int, medium: int, small: int) -> Dictionary:
	var total := 10 * big + 6 * medium + 4 * small
	run.amber += total
	var text := "The old man counts the catch on his bony fingers. \"%d big fish, %d medium and %d small.\" " % [big, medium, small]
	if total > 0:
		text += "\"That's %d Leaves' worth of fish. Here, take them, you've earned them.\" He presses the Leaves into your hand, then starts on a small one, raw." % total
	else:
		text += "\"Nothing at all? Oh well.\" He goes back to staring at the water. \"Another two hundred years it is.\""
	return {"total": total, "text": text}


static func farm_reward(run: RunState, goblins: int, hobgoblins: int, fairies: int) -> Dictionary:
	var total := goblins + 5 * hobgoblins - 2 * fairies
	run.amber = maxi(0, run.amber + total)
	var count := "The farmer counts on his fingers. \"Let's see: %d goblin%s, %d hobgoblin%s and... %d fair%s.\" " % [
		goblins, "" if goblins == 1 else "s", hobgoblins, "" if hobgoblins == 1 else "s", fairies, "y" if fairies == 1 else "ies"]
	var say := ""
	if total > 0:
		say = "\"That comes to %d Leaves. You've earned every one of them.\" He presses them into your hand." % total
	elif total == 0:
		say = "\"That comes to nothing at all. Well, thank you for trying, I suppose.\""
	else:
		say = "\"That's %d Leaves you owe me, I'm afraid. The fairies' families will need them more than you.\" He holds out his hat." % -total
	if fairies == 0 and goblins + hobgoblins > 0:
		say += " \"And not a single fairy hurt. Bless you.\""
	return {"total": total, "text": count + say}


static func choose_event_option(run: RunState, opt: Dictionary) -> Dictionary:
	var waived := run._discount_event(opt)
	if waived != "":
		opt = opt.duplicate()
		opt.amber = int(opt.get("amber", 0)) / 2
		for k in ["hp", "max_hp", "lose_spells", "burden"]:
			opt.erase(k)
	run.amber -= opt.get("amber", 0)
	run.player.hp -= opt.get("hp", 0)
	if opt.has("max_hp"):
		run.player.max_hp -= opt.max_hp
		run.player.hp = minf(run.player.hp, run.player.max_hp)
	var price := ""
	if opt.get("lose_spells", 0) > 0:
		price = "Gone: %s. " % ", ".join(lose_random_spells(run, opt.lose_spells))
	if opt.get("burden", 0) > 0:
		price = "Tangled (1 more Essence each): %s. " % ", ".join(burden_random_spells(run, opt.burden))
	var res := _do_event_option(run, opt)
	res.text = price + String(res.text)
	if waived != "":
		res.text = waived + "\n\n" + String(res.text)
	return res


static func lose_random_spells(run: RunState, n: int) -> Array:
	var names := []
	for k in n:
		if run.spellbook.size() <= 1:
			break
		var gone: String = run.spellbook[run.rng.randi() % run.spellbook.size()]
		names.append(run.spell(gone).name)
		run.spellbook.erase(gone)
		run.loadout.erase(gone)
		run.seals.erase(gone)
		run.burdens.erase(gone)
	return names


static func burden_random_spells(run: RunState, n: int) -> Array:
	var names := []
	for k in n:
		var c := run.curse("burden")
		if c.is_empty():
			break
		names.append(run.spell(String(c.spell)).name)
	return names


static func _do_event_option(run: RunState, opt: Dictionary) -> Dictionary:
	var n: int = opt.get("n", 0)
	match opt.do:
		"heal":
			return {"text": "You heal %d." % run.player.heal(n)}
		"amber":
			run.amber += n
			return {"text": "+%d Leaves." % n}
		"max_hp":
			run.player.max_hp += n
			run.player.hp += n
			return {"text": "+%d max HP." % n}
		"upgrade":
			var names := []
			for i in n:
				var ids := run.upgradable()
				if ids.is_empty():
					break
				var id: String = ids[run.rng.randi() % ids.size()]
				var free := run.sealable(id)
				run.seal_spell(id, free[run.rng.randi() % free.size()])
				names.append(run.spell(id).name)
			return {"text": "A purple seal: %s needs one Essence less." % (", ".join(names) if not names.is_empty() else "nothing left to upgrade")}
		"bottle":
			var got := []
			for b in Bottles.random(run.rng, maxi(1, n)):
				if run.gain_bottle(b):
					got.append(Bottles.get_def(b).name)
			if got.is_empty():
				run.amber += opt.get("amber", 0)
				return {"text": "Your bottle slots are full. You keep your Leaves."}
			return {"text": "You take: %s." % ", ".join(got)}
		"spell":
			var pool := run.unlocked_spells.filter(func(sid): return not (sid in run.spellbook) and run.db.get_spell(sid).get("rarity", "") == opt.rarity and not run.db.get_spell(sid).get("starter", false))
			if pool.is_empty():
				run.amber += opt.get("amber", 0)
				return {"text": "There was nothing left to learn. You keep your Leaves."}
			var id: String = pool[run.rng.randi() % pool.size()]
			run.learn_spell(id)
			return {"text": "You learn %s." % run.db.get_spell(id).name, "spell": id}
		"artifact":
			var a := Artifacts.offer(run.unlocked_artifacts, run.artifacts, run.rng, 1, opt.get("pool", "normal"))
			if a.is_empty():
				return {"text": "It was empty."}
			run.gain_artifact(a[0].id)
			return {"text": "You gain %s: %s" % [a[0].name, a[0].desc]}
		"curse_amber":
			run.amber += n
			var c := Artifacts.offer(run.unlocked_artifacts, run.artifacts, run.rng, 1, "curse")
			if c.is_empty():
				return {"text": "+%d Leaves." % n}
			run.gain_artifact(c[0].id)
			return {"text": "+%d Leaves, and %s clings to you: %s" % [n, c[0].name, c[0].desc]}
		"gamble":
			if run.rng.randf() < 0.5:
				run.player.heal(run.player.max_hp)
				return {"text": "The mushrooms approve. You feel wonderful (healed to full)."}
			return {"text": "The mushrooms do not approve. Something jumps out!", "fight": true}
		"fight":
			return {"text": "It attacks!", "fight": true}
	return {"text": "You move on."}
