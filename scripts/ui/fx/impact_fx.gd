class_name ImpactFx
extends Control
## An enemy's hit landing on you: three slash marks tear across, sparks burst out, then everything fades.
## Blue when your Shield took it, red when it hurt.

var at := Vector2.ZERO
var col := Color(1, 0.3, 0.25)
var _t := 0.0
var _sparks: Array = []  # [pos, vel, life]
var _rng := RandomNumberGenerator.new()

const LIFE := 0.55


static func burst(parent: Control, p_at: Vector2, blocked: bool) -> ImpactFx:
	var fx := ImpactFx.new()
	fx.at = p_at
	fx.col = Color(0.55, 0.85, 1.0) if blocked else Color(1, 0.3, 0.25)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx.z_index = 45
	parent.add_child(fx)
	return fx


func _ready() -> void:
	_rng.randomize()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	for i in 22:
		var v := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(160, 480)
		_sparks.append([at, v, 1.0, _rng.randf_range(3.0, 6.5)])


func _process(d: float) -> void:
	_t += d
	for s in _sparks:
		s[0] += s[1] * d
		s[1] *= pow(0.08, d)
		s[2] -= d * 2.1
	queue_redraw()
	if _t > LIFE + 0.3:
		queue_free()


func _draw_tapered_cut(a: Vector2, b: Vector2, reach: float, max_w: float, c: Color, bend: float) -> void:
	var d := b - a
	var n := d.orthogonal().normalized()
	var steps := 14
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	for i in steps + 1:
		var u := (float(i) / float(steps)) * reach
		var center := a + d * u + n * sin(u * PI) * bend
		var w := maxf(0.4, sin(clampf(u / maxf(0.001, reach), 0.0, 1.0) * PI) * max_w)
		top.append(center + n * w * 0.5)
		if i > 0 and i < steps:
			bot.append(center - n * w * 0.5)
	bot.reverse()
	var poly := top + bot
	if poly.size() >= 3:
		draw_colored_polygon(poly, c)


func _draw() -> void:
	var k := 1.0 - pow(1.0 - clampf(_t / 0.10, 0.0, 1.0), 3.0)
	var fade := clampf(1.0 - (_t - 0.14) / LIFE, 0.0, 1.0)
	var gtex: Texture2D = Vfx.glow_tex()
	var hdr_c := Color(col.r * 1.35, col.g * 1.35, col.b * 1.35, 1.0)

	# Impact bloom burst + textured ring
	var flash: float = clampf(1.0 - _t / 0.28, 0.0, 1.0)
	if flash > 0.0:
		var r_g: float = 95.0 * (0.55 + 0.65 * (1.0 - flash))
		draw_texture_rect(gtex, Rect2(at - Vector2(r_g, r_g), Vector2(r_g, r_g) * 2.0), false, Color(hdr_c.r, hdr_c.g, hdr_c.b, flash * 0.58))
		var r_imp: float = lerpf(28.0, 125.0, 1.0 - flash)
		draw_texture_rect(VfxNoise.pro_tex("vfx_ring_white"), Rect2(at - Vector2(r_imp, r_imp), Vector2(r_imp, r_imp) * 2.0), false, Color(hdr_c.r, hdr_c.g, hdr_c.b, flash * 0.55))

	# Three razor curved slashes (replaces flat draw_line)
	for i in 3:
		var off := Vector2((i - 1) * 32.0, (i - 1) * -8.0)
		var a := at + off + Vector2(-78.0, -64.0)
		var b := at + off + Vector2(78.0, 64.0)
		var bend: float = 16.0 + float(i) * 4.0
		_draw_tapered_cut(a, b, k, 22.0 * fade, Color(col.r, col.g, col.b, fade * 0.34), bend)
		_draw_tapered_cut(a, b, k, 9.0 * fade, Color(hdr_c.r, hdr_c.g, hdr_c.b, fade * 0.92), bend)
		_draw_tapered_cut(a, b, k, 3.2 * fade, Color(1.55, 1.52, 1.46, fade), bend)

	# Velocity-stretched soft HDR sparks (replaces hard draw_circle)
	for s in _sparks:
		var life: float = s[2]
		if life <= 0.0:
			continue
		var pos: Vector2 = s[0]
		var vel: Vector2 = s[1]
		var sz: float = float(s[3]) * life
		var ln: float = sz * (1.4 + vel.length() / 75.0)
		draw_set_transform(pos, vel.angle(), Vector2.ONE)
		draw_texture_rect(gtex, Rect2(-ln, -sz * 0.65, ln * 2.0, sz * 1.3), false, Color(hdr_c.r, hdr_c.g, hdr_c.b, life * 0.85))
		draw_texture_rect(gtex, Rect2(-ln * 0.55, -sz * 0.28, ln * 1.1, sz * 0.56), false, Color(1.5, 1.48, 1.42, life))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
