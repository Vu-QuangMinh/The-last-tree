class_name RunCurses
extends RefCounted
## Spell curse application, unfusing, and curse removal helpers for RunState.


static func curse(run: RunState, kind := "", el := "") -> Dictionary:
	var kinds: Array = RunState.CURSES.filter(func(kn): return _can_curse(run, kn)) if kind == "" else ([kind] if _can_curse(run, kind) else [])
	if kinds.is_empty():
		return {}
	var k: String = kinds[run.rng.randi() % kinds.size()]
	if "halo" in run.artifacts:
		var hpool := _active_pool(run).filter(func(x): return k != "burden" or String(run.spell(x).get("pattern", "")) != "")
		if hpool.is_empty():
			return {}
		var hk := k if not (k in ["separation", "binding", "void"]) else "fragility"
		var blocked := {"kind": hk, "spell": String(hpool[run.rng.randi() % hpool.size()]), "blocked": true}
		run.pending_curses.append(blocked)
		return blocked
	var res := {"kind": k}
	match k:
		"separation":
			var pool := run.spellbook.filter(func(x): return run.fused.has(x) and not _fused_parts(run, x).is_empty())
			var fid: String = pool[run.rng.randi() % pool.size()]
			res.fused = run.spell(fid)
			var parts := _unfuse(run, fid)
			for p in parts:
				_mark_curse(run, p, "separation")
			res.spell = parts[0]
			res.parts = parts
		"binding":
			var pool := run.spellbook.filter(func(x): return not (x in run.loadout) and not ("void" in run.curses.get(x, [])))
			var id: String = pool[run.rng.randi() % pool.size()]
			if run.loadout.size() >= run.active_slots():
				var out := run.loadout.filter(func(x): return not ("binding" in run.curses.get(x, [])))
				if not out.is_empty():
					run.loadout.erase(out[run.rng.randi() % out.size()])
			if run.loadout.size() < run.active_slots():
				run.loadout.append(id)
			_mark_curse(run, id, "binding")
			res.spell = id
		"void":
			var pool := run.loadout.filter(func(x): return not ("binding" in run.curses.get(x, [])))
			var id: String = pool[run.rng.randi() % pool.size()]
			run.loadout.erase(id)
			_mark_curse(run, id, "void")
			res.spell = id
		_:
			var pool := _active_pool(run)
			if k == "burden":
				pool = pool.filter(func(x): return String(run.spell(x).get("pattern", "")) != "")
			var id: String = pool[run.rng.randi() % pool.size()]
			if k == "burden":
				run.burdens[id] = String(run.burdens.get(id, "")) + (el if el != "" else Elements.random(run.rng))
			_mark_curse(run, id, k)
			res.spell = id
	run.pending_curses.append(res)
	return res


static func curse_spell(run: RunState, id: String, k: String) -> Dictionary:
	var res := {"kind": k, "spell": id}
	if "halo" in run.artifacts:
		res.blocked = true
	else:
		if k == "burden":
			run.burdens[id] = String(run.burdens.get(id, "")) + Elements.random(run.rng)
		_mark_curse(run, id, k)
	run.pending_curses.append(res)
	return res


static func _active_pool(run: RunState) -> Array:
	return run.loadout.duplicate() if not run.loadout.is_empty() else run.spellbook.duplicate()


static func _can_curse(run: RunState, k: String) -> bool:
	match k:
		"separation":
			return run.spellbook.any(func(x): return run.fused.has(x) and not _fused_parts(run, x).is_empty())
		"binding":
			return run.spellbook.any(func(x): return not (x in run.loadout) and not ("void" in run.curses.get(x, [])))
		"void":
			return run.loadout.size() > 1 and run.loadout.any(func(x): return not ("binding" in run.curses.get(x, [])))
		"burden":
			return _active_pool(run).any(func(x): return String(run.spell(x).get("pattern", "")) != "")
	return not _active_pool(run).is_empty()


static func _mark_curse(run: RunState, id: String, k: String) -> void:
	var cs: Array = run.curses.get(id, [])
	cs.append(k)
	run.curses[id] = cs


static func _fused_parts(run: RunState, fid: String) -> Array:
	var f: Dictionary = run.fused.get(fid, {})
	if f.has("fused_ids"):
		return f.fused_ids.filter(func(x): return not run.db.get_spell(String(x)).is_empty())
	var out := []
	for nm in f.get("fused_from", []):
		for sp in run.db.all_spells:
			if sp.name == nm:
				out.append(sp.id)
				break
	return out if out.size() == 2 else []


static func _unfuse(run: RunState, fid: String) -> Array:
	var parts := _fused_parts(run, fid)
	var was_active := fid in run.loadout
	var at := run.loadout.find(fid)
	run.spellbook.erase(fid)
	run.loadout.erase(fid)
	run.fused.erase(fid)
	run.seals.erase(fid)
	for p in parts:
		if not (p in run.spellbook):
			run.spellbook.append(p)
	if was_active:
		for p in parts:
			if run.loadout.size() < run.active_slots() and not (p in run.loadout):
				run.loadout.insert(clampi(at, 0, run.loadout.size()), p)
				at += 1
	return parts


static func remove_curse(run: RunState, id: String, kind := "") -> bool:
	var cs: Array = run.curses.get(id, [])
	if cs.is_empty():
		return false
	var k: String = kind if kind != "" and kind in cs else String(cs[0])
	cs.erase(k)
	if cs.is_empty():
		run.curses.erase(id)
	else:
		run.curses[id] = cs
	if k == "burden":
		var b := String(run.burdens.get(id, ""))
		if b.length() <= 1:
			run.burdens.erase(id)
		else:
			run.burdens[id] = b.substr(0, b.length() - 1)
	return true
