class_name VfxTestScreen
extends Control
## VFX Test (Dev Mode): 3-column layout with scrollable VFX list on the left, live preview stage
## in the center, and dynamic per-VFX real-time parameter sliders on the right (auto-saved).

signal back

const BG_DARK := Color(0.04, 0.04, 0.07)
const BG_STAGE := Color(0.09, 0.07, 0.14)
const BG_LIGHT := Color(0.94, 0.94, 0.96)
const ACTIVE_ORANGE := Color(1.0, 0.55, 0.12)

const BASE_PILLAR_SIZE := Vector2(460.0, 650.0)
const BASE_PROJECTILE_SIZE := Vector2(760.0, 360.0)
const BASE_EXPLOSION_SIZE := Vector2(680.0, 560.0)
const BASE_LIGHTNING_SIZE := Vector2(580.0, 660.0)
const BASE_CRAFTED_SIZE := Vector2(660.0, 620.0)

var _entries: Array[Dictionary] = []
var _selected: int = 0
var _bg_mode: int = 0  # 0 = Dark, 1 = Stage, 2 = Light

var _note: Label
var _left_scroll: ScrollContainer
var _list_buttons: Array[Button] = []
var _bg_buttons: Array[Button] = []

var _stage_bg: ColorRect
var _floor_line: ColorRect
var _single_box: VBoxContainer
var _pillar_node: EnergyPillar
var _proj_node: ProjectileVfx
var _expl_node: ExplosionVfx
var _bolt_node: LightningVfx
var _crafted_node: CraftedVfx
var _perf_lbl: Label
var _perf_accum: float = 0.0
var _single_title: Label
var _single_desc: Label

var _param_target_lbl: Label
var _params_box: VBoxContainer
var _track_sb: StyleBoxFlat
var _fill_sb: StyleBoxFlat
var _fill_hi_sb: StyleBoxFlat
var _active_kind: String = ""
var _sliders: Dictionary = {}  # key -> HSlider
var _val_labels: Dictionary = {}  # key -> Label
var _active_params: Dictionary = {}
var _updating_sliders: bool = false
var _dirty: bool = false
var _save_timer: Timer

var _tube_preview_on: bool = false
var _tube_preview_btn: Button
var _tube_dock: PanelContainer
var _preview_card_opt: OptionButton
var _preview_card_holder: CenterContainer
var _preview_card: SpellCard
var _preview_awake: bool = false
var _preview_awake_btn: Button
var _preview_fill: float = 1.0
var _preview_fill_lbl: Label
var _preview_card_ids: Array[String] = []
var _tube_scope_opt: OptionButton
var _tube_scope_card_ids: Array[String] = []
var _tube_btns_box: VBoxContainer
var _tube_status_lbl: Label


func entry_count() -> int:
	return _entries.size()


func get_entry(idx: int) -> Dictionary:
	return _entries[clampi(idx, 0, _entries.size() - 1)]


func _build_entries() -> void:
	_entries.clear()
	for i in EnergyPillar.preset_count():
		_entries.append({
			"kind": "pillar",
			"category": "Pillars",
			"local_idx": i,
			"preset": EnergyPillar.get_preset(i),
			"base_size": BASE_PILLAR_SIZE,
		})
	for i in ProjectileVfx.preset_count():
		_entries.append({
			"kind": "projectile",
			"category": "Projectiles",
			"local_idx": i,
			"preset": ProjectileVfx.get_preset(i),
			"base_size": BASE_PROJECTILE_SIZE,
		})
	for i in ExplosionVfx.preset_count():
		_entries.append({
			"kind": "explosion",
			"category": "Explosions",
			"local_idx": i,
			"preset": ExplosionVfx.get_preset(i),
			"base_size": BASE_EXPLOSION_SIZE,
		})
	for i in LightningVfx.preset_count():
		_entries.append({
			"kind": "lightning",
			"category": "Lightning",
			"local_idx": i,
			"preset": LightningVfx.get_preset(i),
			"base_size": BASE_LIGHTNING_SIZE,
		})
	for i in CraftedVfx.preset_count():
		_entries.append({
			"kind": "crafted",
			"category": "AAA Pro (GPU + Tex)",
			"local_idx": i,
			"preset": CraftedVfx.get_preset(i),
			"base_size": BASE_CRAFTED_SIZE,
		})


func _specs_for_kind(kind: String) -> Array[Dictionary]:
	match kind:
		"projectile":
			return ProjectileVfx.PARAM_SPECS
		"explosion":
			return ExplosionVfx.PARAM_SPECS
		"lightning":
			return LightningVfx.PARAM_SPECS
		"crafted":
			return CraftedVfx.PARAM_SPECS
		_:
			return EnergyPillar.PARAM_SPECS


func _node_for_kind(kind: String) -> Control:
	match kind:
		"projectile":
			return _proj_node
		"explosion":
			return _expl_node
		"lightning":
			return _bolt_node
		"crafted":
			return _crafted_node
		_:
			return _pillar_node


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.get_theme()
	_build_entries()

	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = 0.15
	_save_timer.timeout.connect(_flush_save)
	add_child(_save_timer)

	var outer_bg := ColorRect.new()
	outer_bg.color = Color(0.07, 0.06, 0.05)
	outer_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(outer_bg)

	var root := VBoxContainer.new()
	root.position = Vector2(30, 20)
	root.size = Vector2(1860, 1040)
	root.add_theme_constant_override("separation", 12)
	add_child(root)

	_build_top_bar(root)
	_build_body(root)
	_select_vfx(0)
	_set_bg_mode(0)


func _exit_tree() -> void:
	_flush_save()


func _build_top_bar(root: VBoxContainer) -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	root.add_child(top)

	top.add_child(UiTheme.heading("VFX Test", 32, UiTheme.ACCENT))

	_note = UiTheme.label("", 17, UiTheme.MUTED)
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note.clip_text = true
	top.add_child(_note)

	var bg_lbl := UiTheme.label("BG:", 16, UiTheme.MUTED)
	top.add_child(bg_lbl)

	var bg_names: Array[String] = ["Dark", "Stage", "Light"]
	for i in bg_names.size():
		var idx: int = i
		var b := UiTheme.button(bg_names[i], func() -> void: _set_bg_mode(idx), 16)
		b.custom_minimum_size = Vector2(78, 42)
		b.focus_mode = Control.FOCUS_NONE
		top.add_child(b)
		_bg_buttons.append(b)

	var replay_btn := UiTheme.button("Replay", func() -> void: _replay_active(), 18)
	replay_btn.custom_minimum_size = Vector2(110, 42)
	replay_btn.focus_mode = Control.FOCUS_NONE
	top.add_child(replay_btn)

	_tube_preview_btn = UiTheme.button("Card Tubes", func() -> void: _toggle_tube_preview(not _tube_preview_on), 17)
	_tube_preview_btn.custom_minimum_size = Vector2(132, 42)
	_tube_preview_btn.focus_mode = Control.FOCUS_NONE
	top.add_child(_tube_preview_btn)

	var menu_btn := UiTheme.button("Main menu", func() -> void: _go_back(), 20)
	menu_btn.custom_minimum_size = Vector2(138, 42)
	menu_btn.focus_mode = Control.FOCUS_NONE
	top.add_child(menu_btn)


func _build_body(root: VBoxContainer) -> void:
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	root.add_child(body)

	_build_left_list(body)
	_build_center_stage(body)
	_build_right_params(body)


func _build_left_list(body: HBoxContainer) -> void:
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(300, 0)
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.11, 0.13, 0.95)
	sb.border_color = Color(0.26, 0.3, 0.34)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(14)
	left_panel.add_theme_stylebox_override("panel", sb)
	body.add_child(left_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	left_panel.add_child(col)

	var hdr := UiTheme.heading("VFX List (%d)" % _entries.size(), 22, Color(0.95, 0.9, 0.72))
	col.add_child(hdr)

	var hint := UiTheme.label("Click an item or Up/Down", 14, UiTheme.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(hint)

	_left_scroll = ScrollContainer.new()
	_left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_left_scroll)

	var list_box := VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 7)
	_left_scroll.add_child(list_box)

	var last_cat: String = ""
	for i in _entries.size():
		var idx: int = i
		var entry: Dictionary = _entries[i]
		var cat: String = String(entry.get("category", ""))
		if cat != last_cat:
			last_cat = cat
			var cat_lbl := UiTheme.label(cat.to_upper(), 13, UiTheme.ACCENT)
			cat_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			list_box.add_child(cat_lbl)

		var preset: Dictionary = entry.get("preset", {})
		var title: String = String(preset.get("name", "VFX %d" % (i + 1)))
		var pcol: Color = preset.get("primary", Color.WHITE)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(256, 52)
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "      %d. %s" % [i + 1, title]
		btn.add_theme_font_size_override("font_size", 17)
		btn.pressed.connect(func() -> void: _select_vfx(idx))

		var swatch := ColorRect.new()
		swatch.color = pcol
		swatch.position = Vector2(12, 14)
		swatch.size = Vector2(10, 24)
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(swatch)

		list_box.add_child(btn)
		_list_buttons.append(btn)


func _build_center_stage(body: HBoxContainer) -> void:
	var center_panel := PanelContainer.new()
	center_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_panel.clip_contents = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = BG_DARK
	sb.border_color = Color(0.28, 0.34, 0.4)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(0)
	center_panel.add_theme_stylebox_override("panel", sb)
	body.add_child(center_panel)

	var canvas := Control.new()
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	canvas.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	canvas.tooltip_text = "Click stage to replay VFX"
	canvas.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_replay_active())
	center_panel.add_child(canvas)

	_stage_bg = ColorRect.new()
	_stage_bg.color = BG_DARK
	_stage_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_stage_bg)

	_floor_line = ColorRect.new()
	_floor_line.color = Color(1.0, 1.0, 1.0, 0.08)
	_floor_line.anchor_left = 0.06
	_floor_line.anchor_right = 0.94
	_floor_line.anchor_top = 0.78
	_floor_line.anchor_bottom = 0.78
	_floor_line.offset_top = -1.0
	_floor_line.offset_bottom = 1.0
	_floor_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_floor_line)

	_single_box = VBoxContainer.new()
	_single_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_single_box.offset_left = 24.0
	_single_box.offset_right = -24.0
	_single_box.offset_top = 16.0
	_single_box.offset_bottom = -20.0
	_single_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_single_box.add_theme_constant_override("separation", 8)
	_single_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_single_box)

	var vfx_wrap := CenterContainer.new()
	vfx_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_single_box.add_child(vfx_wrap)

	_pillar_node = EnergyPillar.new(0)
	_pillar_node.custom_minimum_size = BASE_PILLAR_SIZE
	vfx_wrap.add_child(_pillar_node)

	_proj_node = ProjectileVfx.new(0)
	_proj_node.custom_minimum_size = BASE_PROJECTILE_SIZE
	_proj_node.visible = false
	_proj_node.process_mode = Node.PROCESS_MODE_DISABLED
	vfx_wrap.add_child(_proj_node)

	_expl_node = ExplosionVfx.new(0)
	_expl_node.custom_minimum_size = BASE_EXPLOSION_SIZE
	_expl_node.visible = false
	_expl_node.process_mode = Node.PROCESS_MODE_DISABLED
	vfx_wrap.add_child(_expl_node)

	_bolt_node = LightningVfx.new(0)
	_bolt_node.custom_minimum_size = BASE_LIGHTNING_SIZE
	_bolt_node.visible = false
	_bolt_node.process_mode = Node.PROCESS_MODE_DISABLED
	vfx_wrap.add_child(_bolt_node)

	_crafted_node = CraftedVfx.new(0)
	_crafted_node.custom_minimum_size = BASE_CRAFTED_SIZE
	_crafted_node.visible = false
	_crafted_node.process_mode = Node.PROCESS_MODE_DISABLED
	vfx_wrap.add_child(_crafted_node)

	var perf_badge := PanelContainer.new()
	perf_badge.position = Vector2(14.0, 12.0)
	perf_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.06, 0.07, 0.10, 0.78)
	psb.border_color = Color(0.28, 0.34, 0.42, 0.65)
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(6)
	psb.set_content_margin_all(6)
	psb.content_margin_left = 10.0
	psb.content_margin_right = 10.0
	perf_badge.add_theme_stylebox_override("panel", psb)
	_perf_lbl = UiTheme.label("FPS: -- | CPU: -- ms | Draws: --", 13, Color(0.76, 0.94, 0.82))
	_perf_lbl.remove_meta("hg")
	_perf_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	perf_badge.add_child(_perf_lbl)
	canvas.add_child(perf_badge)

	_single_title = UiTheme.heading("", 28, Color.WHITE)
	_single_title.remove_meta("hg")
	_single_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_single_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_single_box.add_child(_single_title)

	_single_desc = UiTheme.label("", 17, UiTheme.MUTED)
	_single_desc.remove_meta("hg")
	_single_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_single_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_single_desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_single_box.add_child(_single_desc)

	_build_tube_preview_dock(canvas)


func _build_right_params(body: HBoxContainer) -> void:
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(380, 0)
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.11, 0.13, 0.95)
	sb.border_color = Color(0.26, 0.3, 0.34)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(14)
	right_panel.add_theme_stylebox_override("panel", sb)
	body.add_child(right_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	right_panel.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)

	var hdr := UiTheme.heading("Parameters", 22, Color(0.95, 0.9, 0.72))
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hdr)

	var reset_btn := UiTheme.button("Reset", func() -> void: _reset_current_params(), 15)
	reset_btn.custom_minimum_size = Vector2(82, 34)
	reset_btn.focus_mode = Control.FOCUS_NONE
	head.add_child(reset_btn)

	_param_target_lbl = UiTheme.label("Changes apply & save automatically", 13, UiTheme.MUTED)
	_param_target_lbl.clip_text = true
	col.add_child(_param_target_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)

	_params_box = VBoxContainer.new()
	_params_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_params_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_params_box)

	_track_sb = StyleBoxFlat.new()
	_track_sb.bg_color = Color(0.2, 0.22, 0.27)
	_track_sb.set_corner_radius_all(4)
	_track_sb.content_margin_top = 4.0
	_track_sb.content_margin_bottom = 4.0

	_fill_sb = StyleBoxFlat.new()
	_fill_sb.bg_color = Color(0.9, 0.5, 0.14)
	_fill_sb.set_corner_radius_all(4)
	_fill_sb.content_margin_top = 4.0
	_fill_sb.content_margin_bottom = 4.0

	_fill_hi_sb = StyleBoxFlat.new()
	_fill_hi_sb.bg_color = ACTIVE_ORANGE
	_fill_hi_sb.set_corner_radius_all(4)
	_fill_hi_sb.content_margin_top = 4.0
	_fill_hi_sb.content_margin_bottom = 4.0

	_build_tube_assign_panel(col)


func _rebuild_sliders(specs: Array[Dictionary]) -> void:
	for child in _params_box.get_children():
		_params_box.remove_child(child)
		child.queue_free()
	_sliders.clear()
	_val_labels.clear()

	var last_group: String = ""
	for spec in specs:
		var grp: String = String(spec.get("group", ""))
		if grp != last_group:
			last_group = grp
			var g_lbl := UiTheme.label(grp.to_upper(), 13, UiTheme.ACCENT)
			_params_box.add_child(g_lbl)

		var key: String = String(spec["key"])
		var lbl_text: String = String(spec["label"])
		var is_int: bool = bool(spec.get("int", false))

		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		_params_box.add_child(row)

		var top_row := HBoxContainer.new()
		row.add_child(top_row)

		var name_lbl := UiTheme.label(lbl_text, 15, Color(0.88, 0.9, 0.94))
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_row.add_child(name_lbl)

		var val_lbl := UiTheme.label("0", 15, Color(1.0, 0.82, 0.5))
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		top_row.add_child(val_lbl)
		_val_labels[key] = val_lbl

		var sl := HSlider.new()
		sl.min_value = float(spec["min"])
		sl.max_value = float(spec["max"])
		sl.step = float(spec["step"])
		sl.focus_mode = Control.FOCUS_NONE
		sl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		sl.custom_minimum_size = Vector2(320, 22)
		sl.add_theme_stylebox_override("slider", _track_sb)
		sl.add_theme_stylebox_override("grabber_area", _fill_sb)
		sl.add_theme_stylebox_override("grabber_area_highlight", _fill_hi_sb)
		sl.value_changed.connect(func(v: float) -> void: _on_slider_changed(key, v, is_int))
		sl.drag_ended.connect(func(_changed: bool) -> void: _flush_save())
		row.add_child(sl)
		_sliders[key] = sl


func _select_vfx(idx: int) -> void:
	_flush_save()
	_selected = clampi(idx, 0, _entries.size() - 1)
	var entry: Dictionary = _entries[_selected]
	var kind: String = String(entry["kind"])
	var local_idx: int = int(entry["local_idx"])
	var preset: Dictionary = entry.get("preset", {})
	var title: String = String(preset.get("name", ""))
	var desc: String = String(preset.get("desc", ""))

	_single_title.text = title
	_single_desc.text = desc
	_note.text = "%s — %s" % [title, desc]
	if is_instance_valid(_param_target_lbl):
		_param_target_lbl.text = "%s — changes apply & save automatically" % title

	var all_nodes: Array[Control] = [_pillar_node, _proj_node, _expl_node, _bolt_node, _crafted_node]
	var active_node: Control = _node_for_kind(kind)
	for node in all_nodes:
		var is_active: bool = node == active_node
		node.visible = is_active
		node.process_mode = Node.PROCESS_MODE_INHERIT if is_active else Node.PROCESS_MODE_DISABLED

	match kind:
		"projectile":
			_proj_node.apply_preset(local_idx)
			_active_params = _proj_node.current_params()
		"explosion":
			_expl_node.apply_preset(local_idx)
			_active_params = _expl_node.current_params()
		"lightning":
			_bolt_node.apply_preset(local_idx)
			_active_params = _bolt_node.current_params()
		"crafted":
			_crafted_node.apply_preset(local_idx)
			_active_params = _crafted_node.current_params()
		_:
			_pillar_node.apply_preset(local_idx)
			_active_params = _pillar_node.current_params()

	if _active_kind != kind:
		_active_kind = kind
		_rebuild_sliders(_specs_for_kind(kind))

	_load_sliders()
	_apply_display_scale()
	_sync_preview_card_params()
	_paint_list()
	_sync_stage_colors()
	_ensure_selected_visible.call_deferred()


func _ensure_selected_visible() -> void:
	if is_instance_valid(_left_scroll) and _selected >= 0 and _selected < _list_buttons.size():
		_left_scroll.ensure_control_visible(_list_buttons[_selected])


func _load_sliders() -> void:
	_updating_sliders = true
	var specs: Array[Dictionary] = _specs_for_kind(_active_kind)
	for spec in specs:
		var key: String = String(spec["key"])
		var is_int: bool = bool(spec.get("int", false))
		var val: float = float(_active_params.get(key, spec["default"]))
		var sl: HSlider = _sliders[key]
		sl.value = val
		_update_val_label(key, val, is_int)
	_updating_sliders = false


func _on_slider_changed(key: String, val: float, is_int: bool) -> void:
	_update_val_label(key, val, is_int)
	if _updating_sliders:
		return
	_active_params[key] = val
	match _active_kind:
		"projectile":
			_proj_node.apply_params(_active_params)
		"explosion":
			_expl_node.apply_params(_active_params)
		"lightning":
			_bolt_node.apply_params(_active_params)
		"crafted":
			_crafted_node.apply_params(_active_params)
		_:
			_pillar_node.apply_params(_active_params)
	if key == "scale_factor":
		_apply_display_scale()
	_dirty = true
	if is_instance_valid(_save_timer):
		_save_timer.start()
	_sync_preview_card_params()


func _update_val_label(key: String, val: float, is_int: bool) -> void:
	var lbl: Label = _val_labels.get(key, null)
	if lbl != null:
		lbl.text = "%d" % roundi(val) if is_int else "%.2f" % val


func _apply_display_scale() -> void:
	var entry: Dictionary = _entries[_selected]
	var base_sz: Vector2 = entry.get("base_size", BASE_PILLAR_SIZE)
	var sc: float = clampf(float(_active_params.get("scale_factor", 1.0)), 0.4, 1.4)
	var active_node: Control = _node_for_kind(String(entry["kind"]))
	active_node.custom_minimum_size = base_sz * sc


func _reset_current_params() -> void:
	_dirty = false
	if is_instance_valid(_save_timer):
		_save_timer.stop()
	var entry: Dictionary = _entries[_selected]
	var kind: String = String(entry["kind"])
	var local_idx: int = int(entry["local_idx"])
	match kind:
		"projectile":
			_active_params = ProjectileVfx.reset_saved_params(local_idx)
			_proj_node.apply_params(_active_params)
		"explosion":
			_active_params = ExplosionVfx.reset_saved_params(local_idx)
			_expl_node.apply_params(_active_params)
		"lightning":
			_active_params = LightningVfx.reset_saved_params(local_idx)
			_bolt_node.apply_params(_active_params)
		"crafted":
			_active_params = CraftedVfx.reset_saved_params(local_idx)
			_crafted_node.apply_params(_active_params)
		_:
			_active_params = EnergyPillar.reset_saved_params(local_idx)
			_pillar_node.apply_params(_active_params)
	_load_sliders()
	_apply_display_scale()
	_sync_preview_card_params()


func _flush_save() -> void:
	if not _dirty or _entries.is_empty():
		return
	_dirty = false
	var entry: Dictionary = _entries[_selected]
	var kind: String = String(entry["kind"])
	var local_idx: int = int(entry["local_idx"])
	match kind:
		"projectile":
			ProjectileVfx.set_saved_params(local_idx, _active_params)
		"explosion":
			ExplosionVfx.set_saved_params(local_idx, _active_params)
		"lightning":
			LightningVfx.set_saved_params(local_idx, _active_params)
		"crafted":
			CraftedVfx.set_saved_params(local_idx, _active_params)
		_:
			EnergyPillar.set_saved_params(local_idx, _active_params)


func _replay_active() -> void:
	match _active_kind:
		"projectile":
			_proj_node.replay()
		"explosion":
			_expl_node.replay()
		"lightning":
			_bolt_node.replay()
		"crafted":
			_crafted_node.replay()
		_:
			_pillar_node.replay()


func _go_back() -> void:
	_flush_save()
	back.emit()


# ------------------------------------------------------------------ Card Glass Tube VFX Assignment

func _sorted_card_ids() -> Array[String]:
	var featured: Array[String] = ["elizes_hesitation", "steam_gun", "geyser", "spark", "elemental_core", "laser_beam", "ocean", "adams_awakening"]
	var out: Array[String] = []
	for fid in featured:
		if MarbleCards.has(fid):
			out.append(fid)
	var rest: Array[String] = []
	for cid in MarbleCards.C.keys():
		var s: String = String(cid)
		if not (s in out):
			rest.append(s)
	rest.sort()
	out.append_array(rest)
	return out


func _build_tube_preview_dock(parent: Control) -> void:
	_tube_dock = PanelContainer.new()
	_tube_dock.visible = false
	_tube_dock.anchor_left = 1.0
	_tube_dock.anchor_right = 1.0
	_tube_dock.anchor_top = 0.0
	_tube_dock.anchor_bottom = 1.0
	_tube_dock.offset_left = -384.0
	_tube_dock.offset_right = -14.0
	_tube_dock.offset_top = 14.0
	_tube_dock.offset_bottom = -14.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.08, 0.11, 0.94)
	sb.border_color = Color(0.45, 0.36, 0.22)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(12)
	_tube_dock.add_theme_stylebox_override("panel", sb)
	parent.add_child(_tube_dock)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	_tube_dock.add_child(col)

	var hdr := UiTheme.heading("Card Tube Preview", 20, Color(1.0, 0.86, 0.52))
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(hdr)

	_preview_card_ids = _sorted_card_ids()
	_preview_card_opt = OptionButton.new()
	_preview_card_opt.focus_mode = Control.FOCUS_NONE
	_preview_card_opt.custom_minimum_size = Vector2(0, 32)
	for cid in _preview_card_ids:
		var cinfo: Dictionary = MarbleCards.C.get(cid, {})
		var cname: String = String(cinfo.get("n", cid))
		var p0: Dictionary = (cinfo.get("L", [{}]) as Array)[0]
		var tags: Array[String] = []
		if p0.has("dur"):
			tags.append("Dur")
		if p0.has("at"):
			tags.append("Chg")
		var suffix: String = (" [%s]" % "/".join(tags)) if not tags.is_empty() else ""
		_preview_card_opt.add_item(cname + suffix)
	_preview_card_opt.item_selected.connect(func(_i: int) -> void: _rebuild_preview_card())
	col.add_child(_preview_card_opt)

	_preview_card_holder = CenterContainer.new()
	_preview_card_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_card_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_preview_card_holder)

	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 8)
	col.add_child(ctrl_row)

	_preview_awake_btn = UiTheme.button("Awake: OFF", func() -> void:
		_preview_awake = not _preview_awake
		_preview_awake_btn.text = "Awake: ON" if _preview_awake else "Awake: OFF"
		_style_pill_button(_preview_awake_btn, _preview_awake)
		if is_instance_valid(_preview_card):
			_preview_card.charges = 1 if _preview_awake else 0
			_preview_card.refresh(), 14)
	_preview_awake_btn.custom_minimum_size = Vector2(116, 32)
	_preview_awake_btn.focus_mode = Control.FOCUS_NONE
	ctrl_row.add_child(_preview_awake_btn)

	_preview_fill_lbl = UiTheme.label("Fill: 100%", 14, Color(0.9, 0.9, 0.85))
	_preview_fill_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_fill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ctrl_row.add_child(_preview_fill_lbl)

	var fill_sl := HSlider.new()
	fill_sl.min_value = 0.0
	fill_sl.max_value = 1.0
	fill_sl.step = 0.05
	fill_sl.value = 1.0
	fill_sl.focus_mode = Control.FOCUS_NONE
	fill_sl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	fill_sl.value_changed.connect(func(v: float) -> void:
		_preview_fill = v
		_preview_fill_lbl.text = "Fill: %d%%" % roundi(v * 100.0)
		if is_instance_valid(_preview_card):
			_preview_card.tube_fill_override = v
			_preview_card.refresh())
	col.add_child(fill_sl)


func _build_tube_assign_panel(parent_col: VBoxContainer) -> void:
	var sep := HSeparator.new()
	parent_col.add_child(sep)

	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.10, 0.09, 0.95)
	sb.border_color = Color(0.45, 0.34, 0.2)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	box.add_theme_stylebox_override("panel", sb)
	parent_col.add_child(box)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	box.add_child(v)

	var hdr := UiTheme.label("CARD GLASS TUBES (ASSIGN SELECTED VFX)", 13, Color(1.0, 0.82, 0.45))
	v.add_child(hdr)

	_tube_scope_opt = OptionButton.new()
	_tube_scope_opt.focus_mode = Control.FOCUS_NONE
	_tube_scope_opt.custom_minimum_size = Vector2(0, 30)
	_tube_scope_opt.add_item("Roles: Durability (L) / Charge & Awake (R)")
	_tube_scope_opt.add_item("Default: All Cards Fallback")
	_tube_scope_opt.add_item("Category: Offensive")
	_tube_scope_opt.add_item("Category: Defensive")
	_tube_scope_opt.add_item("Category: Utility")
	_tube_scope_card_ids = _sorted_card_ids()
	for cid in _tube_scope_card_ids:
		var cname: String = String((MarbleCards.C.get(cid, {}) as Dictionary).get("n", cid))
		_tube_scope_opt.add_item("Card: " + cname)
	_tube_scope_opt.item_selected.connect(func(_i: int) -> void: _refresh_tube_assign_ui())
	v.add_child(_tube_scope_opt)

	_tube_btns_box = VBoxContainer.new()
	_tube_btns_box.add_theme_constant_override("separation", 5)
	v.add_child(_tube_btns_box)

	_tube_status_lbl = UiTheme.label("", 12, Color(0.84, 0.86, 0.9))
	_tube_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_tube_status_lbl)

	_refresh_tube_assign_ui()


func _current_vfx_id() -> String:
	if _entries.is_empty():
		return ""
	var entry: Dictionary = _entries[clampi(_selected, 0, _entries.size() - 1)]
	var preset: Dictionary = entry.get("preset", {})
	return String(preset.get("id", ""))


func _toggle_tube_preview(on: bool) -> void:
	_tube_preview_on = on
	if is_instance_valid(_tube_preview_btn):
		_style_pill_button(_tube_preview_btn, on)
	if is_instance_valid(_tube_dock):
		_tube_dock.visible = on
	if is_instance_valid(_single_box):
		_single_box.offset_right = -402.0 if on else -24.0
	if on and not is_instance_valid(_preview_card):
		_rebuild_preview_card()


func _rebuild_preview_card() -> void:
	if not is_instance_valid(_preview_card_holder) or _preview_card_ids.is_empty():
		return
	for ch in _preview_card_holder.get_children():
		ch.queue_free()
	var idx: int = clampi(_preview_card_opt.selected, 0, _preview_card_ids.size() - 1)
	var cid: String = _preview_card_ids[idx]
	var sp: Dictionary = MarbleCards.as_spell(cid, 0)
	_preview_card = SpellCard.make(sp)
	_preview_card.is_zoom_copy = true
	_preview_card.no_lean = true
	_preview_card.zoom = 1.78
	_preview_card.tube_fill_override = _preview_fill
	_preview_card.charges = 1 if _preview_awake else 0
	_preview_card_holder.add_child(_preview_card)


func _sync_preview_card_params() -> void:
	if is_instance_valid(_preview_card):
		_preview_card.refresh_tube_vfx()


func _assign_tube_and_preview(apply_fn: Callable) -> void:
	apply_fn.call()
	_refresh_tube_assign_ui()
	if not _tube_preview_on:
		_toggle_tube_preview(true)
	if is_instance_valid(_preview_card):
		_preview_card.refresh_tube_vfx()


func _refresh_tube_assign_ui() -> void:
	if not is_instance_valid(_tube_btns_box) or not is_instance_valid(_tube_scope_opt):
		return
	for ch in _tube_btns_box.get_children():
		_tube_btns_box.remove_child(ch)
		ch.queue_free()

	var scope: int = _tube_scope_opt.selected
	var cfg: Dictionary = CardTubeVfx.get_config()
	var roles: Dictionary = cfg.get("roles", {})

	if scope == 0:
		var specs: Array = [
			["Durability (L)", "durability_left"],
			["Charge (R)", "charge_right"],
			["Awake (R)", "awake_right"],
		]
		var lines: Array[String] = []
		for item in specs:
			var lbl: String = String(item[0])
			var rkey: String = String(item[1])
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			var b_set := UiTheme.button("Set " + lbl, func() -> void:
				_assign_tube_and_preview(func() -> void: CardTubeVfx.set_role_vfx(rkey, _current_vfx_id())), 13)
			b_set.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_set.custom_minimum_size = Vector2(0, 28)
			b_set.focus_mode = Control.FOCUS_NONE
			row.add_child(b_set)
			var b_clr := UiTheme.button("Clear", func() -> void:
				_assign_tube_and_preview(func() -> void: CardTubeVfx.set_role_vfx(rkey, "")), 13)
			b_clr.custom_minimum_size = Vector2(62, 28)
			b_clr.focus_mode = Control.FOCUS_NONE
			row.add_child(b_clr)
			_tube_btns_box.add_child(row)
			lines.append("%s: %s" % [lbl, CardTubeVfx.preset_label(String(roles.get(rkey, "")))])
		_tube_status_lbl.text = "\n".join(lines)
		return

	var cur_l: String = ""
	var cur_r: String = ""
	var set_l: Callable
	var set_r: Callable
	if scope == 1:
		cur_l = String(roles.get("default_left", ""))
		cur_r = String(roles.get("default_right", ""))
		set_l = func(v: String) -> void: CardTubeVfx.set_role_vfx("default_left", v)
		set_r = func(v: String) -> void: CardTubeVfx.set_role_vfx("default_right", v)
	elif scope >= 2 and scope <= 4:
		var cat_name: String = ["Offensive", "Defensive", "Utility"][scope - 2]
		var cat_d: Dictionary = (cfg.get("categories", {}) as Dictionary).get(cat_name, {})
		cur_l = String(cat_d.get("left", ""))
		cur_r = String(cat_d.get("right", ""))
		set_l = func(v: String) -> void: CardTubeVfx.set_category_vfx(cat_name, "left", v)
		set_r = func(v: String) -> void: CardTubeVfx.set_category_vfx(cat_name, "right", v)
	else:
		var cidx: int = clampi(scope - 5, 0, _tube_scope_card_ids.size() - 1)
		var cid: String = _tube_scope_card_ids[cidx]
		var cd: Dictionary = (cfg.get("cards", {}) as Dictionary).get(cid, {})
		cur_l = String(cd.get("left", ""))
		cur_r = String(cd.get("right", ""))
		set_l = func(v: String) -> void: CardTubeVfx.set_card_vfx(cid, "left", v)
		set_r = func(v: String) -> void: CardTubeVfx.set_card_vfx(cid, "right", v)
		if is_instance_valid(_preview_card_opt):
			var p_idx: int = _preview_card_ids.find(cid)
			if p_idx >= 0 and _preview_card_opt.selected != p_idx:
				_preview_card_opt.selected = p_idx
				if _tube_preview_on:
					_rebuild_preview_card()

	for pair in [["Left Tube", set_l], ["Right Tube", set_r]]:
		var side_lbl: String = String(pair[0])
		var fn: Callable = pair[1]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var b_set := UiTheme.button("Set " + side_lbl, func() -> void:
			_assign_tube_and_preview(func() -> void: fn.call(_current_vfx_id())), 13)
		b_set.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_set.custom_minimum_size = Vector2(0, 28)
		b_set.focus_mode = Control.FOCUS_NONE
		row.add_child(b_set)
		var b_clr := UiTheme.button("Clear", func() -> void:
			_assign_tube_and_preview(func() -> void: fn.call("")), 13)
		b_clr.custom_minimum_size = Vector2(62, 28)
		b_clr.focus_mode = Control.FOCUS_NONE
		row.add_child(b_clr)
		_tube_btns_box.add_child(row)

	_tube_status_lbl.text = "Left: %s\nRight: %s" % [CardTubeVfx.preset_label(cur_l), CardTubeVfx.preset_label(cur_r)]


func _set_bg_mode(mode: int) -> void:
	_bg_mode = clampi(mode, 0, 2)
	_sync_stage_colors()
	for i in _bg_buttons.size():
		_style_pill_button(_bg_buttons[i], i == _bg_mode)


func _sync_stage_colors() -> void:
	var bg_col: Color = BG_DARK
	var text_col: Color = Color.WHITE
	var sub_col: Color = UiTheme.MUTED
	var line_col: Color = Color(1.0, 1.0, 1.0, 0.08)
	if _bg_mode == 1:
		bg_col = BG_STAGE
	elif _bg_mode == 2:
		bg_col = BG_LIGHT
		text_col = Color(0.14, 0.14, 0.18)
		sub_col = Color(0.35, 0.36, 0.42)
		line_col = Color(0.0, 0.0, 0.0, 0.10)

	_stage_bg.color = bg_col
	_floor_line.color = line_col
	_single_title.add_theme_color_override("font_color", text_col)
	_single_desc.add_theme_color_override("font_color", sub_col)


func _paint_list() -> void:
	for i in _list_buttons.size():
		var btn: Button = _list_buttons[i]
		var active: bool = i == _selected
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(8)
		sb.set_border_width_all(2)
		if active:
			sb.bg_color = Color(0.22, 0.17, 0.10)
			sb.border_color = ACTIVE_ORANGE
			for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				btn.add_theme_color_override(c, Color(1.0, 0.88, 0.65))
		else:
			sb.bg_color = Color(0.14, 0.15, 0.18)
			sb.border_color = Color(0.24, 0.27, 0.31)
			for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				btn.add_theme_color_override(c, Color(0.84, 0.86, 0.9))
		for st in ["normal", "hover", "pressed", "focus"]:
			btn.add_theme_stylebox_override(st, sb)


func _style_pill_button(btn: Button, active: bool) -> void:
	if active:
		var sb := StyleBoxFlat.new()
		sb.bg_color = ACTIVE_ORANGE
		sb.set_corner_radius_all(6)
		for st in ["normal", "hover", "pressed", "focus"]:
			btn.add_theme_stylebox_override(st, sb)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			btn.add_theme_color_override(c, Color(0.12, 0.07, 0.0))
	else:
		for st in ["normal", "hover", "pressed", "focus"]:
			btn.remove_theme_stylebox_override(st)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			btn.remove_theme_color_override(c)


func _process(delta: float) -> void:
	_perf_accum += delta
	if _perf_accum < 0.25 or not is_instance_valid(_perf_lbl):
		return
	_perf_accum = 0.0
	var fps: int = int(Engine.get_frames_per_second())
	var cpu_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var draws: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var mode_tag: String = "GPU+Tex" if _active_kind == "crafted" else "Shader+CPU"
	var rend: String = "Forward+ HDR" if RenderingServer.get_current_rendering_method() == "forward_plus" else "GL Compat"
	_perf_lbl.text = "FPS: %d  |  CPU: %.2f ms  |  Draws: %d  |  %s (%s)" % [fps, cpu_ms, draws, mode_tag, rend]


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var kev := ev as InputEventKey
		if kev.keycode == KEY_UP:
			_select_vfx(posmod(_selected - 1, _entries.size()))
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_DOWN:
			_select_vfx(posmod(_selected + 1, _entries.size()))
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_SPACE:
			_replay_active()
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_ESCAPE:
			_go_back()
			get_viewport().set_input_as_handled()
