class_name VfxAtmos
extends RefCounted
## What an enemy's blow leaves behind (the user 2026-12-10: "like Diablo IV / Dota 2, but light"): sparks and smoke that
## hang in the air (GPU particles: the CPU does nothing per particle), a shockwave that bends the picture around the hit,
## a real light that falls on the stage and the puppet, and a mark that cools down. Everything frees itself.

## EnemyFx style -> sparks [count, fall px/s² (< 0 rises), speed, life] · smoke [colour, puffs] · bend px · light · mark
const LOOK := {
	"claw": {"sparks": [46, 650.0, 520.0, 0.9], "smoke": [Color(0.55, 0.36, 0.3, 0.26), 7], "bend": 14.0, "light": 0.9, "mark": ["scratch_01", Color(1.0, 0.22, 0.08)]},
	"bite": {"sparks": [34, 800.0, 420.0, 0.9], "smoke": [Color(0.45, 0.04, 0.05, 0.38), 8], "bend": 12.0, "light": 0.9},
	"fire": {"sparks": [90, -190.0, 460.0, 1.7], "smoke": [Color(0.17, 0.12, 0.1, 0.46), 12], "bend": 16.0, "light": 1.3, "mark": ["scorch_01", Color(1.0, 0.38, 0.06)]},
	"ice": {"sparks": [60, 110.0, 380.0, 1.6], "smoke": [Color(0.68, 0.85, 1.0, 0.3), 12], "bend": 12.0, "light": 1.0, "mark": ["star_08", Color(0.5, 0.82, 1.0)]},
	"wind": {"sparks": [40, -40.0, 640.0, 0.9], "smoke": [Color(0.8, 0.95, 0.9, 0.2), 9], "bend": 22.0, "light": 0.5},
	"storm": {"sparks": [70, 300.0, 820.0, 0.7], "smoke": [Color(0.35, 0.34, 0.42, 0.3), 7], "bend": 20.0, "light": 1.7, "mark": ["scorch_02", Color(1.0, 0.85, 0.35)]},
	"water": {"sparks": [60, 950.0, 520.0, 1.0], "smoke": [Color(0.5, 0.7, 0.95, 0.3), 11], "bend": 24.0, "light": 0.8},
	"slime": {"sparks": [44, -90.0, 260.0, 1.6], "smoke": [Color(0.24, 0.42, 0.08, 0.34), 10], "bend": 12.0, "light": 0.8},
	"slam": {"sparks": [40, 900.0, 600.0, 0.9], "smoke": [Color(0.42, 0.34, 0.26, 0.48), 16], "bend": 30.0, "light": 0.8, "mark": ["scorch_03", Color(0.85, 0.5, 0.2)]},
	"blade": {"sparks": [56, 900.0, 760.0, 0.7], "smoke": [Color(0.5, 0.52, 0.6, 0.2), 5], "bend": 16.0, "light": 1.0},
	"stab": {"sparks": [34, 800.0, 620.0, 0.6], "smoke": [Color(0.5, 0.44, 0.36, 0.22), 4], "bend": 12.0, "light": 0.8},
	"shot": {"sparks": [22, 900.0, 420.0, 0.7], "smoke": [Color(0.52, 0.44, 0.34, 0.4), 7], "bend": 9.0, "light": 0.5},
	"thorn": {"sparks": [36, 260.0, 380.0, 1.1], "smoke": [Color(0.24, 0.32, 0.12, 0.3), 7], "bend": 11.0, "light": 0.7},
	"magic": {"sparks": [64, -110.0, 340.0, 1.7], "smoke": [Color(0.36, 0.2, 0.55, 0.3), 9], "bend": 18.0, "light": 1.2},
	"shadow": {"sparks": [40, -80.0, 280.0, 1.6], "smoke": [Color(0.08, 0.02, 0.13, 0.58), 15], "bend": 20.0, "light": 0.9},
	"moth": {"sparks": [60, 50.0, 260.0, 2.0], "smoke": [Color(0.7, 0.56, 0.3, 0.2), 6], "bend": 0.0, "light": 0.7},
	"music": {"sparks": [50, -150.0, 300.0, 1.6], "smoke": [Color(0.55, 0.24, 0.42, 0.24), 6], "bend": 16.0, "light": 1.0},
	"hit": {"sparks": [32, 700.0, 460.0, 0.7], "smoke": [Color(0.45, 0.4, 0.34, 0.26), 5], "bend": 12.0, "light": 0.8},
}

const _WAVE_CODE := """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float progress = 0.0;
uniform float bend = 16.0;
void fragment() {
	vec2 p = UV - 0.5;
	float d = length(p) * 2.0;
	float band = smoothstep(0.24, 0.0, abs(d - progress)) * (1.0 - smoothstep(0.45, 1.0, progress)) * (1.0 - smoothstep(0.85, 1.0, d));
	vec2 off = (d > 0.001 ? normalize(p) : vec2(0.0)) * band * bend * SCREEN_PIXEL_SIZE;
	float r = texture(screen_tex, SCREEN_UV - off * 1.1).r;
	float g = texture(screen_tex, SCREEN_UV - off).g;
	float b = texture(screen_tex, SCREEN_UV - off * 0.9).b;
	COLOR = vec4(r, g, b, clamp(band * 4.0, 0.0, 1.0));
}
"""

static var _wave: Shader
static var _add: CanvasItemMaterial
static var _shrink: CurveTexture
static var _swell: CurveTexture


## The blow lands `delay` seconds from now.
static func after(layer: Control, style: String, at: Vector2, col: Color, k: float, delay: float) -> void:
	if not layer.is_inside_tree():
		return
	var tw := layer.create_tween()
	tw.tween_interval(maxf(0.001, delay))
	tw.tween_callback(impact.bind(layer, style, at, col, k))


static func impact(layer: Control, style: String, at: Vector2, col: Color, k: float) -> void:
	var look: Dictionary = LOOK.get(style, LOOK.hit)
	var s: Array = look.sparks
	sparks(layer, at, col, int(s[0] * k), s[1], s[2] * k, s[3])
	smoke(layer, at, look.smoke[0], look.smoke[1], k)
	if float(look.bend) > 0.0:
		shockwave(layer, at, 300.0 * k, float(look.bend) * k)
	light(layer, at, col, 560.0 * k, look.light, 0.05, 0.75)
	if look.has("mark"):
		mark(layer, look.mark[0], at, look.mark[1], 300.0 * k)


## While the puppet winds up, its attack's colour lights it and the stage around it.
static func charge(layer: Control, puppet: CanvasItem, at: Vector2, col: Color, wind: float, r: float) -> void:
	light(layer, at, col, r * 3.6, 1.1, wind, 0.4)
	sparks(layer, at + Vector2(0, r * 0.5), col, 22, -260.0, 90.0, wind + 0.5, 0.25, r * 0.8)
	var lit := Color.WHITE.lerp(Color(col.r * 1.9, col.g * 1.9, col.b * 1.9), 0.4)
	var tw := puppet.create_tween()
	tw.tween_property(puppet, "modulate", Color(lit, 1.0), wind)
	tw.tween_property(puppet, "modulate", Color.WHITE, 0.45)


static func sparks(layer: Control, at: Vector2, col: Color, n: int, fall: float, speed: float, life: float, burst := 0.9, spread := 36.0) -> void:
	var m := _material(spread, speed * 0.12, speed, fall)
	m.damping_min = speed * 0.45
	m.damping_max = speed * 0.95
	m.tangential_accel_min = -110.0
	m.tangential_accel_max = 110.0
	m.scale_min = 0.08
	m.scale_max = 0.3
	if _shrink == null:
		_shrink = _curve(1.0, 0.15)
	m.scale_curve = _shrink
	m.color_ramp = _ramp([0.0, 0.14, 0.6, 1.0], [Color(2.4, 2.2, 1.9, 1.0), Color(col.r * 1.9, col.g * 1.9, col.b * 1.9, 1.0),
		Color(col.r * 1.25, col.g * 1.25, col.b * 1.25, 0.8), Color(col.r * 0.5, col.g * 0.5, col.b * 0.5, 0.0)])
	if _add == null:
		_add = CanvasItemMaterial.new()
		_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_emit(layer, at, m, Vfx.glow_tex(), n, life, burst, _add, 73)


static func smoke(layer: Control, at: Vector2, col: Color, n: int, k: float) -> void:
	var tex := Vfx.fx_tex("smoke_0%d" % randi_range(1, 9))
	if tex == null:
		return
	var m := _material(70.0 * k, 25.0, 150.0 * k, -38.0)
	m.damping_min = 45.0
	m.damping_max = 90.0
	m.angle_min = 0.0
	m.angle_max = 360.0
	m.angular_velocity_min = -35.0
	m.angular_velocity_max = 35.0
	m.scale_min = 170.0 * k / tex.get_width()
	m.scale_max = 320.0 * k / tex.get_width()
	if _swell == null:
		_swell = _curve(0.45, 1.0)
	m.scale_curve = _swell
	m.color_ramp = _ramp([0.0, 0.12, 0.5, 1.0], [Color(col, 0.0), col, Color(col, col.a * 0.55), Color(col, 0.0)])
	_emit(layer, at, m, tex, n, 1.7, 0.85, null, 71)


## A ring that bends whatever is behind it as it races out.
static func shockwave(layer: Control, at: Vector2, radius: float, bend: float) -> void:
	if _wave == null:
		_wave = Shader.new()
		_wave.code = _WAVE_CODE
	var holder := Node2D.new()
	holder.position = at
	holder.z_index = 70
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT  # (a RECT copy reads back black in Forward+)
	holder.add_child(copy)
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.position = Vector2(-radius, -radius)
	rect.size = Vector2(radius, radius) * 2.0
	var mat := ShaderMaterial.new()
	mat.shader = _wave
	mat.set_shader_parameter("bend", bend)
	rect.material = mat
	holder.add_child(rect)
	layer.add_child(holder)
	var tw := holder.create_tween()
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("progress", v), 0.08, 1.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(holder.queue_free)


static func light(layer: Control, at: Vector2, col: Color, radius: float, energy: float, rise: float, fall: float) -> void:
	var l := PointLight2D.new()
	l.texture = Vfx.glow_tex()
	l.texture_scale = radius * 2.0 / l.texture.get_width()
	l.color = col
	l.energy = 0.0
	l.range_layer_min = -100
	l.range_layer_max = 100
	l.position = at
	layer.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "energy", energy, rise)
	tw.tween_property(l, "energy", 0.0, fall).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(l.queue_free)


## A glowing scar where it struck, cooling from bright to nothing.
static func mark(layer: Control, tex_name: String, at: Vector2, col: Color, px: float) -> void:
	var tex := Vfx.fx_tex(tex_name)
	if tex == null:
		return
	var v := Vfx.make(layer, 71)
	var it := v.part(at, Vector2.ZERO, Color(col.r * 1.7, col.g * 1.7, col.b * 1.7, 0.85), 1.5, px * 0.5)
	it.tex = tex
	it.size1 = px * 0.55
	it.col1 = Color(col.r * 0.5, col.g * 0.4, col.b * 0.4, 0.0)
	it.hold = 0.15
	it.rot = randf_range(-0.5, 0.5)
	it.aspect = 0.7


## Draws one of each, all but invisible, when the game starts: the first real blow doesn't stop to compile shaders.
static func prewarm(parent: Node) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.modulate.a = 0.01
	parent.add_child(c)
	var at := Vector2(40, 40)
	sparks(c, at, Color.WHITE, 2, 0.0, 10.0, 0.3)
	smoke(c, at, Color(1, 1, 1, 0.05), 1, 0.1)
	shockwave(c, at, 8.0, 0.1)
	light(c, at, Color.WHITE, 8.0, 0.01, 0.1, 0.1)
	parent.get_tree().create_timer(0.8).timeout.connect(c.queue_free)


static func _material(spread_r: float, v_min: float, v_max: float, fall: float) -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	m.particle_flag_disable_z = true
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = spread_r
	m.direction = Vector3(0, -1, 0)
	m.spread = 180.0
	m.initial_velocity_min = v_min
	m.initial_velocity_max = v_max
	m.gravity = Vector3(0, fall, 0)
	m.lifetime_randomness = 0.45
	return m


static func _emit(layer: Control, at: Vector2, m: ParticleProcessMaterial, tex: Texture2D, n: int, life: float, burst: float, mat: Material, z: int) -> void:
	var p := GPUParticles2D.new()
	p.process_material = m
	p.texture = tex
	p.amount = maxi(1, n)
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = burst
	p.local_coords = false
	p.visibility_rect = Rect2(-800, -800, 1600, 1600)
	p.material = mat
	p.z_index = z
	p.position = at
	layer.add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(life * 2.0)
	tw.tween_callback(p.queue_free)


static func _curve(a: float, b: float) -> CurveTexture:
	var c := Curve.new()
	c.add_point(Vector2(0, a))
	c.add_point(Vector2(1, b))
	var t := CurveTexture.new()
	t.curve = c
	return t


static func _ramp(at: Array, cols: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(at)
	g.colors = PackedColorArray(cols)
	var t := GradientTexture1D.new()
	t.gradient = g
	t.width = 64
	t.use_hdr = true
	return t
