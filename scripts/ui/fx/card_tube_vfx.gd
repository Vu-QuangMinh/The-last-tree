class_name CardTubeVfx
extends Control
## Clipped procedural VFX container for the left & right glass tubes built into card_frame_v2.
## Supports all 18 VFX presets from VfxTestScreen (EnergyPillar, ProjectileVfx, ExplosionVfx,
## LightningVfx) with persistent role, category, and per-card assignment in data/card_tube_vfx.json.

const META_KEY := "_card_tube_vfx_state"

static var _catalog_cache: Array[Dictionary] = []


static func _st() -> Dictionary:
	if not Engine.has_meta(META_KEY):
		Engine.set_meta(META_KEY, {
			"config_file": "res://data/card_tube_vfx.json",
			"loaded": false,
			"path": "",
			"cfg": {},
			"revision": 0,
		})
	return Engine.get_meta(META_KEY) as Dictionary


static func get_config_path() -> String:
	return String(_st()["config_file"])


static func get_revision() -> int:
	return int(_st()["revision"])

var side: String = "left"
var card_zoom: float = 1.0
var fill_ratio: float = 1.0
var target_fill: float = 1.0

var _spell_id: String = ""
var _category: String = "Utility"
var _has_dur: bool = false
var _has_chg: bool = false
var _is_awake: bool = false
var _override_vfx_id: String = ""
var _active_vfx_id: String = ""
var _active_kind: String = ""
var _active_local_idx: int = -1
var _seen_rev: int = -1

var _cavity: ColorRect
var _clip: Control
var _vfx_node: Control
var _meniscus: ColorRect


static func all_presets() -> Array[Dictionary]:
	if not _catalog_cache.is_empty():
		return _catalog_cache
	var out: Array[Dictionary] = []
	for i in EnergyPillar.preset_count():
		var p: Dictionary = EnergyPillar.get_preset(i)
		out.append({
			"id": String(p.get("id", "")),
			"name": String(p.get("name", "")),
			"kind": "pillar",
			"local_idx": i,
			"primary": p.get("primary", Color.WHITE),
		})
	for i in ProjectileVfx.preset_count():
		var p: Dictionary = ProjectileVfx.get_preset(i)
		out.append({
			"id": String(p.get("id", "")),
			"name": String(p.get("name", "")),
			"kind": "projectile",
			"local_idx": i,
			"primary": p.get("primary", Color.WHITE),
		})
	for i in ExplosionVfx.preset_count():
		var p: Dictionary = ExplosionVfx.get_preset(i)
		out.append({
			"id": String(p.get("id", "")),
			"name": String(p.get("name", "")),
			"kind": "explosion",
			"local_idx": i,
			"primary": p.get("primary", Color.WHITE),
		})
	for i in LightningVfx.preset_count():
		var p: Dictionary = LightningVfx.get_preset(i)
		out.append({
			"id": String(p.get("id", "")),
			"name": String(p.get("name", "")),
			"kind": "lightning",
			"local_idx": i,
			"primary": p.get("primary", Color.WHITE),
		})
	_catalog_cache = out
	return _catalog_cache


static func preset_by_id(id: String) -> Dictionary:
	if id == "" or id == "none":
		return {}
	for entry in all_presets():
		if String(entry.get("id", "")) == id:
			return entry
	return {}


static func preset_label(id: String) -> String:
	if id == "" or id == "none":
		return "(None)"
	var rec: Dictionary = preset_by_id(id)
	if rec.is_empty():
		return id
	return String(rec.get("name", id))


static func _default_config() -> Dictionary:
	return {
		"roles": {
			"default_left": "",
			"default_right": "",
			"durability_left": "astral_rift",
			"charge_right": "gilded_void",
			"awake_right": "solar_flame_jet",
		},
		"categories": {
			"Offensive": {"left": "", "right": ""},
			"Defensive": {"left": "", "right": ""},
			"Utility": {"left": "", "right": ""},
		},
		"cards": {},
	}


static func _ensure_loaded() -> void:
	var st: Dictionary = _st()
	var cfg_file: String = String(st["config_file"])
	if bool(st["loaded"]) and String(st["path"]) == cfg_file:
		return
	st["loaded"] = true
	st["path"] = cfg_file
	var cfg: Dictionary = _default_config()
	st["cfg"] = cfg
	if not FileAccess.file_exists(cfg_file):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(cfg_file))
	if not (parsed is Dictionary):
		return
	var raw: Dictionary = parsed
	if raw.get("roles", null) is Dictionary:
		var r_in: Dictionary = raw["roles"]
		var r_out: Dictionary = cfg["roles"]
		for k in r_in:
			r_out[String(k)] = String(r_in[k])
	if raw.get("categories", null) is Dictionary:
		var c_in: Dictionary = raw["categories"]
		var c_out: Dictionary = cfg["categories"]
		for cat in c_in:
			if c_in[cat] is Dictionary:
				var cd: Dictionary = c_in[cat]
				c_out[String(cat)] = {
					"left": String(cd.get("left", "")),
					"right": String(cd.get("right", "")),
				}
	if raw.get("cards", null) is Dictionary:
		var cards_in: Dictionary = raw["cards"]
		var cards_out: Dictionary = {}
		for cid in cards_in:
			if cards_in[cid] is Dictionary:
				var cd2: Dictionary = cards_in[cid]
				var entry: Dictionary = {}
				if cd2.has("left"):
					entry["left"] = String(cd2["left"])
				if cd2.has("right"):
					entry["right"] = String(cd2["right"])
				if not entry.is_empty():
					cards_out[String(cid)] = entry
		cfg["cards"] = cards_out


static func reload() -> void:
	var st: Dictionary = _st()
	st["loaded"] = false
	_ensure_loaded()
	st["revision"] = int(st["revision"]) + 1


static func set_config_path(p_path: String) -> void:
	var st: Dictionary = _st()
	st["config_file"] = p_path
	st["loaded"] = false
	st["path"] = ""
	_ensure_loaded()
	st["revision"] = int(st["revision"]) + 1


static func get_config() -> Dictionary:
	_ensure_loaded()
	var cfg: Dictionary = _st()["cfg"]
	return cfg.duplicate(true)


static func _save() -> void:
	var st: Dictionary = _st()
	var target_path: String = String(st["config_file"])
	var gpath: String = ProjectSettings.globalize_path(target_path)
	var dir_path: String = gpath.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir_path):
		DirAccess.make_dir_recursive_absolute(dir_path)
	var f: FileAccess = FileAccess.open(target_path, FileAccess.WRITE)
	if f == null:
		return
	var cfg: Dictionary = st["cfg"]
	f.store_string(JSON.stringify(cfg, "\t") + "\n")
	f.close()
	st["revision"] = int(st["revision"]) + 1


static func set_role_vfx(role_key: String, vfx_id: String) -> void:
	_ensure_loaded()
	var cfg: Dictionary = _st()["cfg"]
	var roles: Dictionary = cfg["roles"]
	roles[role_key] = vfx_id
	_save()


static func set_category_vfx(cat: String, p_side: String, vfx_id: String) -> void:
	_ensure_loaded()
	var cfg: Dictionary = _st()["cfg"]
	var cats: Dictionary = cfg["categories"]
	if not cats.has(cat) or not (cats[cat] is Dictionary):
		cats[cat] = {"left": "", "right": ""}
	var entry: Dictionary = cats[cat]
	entry[p_side] = vfx_id
	_save()


static func set_card_vfx(spell_id: String, p_side: String, vfx_id: String) -> void:
	_ensure_loaded()
	if spell_id == "":
		return
	var cfg: Dictionary = _st()["cfg"]
	var cards: Dictionary = cfg["cards"]
	if vfx_id == "":
		if cards.has(spell_id) and cards[spell_id] is Dictionary:
			var ce: Dictionary = cards[spell_id]
			ce.erase(p_side)
			if ce.is_empty():
				cards.erase(spell_id)
		_save()
		return
	if not cards.has(spell_id) or not (cards[spell_id] is Dictionary):
		cards[spell_id] = {}
	var entry: Dictionary = cards[spell_id]
	entry[p_side] = vfx_id
	_save()


static func resolve_tube_vfx(
	spell_id: String,
	category: String,
	has_dur: bool,
	has_chg: bool,
	is_awake: bool,
	p_side: String
) -> String:
	_ensure_loaded()
	var cfg: Dictionary = _st()["cfg"]
	var cards: Dictionary = cfg.get("cards", {})
	if spell_id != "" and cards.has(spell_id) and cards[spell_id] is Dictionary:
		var ce: Dictionary = cards[spell_id]
		if ce.has(p_side):
			var cv: String = String(ce[p_side])
			return "" if cv == "none" else cv

	var cats: Dictionary = cfg.get("categories", {})
	if category != "" and cats.has(category) and cats[category] is Dictionary:
		var cat_entry: Dictionary = cats[category]
		var cat_v: String = String(cat_entry.get(p_side, ""))
		if cat_v == "none":
			return ""
		if cat_v != "":
			return cat_v

	var roles: Dictionary = cfg.get("roles", {})
	if p_side == "left":
		if has_dur:
			var dv: String = String(roles.get("durability_left", ""))
			if dv != "" and dv != "none":
				return dv
	else:
		if is_awake:
			var av: String = String(roles.get("awake_right", ""))
			if av != "" and av != "none":
				return av
		if has_chg:
			var chv: String = String(roles.get("charge_right", ""))
			if chv != "" and chv != "none":
				return chv

	var def_v: String = String(roles.get("default_" + p_side, ""))
	return "" if def_v == "none" else def_v


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

	_cavity = ColorRect.new()
	_cavity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cavity.color = Color(0.035, 0.03, 0.045, 0.88)
	_cavity.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_cavity)

	_clip = Control.new()
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.clip_contents = true
	add_child(_clip)

	_meniscus = ColorRect.new()
	_meniscus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meniscus.visible = false
	add_child(_meniscus)

	resized.connect(_layout_vfx)
	_sync_from_config(true)


func configure(
	p_spell_id: String,
	p_category: String,
	p_has_dur: bool,
	p_has_chg: bool,
	p_is_awake: bool,
	p_side: String,
	p_card_zoom: float = 1.0
) -> void:
	_spell_id = p_spell_id
	_category = p_category
	_has_dur = p_has_dur
	_has_chg = p_has_chg
	_is_awake = p_is_awake
	side = p_side
	card_zoom = p_card_zoom
	_override_vfx_id = ""
	if is_inside_tree():
		_sync_from_config(false)


func set_vfx_id(p_vfx_id: String) -> void:
	_override_vfx_id = p_vfx_id
	if is_inside_tree():
		_sync_from_config(true)


func set_fill(p_ratio: float, instant := false) -> void:
	target_fill = clampf(p_ratio, 0.0, 1.0)
	if instant or not is_inside_tree():
		fill_ratio = target_fill
		_layout_vfx()


func refresh_params() -> void:
	if not is_instance_valid(_vfx_node) or _active_local_idx < 0:
		return
	var params: Dictionary = _scaled_params(_active_kind, _active_local_idx)
	match _active_kind:
		"projectile":
			(_vfx_node as ProjectileVfx).apply_params(params)
		"explosion":
			(_vfx_node as ExplosionVfx).apply_params(params)
		"lightning":
			(_vfx_node as LightningVfx).apply_params(params)
		_:
			(_vfx_node as EnergyPillar).apply_params(params)


func _scaled_params(kind: String, local_idx: int) -> Dictionary:
	var params: Dictionary
	match kind:
		"projectile":
			params = ProjectileVfx.get_params(local_idx)
		"explosion":
			params = ExplosionVfx.get_params(local_idx)
		"lightning":
			params = LightningVfx.get_params(local_idx)
		_:
			params = EnergyPillar.get_params(local_idx)
	var cap: float = 18.0 if card_zoom <= 1.05 else 42.0
	if params.has("particle_count"):
		params["particle_count"] = minf(float(params["particle_count"]), cap)
	return params


func _sync_from_config(force: bool) -> void:
	_seen_rev = get_revision()
	var desired: String = _override_vfx_id if _override_vfx_id != "" else resolve_tube_vfx(
		_spell_id, _category, _has_dur, _has_chg, _is_awake, side
	)
	if not force and desired == _active_vfx_id:
		_layout_vfx()
		return
	_active_vfx_id = desired
	if is_instance_valid(_vfx_node):
		_vfx_node.queue_free()
		_vfx_node = null
	_active_kind = ""
	_active_local_idx = -1

	var rec: Dictionary = preset_by_id(desired)
	if rec.is_empty():
		_meniscus.visible = false
		return

	_active_kind = String(rec["kind"])
	_active_local_idx = int(rec["local_idx"])
	var pcol: Color = rec.get("primary", Color.WHITE)
	_meniscus.color = Color(pcol.lightened(0.45), 0.85)

	match _active_kind:
		"projectile":
			var node_p := ProjectileVfx.new(_active_local_idx)
			_vfx_node = node_p
		"explosion":
			var node_e := ExplosionVfx.new(_active_local_idx)
			_vfx_node = node_e
		"lightning":
			var node_l := LightningVfx.new(_active_local_idx)
			_vfx_node = node_l
		_:
			var node_ep := EnergyPillar.new(_active_local_idx)
			_vfx_node = node_ep

	_vfx_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.add_child(_vfx_node)
	refresh_params()
	_layout_vfx()


func _layout_vfx() -> void:
	if not is_instance_valid(_clip):
		return
	var w: float = size.x
	var h: float = size.y
	if w <= 1.0 or h <= 1.0:
		return
	var clamped: float = clampf(fill_ratio, 0.0, 1.0)
	var fill_h: float = h * clamped
	_clip.position = Vector2(0.0, h - fill_h)
	_clip.size = Vector2(w, fill_h)
	_clip.visible = fill_h > 0.5 and is_instance_valid(_vfx_node)

	var show_men: bool = is_instance_valid(_vfx_node) and clamped > 0.04 and clamped < 0.97
	_meniscus.visible = show_men
	if show_men:
		var mh: float = maxf(1.5, w * 0.14)
		_meniscus.position = Vector2(0.0, h - fill_h)
		_meniscus.size = Vector2(w, mh)

	if not is_instance_valid(_vfx_node):
		return
	var overhang_x: float = w * 0.65
	var full_w: float = w + overhang_x * 2.0
	if _active_kind == "projectile":
		# Horizontal jet rotated -90 deg so energy streams UPWARD inside the vertical glass tube
		var beam_len: float = maxf(fill_h * 1.15, h * 0.55)
		_vfx_node.rotation = -PI * 0.5
		_vfx_node.size = Vector2(beam_len, full_w)
		_vfx_node.position = Vector2(-overhang_x, fill_h + (beam_len - fill_h) * 0.12)
	else:
		var col_h: float = maxf(fill_h * 1.12, h * 0.45)
		_vfx_node.rotation = 0.0
		_vfx_node.size = Vector2(full_w, col_h)
		_vfx_node.position = Vector2(-overhang_x, -(col_h - fill_h) * 0.5)


func _process(d: float) -> void:
	if _seen_rev != get_revision():
		_sync_from_config(false)
	if absf(fill_ratio - target_fill) > 0.002:
		fill_ratio = lerpf(fill_ratio, target_fill, 1.0 - exp(-d * 10.0))
		if absf(fill_ratio - target_fill) <= 0.002:
			fill_ratio = target_fill
		_layout_vfx()
