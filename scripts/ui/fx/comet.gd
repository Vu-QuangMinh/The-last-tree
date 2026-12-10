class_name Comet
extends Control
## A chant element released at an enemy: it lifts off, arcs up and flies in as a glowing comet, shedding
## dust in its element's colour. `arrived` fires when the head reaches the target; the dust lingers a moment.

signal arrived

var from := Vector2.ZERO
var to := Vector2.ZERO
var col := Color.WHITE
var dur := 0.42
var rise := 140.0  # how high the arc climbs above the straight line
var fizzle := false  # no target: it just rises and bursts
var ease_out := false  # fast first, then slowing (a ball knocked away); off: slow lift-off, fast arrival
var _t := 0.0
var _done := false
var _dust: Array = []  # [pos, vel, life, size]
var _rng := RandomNumberGenerator.new()


static func launch(parent: Control, p_from: Vector2, p_to: Vector2, p_col: Color, p_fizzle := false) -> Comet:
	var c := Comet.new()
	c.from = p_from
	c.to = p_to
	c.col = p_col
	c.fizzle = p_fizzle
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.z_index = 40
	parent.add_child(c)
	return c


func _ready() -> void:
	_rng.randomize()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m


func _eased() -> float:
	return 1.0 - (1.0 - _t) * (1.0 - _t) if ease_out else _t * _t * (3.0 - 2.0 * _t)


func _point(t: float) -> Vector2:
	var ctrl := (from + to) / 2.0 + Vector2(0, -rise)
	return from.lerp(ctrl, t).lerp(ctrl.lerp(to, t), t)


func _process(d: float) -> void:
	if not _done:
		_t = minf(1.0, _t + d / dur)
		var head := _point(_eased())
		for i in 2:
			var v := Vector2(_rng.randf_range(-45, 45), _rng.randf_range(-25, 55))
			_dust.append([head + Vector2(_rng.randf_range(-5, 5), _rng.randf_range(-5, 5)), v, 1.0, _rng.randf_range(3.5, 7.5)])
		if _t >= 1.0:
			_done = true
			for i in 18:
				var v := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(90, 290)
				_dust.append([to, v, 1.0, _rng.randf_range(4.0, 8.5)])
			arrived.emit()
	for p in _dust:
		p[0] += p[1] * d
		p[1] *= pow(0.14, d)
		p[2] -= d * 2.1
	_dust = _dust.filter(func(p): return p[2] > 0.0)
	if _done and _dust.is_empty():
		queue_free()
	queue_redraw()


func _draw() -> void:
	var gtex: Texture2D = Vfx.glow_tex()
	var hdr_c := Color(col.r * 1.32, col.g * 1.32, col.b * 1.32, 1.0)
	# Soft velocity-stretched starlight dust (replaces hard draw_circle)
	for p in _dust:
		var life: float = p[2]
		var pos: Vector2 = p[0]
		var vel: Vector2 = p[1]
		var sz: float = float(p[3]) * life
		var ln: float = sz * (1.2 + vel.length() / 110.0)
		draw_set_transform(pos, vel.angle(), Vector2.ONE)
		draw_texture_rect(gtex, Rect2(-ln, -sz * 0.7, ln * 2.0, sz * 1.4), false, Color(hdr_c.r, hdr_c.g, hdr_c.b, life * 0.72))
		draw_texture_rect(gtex, Rect2(-ln * 0.5, -sz * 0.3, ln, sz * 0.6), false, Color(1.45, 1.45, 1.45, life * 0.85))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _done:
		return
	var e := _eased()
	# Continuous tapered glowing comet tail along tangent
	var n := 14
	var prev_p := _point(e)
	for i in range(1, n + 1):
		var tt := maxf(0.0, e - float(i) * 0.017)
		var cur_p := _point(tt)
		var f: float = 1.0 - float(i) / float(n)
		var seg := prev_p - cur_p
		if seg.length_squared() > 0.25:
			var ang := seg.angle()
			var ln_s: float = maxf(seg.length() * 1.4, 10.0)
			var w_s: float = 16.0 * pow(f, 0.85)
			draw_set_transform((prev_p + cur_p) * 0.5, ang, Vector2.ONE)
			draw_texture_rect(gtex, Rect2(-ln_s, -w_s, ln_s * 2.0, w_s * 2.0), false, Color(hdr_c.r, hdr_c.g, hdr_c.b, 0.52 * f))
			draw_texture_rect(gtex, Rect2(-ln_s * 0.8, -w_s * 0.38, ln_s * 1.6, w_s * 0.76), false, Color(1.45, 1.42, 1.38, 0.45 * f * f))
		prev_p = cur_p
	# Incandescent HDR comet head with anamorphic flare
	var head := _point(e)
	var back := _point(maxf(0.0, e - 0.02))
	var hang := (head - back).angle() if head.distance_squared_to(back) > 0.1 else 0.0
	draw_set_transform(head, hang, Vector2.ONE)
	draw_texture_rect(gtex, Rect2(-36.0, -24.0, 72.0, 48.0), false, Color(hdr_c.r, hdr_c.g, hdr_c.b, 0.55))
	draw_texture_rect(gtex, Rect2(-28.0, -7.0, 56.0, 14.0), false, Color(1.5, 1.45, 1.38, 0.88))
	draw_texture_rect(gtex, Rect2(-12.0, -12.0, 24.0, 24.0), false, Color(1.65, 1.62, 1.55, 0.98))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
