class_name StageLight
extends Control
## Theatre lighting for the fight (the user 2026-11-30: "it looks very magical comparing to ours"). When a spell is
## cast the house lights go down: the stage darkens to a deep blue-violet, soft spotlights fall on the caster and the
## targets, each from a beam of light coming down from the flies with dust drifting in it; the spell's light then reads
## bright against the dark (there is no 2D HDR in gl_compatibility, so darkness is our bloom). When the casting stops
## the lights come back up. Faint dust also drifts over the stage all the time, so it never stands quite still.
## Two layers, one shader each: the veil (normal blend) and the light (additive: beams, pools, dust).
## Use: focus([Vector3(x, y, radius), ...], hold, tint) (tint: WARM on your turn, DANGER on the enemies') with x, y in this node's own coordinates (the screen's).

const MAX_SPOTS := 8
const LINGER := 0.5  # (a spotlight left behind stays on this long, then fades: the user 2026-11-30)
const DIM := 0.66  # (how dark the stage gets: 0..1)
static var dim_boost := 0.0  # (ShowFx "Deeper night": added to DIM and to the vignette)
const WARM := Color(1.0, 0.9, 0.72)  # (the spotlights' colour on your turn)
const DANGER := Color(1.0, 0.5, 0.42)  # (and on the enemies': a hot red)

const _COMMON := """
uniform vec2 size = vec2(1920.0, 1080.0);
uniform float dim = 0.0;
uniform float edge = 0.18;
uniform vec4 spots[8];
uniform int count = 0;
uniform float t = 0.0;

// light from the spots: x = how lit (1: full light), y = the beam's haze, for the additive layer.
// A spot on the stage is a theatre spotlight: a cone shining down from the flies, narrow at the top and widening
// over its target down to an oval pool on the floor (the user 2026-11-30: "from the top down, not just a circle").
// A spot down in the HUD (a card, your HP) just gets a soft round pool.
vec2 lit(vec2 p) {
	float pool = 0.0;
	float beam = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= count) { break; }
		vec4 s = spots[i];
		if (s.w <= 0.001) { continue; }
		if (s.y > size.y * 0.58) {
			float d = length((p - s.xy) / vec2(1.0, 0.8));
			pool = max(pool, s.w * (1.0 - smoothstep(s.z * 0.45, s.z, d)));
			continue;
		}
		vec2 fl = s.xy + vec2(0.0, s.z * 0.8);  // (the floor under it)
		vec2 top = vec2(s.x + (s.x - size.x * 0.5) * 0.22, -60.0);
		vec2 ab = fl - top;
		float h = clamp(dot(p - top, ab) / dot(ab, ab), 0.0, 1.0);
		float w = mix(s.z * 0.3, s.z * 1.2, h);
		float dl = length(p - (top + ab * h));
		float cone = 1.0 - smoothstep(w * 0.55, w, dl);
		cone *= 1.0 - smoothstep(fl.y, fl.y + s.z * 0.25, p.y);  // (it stops at the floor)
		vec2 e = (p - fl) / vec2(s.z * 1.35, s.z * 0.34);
		float floorpool = 1.0 - smoothstep(0.55, 1.0, length(e));
		pool = max(pool, s.w * max(cone * 0.92, floorpool));
		float streak = 0.8 + 0.2 * sin(dl / w * 10.0 + h * 4.0 + t * 0.6);
		beam = max(beam, s.w * max(cone * streak * (0.35 + 0.65 * h), floorpool * 0.8));
	}
	return vec2(clamp(pool, 0.0, 1.0), clamp(beam, 0.0, 1.0));
}
"""

const _VEIL := "shader_type canvas_item;\n" + _COMMON + """
void fragment() {
	vec2 p = UV * size;
	vec2 l = lit(p);
	// only a vignette: the middle of the stage stays clear (the user 2026-12-10)
	float v = smoothstep(0.44, 0.76, length((UV - 0.5) * vec2(1.0, 1.15)));
	float a = clamp(v * dim * (0.5 + edge) * (1.0 - l.x), 0.0, 0.65);
	COLOR = vec4(0.025, 0.02, 0.07, a);
}
"""

const _LIGHT := "shader_type canvas_item;\nrender_mode blend_add;\n" + _COMMON + """
uniform vec3 warm = vec3(1.0, 0.9, 0.72);
void fragment() {
	vec2 p = UV * size;
	vec2 l = lit(p);
	vec3 c = warm * (l.y * 0.05 * dim);
	COLOR = vec4(c, 1.0);
}
"""

static var _veil_shader: Shader
static var _light_shader: Shader

var _veil: ColorRect
var _light: ColorRect
var _dust: GPUParticles2D
var _dim := 0.0
var _goal := 0.0
var _until := 0.0  # (time, in seconds, the lights come back up)
var _spots: Array = []  # [Vector4 now, Vector3 goal, float time it goes out (-1: it stays)] each
var _spot_arr := PackedVector4Array()
var _time := 0.0
var _tint := WARM
var _tint_goal := WARM
var _idle_synced := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_spot_arr.resize(MAX_SPOTS)


func _ready() -> void:
	if _veil_shader == null:
		_veil_shader = Shader.new()
		_veil_shader.code = _VEIL
	if _light_shader == null:
		_light_shader = Shader.new()
		_light_shader.code = _LIGHT
	_veil = _layer(_veil_shader)
	_veil.visible = false
	_light = _layer(_light_shader)
	_light.visible = false
	_build_dust_particles()
	resized.connect(_sync_dust_box)
	_sync_dust_box.call_deferred()


func _build_dust_particles() -> void:
	_dust = GPUParticles2D.new()
	_dust.name = "StageDust"
	_dust.amount = 44
	_dust.lifetime = 8.5
	_dust.preprocess = 6.0
	_dust.texture = Vfx.glow_tex()
	var cmat := CanvasItemMaterial.new()
	cmat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_dust.material = cmat
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(920.0, 290.0, 1.0)
	pm.direction = Vector3(-0.4, 0.7, 0.0)
	pm.spread = 38.0
	pm.initial_velocity_min = 6.0
	pm.initial_velocity_max = 18.0
	pm.gravity = Vector3(0.0, 0.0, 0.0)
	pm.scale_min = 0.035
	pm.scale_max = 0.095
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 0.94, 0.8, 0.24), Color(1, 0.92, 0.78, 0.20), Color(1, 1, 1, 0)])
	var rtex := GradientTexture1D.new()
	rtex.gradient = ramp
	pm.color_ramp = rtex
	_dust.process_material = pm
	_dust.modulate = Color(WARM.r, WARM.g, WARM.b, 0.55)
	add_child(_dust)


func _sync_dust_box() -> void:
	if not is_instance_valid(_dust):
		return
	var w: float = maxf(size.x, 1920.0)
	var h: float = maxf(size.y, 1080.0)
	_dust.position = Vector2(w * 0.5, h * 0.28)
	var pm := _dust.process_material as ParticleProcessMaterial
	if pm != null:
		pm.emission_box_extents = Vector3(w * 0.48, h * 0.27, 1.0)


func _layer(sh: Shader) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = sh
	r.material = mat
	add_child(r)
	return r


## The house lights go down (or stay down) for `sec` seconds, with a spotlight on each point: Vector3(x, y, radius)
## in this node's coordinates. A point already lit keeps its light; every other one lights up where it is, and the
## spotlights no longer wanted linger LINGER seconds, then fade (the next enemy to act gets its own cone).
func focus(points: Array, sec := 1.2, tint := WARM) -> void:
	_tint_goal = tint
	_goal = 1.0
	_until = maxf(_until, _time + sec)
	var kept := {}
	for i in mini(points.size(), MAX_SPOTS):
		var g: Vector3 = points[i]
		var found := -1
		for j in _spots.size():
			var o: Vector4 = _spots[j][0]
			if not kept.has(j) and Vector2(o.x, o.y).distance_to(Vector2(g.x, g.y)) < 60.0:
				found = j
				break
		if found >= 0:
			_spots[found][1] = g
			_spots[found][2] = -1.0
			kept[found] = true
		else:
			_spots.append([Vector4(g.x, g.y, g.z * 0.8, 0.0), g, -1.0])
			kept[_spots.size() - 1] = true
	for j in _spots.size():
		if not kept.has(j) and float(_spots[j][2]) < 0.0:
			_spots[j][2] = _time + LINGER
	while _spots.size() > MAX_SPOTS:  # (too many: the oldest leaving ones go first)
		var drop := 0
		for j in _spots.size():
			if float(_spots[j][2]) >= 0.0:
				drop = j
				break
		_spots.remove_at(drop)


## Keeps the lights down a little longer, on the spots there are.
func hold(sec: float) -> void:
	_until = maxf(_until, _time + sec)
	_goal = 1.0


func _process(d: float) -> void:
	_time += d
	if _time > _until:
		_goal = 0.0
	_dim = move_toward(_dim, _goal, d * (5.0 if _goal > _dim else 1.6))
	var lm := _light.material as ShaderMaterial
	if _dim <= 0.001 and _goal <= 0.0 and _spots.is_empty():
		_veil.visible = false
		_light.visible = false
		if not _idle_synced:
			_idle_synced = true
			if is_instance_valid(_dust):
				_dust.modulate = Color(WARM.r, WARM.g, WARM.b, 0.55)
		return
	_idle_synced = false
	var live_n := 0
	var k := 1.0 - exp(-d * 9.0)
	for i in _spots.size():
		var sp: Array = _spots[i]
		var now: Vector4 = sp[0]
		var g: Vector3 = sp[1]
		var out: float = sp[2]
		var on := out < 0.0 or _time < out
		now = Vector4(lerpf(now.x, g.x, k), lerpf(now.y, g.y, k), lerpf(now.z, g.z, k), move_toward(now.w, 1.0 if on else 0.0, d * (5.0 if on else 3.0)))
		sp[0] = now
		if on or now.w > 0.0:
			_spots[live_n] = sp
			_spot_arr[live_n] = now
			live_n += 1
	_spots.resize(live_n)
	for i in range(live_n, MAX_SPOTS):
		_spot_arr[i] = Vector4.ZERO
	_tint = _tint.lerp(_tint_goal, 1.0 - exp(-d * 6.0))
	var flicker := 1.0 + 0.015 * sin(_time * 13.0) * sin(_time * 7.3)
	var edge_v := 0.18 + dim_boost * 1.5
	var show_fx: bool = _dim > 0.001
	_veil.visible = show_fx
	_light.visible = show_fx
	if show_fx:
		var vm := _veil.material as ShaderMaterial
		vm.set_shader_parameter("size", size)
		vm.set_shader_parameter("dim", _dim * (DIM + dim_boost))
		vm.set_shader_parameter("edge", edge_v)
		vm.set_shader_parameter("spots", _spot_arr)
		vm.set_shader_parameter("count", live_n)
		vm.set_shader_parameter("t", _time)
		lm.set_shader_parameter("size", size)
		lm.set_shader_parameter("dim", _dim * flicker)
		lm.set_shader_parameter("edge", edge_v)
		lm.set_shader_parameter("spots", _spot_arr)
		lm.set_shader_parameter("count", live_n)
		lm.set_shader_parameter("t", _time)
		lm.set_shader_parameter("warm", Vector3(_tint.r, _tint.g, _tint.b))
	if is_instance_valid(_dust):
		_dust.modulate = Color(_tint.r, _tint.g, _tint.b, lerpf(0.55, 1.0, _dim))
	if _dim <= 0.0 and _goal <= 0.0:
		_spots.clear()


## How far down the lights are now (0 up, 1 down).
func level() -> float:
	return _dim
