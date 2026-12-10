class_name StudioCardData
extends RefCounted
## Runtime loader & dynamic resolver for SpellCardStudio card assets and 4-slot metadata
## compiled into data/studio_cards.json and assets/Puppet/Card/Studio/.

const DATA_PATH := "res://data/studio_cards.json"
const STUDIO_DIR := "res://assets/Puppet/Card/Studio/"
const FONT_BOLD_PATH := "res://assets/Global/Fonts/SFUFuturaBold.TTF"
const FONT_EXTRABOLD_PATH := "res://assets/Global/Fonts/SFUFuturaExtraBold.TTF"
const META_KEY := "_studio_card_json_cache"
## Enemy cards: a set of their own (muted look), synced by SpellCardStudio's "Bài quái".
const ENEMY_DATA_PATH := "res://data/enemy_cards_studio.json"
const ENEMY_DIR := "res://assets/Puppet/Card/Enemy/Studio/"
static var _enemy_cards: Variant = null


static func enemy_id(card_name: String) -> String:
	if _enemy_cards == null:
		_enemy_cards = {}
		if FileAccess.file_exists(ENEMY_DATA_PATH):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ENEMY_DATA_PATH))
			if parsed is Dictionary:
				_enemy_cards = (parsed as Dictionary).get("cards", {})
	var id: String = card_name.to_lower().replace(" ", "_")
	var rec: Dictionary = (_enemy_cards as Dictionary).get(id, {})
	return id if bool(rec.get("art", false)) else ""

## The picture's centre (x, y) and scale (z) on the 624x1000 card, as set in SpellCardStudio.
static func enemy_art_cfg(id: String) -> Vector3:
	var rec: Dictionary = (_enemy_cards as Dictionary).get(id, {}) if _enemy_cards != null else {}
	return Vector3(float(rec.get("x", 312.0)), float(rec.get("y", 400.0)), float(rec.get("scale", 1.1)))


static var _tex_cache: Dictionary = {}
static var _font_bold: Font
static var _font_extrabold: Font
static var _startup_unix: int = 0

static var _re_dmg: RegEx
static var _re_hits: RegEx
static var _re_sh: RegEx
static var _re_burn: RegEx
static var _re_dur: RegEx
static var _re_cd: RegEx
static var _re_rep: RegEx
static var _re_rep_add: RegEx
static var _re_studio_kw: RegEx
static var _re_studio_num: RegEx
static var _re_clean_kw: RegEx

const STUDIO_KW_COLORS := {
	"burn": "#ff9248",
	"ignited": "#ff9248",
	"shield": "#6bb4ff",
	"heal": "#5ce08a",
	"heals": "#5ce08a",
	"stun": "#f472b6",
	"stunned": "#f472b6",
	"vulnerable": "#fb7185",
	"expose": "#f472b6",
	"weaken": "#c084fc",
	"weakened": "#c084fc",
	"power": "#fbbf24",
	"might": "#fbbf24",
	"durability": "#fbbf24",
	"cooldown": "#93c5fd",
	"repeatable": "#fde047",
	"thorns": "#a3e635",
	"ephemeral": "#c4b5fd",
	"exhaust": "#fda4af",
	"infuse": "#67e8f9",
	"charge": "#fde047",
	"charges": "#fde047",
	"damage": "#fca5a5",
	"dodge": "#ffe680",
	"evasion": "#ffe680",
	"cleanse": "#99ffe6",
	"cure": "#99ffe6",
	"silence": "#d98cff",
	"silenced": "#d98cff",
	"repaint": "#ff738c",
	"trigger": "#b3e6ff",
	"execute": "#ff5959",
	"self-replace": "#f2d980",
	"extension": "#f2d980",
	"fire": "#ff7849",
	"water": "#6bb4ff",
	"air": "#5ce0b8",
	"wind": "#5ce0b8",
}


static func _cache() -> Dictionary:
	if not Engine.has_meta(META_KEY):
		Engine.set_meta(META_KEY, {"loaded": false, "data": {}})
	return Engine.get_meta(META_KEY) as Dictionary


static func ensure_loaded() -> void:
	if _startup_unix == 0:
		_startup_unix = int(Time.get_unix_time_from_system())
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


## Hot-reload studio_cards.json (and modified Studio PNGs directly from disk in Dev mode).
static func reload(reload_disk_pngs: bool = false) -> void:
	var c: Dictionary = _cache()
	c["loaded"] = false
	c["data"] = {}
	_enemy_cards = null
	ensure_loaded()
	if reload_disk_pngs and not OS.has_feature("standalone"):
		var base_dir: String = ProjectSettings.globalize_path(STUDIO_DIR)
		for sub in ["arts", "frames", "desc_bg", "titles", "orbs", "icons", "numbers", "letters"]:
			var d := DirAccess.open(base_dir.path_join(sub))
			if d == null:
				continue
			d.list_dir_begin()
			var fn: String = d.get_next()
			while fn != "":
				if not d.current_is_dir() and fn.ends_with(".png"):
					var rel: String = "%s/%s" % [sub, fn]
					var abs_p: String = base_dir.path_join(rel)
					var mt: int = FileAccess.get_modified_time(abs_p)
					if mt >= _startup_unix - 2:
						var im: Image = Image.load_from_file(abs_p)
						if im != null:
							im.generate_mipmaps()
							_tex_cache[rel] = ImageTexture.create_from_image(im)
				fn = d.get_next()
			d.list_dir_end()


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
	var full: String = rel_path if rel_path.begins_with("res://") else STUDIO_DIR + rel_path
	var tex: Texture2D = load(full) as Texture2D if ResourceLoader.exists(full) else null
	_tex_cache[rel_path] = tex
	return tex


static func frame_tex(family: String, sockets: int, enemy: bool = false) -> Texture2D:
	var fam: String = family if family in ["wood", "iron", "brass", "unique"] else "wood"
	if enemy and fam == "unique":  # (the enemy set has no purple frame)
		fam = "brass"
	var sock: int = clampi(sockets, 1, 5)
	return _load_tex((ENEMY_DIR if enemy else "") + "frames/frame_%s_%d.png" % [fam, sock])


static func _category_key(category: String) -> String:
	var key: String = category.to_lower()
	return key if key in ["offensive", "defensive", "utility"] else "utility"


static func desc_bg_tex(category: String, enemy: bool = false) -> Texture2D:
	return _load_tex((ENEMY_DIR if enemy else "") + "desc_bg/desc_bg_%s.png" % _category_key(category))


static func enemy_art_tex(id: String) -> Texture2D:
	return _load_tex(ENEMY_DIR + "arts/%s.png" % id)


static func enemy_bg_tex(category: String) -> Texture2D:
	return _load_tex(ENEMY_DIR + "bg/%s.png" % _category_key(category))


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
	_re_studio_num = RegEx.create_from_string("^([\\(\\[])?([+\\-×]?\\d+%?)([.,;:!?\\)\\]]*)$")
	_re_clean_kw = RegEx.create_from_string("^[^a-zA-Z0-9-]+|[^a-zA-Z0-9-]+$")
	var kw_keys: Array = STUDIO_KW_COLORS.keys()
	kw_keys.sort_custom(func(a: Variant, b: Variant) -> bool: return String(a).length() > String(b).length())
	var escaped_keys: PackedStringArray = PackedStringArray()
	for k in kw_keys:
		escaped_keys.append(String(k).replace("-", "\\-"))
	_re_studio_kw = RegEx.create_from_string("(?i)\\b(" + "|".join(escaped_keys) + ")\\b")


static func _bb_escape(s: String) -> String:
	return s.replace("[", "[lb]")


static func _clean_kw(w: String) -> String:
	_ensure_regex()
	return _re_clean_kw.sub(w, "", true).to_lower()


## Colorize rules text matching SpellCardStudio's renderer.js (KEYWORD_COLORS + tintNumbersLikeOld).
static func format_rules_bbcode(raw_text: String, uppercase: bool = true, only_text: bool = true) -> String:
	var trimmed: String = raw_text.strip_edges()
	if trimmed == "":
		return ""
	_ensure_regex()
	var src: String = trimmed.to_upper() if uppercase else trimmed
	var lines_in: PackedStringArray = src.split("\n")
	var lines_out: PackedStringArray = PackedStringArray()
	for raw_ln in lines_in:
		var words: PackedStringArray = raw_ln.strip_edges().split(" ", false)
		var out_words: PackedStringArray = PackedStringArray()
		for idx in words.size():
			var w: String = words[idx]
			if only_text:
				var nm: RegExMatch = _re_studio_num.search(w)
				if nm != null:
					var next_col: String = ""
					if idx + 1 < words.size():
						next_col = String(STUDIO_KW_COLORS.get(_clean_kw(words[idx + 1]), ""))
					var prev_col: String = ""
					if idx > 0:
						prev_col = String(STUDIO_KW_COLORS.get(_clean_kw(words[idx - 1]), ""))
					var num_col: String = next_col if next_col != "" else (prev_col if prev_col != "" else "#FFE066")
					var pre: String = nm.get_string(1)
					var core: String = nm.get_string(2)
					var suf: String = nm.get_string(3)
					out_words.append(_bb_escape(pre) + "[color=%s][b]%s[/b][/color]" % [num_col, _bb_escape(core)] + _bb_escape(suf))
					continue
			var matches: Array[RegExMatch] = _re_studio_kw.search_all(w)
			if matches.is_empty():
				out_words.append(_bb_escape(w))
			else:
				var built: String = ""
				var cursor: int = 0
				for m in matches:
					if m.get_start() > cursor:
						built += _bb_escape(w.substr(cursor, m.get_start() - cursor))
					var hit: String = m.get_string()
					var col: String = String(STUDIO_KW_COLORS.get(hit.to_lower(), ""))
					if col != "":
						built += "[color=%s][b]%s[/b][/color]" % [col, _bb_escape(hit)]
					else:
						built += _bb_escape(hit)
					cursor = m.get_end()
				if cursor < w.length():
					built += _bb_escape(w.substr(cursor))
				out_words.append(built)
		lines_out.append(" ".join(out_words))
	return "\n".join(lines_out)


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
	if rar_raw == "legendary":
		family = "brass"
	elif rar_raw == "unique":
		family = "unique"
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

	# Pattern sockets & per-frame windows + orb layout
	var full_pat: String = String(spell.get("full_pattern", spell.get("pattern", "")))
	var sockets: int = clampi(full_pat.length(), 1, 5)
	var f_key: String = "%s_%d" % [family, sockets]
	var canvas_arr: Array = _data.get("canvas", [624.0, 1000.0])
	var canvas_w: float = float(canvas_arr[0]) if canvas_arr.size() >= 1 else 624.0
	var center_x: float = canvas_w * 0.5
	var shift_map: Dictionary = _data.get("frameShiftX", {})
	var fw_map: Dictionary = _data.get("frameWindows", {})
	var fw_rec: Dictionary = fw_map.get(f_key, {}) if fw_map.has(f_key) and fw_map[f_key] is Dictionary else {}
	var shift_x: float = float(fw_rec.get("shiftX", shift_map.get(f_key, 0.0)))
	var art_win_rect: Rect2 = _rect_from_arr(fw_rec.get("artWin", _data.get("artWin", [])), Rect2(22.0, 24.0, 580.0, 689.0))
	var desc_win_rect: Rect2 = _rect_from_arr(fw_rec.get("descWin", _data.get("descCenter", [])), Rect2(27.0, 780.0, 570.0, 194.0))

	var orig_code: String = String(rec.get("code", ""))
	var sock_defaults: Dictionary = _data.get("socketDefaults", {})
	var def_arr: Array = sock_defaults.get(str(sockets), [center_x, 89.0, 92.0, 5.0])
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
	var g_root: Dictionary = _data.get("global", {})
	var g_frames: Dictionary = g_root.get("frames", {})
	var auto_tubes: bool = bool(g_frames.get("autoTubes", false))
	var tube_ov: String = String(g_frames.get("tubeModeOverride", "auto"))
	var show_tubes: bool = auto_tubes or not (tube_ov in ["auto", "none", ""])

	var global_stats: Dictionary = g_root.get("stats", {})
	var icon_theme: String = String(global_stats.get("iconTheme", "only_text"))
	var only_text: bool = (icon_theme == "only_text")
	var slot_ov_map: Dictionary = rec.get("slotOverrides", {}) if has_rec and rec.get("slotOverrides", null) is Dictionary else {}
	var placed_slots: Array[Dictionary] = []
	var combat_idx: int = 0
	for i in 3:
		var sl: Dictionary = raw_slots[i]
		if not sl.is_empty() and (String(sl.get("value", "")) != "" or String(sl.get("icon", "")) != ""):
			combat_idx += 1
			var slot_k: String = "slot%d" % combat_idx
			var scfg: Dictionary = (global_stats.get(slot_k, {}) as Dictionary).duplicate()
			if slot_ov_map.has(slot_k) and slot_ov_map[slot_k] is Dictionary:
				scfg.merge(slot_ov_map[slot_k] as Dictionary, true)
			placed_slots.append({
				"slot": slot_k,
				"group": "combat",
				"kind": String(sl.get("kind", "")),
				"icon": String(sl.get("icon", "")),
				"value": String(sl.get("value", "")),
				"mod": int(sl.get("mod", 0)),
				"x": float(scfg.get("x", 56.0 + (combat_idx - 1) * 134.0)) + shift_x,
				"y": float(scfg.get("y", 925.0)),
				"iconSize": float(scfg.get("iconSize", 54.0)),
				"fontSize": float(scfg.get("fontSize", 44.0)),
				"gap": float(scfg.get("gap", 6.0)),
			})
	var meta_sl: Dictionary = raw_slots[3]
	if not meta_sl.is_empty() and (String(meta_sl.get("value", "")) != "" or String(meta_sl.get("icon", "")) != ""):
		var mcfg: Dictionary = (global_stats.get("slot4", {}) as Dictionary).duplicate()
		if slot_ov_map.has("slot4") and slot_ov_map["slot4"] is Dictionary:
			mcfg.merge(slot_ov_map["slot4"] as Dictionary, true)
		placed_slots.append({
			"slot": "slot4",
			"group": "meta",
			"kind": String(meta_sl.get("kind", "")),
			"icon": String(meta_sl.get("icon", "")),
			"value": String(meta_sl.get("value", "")),
			"mod": int(meta_sl.get("mod", 0)),
			"x": float(mcfg.get("x", 472.0)) + shift_x,
			"y": float(mcfg.get("y", 904.0)),
			"iconSize": float(mcfg.get("iconSize", 54.0)),
			"fontSize": float(mcfg.get("fontSize", 44.0)),
			"gap": float(mcfg.get("gap", 6.0)),
		})

	var has_dur: bool = dur_left >= 0 or String((raw_slots[3] as Dictionary).get("kind", "")) == "durability" or _re_dur.search(live_text) != null
	var has_chg: bool = String((raw_slots[2] as Dictionary).get("kind", "")) == "charge" or live_text.contains("Charge")

	var name_cfg: Dictionary = rec.get("nameLayout", {}) if has_rec else {}
	var g_name: Dictionary = g_root.get("name", {})
	var name_center: bool = bool(name_cfg.get("center", g_name.get("center", true)))
	var name_x: float = (center_x if name_center else float(name_cfg.get("x", g_name.get("x", center_x)))) + shift_x
	var name_y: float = float(name_cfg.get("y", g_name.get("y", 745.0)))
	var name_fs: float = float(name_cfg.get("fontSize", g_name.get("fontSize", 32.0)))
	var name_min_fs: float = float(name_cfg.get("minFontSize", g_name.get("minFontSize", 18.0)))
	var name_max_w: float = float(name_cfg.get("maxWidth", g_name.get("maxWidth", 516.0)))

	var g_desc: Dictionary = g_root.get("description", {})
	var desc_fs: float = float(g_desc.get("fontSize", 36.0))
	var desc_min_fs: float = float(g_desc.get("minFontSize", 15.0))
	var desc_uppercase: bool = bool(g_desc.get("uppercase", true))
	var desc_box: Rect2
	if has_rec and rec.get("descLayout", null) is Dictionary:
		var dl: Dictionary = rec["descLayout"]
		var dx_c: float = float(dl.get("x", center_x)) + shift_x
		var dy_c: float = float(dl.get("y", desc_win_rect.position.y + desc_win_rect.size.y * 0.5))
		var dw_b: float = float(dl.get("width", minf(desc_win_rect.size.x - 44.0, 520.0)))
		var dh_b: float = float(dl.get("height", maxf(120.0, desc_win_rect.size.y - 24.0)))
		desc_box = Rect2(dx_c - dw_b * 0.5, dy_c - dh_b * 0.5, dw_b, dh_b)
		desc_fs = float(dl.get("fontSize", desc_fs))
		desc_min_fs = float(dl.get("minFontSize", desc_min_fs))
		desc_uppercase = bool(dl.get("uppercase", desc_uppercase))
	else:
		var dw_f: float = minf(desc_win_rect.size.x - 44.0, 520.0)
		var dh_f: float = maxf(120.0, desc_win_rect.size.y - 24.0)
		var dx_f: float = center_x + shift_x
		var dy_f: float = desc_win_rect.position.y + desc_win_rect.size.y * 0.5
		desc_box = Rect2(dx_f - dw_f * 0.5, dy_f - dh_f * 0.5, dw_f, dh_f)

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
		"enemy_id": enemy_id(raw_name) if is_anti else "",
		"has_art": has_rec and bool(rec.get("hasArt", false)),
		"use_title_plate": use_title_plate,
		"display_name": stripped_raw if stripped_raw != "" else raw_name,
		"upgrade_lv": upgrade_lv,
		"category": category,
		"rarity": rar_raw,
		"family": family,
		"sockets": sockets,
		"shift_x": shift_x,
		"art_win": art_win_rect,
		"desc_center": desc_win_rect,
		"tube_left": _rect_from_arr(_data.get("tubeLeft", []), Rect2(54, 780, 44, 190)),
		"tube_right": _rect_from_arr(_data.get("tubeRight", []), Rect2(526, 780, 44, 190)),
		"orbs": {"x": orb_x + shift_x, "y": orb_y, "size": orb_size, "gap": orb_gap},
		"name_pos": Vector2(name_x, name_y),
		"name_max_w": name_max_w,
		"name_fs": name_fs,
		"name_min_fs": name_min_fs,
		"slots": placed_slots,
		"only_text": only_text,
		"show_tubes": show_tubes,
		"desc_box": desc_box,
		"desc_fs": desc_fs,
		"desc_min_fs": desc_min_fs,
		"desc_uppercase": desc_uppercase,
		"clean_text": clean_text,
		"live_text": live_text,
		"has_dur": has_dur,
		"has_chg": has_chg,
	}
