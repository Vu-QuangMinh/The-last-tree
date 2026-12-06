class_name VfxTestScreen
extends Control
## VFX Test (Dev Mode): 3-column layout with VFX list on the left, live preview stage in the
## center, and real-time parameter sliders on the right (all edits apply and save automatically).

signal back

const BG_DARK := Color(0.04, 0.04, 0.07)
const BG_STAGE := Color(0.09, 0.07, 0.14)
const BG_LIGHT := Color(0.94, 0.94, 0.96)
const ACTIVE_ORANGE := Color(1.0, 0.55, 0.12)
const BASE_PILLAR_SIZE := Vector2(460.0, 650.0)

var _selected: int = 0
var _bg_mode: int = 0  # 0 = Dark, 1 = Stage, 2 = Light

var _note: Label
var _list_buttons: Array[Button] = []
var _bg_buttons: Array[Button] = []

var _stage_bg: ColorRect
var _floor_line: ColorRect
var _single_box: Control
var _single_pillar: EnergyPillar
var _single_title: Label
var _single_desc: Label

var _sliders: Dictionary = {}  # key -> HSlider
var _val_labels: Dictionary = {}  # key -> Label
var _active_params: Dictionary = {}
var _updating_sliders: bool = false
var _dirty: bool = false
var _save_timer: Timer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.get_theme()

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

	var hdr := UiTheme.heading("VFX List (%d)" % EnergyPillar.preset_count(), 22, Color(0.95, 0.9, 0.72))
	col.add_child(hdr)

	var hint := UiTheme.label("Click an item or Up/Down", 14, UiTheme.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(hint)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)

	var list_box := VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(list_box)

	for i in EnergyPillar.preset_count():
		var idx: int = i
		var preset: Dictionary = EnergyPillar.get_preset(i)
		var title: String = String(preset.get("name", "VFX %d" % (i + 1)))
		var pcol: Color = preset.get("primary", Color.WHITE)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(256, 56)
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "      %d. %s" % [i + 1, title]
		btn.add_theme_font_size_override("font_size", 18)
		btn.pressed.connect(func() -> void: _select_vfx(idx))

		var swatch := ColorRect.new()
		swatch.color = pcol
		swatch.position = Vector2(12, 16)
		swatch.size = Vector2(11, 24)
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
	_single_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_single_box.offset_left = -360.0
	_single_box.offset_right = 360.0
	_single_box.offset_top = -420.0
	_single_box.offset_bottom = 420.0
	_single_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_single_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_single_box)

	var pillar_wrap := CenterContainer.new()
	pillar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_single_box.add_child(pillar_wrap)

	_single_pillar = EnergyPillar.new(0)
	_single_pillar.custom_minimum_size = BASE_PILLAR_SIZE
	pillar_wrap.add_child(_single_pillar)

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

	var hint := UiTheme.label("Changes apply & save automatically", 13, UiTheme.MUTED)
	col.add_child(hint)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	scroll.add_child(box)

	var track_sb := StyleBoxFlat.new()
	track_sb.bg_color = Color(0.2, 0.22, 0.27)
	track_sb.set_corner_radius_all(4)
	track_sb.content_margin_top = 4.0
	track_sb.content_margin_bottom = 4.0

	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color(0.9, 0.5, 0.14)
	fill_sb.set_corner_radius_all(4)
	fill_sb.content_margin_top = 4.0
	fill_sb.content_margin_bottom = 4.0

	var fill_hi_sb := StyleBoxFlat.new()
	fill_hi_sb.bg_color = ACTIVE_ORANGE
	fill_hi_sb.set_corner_radius_all(4)
	fill_hi_sb.content_margin_top = 4.0
	fill_hi_sb.content_margin_bottom = 4.0

	var last_group: String = ""
	for spec in EnergyPillar.PARAM_SPECS:
		var grp: String = String(spec.get("group", ""))
		if grp != last_group:
			last_group = grp
			var g_lbl := UiTheme.label(grp.to_upper(), 13, UiTheme.ACCENT)
			box.add_child(g_lbl)

		var key: String = String(spec["key"])
		var lbl_text: String = String(spec["label"])
		var is_int: bool = bool(spec.get("int", false))

		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		box.add_child(row)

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
		sl.add_theme_stylebox_override("slider", track_sb)
		sl.add_theme_stylebox_override("grabber_area", fill_sb)
		sl.add_theme_stylebox_override("grabber_area_highlight", fill_hi_sb)
		sl.value_changed.connect(func(v: float) -> void: _on_slider_changed(key, v, is_int))
		sl.drag_ended.connect(func(_changed: bool) -> void: _flush_save())
		row.add_child(sl)
		_sliders[key] = sl


func _select_vfx(idx: int) -> void:
	_flush_save()
	_selected = clampi(idx, 0, EnergyPillar.preset_count() - 1)
	var preset: Dictionary = EnergyPillar.get_preset(_selected)
	var title: String = String(preset.get("name", ""))
	var desc: String = String(preset.get("desc", ""))
	_single_title.text = title
	_single_desc.text = desc
	_note.text = "%s — %s" % [title, desc]
	_single_pillar.apply_preset(_selected)
	_active_params = _single_pillar.current_params()
	_load_sliders()
	_apply_display_scale()
	_paint_list()
	_sync_stage_colors()


func _load_sliders() -> void:
	_updating_sliders = true
	for spec in EnergyPillar.PARAM_SPECS:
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
	_single_pillar.apply_params(_active_params)
	if key == "scale_factor":
		_apply_display_scale()
	_dirty = true
	if is_instance_valid(_save_timer):
		_save_timer.start()


func _update_val_label(key: String, val: float, is_int: bool) -> void:
	var lbl: Label = _val_labels.get(key, null)
	if lbl != null:
		lbl.text = "%d" % roundi(val) if is_int else "%.2f" % val


func _apply_display_scale() -> void:
	var sc: float = clampf(float(_active_params.get("scale_factor", 1.0)), 0.4, 1.4)
	_single_pillar.custom_minimum_size = BASE_PILLAR_SIZE * sc


func _reset_current_params() -> void:
	_dirty = false
	if is_instance_valid(_save_timer):
		_save_timer.stop()
	_active_params = EnergyPillar.reset_saved_params(_selected)
	_single_pillar.apply_params(_active_params)
	_load_sliders()
	_apply_display_scale()


func _flush_save() -> void:
	if not _dirty:
		return
	_dirty = false
	EnergyPillar.set_saved_params(_selected, _active_params)


func _replay_active() -> void:
	_single_pillar.replay()


func _go_back() -> void:
	_flush_save()
	back.emit()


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


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var kev := ev as InputEventKey
		if kev.keycode == KEY_UP:
			_select_vfx(posmod(_selected - 1, EnergyPillar.preset_count()))
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_DOWN:
			_select_vfx(posmod(_selected + 1, EnergyPillar.preset_count()))
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_SPACE:
			_replay_active()
			get_viewport().set_input_as_handled()
		elif kev.keycode == KEY_ESCAPE:
			_go_back()
			get_viewport().set_input_as_handled()
