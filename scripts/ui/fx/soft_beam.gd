class_name SoftBeam
extends Node2D
## A beam of light with soft edges, like the glow of the Veiled Eyes: many thin lines laid over each other, a bright core in the middle fading
## out to a wide faint halo (added to what is under it), with a round glow at each end. It comes in fast, holds, and fades.

var a := Vector2.ZERO
var b := Vector2.ZERO
var color := Color(0.7, 0.35, 1.0)
var width := 12.0  # the core's width: the halo is several times wider
var life := 0.32
var _age := 0.0


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	z_index = 90


func _process(d: float) -> void:
	_age += d
	if _age >= life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var u := _age / life
	var env := minf(u / 0.12, 1.0) * (1.0 - smoothstep(0.55, 1.0, u))  # (in fast, holds, fades)
	var flicker := 0.92 + 0.08 * sin(_age * 70.0)
	var glow := Vfx.glow_tex()
	var diff := b - a
	var ln := diff.length()
	if ln < 1.0:
		return
	var ang := diff.angle()
	var mid := (a + b) * 0.5
	var hdr_c := Color(color.r * 1.35, color.g * 1.35, color.b * 1.35, 1.0)

	# 3 stretched radial-glow layers + crisp HDR core (replaces 14 stacked draw_line calls)
	draw_set_transform(mid, ang, Vector2.ONE)
	var hl: float = ln * 0.54
	draw_texture_rect(glow, Rect2(-hl, -width * 3.8, hl * 2.0, width * 7.6), false, Color(color.r, color.g, color.b, 0.36 * env * flicker))
	draw_texture_rect(glow, Rect2(-hl, -width * 1.75, hl * 2.0, width * 3.5), false, Color(hdr_c.r, hdr_c.g, hdr_c.b, 0.72 * env * flicker))
	draw_texture_rect(glow, Rect2(-hl * 0.96, -width * 0.55, hl * 1.92, width * 1.1), false, Color(1.55, 1.48, 1.60, 0.95 * env * flicker))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for p in [a, b]:
		var s := width * (6.5 if p == a else 8.8) * (0.85 + 0.15 * env)
		draw_texture_rect(glow, Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(hdr_c.r, hdr_c.g, hdr_c.b, 0.85 * env))
		var cs := s * 0.36
		draw_texture_rect(glow, Rect2(p - Vector2(cs, cs) * 0.5, Vector2(cs, cs)), false, Color(1.55, 1.50, 1.58, 0.95 * env))
