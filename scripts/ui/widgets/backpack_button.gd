class_name BackpackButton
extends Button
## The backpack (the user 2026-11-30: no board before each fight any more). On the map, in the shop and in events (the stage between
## fights) it stands beside the Menu button; a click opens your cards (the active row and the backpack) to rearrange them, the same
## board the fights used to begin with (LoadoutScreen, book only). Hidden during a fight. No painted art yet: the pack is drawn here.

const AT := Vector2(1336.0, 992.0)
const SIZE := Vector2(76.0, 64.0)

var fs: FightScreen


func _init(p_fs: FightScreen) -> void:
	fs = p_fs
	position = AT
	size = SIZE
	custom_minimum_size = SIZE
	focus_mode = Control.FOCUS_NONE
	tooltip_text = "Backpack: rearrange your cards."
	flat = true
	z_index = PuppetStage.CEILING_Z + 3  # (over the screen laid on the stage, an event's or a choice's (CEILING_Z + 2), which ate its clicks; the open
	# backpack (also CEILING_Z + 3, added later) still covers it)
	visible = false
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pressed.connect(func() -> void: fs.spellbook_pressed.emit())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _process(_d: float) -> void:
	var want := fs.stage_flow and fs.get_stage() != null and (fs.map_mode or fs.fight.over) and fs._hud_hidden()
	if want != visible:
		visible = want
	# (a click goes to the LAST of the screen's children under the mouse, whatever their z: a screen laid over the stage after it, an event's
	# or a choice's, ate its clicks. It stays after them; only the open backpack goes over it.)
	var par := get_parent()
	if visible and par != null:
		var last := par.get_child(par.get_child_count() - 1)
		if last != self and not (last is LoadoutScreen):
			par.move_child(self, -1)


func _draw() -> void:
	var hot := is_hovered()
	var tex := UiSkin.tex("backpack_button")
	if tex != null:
		var r := Rect2(Vector2.ZERO, size)
		if hot:
			r = r.grow(2.0)
		draw_texture_rect(tex, r, false, Color(1.12, 1.09, 1.04) if hot else Color.WHITE)
		return
	var plate := StyleBoxFlat.new()  # (fallback when painted art is absent)
	plate.bg_color = Color(0.86, 0.82, 0.74) if not hot else Color(0.95, 0.91, 0.82)
	plate.set_corner_radius_all(10)
	plate.border_color = Color(0.3, 0.2, 0.12)
	plate.set_border_width_all(2)
	plate.shadow_color = Color(0, 0, 0, 0.35)
	plate.shadow_size = 4
	draw_style_box(plate, Rect2(Vector2.ZERO, size))
	var k := 0.82 if not hot else 0.88
	var c := size / 2.0 + Vector2(0, 2)
	draw_set_transform(c, 0.0, Vector2(k, k))
	var leather := Color(0.55, 0.32, 0.16) if not hot else Color(0.66, 0.4, 0.2)
	var dark := Color(0.3, 0.16, 0.07)
	var brass := Color(0.98, 0.78, 0.4)
	# shadow, the loop on top, the body, the flap with its buckle, two side pockets
	draw_rect(Rect2(-24, -16, 52, 44), Color(0, 0, 0, 0.35))
	draw_arc(Vector2(0, -20), 9.0, PI, TAU, 16, dark, 4.0)
	draw_rect(Rect2(-26, -20, 52, 44), leather)
	draw_rect(Rect2(-26, -20, 52, 44), dark, false, 2.5)
	draw_rect(Rect2(-31, -2, 6, 20), dark)
	draw_rect(Rect2(25, -2, 6, 20), dark)
	var flap := PackedVector2Array([Vector2(-26, -20), Vector2(26, -20), Vector2(22, 2), Vector2(0, 8), Vector2(-22, 2)])
	draw_colored_polygon(flap, leather.darkened(0.18))
	draw_polyline(flap + PackedVector2Array([flap[0]]), dark, 2.0)
	draw_rect(Rect2(-5, 2, 10, 9), brass)
	draw_rect(Rect2(-5, 2, 10, 9), dark, false, 1.5)
	draw_line(Vector2(-14, 12), Vector2(-14, 23), dark, 2.0)
	draw_line(Vector2(14, 12), Vector2(14, 23), dark, 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
