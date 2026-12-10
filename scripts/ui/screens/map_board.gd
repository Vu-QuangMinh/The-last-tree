class_name MapBoard
extends RefCounted
## The act's map as a wooden board (the user 2026-11-30), let down onto the stage on two ropes (MapScreen's drop).
## The board is a painting (Map/map_board.png: carved frame, planks), the rooms are their painted wooden charms, the
## paths and the rings round the rooms you can go to are drawn on it in charcoal. A lamp hangs over it: a warm pool of
## light that follows what you point at, dust in the light.

const INK := Color(0.09, 0.07, 0.06)  # charcoal
const RED := Color(0.62, 0.11, 0.07)  # red chalk: elites and the boss
const BOARD_PAD := 190.0  # board edge beyond the outer columns (its carved frame is about 100 px of it)
const CUT_TOP := 364.0  # map_board.png: above this the top of the frame, below CUT_BOTTOM its bottom, between them planks
const CUT_BOTTOM := 1747.0  # (both are seams between planks, so the middle can be repeated)

## The lamp over the board (two layers, as the stage lights): the dark (normal blend) with a soft warm pool cut out of
## it, and the light itself (additive) with dust drifting in it.
const _LAMP_COMMON := """
varying vec4 tint;
void vertex() { tint = COLOR; }  // (its modulate: fades and the drop's warm-up must work on it)
uniform vec2 size = vec2(1920.0, 1080.0);
uniform vec2 lamp = vec2(960.0, 500.0);
uniform float radius = 620.0;
uniform float t = 0.0;
uniform float flick = 1.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float pool(vec2 p) {
	float d = length((p - lamp) / vec2(1.0, 0.82));
	return 1.0 - smoothstep(radius * 0.25, radius * flick, d);
}
"""
const LAMP_DARK := "shader_type canvas_item;\n" + _LAMP_COMMON + """
void fragment() {
	vec2 p = UV * size;
	float a = 0.72 * (1.0 - pool(p));
	COLOR = vec4(0.02, 0.015, 0.03, a * tint.a);
}
"""
const LAMP_LIGHT := "shader_type canvas_item;\nrender_mode blend_add;\n" + _LAMP_COMMON + """
uniform float drift = 0.0;
float motes(vec2 p) {
	float m = 0.0;
	vec2 pp = p + vec2(t * 7.0, -t * 11.0);
	vec2 c = floor(pp / 40.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 cc = c + vec2(float(x), float(y));
			float r = hash(cc);
			if (r < 0.7) { continue; }
			vec2 o = vec2(hash(cc + 3.1), hash(cc + 7.7)) * 40.0 + vec2(sin(t * 0.6 + r * 30.0), cos(t * 0.45 + r * 17.0)) * 8.0;
			float d = length(pp - (cc * 40.0 + o));
			m += (1.0 - smoothstep(0.0, 1.8 + r * 1.4, d)) * (0.55 + 0.45 * sin(t * (1.3 + r * 2.0) + r * 40.0));
		}
	}
	return m;
}
void fragment() {
	vec2 p = UV * size;
	float l = pool(p);
	vec3 warm = vec3(1.0, 0.78, 0.48);
	vec3 c = warm * l * l * 0.13 * flick;
	if (l > 0.001) {
		c += vec3(1.0, 0.92, 0.75) * motes(p - vec2(0.0, drift)) * l * 0.5;
	}
	COLOR = vec4(c * tint.a, 1.0);
}
"""


static var _shaders := {}  # code -> Shader: one per kind, shared (a new Shader per room was compiled ~70 times: a 400 ms freeze)


static func shader_mat(code: String) -> ShaderMaterial:
	if not _shaders.has(code):
		var sh := Shader.new()
		sh.code = code
		_shaders[code] = sh
	var m := ShaderMaterial.new()
	m.shader = _shaders[code]
	return m


## The board, `sz` big: the top and bottom of the painting as they are, its planks repeated as often as the height needs.
static func make_board(sz: Vector2) -> Control:
	var board := Control.new()
	board.size = sz
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var tex := UiSkin.tex("map_board")
	board.draw.connect(func() -> void:
		var tw := float(tex.get_width())
		var th := float(tex.get_height())
		var s := sz.x / tw
		var top := CUT_TOP * s
		var bottom := (th - CUT_BOTTOM) * s
		var room := sz.y - top - bottom
		var n := maxi(1, roundi(room / ((CUT_BOTTOM - CUT_TOP) * s)))
		board.draw_texture_rect_region(tex, Rect2(0, 0, sz.x, top), Rect2(0, 0, tw, CUT_TOP))
		for i in n:
			board.draw_texture_rect_region(tex, Rect2(0, top + room / n * i, sz.x, room / n + 0.5), Rect2(0, CUT_TOP, tw, CUT_BOTTOM - CUT_TOP))
		board.draw_texture_rect_region(tex, Rect2(0, sz.y - bottom, sz.x, bottom), Rect2(0, CUT_BOTTOM, tw, th - CUT_BOTTOM)))
	return board


## A room's painted charm, `sz` across, with its shadow on the board.
static func charm(tex: Texture2D, sz: float) -> TextureRect:
	var pic := _picture(tex, sz)
	var shadow := _picture(tex, sz)
	shadow.show_behind_parent = true
	shadow.position = Vector2(5, 8)
	shadow.modulate = Color(0, 0, 0, 0.42)
	pic.add_child(shadow)
	return pic


static func _picture(tex: Texture2D, sz: float) -> TextureRect:
	var pic := TextureRect.new()
	pic.texture = tex
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.size = Vector2(sz, sz)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return pic


## Two lamp layers covering `sz` (dark, then light): set their "lamp" (where it shines) every frame.
static func make_lamp(sz: Vector2) -> Array:
	var out := []
	for code in [LAMP_DARK, LAMP_LIGHT]:
		var r := ColorRect.new()
		r.size = sz
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := shader_mat(code)
		m.set_shader_parameter("size", sz)
		r.material = m
		out.append(r)
	return out


# ------------------------------------------------------------------ charcoal strokes (drawn on a CanvasItem)

static func _rng(sd: int) -> RandomNumberGenerator:
	var g := RandomNumberGenerator.new()
	g.seed = sd
	return g


## The points of a hand-drawn line a -> b: a gentle bow and a little tremor of the hand.
static func hand_line(a: Vector2, b: Vector2, sd: int, bow := 18.0) -> PackedVector2Array:
	var g := _rng(sd)
	var d := b - a
	var n := d.orthogonal().normalized()
	var bend := g.randf_range(-bow, bow)
	var steps := maxi(4, int(d.length() / 14.0))
	var ph := g.randf() * 10.0
	var pts := PackedVector2Array()
	for i in steps + 1:
		var u := i / float(steps)
		var p := a.lerp(b, u) + n * (bend * 4.0 * u * (1.0 - u) + sin(u * 9.0 + ph) * 1.6)
		pts.append(p)
	return pts


## A charcoal stroke along `pts`: a main line, two lighter strands beside it, and specks of dust off it. `dash` > 0:
## broken into dashes that long (with gaps of half that).
static func stroke(ci: CanvasItem, pts: PackedVector2Array, width: float, col: Color, sd: int, dash := 0.0) -> void:
	if pts.size() < 2:
		return
	var g := _rng(sd)
	var runs: Array = [pts]
	if dash > 0.0:
		runs = []
		var cur := PackedVector2Array([pts[0]])
		var acc := 0.0
		var on := true
		for i in range(1, pts.size()):
			var seg := pts[i - 1].distance_to(pts[i])
			acc += seg
			if on:
				cur.append(pts[i])
			if acc >= (dash if on else dash * 0.5):
				acc = 0.0
				if on and cur.size() > 1:
					runs.append(cur)
				on = not on
				cur = PackedVector2Array([pts[i]])
		if on and cur.size() > 1:
			runs.append(cur)
	for run: PackedVector2Array in runs:
		ci.draw_polyline(run, Color(col, col.a * 0.85), width, true)
		for k in 2:
			var off := g.randf_range(-width * 0.55, width * 0.55)
			var strand := PackedVector2Array()
			for i in run.size():
				var dir := (run[mini(i + 1, run.size() - 1)] - run[maxi(i - 1, 0)]).normalized().orthogonal()
				strand.append(run[i] + dir * (off + g.randf_range(-0.6, 0.6)))
			ci.draw_polyline(strand, Color(col, col.a * 0.32), maxf(1.0, width * 0.45), true)
		for i in run.size():
			if g.randf() < 0.2:
				ci.draw_circle(run[i] + Vector2(g.randf_range(-width * 1.6, width * 1.6), g.randf_range(-width * 1.6, width * 1.6)), g.randf_range(0.5, 1.3), Color(col, col.a * 0.3))


## A scribbled ring round a room: a slightly squashed loop drawn past where it began, twice, `progress` 0..1 of it drawn.
static func ring(ci: CanvasItem, c: Vector2, r: float, width: float, col: Color, sd: int, progress := 1.0) -> void:
	var g := _rng(sd)
	for pass_i in 2:
		var a0 := g.randf() * TAU
		var turn := TAU * 1.12
		var squash := g.randf_range(0.82, 0.92)
		var rr := r * g.randf_range(0.96, 1.06)
		var pts := PackedVector2Array()
		var n := int(48 * progress) + 1
		for i in n + 1:
			var u := i / 48.0
			var a := a0 + turn * u
			var wob := 1.0 + 0.05 * sin(u * 11.0 + sd) + 0.04 * u
			pts.append(c + Vector2(cos(a), sin(a) * squash) * rr * wob)
		stroke(ci, pts, width * (1.0 if pass_i == 0 else 0.6), Color(col, col.a * (1.0 if pass_i == 0 else 0.55)), sd + pass_i * 31)


## A charcoal cross scratched over a room you have been through.
static func cross(ci: CanvasItem, c: Vector2, r: float, col: Color, sd: int) -> void:
	stroke(ci, hand_line(c + Vector2(-r, -r * 0.8), c + Vector2(r, r * 0.85), sd, 5.0), 4.5, col, sd)
	stroke(ci, hand_line(c + Vector2(r * 0.9, -r * 0.85), c + Vector2(-r * 0.85, r * 0.8), sd + 7, 5.0), 4.5, col, sd + 7)
