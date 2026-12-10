class_name CrescentSlash
extends Node2D
## The Samurai's air slash: a pale crescent that flies out of his sword and cuts a chant Essence out of the air
## (his Deflect). `arrived` fires when it reaches the Essence; then it flares and fades.

signal arrived

const R := 34.0  # the crescent's radius
var from := Vector2.ZERO
var to := Vector2.ZERO
var dur := 0.42
var _t := 0.0
var _fade := 1.0
var _done := false


static func launch(parent: Node, p_from: Vector2, p_to: Vector2, p_dur := 0.42) -> CrescentSlash:
	var c := CrescentSlash.new()
	c.from = p_from
	c.to = p_to
	c.dur = p_dur
	c.position = p_from
	c.rotation = (p_to - p_from).angle()
	c.z_index = 41  # (just over the comets)
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	c.material = m
	parent.add_child(c)
	return c


func _process(d: float) -> void:
	if not _done:
		_t = minf(1.0, _t + d / dur)
		var e := 1.0 - pow(1.0 - _t, 2.0)  # (out of the sword fast, then it slows a little)
		position = from.lerp(to, e)
		scale = Vector2.ONE * lerpf(0.55, 1.25, e)
		if _t >= 1.0:
			_done = true
			arrived.emit()
	else:
		_fade -= d / 0.18
		scale *= 1.0 + d * 2.5
		if _fade <= 0.0:
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	var a := clampf(_fade, 0.0, 1.0)
	var gtex: Texture2D = Vfx.glow_tex()
	var stex: Texture2D = VfxNoise.pro_tex("vfx_slash_white")
	# Soft ice-steel aura behind the flying crescent
	draw_texture_rect(gtex, Rect2(-R * 1.9, -R * 1.6, R * 3.8, R * 3.2), false, Color(0.55, 0.92, 1.35, 0.36 * a))
	# Painterly brush crescent oriented forward (+X)
	draw_set_transform(Vector2(R * 0.18, 0.0), PI * 0.5, Vector2.ONE)
	var sz: float = R * 2.8
	draw_texture_rect(stex, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false, Color(0.75, 1.15, 1.45, 0.85 * a))
	draw_texture_rect(stex, Rect2(-sz * 0.44, -sz * 0.44, sz * 0.88, sz * 0.88), false, Color(1.55, 1.60, 1.65, 0.95 * a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
