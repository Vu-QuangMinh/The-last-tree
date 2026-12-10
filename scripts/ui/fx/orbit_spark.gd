class_name OrbitSpark
extends Control
## A bright yellow spark running round a spell card's frame, with a short glowing trail: the chant you are
## building will wake this spell. It sits in the card's content box and draws out onto the frame.

var margins := [6.0, 7.0, 6.0, 5.0]  # the card's content margins (left, top, right, bottom): where the frame is
var zoom := 1.0
var loop_time := 2.2  # seconds for one full lap
var color := Color(1.0, 0.9, 0.3)  # the spark's colour (the card passes its own)
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m


func _process(d: float) -> void:
	if is_visible_in_tree():
		_t += d
		queue_redraw()


## A point on the frame, u from 0 to 1 once round (clockwise from the top-left corner).
func _on_frame(u: float, r: Rect2) -> Vector2:
	var w := r.size.x
	var h := r.size.y
	var d := fposmod(u, 1.0) * 2.0 * (w + h)
	if d < w:
		return r.position + Vector2(d, 0)
	d -= w
	if d < h:
		return r.position + Vector2(w, d)
	d -= h
	if d < w:
		return r.position + Vector2(w - d, h)
	d -= w
	return r.position + Vector2(0, h - d)


func _draw() -> void:
	var frame := Rect2(Vector2(-margins[0], -margins[1]), size + Vector2(margins[0] + margins[2], margins[1] + margins[3])).grow(-1.5 * zoom)
	var u := _t / loop_time
	var gtex: Texture2D = Vfx.glow_tex()
	var hdr_col := Color(color.r * 1.28, color.g * 1.28, color.b * 1.28, 1.0)
	# Twin opposite soft comets gliding smoothly along the card rim (zero hard circles)
	for twin in 2:
		var u0: float = u + float(twin) * 0.5
		var trail := 14
		var prev := _on_frame(u0, frame)
		for k in range(1, trail + 1):
			var p := _on_frame(u0 - k * 0.007, frame)
			var a := pow(1.0 - float(k) / float(trail), 1.65)
			var seg := prev - p
			var ang := seg.angle() if seg.length_squared() > 0.01 else 0.0
			var len_px: float = maxf(seg.length() * 1.45, 7.0 * zoom)
			var thick: float = (2.8 + 5.8 * a) * zoom
			draw_set_transform((prev + p) * 0.5, ang, Vector2.ONE)
			draw_texture_rect(gtex, Rect2(-len_px, -thick, len_px * 2.0, thick * 2.0), false, Color(hdr_col.r, hdr_col.g, hdr_col.b, 0.72 * a))
			prev = p
		var head := _on_frame(u0, frame)
		var back := _on_frame(u0 - 0.006, frame)
		var hang := (head - back).angle() if head.distance_squared_to(back) > 0.01 else 0.0
		var hs: float = 17.0 * zoom
		draw_set_transform(head, hang, Vector2.ONE)
		draw_texture_rect(gtex, Rect2(-hs * 1.45, -hs * 0.42, hs * 2.9, hs * 0.84), false, Color(hdr_col.r, hdr_col.g, hdr_col.b, 0.82))
		draw_texture_rect(gtex, Rect2(-hs * 0.65, -hs * 0.65, hs * 1.3, hs * 1.3), false, Color(1.45, 1.42, 1.30, 0.95))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
