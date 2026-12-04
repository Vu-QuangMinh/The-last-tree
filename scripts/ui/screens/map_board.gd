class_name MapBoard
extends RefCounted
## The act's map as a wooden board (the user 2026-11-30: "a wooden board with black chalk drawing of the paths and
## enemies ... with our aesthetic and lights"). The board is let down onto the stage on two ropes (MapScreen's drop);
## everything on it is drawn in charcoal: the paths are hand-drawn strokes, the rooms are their pictures turned into
## charcoal sketches by a shader (fights and elites the act's creatures, the boss its own portrait), the rooms you can
## go to get a circle scribbled round them, the rooms behind you a cross. A lamp hangs over it: a warm pool of light
## that follows what you point at, the rest of the stage in the dark, dust in the light. You are a little painted
## wooden piece standing on the board, with its shadow.
## Everything here is drawn in code and shaders: no new pictures needed.

const INK := Color(0.09, 0.07, 0.06)  # charcoal
const RED := Color(0.62, 0.11, 0.07)  # red chalk: elites and the boss
const BOARD_PAD := 120.0  # board edge beyond the outer columns
const FRAME := 30.0

const _NOISE := """
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; }
	return v;
}
"""

## The board: warm planks with grain, seams and a few knots, old smudges of rubbed-out charcoal, nails, and a darker
## bevelled frame round it.
const WOOD := "shader_type canvas_item;\n" + _NOISE + """
varying vec4 tint;
void vertex() { tint = COLOR; }  // (its modulate: fades and the drop's warm-up must work on it)
uniform vec2 size = vec2(1200.0, 2400.0);
uniform float frame = 30.0;
void fragment() {
	vec2 p = UV * size;
	float ph = 150.0;
	float plank = floor(p.y / ph);
	float r = hash(vec2(plank, 3.7));
	vec2 q = vec2(p.x + r * 1700.0, p.y + r * 40.0);
	float g = fbm(vec2(q.x * 0.0035, q.y * 0.045 + r * 9.0));
	float rings = 0.5 + 0.5 * sin(q.y * 0.16 + g * 9.0 + r * 30.0);
	float fine = noise(vec2(q.x * 0.03, q.y * 1.3));
	vec3 light = vec3(0.80, 0.61, 0.40);
	vec3 dark = vec3(0.55, 0.37, 0.21);
	vec3 col = mix(dark, light, clamp(0.35 + 0.45 * g + 0.25 * rings * g, 0.0, 1.0));
	col *= 0.9 + 0.18 * r;
	col *= 0.93 + 0.09 * fine;
	// a knot now and then
	vec2 kc = vec2(hash(vec2(plank, 1.3)) * size.x, (plank + 0.5) * ph);
	float kd = length((p - kc) / vec2(2.6, 1.0));
	if (hash(vec2(plank, 8.1)) > 0.55) {
		col = mix(col, dark * 0.7, (1.0 - smoothstep(6.0, 16.0, kd)) * 0.8);
		col *= 1.0 - 0.12 * (1.0 - smoothstep(16.0, 40.0, kd)) * (0.5 + 0.5 * sin(kd * 0.9));
	}
	// the seams between the planks
	float sy = fract(p.y / ph);
	col *= mix(0.42, 1.0, smoothstep(0.0, 0.018, sy) * smoothstep(1.0, 0.988, sy));
	col *= 1.0 + 0.06 * smoothstep(0.02, 0.0, abs(sy - 0.022));
	// old charcoal, rubbed out
	float sm = fbm(p * 0.004 + 17.0);
	col *= 1.0 - 0.16 * smoothstep(0.55, 0.85, sm);
	// nails at the ends of every plank
	for (int s = 0; s < 2; s++) {
		vec2 nc = vec2(s == 0 ? frame + 26.0 : size.x - frame - 26.0, (plank + 0.5) * ph);
		float nd = length(p - nc);
		col = mix(col, vec3(0.18, 0.15, 0.13), 1.0 - smoothstep(4.5, 6.5, nd));
		col += vec3(0.25) * (1.0 - smoothstep(0.0, 2.5, length(p - nc + vec2(1.5, 1.5))));
	}
	// the frame: darker wood, bevelled
	float bx = min(min(p.x, size.x - p.x), min(p.y, size.y - p.y));
	if (bx < frame) {
		vec3 fc = mix(vec3(0.30, 0.18, 0.09), vec3(0.45, 0.29, 0.15), fbm(vec2(p.x * 0.01, p.y * 0.01) + vec2(p.y * 0.002, 0.0)));
		float bev = bx / frame;
		fc *= 0.75 + 0.45 * smoothstep(0.0, 0.25, bev) * (1.0 - smoothstep(0.75, 1.0, bev));
		col = fc;
	}
	col *= 1.0 - 0.35 * (1.0 - smoothstep(frame, frame + 40.0, bx));  // (the frame's shadow on the planks)
	COLOR = vec4(col, 1.0) * tint;
}
"""

## A picture as a charcoal sketch: its outlines (where its colour or its edge changes), hatching in its dark parts,
## the grain of charcoal on wood. step_uv: how far its outline looks (1.6 px of its size on screen).
const SKETCH := "shader_type canvas_item;\n" + _NOISE + """
varying vec4 tint;
void vertex() { tint = COLOR; }  // (its modulate: fades and the drop's warm-up must work on it)
uniform vec4 ink : source_color = vec4(0.09, 0.07, 0.06, 1.0);
uniform float step_uv = 0.02;
uniform float disp = 100.0;
uniform float seed = 0.0;
uniform float reveal = 1.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	float e = 0.0;
	for (int i = 0; i < 8; i++) {
		float an = float(i) * 0.785398;
		vec2 d = vec2(cos(an), sin(an)) * step_uv;
		vec4 n = texture(TEXTURE, UV + d);
		float ln = dot(n.rgb, vec3(0.299, 0.587, 0.114));
		e += abs(c.a - n.a) + abs(l * c.a - ln * n.a) * 1.2;
	}
	e = smoothstep(0.35, 1.6, e);
	float shade = c.a * smoothstep(0.7, 0.12, l);
	float hatch = 0.5 + 0.5 * sin((UV.x + UV.y * 0.6) * disp * 0.9 + noise(UV * disp * 0.08 + seed) * 4.0);
	hatch = smoothstep(0.55, 0.95, hatch);
	float v = max(e, shade * (0.22 + 0.3 * hatch));
	v = max(v, c.a * 0.06);
	v *= 0.6 + 0.55 * noise(UV * disp * 0.55 + seed * 3.0);
	v *= reveal;
	COLOR = vec4(ink.rgb, clamp(v, 0.0, 1.0) * ink.a * c.a * 1.25 * tint.a);
}
"""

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
		c += vec3(1.0, 0.92, 0.75) * motes(p) * l * 0.5;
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


## The board, `sz` big (in its parent's coordinates, at `pos`).
static func make_board(pos: Vector2, sz: Vector2) -> ColorRect:
	var r := ColorRect.new()
	r.position = pos
	r.size = sz
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := shader_mat(WOOD)
	m.set_shader_parameter("size", sz)
	m.set_shader_parameter("frame", FRAME)
	r.material = m
	return r


## A picture drawn in charcoal (a TextureRect `sz` across), red chalk when `red`.
static func sketch(tex: Texture2D, sz: float, sd: float, red := false) -> TextureRect:
	var pic := TextureRect.new()
	pic.texture = tex
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.size = Vector2(sz, sz)
	pic.custom_minimum_size = Vector2(sz, sz)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var m := shader_mat(SKETCH)
	m.set_shader_parameter("ink", RED.darkened(0.1) if red else INK)
	m.set_shader_parameter("step_uv", 1.7 / sz)
	m.set_shader_parameter("disp", sz)
	m.set_shader_parameter("seed", sd)
	pic.material = m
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
