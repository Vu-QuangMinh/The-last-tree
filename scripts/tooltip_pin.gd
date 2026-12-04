class_name TooltipPin
extends RefCounted
## Right-click tooltip pinning helper (extracted from main.gd).

var m: Main
var _pinned: CanvasLayer
var _pinned_owner: Control
var _pinned_text := ""


func _init(p_main: Main) -> void:
	m = p_main


func handle_input(ev: InputEvent) -> bool:
	if not (ev is InputEventMouseButton) or not ev.pressed:
		return false
	if is_instance_valid(_pinned):
		_pinned.queue_free()
		_pinned = null
		if is_instance_valid(_pinned_owner):
			_pinned_owner.remove_meta("tip_pinned")
			_pinned_owner.tooltip_text = "" if _pinned_owner is KeywordText else _pinned_text
		_pinned_owner = null
		if ev.button_index == MOUSE_BUTTON_RIGHT:
			return true
	if ev.button_index != MOUSE_BUTTON_RIGHT or _right_click_busy():
		return false
	var c := m.get_viewport().gui_get_hovered_control()
	while c != null and c.tooltip_text == "":
		c = c.get_parent() as Control
	if c == null:
		return false
	var content = c.call("_make_custom_tooltip", c.tooltip_text) if c.has_method("_make_custom_tooltip") else null
	if not (content is Control):
		content = Keywords.make_tooltip(Keywords.colorize(c.tooltip_text))
	_pin_tooltip(content)
	_pinned_owner = c
	_pinned_text = c.tooltip_text
	c.tooltip_text = ""
	c.set_meta("tip_pinned", true)
	var mp := m.get_viewport().get_mouse_position()
	m.get_viewport().warp_mouse(mp + Vector2(1, 0))
	m.get_viewport().warp_mouse(mp)
	return true


func _right_click_busy() -> bool:
	if m._rope_active:
		return true
	var fs: FightScreen = null
	if m.current is FightScreen:
		fs = m.current
	return fs != null and is_instance_valid(fs) and (fs.aiming or fs.move_view != null or fs.pick_view != null or fs.chant_mode != "")


func _pin_tooltip(content: Control) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	var p := PanelContainer.new()
	p.theme = UiTheme.get_theme()
	p.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if content.has_meta("bare") else UiTheme.get_theme().get_stylebox("panel", "TooltipPanel"))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	v.add_child(content)
	var hint := UiTheme.label("📌 Pinned · click anywhere to close", 15, UiTheme.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(hint)
	layer.add_child(p)
	m.add_child(layer)
	_pinned = layer
	var at := m.get_viewport().get_mouse_position()
	p.position = at + Vector2(18, 18)
	await m.get_tree().process_frame
	if not is_instance_valid(p):
		return
	var vs := m.get_viewport().get_visible_rect().size
	p.position = Vector2(clampf(at.x + 18, 10, vs.x - p.size.x - 10), clampf(at.y + 18, 10, vs.y - p.size.y - 10))
