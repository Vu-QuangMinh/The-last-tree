class_name RunFusions
extends RefCounted
## Campfire spell fusing, Trinity formation, and wax-sealing helpers for RunState.

static var _fusion_names := {}
static var _fusion_default_names: Array = []
static var _fusion_default_loaded := false


static func can_fuse(run: RunState, id: String) -> bool:
	var s := run.spell(id)
	return not s.is_empty() and not s.get("power", false) and not s.get("fused", false) and not s.get("anti", false) and not s.get("no_fuse", false)


static func can_fuse_pair(run: RunState, id_a: String, id_b: String) -> bool:
	return can_fuse(run, id_a) and can_fuse(run, id_b) and id_a != id_b and run.spell(id_a).get("anti", false) == run.spell(id_b).get("anti", false)


static func fusable(run: RunState) -> Array:
	return run.spellbook.filter(func(id): return can_fuse(run, id))


static func fusion_name(id_a: String, id_b: String, name_a := "", name_b := "") -> String:
	if _fusion_names.is_empty():
		var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/fusion_names.json"))
		_fusion_names = data if data is Dictionary else {"_": ""}
	var ids := [id_a, id_b]
	ids.sort()
	return _fusion_names.get("|".join(ids), "%s %s" % [name_a, name_b])


static func default_fusion_name(id_a: String, id_b: String) -> String:
	if not _fusion_default_loaded:
		_fusion_default_loaded = true
		var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/HP_spell_new.json"))
		_fusion_default_names = data.get("fusion_default_names", []) if data is Dictionary else []
	if _fusion_default_names.is_empty():
		return "Elemental Fury"
	var ids := [id_a, id_b]
	ids.sort()
	return String(_fusion_default_names[absi(hash("|".join(ids))) % _fusion_default_names.size()])


static func fuse_preview(run: RunState, id_a: String, id_b: String, drop := -1) -> Dictionary:
	var a := run.spell(id_a)
	var b := run.spell(id_b)
	var order := ["common", "rare", "legendary"]
	var rarity: String = order[maxi(order.find(a.rarity), order.find(b.rarity))]
	var effects: Array = a.effects.duplicate(true) + b.effects.duplicate(true)
	if not (a.get("anti", false) and b.get("anti", false)):
		var key := [id_a, id_b]
		key.sort()
		effects = FuseRules.merge(effects, "|".join(key))
	var s := {
		"id": "fused_%d" % (run.fuse_count + 1), "name": default_fusion_name(id_a, id_b) if a.get("marble", false) else fusion_name(id_a, id_b, a.name, b.name),
		"pattern": "", "effects": effects, "rarity": rarity,
		"flavor": "Forged at a campfire from %s and %s." % [a.name, b.name],
		"fused": true, "fused_from": [a.name, b.name], "fused_ids": [id_a, id_b],
	}
	var cd := maxi(int(a.get("cooldown", 0)), int(b.get("cooldown", 0)))
	if cd > 0:
		s.cooldown = cd
	if a.get("anti", false) and b.get("anti", false):
		s.anti = true
		s.patterns = [String(a.pattern), String(b.pattern)]
		s.pattern = a.pattern + b.pattern
	else:
		var full_a: String = a.get("full_pattern", a.pattern)
		var full: String = full_a + String(b.get("full_pattern", b.pattern))
		var sl: Array = a.get("seals", []).duplicate()
		for i in b.get("seals", []):
			sl.append(i + full_a.length())
		if drop >= 0:
			var live := -1
			for i in full.length():
				if i in sl:
					continue
				live += 1
				if live == drop:
					full = full.substr(0, i) + full.substr(i + 1)
					sl = sl.map(func(k): return k - 1 if k > i else k)
					break
		var p := ""
		for i in full.length():
			if not (i in sl):
				p += full[i]
		s.pattern = p
		if not sl.is_empty():
			s.full_pattern = full
			s.seals = sl
	var durs: Array[int] = []
	for x in [a, b]:
		var d := int(x.get("durability", 1 if x.get("fleeting", false) else 0))
		if d > 0:
			durs.append(d)
	if not durs.is_empty():
		s.durability = durs.min()
	s.size = s.pattern.length()
	s.rarity_name = SpellDB.RARITY_NAMES[rarity]
	s.power = false
	s.starter = false
	s.upgraded = false
	s.kind = SpellDB.kind_of(effects)
	s.targeted = SpellDB._needs_target(effects)
	if a.get("marble", false) or b.get("marble", false):
		s.marble = true
		s.desc = "%s %s" % [String(a.get("desc", "")), String(b.get("desc", ""))]
		s.kind = String(a.get("kind", "utility")) if a.get("kind", "") != "utility" else String(b.get("kind", "utility"))
		s.targeted = bool(a.get("targeted", false)) or bool(b.get("targeted", false))
	return s


static func form_trinity(run: RunState) -> void:
	var at := -1
	for id in Fight.TRINITY_PARTS:
		var i := run.loadout.find(id)
		if i >= 0 and (at < 0 or i < at):
			at = i
		run.spellbook.erase(id)
		run.loadout.erase(id)
		run.upgraded.erase(id)
		run.seals.erase(id)
		run.burdens.erase(id)
	if not ("trinity" in run.spellbook):
		run.spellbook.append("trinity")
	if at >= 0 and not ("trinity" in run.loadout):
		run.loadout.insert(mini(at, run.loadout.size()), "trinity")


static func fuse_commit(run: RunState, new_spell: Dictionary, id_a: String, id_b: String) -> void:
	run.fuse_count += 1
	var was_active := id_a in run.loadout or id_b in run.loadout
	for id in [id_a, id_b]:
		run.spellbook.erase(id)
		run.loadout.erase(id)
		run.upgraded.erase(id)
		run.seals.erase(id)
		run.burdens.erase(id)
	var stored := new_spell.duplicate(true)
	if stored.has("full_pattern"):
		stored.pattern = stored.full_pattern
		stored.size = stored.pattern.length()
		run.seals[stored.id] = stored.seals.duplicate()
		stored.erase("full_pattern")
		stored.erase("seals")
	run.fused[new_spell.id] = stored
	run.spellbook.append(new_spell.id)
	if was_active and run.loadout.size() < run.active_slots():
		run.loadout.append(new_spell.id)


static func seal_spell(run: RunState, id: String, idx: int) -> void:
	if not (id in run.spellbook):
		return
	var full: String = run.spell(id).get("full_pattern", run.spell(id).pattern)
	var sl: Array = run.seals.get(id, [])
	if idx < 0 or idx >= full.length() or idx in sl or String(run.spell(id).pattern).length() <= RunState.MIN_WAX_COST:
		return
	sl.append(idx)
	sl.sort()
	run.seals[id] = sl


static func upgradable(run: RunState) -> Array:
	return run.spellbook.filter(func(id): return String(run.spell(id).pattern).length() > RunState.MIN_WAX_COST and not run.spell(id).has("patterns"))


static func sealable(run: RunState, id: String) -> Array:
	var s := run.spell(id)
	if String(s.pattern).length() <= RunState.MIN_WAX_COST:
		return []
	var full: String = s.get("full_pattern", s.pattern)
	var out := []
	for i in full.length():
		if not (i in s.get("seals", [])):
			out.append(i)
	return out
