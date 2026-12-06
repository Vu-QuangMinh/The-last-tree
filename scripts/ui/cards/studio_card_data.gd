class_name StudioCardData
extends RefCounted
## Runtime loader & dynamic resolver for SpellCardStudio card assets and 4-slot metadata
## compiled into data/studio_cards.json and assets/Puppet/Card/Studio/.

const DATA_PATH := "res://data/studio_cards.json"
const STUDIO_DIR := "res://assets/Puppet/Card/Studio/"
const FONT_BOLD_PATH := "res://assets/Global/Fonts/SFUFuturaBold.TTF"
const FONT_EXTRABOLD_PATH := "res://assets/Global/Fonts/SFUFuturaExtraBold.TTF"
const META_KEY := "_studio_card_json_cache"

static var _tex_cache: Dictionary = {}
static var _font_bold: Font
static var _font_extrabold: Font

static var _re_dmg: RegEx
static var _re_hits: RegEx
static var _re_sh: RegEx
static var _re_burn: RegEx
static var _re_dur: RegEx
static var _re_cd: RegEx
static var _re_rep: RegEx
static var _re_rep_add: RegEx


static func _cache() -> Dictionary:
	if not Engine.has_meta(META_KEY):
		Engine.set_meta(META_KEY, {"loaded": false, "data": {}})
	return Engine.get_meta(META_KEY) as Dictionary


static func ensure_loaded() -> void:
	var c: Dictionary = _cache()
	if bool(c["loaded"]):
		return
	c["loaded"] = true
	if not FileAccess.file_exists(DATA_PATH):
		c["data"] = {}
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if parsed is Dictionary:
		c["data"] = parsed
	else:
		c["data"] = {}


static func data() -> Dictionary:
	ensure_loaded()
	return _cache()["data"] as Dictionary


static func has_studio_data() -> bool:
	return not data().is_empty()


static func font_bold() -> Font:
	if _font_bold == null and ResourceLoader.exists(FONT_BOLD_PATH):
		_font_bold = load(FONT_BOLD_PATH) as Font
	return _font_bold


static func font_extrabold() -> Font:
	if _font_extrabold == null and ResourceLoader.exists(FONT_EXTRABOLD_PATH):
		_font_extrabold = load(FONT_EXTRABOLD_PATH) as Font
	return _font_extrabold


static func _load_tex(rel_path: String) -> Texture2D:
	if rel_path == "":
		return null
	if _tex_cache.has(rel_path):
		return _tex_cache[rel_path] as Texture2D
	var full: String = STUDIO_DIR + rel_path
	var tex: Texture2D = load(full) as Texture2D if ResourceLoader.exists(full) else null
	_tex_cache[rel_path] = tex
	return tex


static func frame_tex(family: String, sockets: int) -> Texture2D:
	var fam: String = family if family in ["wood", "iron", "brass"] else "wood"
	var sock: int = clampi(sockets, 1, 5)
	return _load_tex("frames/frame_%s_%d.png" % [fam, sock])


static func desc_bg_tex(category: String) -> Texture2D:
	var key: String = category.to_lower()
	if not (key in ["offensive", "defensive", "utility"]):
		key = "utility"
	return _load_tex("desc_bg/desc_bg_%s.png" % key)


static func art_tex(base_id: String) -> Texture2D:
	if base_id == "":
		return null
	return _load_tex("arts/%s.png" % base_id)


static func title_tex(base_id: String) -> Texture2D:
	if base_id == "":
		return null
	return _load_tex("titles/%s.png" % base_id)


static func icon_tex(fname: String) -> Texture2D:
	if fname == "":
		return null
	return _load_tex("icons/%s" % fname)


static func number_tex(ch: String) -> Texture2D:
	var fname: String = ""
	if ch.length() == 1 and ch >= "0" and ch <= "9":
		fname = ch + ".png"
	elif ch == "+":
		fname = "plus.png"
	elif ch == "-":
		fname = "minus.png"
	elif ch == "x" or ch == "X" or ch == "×":
		fname = "mul.png"
	return _load_tex("numbers/%s" % fname) if fname != "" else null


static func letter_tex(ch: String) -> Texture2D:
	var up: String = ch.to_upper()
	var fname: String = ""
	if up.length() == 1 and up >= "A" and up <= "Z":
		fname = up + ".png"
	elif ch == "'":
		fname = "apostrophe.png"
	elif ch == "!":
		fname = "exclamation.png"
	elif ch == "-":
		fname = "hyphen.png"
	return _load_tex("letters/%s" % fname) if fname != "" else null


static func orb_plain_tex(el: String) -> Texture2D:
	var map: Dictionary = {
		"F": "orbs/essence_fire_plain.png",
		"W": "orbs/essence_water_plain.png",
		"A": "orbs/essence_wind_plain.png",
		"?": "orbs/essence_any.png",
		"hidden": "orbs/essence_unknown.png",
	}
	var rel: String = String(map.get(el, "orbs/essence_any.png"))
	return _load_tex(rel)


static func base_id_of(raw_id: String, raw_name: String = "") -> String:
	var d: Dictionary = data()
	var cards: Dictionary = d.get("cards", {})
	var id: String = raw_id.strip_edges()
	while id.ends_with("+"):
		id = id.trim_suffix("+")
	if id != "" and cards.has(id):
		return id
	if raw_name != "":
		var clean_nm: String = raw_name.strip_edges()
		while clean_nm.ends_with("+"):
			clean_nm = clean_nm.trim_suffix("+")
		var by_name: String = MarbleCards.id_of(clean_nm)
		if by_name != "" and cards.has(by_name):
			return by_name
	return id


static func _ensure_regex() -> void:
	if _re_dmg != null:
		return
	_re_dmg = RegEx.create_from_string("(?:Deal )(\\d+)(?: damage)(?! for each)")
	_re_hits = RegEx.create_from_string("Deal (\\d+) damage(?:,? | )(\\d+) times?")
	_re_sh = RegEx.create_from_string("(?:Gain |damage and gain )(\\d+)(?: Shield)(?! for each)")
	_re_burn = RegEx.create_from_string("(?:Apply )(\\d+)(?: Burn)(?! for each)")
	_re_dur = RegEx.create_from_string("Durability (\\d+)(?:/\\d+)?")
	_re_cd = RegEx.create_from_string("Cooldown (\\d+)")
	_re_rep = RegEx.create_from_string("Repeatable (\\d+)")
	_re_rep_add = RegEx.create_from_string("\\+(\\d+) Repeatable")


static func _int_from_val(v: String) -> int:
	var clean: String = v.strip_edges().trim_prefix("+")
	if clean.is_valid_int():
		return int(clean)
	return -99999


static func _rect_from_arr(arr: Array, fallback: Rect2) -> Rect2:
	if arr.size() >= 4:
		return Rect2(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))
	return fallback


static func resolve(spell: Dictionary, dur_left: int = -1, dur_max: int = -1) -> Dictionary:
	var _data: Dictionary = data()
	_ensure_regex()
	var cards: Dictionary = _data.get("cards", {})
	var kind_icons: Dictionary = _data.get("kindIcons", {})
	var raw_id: String = String(spell.get("id", ""))
	var raw_name: String = String(spell.get("name", ""))
	var base_id: String = base_id_of(raw_id, raw_name)
	var is_fused: bool = bool(spell.get("fused", false)) or spell.has("parts")
	var is_anti: bool = bool(spell.get("anti", false))
	var has_rec: bool = cards.has(base_id) and not is_fused and not is_anti
	var rec: Dictionary = cards.get(base_id, {}) if has_rec else {}

	# Determine upgrade level (0, 1, 2)
	var upgrade_lv: int = clampi(int(spell.get("level", 0)), 0, 2)
	if upgrade_lv == 0 and bool(spell.get("upgraded", false)):
		var plus_cnt: int = 0
		var nm_scan: String = raw_name.strip_edges()
		while nm_scan.ends_with("+"):
			plus_cnt += 1
			nm_scan = nm_scan.trim_suffix("+")
		upgrade_lv = clampi(maxi(1, plus_cnt), 0, 2)

	# Determine rarity & frame family
	var rar_raw: String = String(spell.get("rarity", rec.get("rarity", "common"))).to_lower()
	var family: String = "wood"
	if rar_raw in ["legendary", "unique"]:
		family = "brass"
	elif rar_raw == "rare":
		family = "iron"

	# Determine category for description velvet background
	var category: String = String(rec.get("category", ""))
	if category == "":
		var skind: String = String(spell.get("kind", "utility"))
		if skind == "damage":
			category = "Offensive"
		elif skind == "defense":
			category = "Defensive"
		else:
			category = "Utility"

	# Pattern sockets & orb layout
	var full_pat: String = String(spell.get("full_pattern", spell.get("pattern", "")))
	var sockets: int = clampi(full_pat.length(), 1, 5)
	var shift_map: Dictionary = _data.get("frameShiftX", {})
	var shift_x: float = float(shift_map.get("%s_%d" % [family, sockets], 0.0))

	var orig_code: String = String(rec.get("code", ""))
	var sock_defaults: Dictionary = _data.get("socketDefaults", {})
	var def_arr: Array = sock_defaults.get(str(sockets), [375.0, 51.0, 68.0, 6.0])
	var orb_x: float = float(def_arr[0])
	var orb_y: float = float(def_arr[1])
	var orb_size: float = float(def_arr[2])
	var orb_gap: float = float(def_arr[3])
	if has_rec and full_pat.length() == orig_code.length() and rec.get("orbs", null) is Dictionary:
		var ocfg: Dictionary = rec["orbs"]
		orb_x = float(ocfg.get("x", orb_x))
		orb_y = float(ocfg.get("y", orb_y))
		orb_size = float(ocfg.get("size", orb_size))
		orb_gap = float(ocfg.get("gap", orb_gap))

	# Live text from game rules (includes combat modifiers, aim preview words_vs, curses, durability)
	var sp_copy: Dictionary = spell.duplicate()
	if dur_left >= 0:
		sp_copy["durability_left"] = dur_left
	if dur_max > 0:
		sp_copy["durability_max"] = dur_max
	var live_text: String = SpellText.card_text(sp_copy)

	# Resolve 4-slot stats + cleanEffect
	var raw_slots: Array = [{}, {}, {}, {}]
	var clean_text: String = live_text
	if has_rec:
		var lvs: Array = rec.get("levels", [])
		var lv_rec: Dictionary = lvs[clampi(upgrade_lv, 0, lvs.size() - 1)] if not lvs.is_empty() else {}
		var lv_slots: Array = lv_rec.get("slots", [])
		for i in mini(4, lv_slots.size()):
			if lv_slots[i] is Dictionary:
				raw_slots[i] = (lv_slots[i] as Dictionary).duplicate()
		clean_text = String(lv_rec.get("cleanEffect", ""))

		# Sync live combat numbers & curses onto slots
		var m_hits: RegExMatch = _re_hits.search(live_text)
		var m_dmg: RegExMatch = _re_dmg.search(live_text)
		var m_sh: RegExMatch = _re_sh.search(live_text)
		var m_burn: RegExMatch = _re_burn.search(live_text)
		var m_dur: RegExMatch = _re_dur.search(live_text)
		var m_cd: RegExMatch = _re_cd.search(live_text)
		var m_rep: RegExMatch = _re_rep.search(live_text)
		var m_rep_add: RegExMatch = _re_rep_add.search(live_text)

		for i in 4:
			var sl: Dictionary = raw_slots[i]
			if sl.is_empty():
				continue
			var knd: String = String(sl.get("kind", ""))
			var base_val: String = String(sl.get("value", ""))
			var new_val: String = base_val
			var mod_dir: int = 0
			match knd:
				"damage":
					if m_hits != null:
						var hd: int = int(m_hits.get_string(1))
						var hc: int = int(m_hits.get_string(2))
						new_val = "%dx%d" % [hd, hc]
						var b_parts: PackedStringArray = base_val.to_lower().split("x")
						var b_tot: int = int(b_parts[0]) * (int(b_parts[1]) if b_parts.size() > 1 else 1) if not b_parts.is_empty() and b_parts[0].is_valid_int() else hd * hc
						if hd * hc > b_tot:
							mod_dir = 1
						elif hd * hc < b_tot:
							mod_dir = -1
					elif m_dmg != null:
						var nv: int = int(m_dmg.get_string(1))
						new_val = str(nv)
						var bv: int = _int_from_val(base_val)
						if bv > -99990:
							mod_dir = 1 if nv > bv else (-1 if nv < bv else 0)
				"shield":
					if m_sh != null:
						var nv_s: int = int(m_sh.get_string(1))
						new_val = "+%d" % nv_s
						var bv_s: int = _int_from_val(base_val)
						if bv_s > -99990:
							mod_dir = 1 if nv_s > bv_s else (-1 if nv_s < bv_s else 0)
				"burn":
					if i == 0 and m_burn != null:
						var nv_b: int = int(m_burn.get_string(1))
						new_val = "+%d" % nv_b
						var bv_b: int = _int_from_val(base_val)
						if bv_b > -99990:
							mod_dir = 1 if nv_b > bv_b else (-1 if nv_b < bv_b else 0)
				"durability":
					if dur_left >= 0:
						new_val = str(dur_left)
						var bv_d: int = dur_max if dur_max > 0 else _int_from_val(base_val)
						if bv_d > 0 and dur_left < bv_d:
							mod_dir = -1
					elif m_dur != null:
						var nv_d: int = int(m_dur.get_string(1))
						new_val = str(nv_d)
						var bv_d2: int = _int_from_val(base_val)
						if bv_d2 > -99990:
							mod_dir = 1 if nv_d > bv_d2 else (-1 if nv_d < bv_d2 else 0)
				"cooldown":
					if m_cd != null:
						var nv_c: int = int(m_cd.get_string(1))
						new_val = str(nv_c)
						var bv_c: int = _int_from_val(base_val)
						if bv_c > -99990:
							mod_dir = -1 if nv_c > bv_c else (1 if nv_c < bv_c else 0)
				"repeatable":
					if m_rep != null and base_val != "INF":
						var nv_r: int = int(m_rep.get_string(1))
						if m_rep_add != null:
							nv_r += int(m_rep_add.get_string(1))
						new_val = str(nv_r)
						var bv_r: int = _int_from_val(base_val)
						if bv_r > -99990 and nv_r > bv_r:
							mod_dir = 1
			sl["value"] = new_val
			sl["mod"] = mod_dir
			raw_slots[i] = sl

		# Dynamic meta additions from curses/artifacts (e.g. Curse of Fragility adding Durability, Shopping List adding Repeatable)
		if (raw_slots[3] as Dictionary).is_empty():
			if dur_left >= 0:
				raw_slots[3] = {
					"kind": "durability",
					"icon": String(kind_icons.get("durability", "icon_durability.png")),
					"value": str(dur_left),
					"mod": -1 if (dur_max > 0 and dur_left < dur_max) else 0,
				}
			elif m_dur != null:
				raw_slots[3] = {
					"kind": "durability",
					"icon": String(kind_icons.get("durability", "icon_durability.png")),
					"value": m_dur.get_string(1),
					"mod": -1,
				}
			elif m_cd != null:
				raw_slots[3] = {
					"kind": "cooldown",
					"icon": String(kind_icons.get("cooldown", "icon_cooldown.png")),
					"value": m_cd.get_string(1),
					"mod": -1,
				}
			elif m_rep_add != null:
				raw_slots[3] = {
					"kind": "repeatable",
					"icon": String(kind_icons.get("repeatable", "repeatable.png")),
					"value": str(1 + int(m_rep_add.get_string(1))),
					"mod": 1,
				}

		# Dynamic growing text sync (Water Gun, Stream, Warm Up, Wave, Fire Storm, Focus Fire)
		if clean_text != "" and bool(spell.get("live_text", false)):
			if m_dmg != null and _re_dmg.search(clean_text) != null:
				clean_text = _re_dmg.sub(clean_text, "Deal %s damage" % m_dmg.get_string(1))
			if m_sh != null and _re_sh.search(clean_text) != null:
				var ms_clean: RegExMatch = _re_sh.search(clean_text)
				clean_text = _re_sh.sub(clean_text, "%s%s Shield" % [ms_clean.get_string(1), m_sh.get_string(1)])
			if m_burn != null and _re_burn.search(clean_text) != null:
				clean_text = _re_burn.sub(clean_text, "Apply %s Burn" % m_burn.get_string(1))
			if base_id == "focus_fire" and m_hits != null:
				var fh_n: int = int(m_hits.get_string(2))
				clean_text = clean_text.replace("1 time", "%d %s" % [fh_n, "time" if fh_n == 1 else "times"])

	# Compact active combat slots into slot1..slot3 positions, keep meta fixed at slot4 (matches renderer.js)
	var global_stats: Dictionary = (_data.get("global", {}) as Dictionary).get("stats", {})
	var placed_slots: Array[Dictionary] = []
	var combat_idx: int = 0
	for i in 3:
		var sl: Dictionary = raw_slots[i]
		if not sl.is_empty() and (String(sl.get("value", "")) != "" or String(sl.get("icon", "")) != ""):
			combat_idx += 1
			var scfg: Dictionary = global_stats.get("slot%d" % combat_idx, {})
			placed_slots.append({
				"slot": "slot%d" % combat_idx,
				"group": "combat",
				"kind": String(sl.get("kind", "")),
				"icon": String(sl.get("icon", "")),
				"value": String(sl.get("value", "")),
				"mod": int(sl.get("mod", 0)),
				"x": float(scfg.get("x", 202.0 + (combat_idx - 1) * 168.0)) + shift_x,
				"y": float(scfg.get("y", 727.0)),
				"iconSize": float(scfg.get("iconSize", 62.0)),
				"fontSize": float(scfg.get("fontSize", 52.0)),
				"gap": float(scfg.get("gap", 6.0)),
			})
	var meta_sl: Dictionary = raw_slots[3]
	if not meta_sl.is_empty() and (String(meta_sl.get("value", "")) != "" or String(meta_sl.get("icon", "")) != ""):
		var mcfg: Dictionary = global_stats.get("slot4", {})
		placed_slots.append({
			"slot": "slot4",
			"group": "meta",
			"kind": String(meta_sl.get("kind", "")),
			"icon": String(meta_sl.get("icon", "")),
			"value": String(meta_sl.get("value", "")),
			"mod": int(meta_sl.get("mod", 0)),
			"x": float(mcfg.get("x", 195.0)) + shift_x,
			"y": float(mcfg.get("y", 887.0)),
			"iconSize": float(mcfg.get("iconSize", 62.0)),
			"fontSize": float(mcfg.get("fontSize", 52.0)),
			"gap": float(mcfg.get("gap", 6.0)),
		})

	var has_dur: bool = dur_left >= 0 or String((raw_slots[3] as Dictionary).get("kind", "")) == "durability" or _re_dur.search(live_text) != null
	var has_chg: bool = String((raw_slots[2] as Dictionary).get("kind", "")) == "charge" or live_text.contains("Charge")

	var name_cfg: Dictionary = rec.get("nameLayout", {}) if has_rec else {}
	var g_name: Dictionary = (_data.get("global", {}) as Dictionary).get("name", {})
	var name_center: bool = bool(name_cfg.get("center", true))
	var name_x: float = (375.0 if name_center else float(name_cfg.get("x", 375.0))) + shift_x
	var name_y: float = float(name_cfg.get("y", g_name.get("y", 633.0)))

	# Title plate only matches if the card hasn't been renamed by FuseScreen
	var expected_name: String = String(rec.get("name", "")).strip_edges().to_upper()
	var stripped_raw: String = raw_name.strip_edges()
	while stripped_raw.ends_with("+"):
		stripped_raw = stripped_raw.trim_suffix("+")
	var use_title_plate: bool = has_rec and bool(rec.get("hasTitle", false)) and (stripped_raw.to_upper() == expected_name or expected_name == "")

	return {
		"base_id": base_id,
		"is_studio": has_rec,
		"is_fused": is_fused,
		"is_anti": is_anti,
		"has_art": has_rec and bool(rec.get("hasArt", false)),
		"use_title_plate": use_title_plate,
		"display_name": stripped_raw if stripped_raw != "" else raw_name,
		"upgrade_lv": upgrade_lv,
		"category": category,
		"rarity": rar_raw,
		"family": family,
		"sockets": sockets,
		"shift_x": shift_x,
		"art_win": _rect_from_arr(_data.get("artWin", []), Rect2(46, 47, 658, 563)),
		"desc_center": _rect_from_arr(_data.get("descCenter", []), Rect2(135, 686, 480, 244)),
		"tube_left": _rect_from_arr(_data.get("tubeLeft", []), Rect2(68, 688, 48, 242)),
		"tube_right": _rect_from_arr(_data.get("tubeRight", []), Rect2(634, 688, 48, 242)),
		"orbs": {"x": orb_x + shift_x, "y": orb_y, "size": orb_size, "gap": orb_gap},
		"name_pos": Vector2(name_x, name_y),
		"name_max_w": float(g_name.get("maxWidth", 590.0)),
		"name_fs": float(g_name.get("fontSize", 36.0)),
		"slots": placed_slots,
		"clean_text": clean_text,
		"live_text": live_text,
		"has_dur": has_dur,
		"has_chg": has_chg,
	}
