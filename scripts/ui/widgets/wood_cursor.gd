class_name WoodCursor
extends Control
## Puppet Stage: the mouse pointer is a carved wooden arrow (UI art "cursor_arrow", drawn pointing straight up, its tip is the hotspot).
## It always lies slanted (pointing up-left, like a normal pointer); it no longer turns over the Essences of the Bag and the chant (2026-10-20).
## The real pointer is made see-through while this shows
## (and given back when the theme changes, or while a spell's own aim cursor hides the pointer).

const SIZE_PX := 23.0  # (half of what it was)
const SLANT := -PI / 4.0  # up-left
const UP := 0.0
const DOWN := PI

## A picture that replaces the arrow for a while (An Abandoned Camp: the torch). It stands upright, its top is the hotspot. `override_owner` is who set it.
static var override_name := ""
static var override_owner: Object = null

## () -> the screen on show (not used for the angle any more: the arrow does not turn).
var get_screen: Callable
var _angle := SLANT
var _hidden_os := false
var _blank: ImageTexture
var _last_pos := Vector2(-9999.0, -9999.0)
var _last_override := ""
var _pull := Vector2.ZERO  # Essence snap: how far the drawn arrow stands from the real pointer (the real one is never moved)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_blank = ImageTexture.create_from_image(img)


func _hide_os(on: bool) -> void:
	if on == _hidden_os:
		return
	_hidden_os = on
	for shape in range(Input.CURSOR_ARROW, Input.CURSOR_HELP + 1):
		Input.set_custom_mouse_cursor(_blank if on else null, shape as Input.CursorShape)


func _process(d: float) -> void:
	var has_arrow := UiSkin.is_puppet() and UiSkin.tex("cursor_arrow") != null
	_hide_os(has_arrow)
	var on := has_arrow and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE
	if visible != on:
		visible = on
		if on:
			queue_redraw()
	if not on:
		return
	var mp := get_local_mouse_position()
	var prev_angle := _angle
	_angle = lerp_angle(_angle, SLANT, clampf(d * 16.0, 0.0, 1.0))
	var want := Vector2.ZERO
	var orb := _hovered_orb()
	if orb != null and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and orb.snap_reaches(get_global_mouse_position()):
		want = orb.get_global_transform() * (orb.size / 2.0) - get_global_mouse_position()
	var prev_pull := _pull
	_pull = _pull.lerp(want, clampf(d * 30.0, 0.0, 1.0))
	if mp.distance_squared_to(_last_pos) > 0.01 or _last_override != override_name or absf(_angle - prev_angle) > 0.001 or _pull.distance_squared_to(prev_pull) > 0.01:
		_last_pos = mp
		_last_override = override_name
		queue_redraw()


## The snapping Essence under the pointer (the one that would take the click): itself, or the one in the chant slot hovered.
func _hovered_orb() -> ElementIcon:
	var h := get_viewport().gui_get_hovered_control()
	if h is Panel:
		for c in h.get_children():
			if c is ElementIcon and c.snap:
				return c
	return h as ElementIcon if h is ElementIcon and h.snap else null


func _draw() -> void:
	if override_name != "" and UiSkin.tex(override_name) != null:
		var ot := UiSkin.tex(override_name)
		var oh := 120.0
		var ow := oh * ot.get_width() / float(ot.get_height())
		draw_texture_rect(ot, Rect2(get_local_mouse_position() + Vector2(-ow / 2.0, 0.0), Vector2(ow, oh)), false)
		return
	var t := UiSkin.tex("cursor_arrow")
	if t == null:
		return
	var h := SIZE_PX
	var w := h * t.get_width() / float(t.get_height())
	draw_set_transform(get_local_mouse_position() + _pull, _angle, Vector2.ONE)
	draw_texture_rect(t, Rect2(Vector2(-w / 2.0, -2.0), Vector2(w, h)), false)  # (tip at the origin: the pointer's hotspot)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _exit_tree() -> void:
	_hide_os(false)
