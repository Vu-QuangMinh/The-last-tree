class_name ExplosionVfx
extends Control
## Three procedural 2D stylized explosion VFX built for gl_compatibility (no 2D HDR required):
## 1. Dual-layer ColorRect shaders: dark smoke/shard backing (blend_mix) topped by an additive
##    glow shader (blend_add) with polar impact spikes, Voronoi cells & elliptical ground rings.
## 2. An additive particle overlay drawn via _draw() exclusively with soft layered Vfx.glow_tex().
## Supports looping detonation cycles, instant replay(), and a Freeze Phase scrubber (0 = auto-loop).

enum Style { ARCANE_VOID_NOVA, INFERNO_DETONATION, CRYO_STORM_SHATTER }

const PRESETS: Array[Dictionary] = [
	{
		"id": "arcane_void_nova",
		"name": "Arcane Void Nova",
		"style": Style.ARCANE_VOID_NOVA,
		"desc": "Purple-magenta hemisphere blast with blazing white core, spike crown & twin ground rings.",
		"primary": Color(0.86, 0.22, 0.96),
		"secondary": Color(0.42, 0.06, 0.72),
		"core": Color(1.0, 0.94, 1.0),
		"back": Color(0.11, 0.02, 0.16),
		"intensity": 1.24,
		"spike_power": 1.10,
		"ring_power": 1.15,
		"particle_count": 58,
	},
	{
		"id": "inferno_detonation",
		"name": "Inferno Detonation",
		"style": Style.INFERNO_DETONATION,
		"desc": "Boiling gold-orange Voronoi fireball, dark smoke shell, crimson spikes & golden ground ring.",
		"primary": Color(1.0, 0.64, 0.10),
		"secondary": Color(0.92, 0.18, 0.04),
		"core": Color(1.0, 0.98, 0.72),
		"back": Color(0.16, 0.04, 0.02),
		"intensity": 1.22,
		"spike_power": 1.20,
		"ring_power": 1.05,
		"particle_count": 68,
	},
	{
		"id": "cryo_storm_shatter",
		"name": "Cryo Storm Shatter",
		"style": Style.CRYO_STORM_SHATTER,
		"desc": "Glacial sapphire-cyan shockwave dome with crystalline fracture veins & frost shard spikes.",
		"primary": Color(0.22, 0.86, 1.0),
		"secondary": Color(0.06, 0.34, 0.86),
		"core": Color(0.94, 1.0, 1.0),
		"back": Color(0.02, 0.06, 0.16),
		"intensity": 1.22,
		"spike_power": 1.15,
		"ring_power": 1.10,
		"particle_count": 60,
	},
]

const PARAM_SPECS: Array[Dictionary] = [
	{"key": "intensity", "group": "Blast & Shape", "label": "Glow Intensity", "min": 0.2, "max": 2.5, "step": 0.02, "default": 1.22},
	{"key": "blast_radius", "group": "Blast & Shape", "label": "Blast Radius", "min": 0.5, "max": 1.45, "step": 0.02, "default": 1.0},
	{"key": "spike_power", "group": "Blast & Shape", "label": "Impact Spikes", "min": 0.0, "max": 2.0, "step": 0.05, "default": 1.0},
	{"key": "ring_power", "group": "Blast & Shape", "label": "Ground Shockwave", "min": 0.0, "max": 2.0, "step": 0.05, "default": 1.0},
	{"key": "softness", "group": "Blast & Shape", "label": "Edge Softness", "min": 0.3, "max": 2.2, "step": 0.05, "default": 0.85},
	{"key": "backing_alpha", "group": "Blast & Shape", "label": "Smoke Backing", "min": 0.0, "max": 1.0, "step": 0.02, "default": 0.92},
	{"key": "speed", "group": "Timing & Detail", "label": "Cycle Speed", "min": 0.1, "max": 2.5, "step": 0.05, "default": 1.0},
	{"key": "freeze_phase", "group": "Timing & Detail", "label": "Freeze Phase (0=Loop)", "min": 0.0, "max": 0.95, "step": 0.01, "default": 0.0},
	{"key": "core_strength", "group": "Timing & Detail", "label": "Core & Voronoi", "min": 0.2, "max": 2.0, "step": 0.05, "default": 1.0},
	{"key": "particle_count", "group": "Particles", "label": "Ember / Debris", "min": 0.0, "max": 180.0, "step": 2.0, "default": 56.0, "int": true},
	{"key": "particle_size", "group": "Particles", "label": "Ember Size", "min": 0.3, "max": 2.5, "step": 0.05, "default": 1.0},
	{"key": "hue_shift", "group": "Color & Scale", "label": "Hue Shift", "min": -0.5, "max": 0.5, "step": 0.01, "default": 0.0},
	{"key": "saturation", "group": "Color & Scale", "label": "Saturation", "min": 0.0, "max": 1.5, "step": 0.02, "default": 1.0},
	{"key": "scale_factor", "group": "Color & Scale", "label": "Display Scale", "min": 0.4, "max": 1.4, "step": 0.05, "default": 1.0},
]

const MAX_PARTICLES := 180
const CYCLE_DUR := 1.40

const _NOISE_GLSL := """
float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	return vec2(hash21(p), hash21(p + vec2(37.2, 19.7)));
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm3(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = p * 2.07 + vec2(15.2, 27.9);
		a *= 0.5;
	}
	return v;
}

vec2 voronoi_f1f2(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float md1 = 8.0;
	float md2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < md1) {
				md2 = md1;
				md1 = d;
			} else if (d < md2) {
				md2 = d;
			}
		}
	}
	return vec2(sqrt(md1), sqrt(md2) - sqrt(md1));
}

float radial_spikes(float ang, float r, float r_inner, float r_outer, float sectors, float seed_v, float aa) {
	float sec = (ang / 3.14159) * sectors;
	float sid = floor(sec);
	float sf = fract(sec) - 0.5;
	float rnd = hash21(vec2(sid, seed_v));
	float jitter = (hash21(vec2(sid, seed_v + 13.7)) - 0.5) * 0.24;
	float tip_r = mix(r_inner * 1.08, r_outer, 0.35 + 0.65 * rnd);
	float prog = clamp((r - r_inner * 0.65) / max(0.03, tip_r - r_inner * 0.65), 0.0, 1.0);
	float half_w = mix(0.24, 0.008, pow(prog, 0.85));
	float in_ang = 1.0 - smoothstep(half_w, half_w + aa * 1.4, abs(sf - jitter));
	float in_rad = smoothstep(r_inner * 0.58, r_inner * 0.85, r) * (1.0 - smoothstep(tip_r - 0.03, tip_r + 0.02, r));
	return in_ang * in_rad * smoothstep(0.18, 0.45, rnd);
}
"""

const _BACK_SHADER_CODE := "shader_type canvas_item;\n" + _NOISE_GLSL + """
uniform int style = 0;
uniform float phase = 0.28;
uniform float t = 0.0;
uniform float blast_radius = 1.0;
uniform float spike_power = 1.0;
uniform float softness = 0.85;
uniform float backing_alpha = 0.92;
uniform vec3 back_col = vec3(0.12, 0.03, 0.14);

void fragment() {
	vec2 uv = UV;
	float soft = clamp(softness, 0.3, 2.2);
	float vig = 1.0 - smoothstep(0.55, 0.96, length((uv - 0.5) * 2.0));
	float edge_fade = smoothstep(0.0, 0.14, uv.x) * smoothstep(1.0, 0.86, uv.x)
		* smoothstep(0.0, 0.14, uv.y) * smoothstep(1.0, 0.86, uv.y) * vig;

	float u = clamp(phase / 0.84, 0.0, 1.0);
	float active_env = smoothstep(0.0, 0.04, phase) * (1.0 - smoothstep(0.72, 0.92, phase));
	float expand = 1.0 - pow(1.0 - clamp(u / 0.24, 0.0, 1.0), 3.2);
	float dissolve = smoothstep(0.45, 0.98, u);

	vec2 p = vec2((uv.x - 0.5) * (680.0 / 560.0), uv.y - 0.77) / max(0.35, blast_radius);
	float r = length(p);
	float ang = atan(-p.y, p.x + 0.0001);
	float hemi = smoothstep(0.84, 0.74, uv.y);

	float smoke_n = fbm3(p * 4.8 + vec2(0.0, t * 0.65 - u * 1.4));
	float dome_r = (0.34 + 0.12 * u) * expand;
	float canopy_d = r - (dome_r + (smoke_n - 0.48) * 0.11);
	float canopy = (1.0 - smoothstep(-0.02, 0.09 + 0.06 * soft, canopy_d)) * hemi;

	// Dark ground shards / spikes around base
	float sp = 0.0;
	if (ang > -0.15 && ang < 3.29 && spike_power > 0.01) {
		sp = radial_spikes(clamp(ang, 0.0, 3.14159), r, dome_r * 0.72, dome_r * (1.15 + 0.45 * spike_power), 16.0, 4.1 + float(style) * 7.3, 0.05 + 0.04 * soft);
	}
	float base_shadow = exp(-pow(p.x / (dome_r * 1.25 + 0.06), 2.0)) * exp(-pow(p.y / 0.055, 2.0));

	float mask = max(canopy * (1.0 - dissolve * 0.75 * smoke_n), max(sp * 0.85 * (1.0 - dissolve), base_shadow * 0.75));
	float alpha = clamp(mask * 0.92, 0.0, 0.93) * edge_fade * active_env * clamp(backing_alpha, 0.0, 1.0);
	vec3 col = mix(back_col * 0.45, back_col * 1.35, smoke_n);
	COLOR = vec4(col, alpha);
}
"""

const _GLOW_SHADER_CODE := "shader_type canvas_item;\nrender_mode blend_add;\n" + _NOISE_GLSL + """
uniform int style = 0;
uniform float phase = 0.28;
uniform float t = 0.0;
uniform float intensity = 1.22;
uniform float blast_radius = 1.0;
uniform float spike_power = 1.0;
uniform float ring_power = 1.0;
uniform float softness = 0.85;
uniform float core_strength = 1.0;
uniform vec3 col_primary = vec3(0.86, 0.22, 0.96);
uniform vec3 col_secondary = vec3(0.42, 0.06, 0.72);
uniform vec3 col_core = vec3(1.0, 0.94, 1.0);

void fragment() {
	vec2 uv = UV;
	float soft = clamp(softness, 0.3, 2.2);
	float aa = 0.025 + 0.055 * soft;
	float vig = 1.0 - smoothstep(0.55, 0.96, length((uv - 0.5) * 2.0));
	float edge_fade = smoothstep(0.0, 0.14, uv.x) * smoothstep(1.0, 0.86, uv.x)
		* smoothstep(0.0, 0.14, uv.y) * smoothstep(1.0, 0.86, uv.y) * vig;

	float u = clamp(phase / 0.84, 0.0, 1.0);
	float active_env = smoothstep(0.0, 0.03, phase) * (1.0 - smoothstep(0.66, 0.88, phase));
	float expand = 1.0 - pow(1.0 - clamp(u / 0.22, 0.0, 1.0), 3.4);
	float dissolve = smoothstep(0.42, 0.96, u);
	float flash = exp(-u * 12.0) * 1.35;

	vec2 p = vec2((uv.x - 0.5) * (680.0 / 560.0), uv.y - 0.77) / max(0.35, blast_radius);
	float r = length(p);
	float ang = atan(-p.y, p.x + 0.0001);
	float hemi = smoothstep(0.82, 0.74, uv.y);
	float dome_r = (0.31 + 0.13 * u) * expand;

	// Perspective ground shockwave rings
	vec2 gp = vec2(p.x * 0.78, p.y * 5.2);
	float gr = length(gp);
	float ring1_r = (0.28 + 0.32 * u) * expand;
	float ring2_r = (0.18 + 0.22 * u) * expand;
	float ring_w = 0.024 + 0.026 * soft;
	float g_ring1 = exp(-pow((gr - ring1_r) / ring_w, 2.0)) * (1.0 - u * 0.65);
	float g_ring2 = exp(-pow((gr - ring2_r) / (ring_w * 0.75), 2.0)) * (1.0 - u * 0.5);
	float ground_rings = (g_ring1 + g_ring2 * 0.65) * ring_power;

	vec3 acc = vec3(0.0);

	if (style == 0) {
		// ARCANE_VOID_NOVA: off-center white core, concentric violet shells, spike crown & ground rings
		vec2 p_core = p - vec2(-0.02, -0.09 * expand);
		float r_core = length(p_core);
		float inner_sphere = exp(-pow(r_core / max(0.03, 0.13 * expand * (0.75 + 0.25 * soft)), 2.0)) * hemi * (1.0 - dissolve * 0.65);
		float mid_shell = (1.0 - smoothstep(dome_r * 0.72 - aa, dome_r * 0.78 + aa, r)) * hemi;
		float outer_arc = exp(-pow((r - dome_r * 1.04) / (0.022 + 0.024 * soft), 2.0)) * hemi * (1.0 - dissolve * 0.8);
		float inner_ring = exp(-pow((r - dome_r * 0.56) / (0.028 + 0.020 * soft), 2.0)) * hemi;

		float n_erode = fbm3(p * 6.5 - vec2(0.0, t * 1.2));
		float shell_body = mid_shell * smoothstep(dissolve * 0.85, dissolve * 0.85 + 0.28, n_erode + 0.35);

		float sp1 = 0.0;
		float sp2 = 0.0;
		if (ang > -0.10 && ang < 3.24 && spike_power > 0.01) {
			sp1 = radial_spikes(clamp(ang, 0.0, 3.14159), r, dome_r * 0.55, dome_r * (1.08 + 0.38 * spike_power), 18.0, 3.7, 0.04 + 0.04 * soft);
			sp2 = radial_spikes(clamp(ang, 0.0, 3.14159), r, dome_r * 0.48, dome_r * (0.95 + 0.24 * spike_power), 12.0, 11.2, 0.05 + 0.04 * soft);
		}
		float halo = exp(-pow(r / (dome_r * 0.92 + 0.07), 2.0)) * hemi * 0.36;

		acc = col_secondary * (halo + shell_body * 0.75 + outer_arc * 0.95 + ground_rings * 0.85)
			+ col_primary * (shell_body * 0.90 + inner_ring * 0.95 + (sp1 + sp2 * 0.7) * 1.05 + ground_rings * 0.75)
			+ col_core * ((inner_sphere * 1.35 + sp2 * 0.65 + flash * exp(-r * 3.5)) * core_strength);
	} else if (style == 1) {
		// INFERNO_DETONATION: boiling Voronoi fireball + cel-shaded flame canopy + crimson spikes
		vec2 vf = voronoi_f1f2(p * 6.2 + vec2(0.0, u * 1.8));
		float f_noise = fbm3(p * 5.4 + vec2(t * 0.4, -u * 2.2));
		float boil = clamp(1.0 - vf.x * 1.15, 0.0, 1.0);

		float radial_f = 1.0 - r / max(0.05, dome_r * (0.95 + 0.32 * f_noise));
		float field = (radial_f + (f_noise - 0.45) * 0.38 - dissolve * 0.62) * hemi;

		float outer_fire = smoothstep(0.08 - aa * 0.5, 0.08 + aa * 0.5, field) * hemi;
		float mid_fire = smoothstep(0.32 - aa * 0.45, 0.32 + aa * 0.45, field + boil * 0.20 * hemi) * hemi;
		float hot_cells = smoothstep(0.56 - aa * 0.4, 0.56 + aa * 0.4, field + boil * 0.34 * hemi) * hemi * (1.0 - dissolve * 0.55);

		float sp_long = 0.0;
		float sp_base = 0.0;
		if (ang > -0.10 && ang < 3.24 && spike_power > 0.01) {
			sp_long = radial_spikes(clamp(ang, 0.0, 3.14159), r, dome_r * 0.68, dome_r * (1.15 + 0.48 * spike_power), 15.0, 9.4, 0.04 + 0.04 * soft);
			sp_base = radial_spikes(clamp(ang, 0.0, 3.14159), r, dome_r * 0.25, dome_r * (0.85 + 0.25 * spike_power), 20.0, 21.8, 0.05 + 0.04 * soft);
		}
		float aura = exp(-pow(r / (dome_r * 0.95 + 0.07), 2.0)) * hemi * 0.38;

		acc = col_secondary * (aura + outer_fire * 0.95 + sp_long * 1.15)
			+ col_primary * (mid_fire * 1.08 + sp_base * 0.85 + ground_rings * 1.05)
			+ col_core * ((hot_cells * 1.25 + ground_rings * 0.45 + flash * exp(-r * 3.2)) * core_strength);
	} else {
		// CRYO_STORM_SHATTER: crystalline Voronoi fracture dome + razor frost spikes + frost rings
		vec2 vf = voronoi_f1f2(p * 7.2 - vec2(0.0, u * 1.1));
		float crack = 1.0 - smoothstep(0.03, 0.16 + 0.06 * soft, vf.y);
		float dome_mask = (1.0 - smoothstep(dome_r * 0.90 - aa, dome_r * 1.02 + aa, r)) * hemi * (1.0 - dissolve * 0.72);
		float rim = exp(-pow((r - dome_r * 0.95) / (0.022 + 0.024 * soft), 2.0)) * hemi * (1.0 - dissolve * 0.65);

		float sp_ice = 0.0;
		if (ang > -0.10 && ang < 3.24 && spike_power > 0.01) {
			sp_ice = radial_spikes(clamp(ang, 0.0, 3.14159), r, dome_r * 0.58, dome_r * (1.18 + 0.44 * spike_power), 19.0, 17.5, 0.035 + 0.035 * soft);
		}
		float core_glow = exp(-pow(r / max(0.04, dome_r * 0.52), 2.0)) * hemi * (1.0 - dissolve * 0.55);
		float halo = exp(-pow(r / (dome_r * 0.95 + 0.07), 2.0)) * hemi * 0.34;

		acc = col_secondary * (halo + dome_mask * 0.65 + ground_rings * 0.80)
			+ col_primary * (dome_mask * 0.55 + rim * 1.05 + crack * dome_mask * 1.05 + sp_ice * 1.10 + ground_rings * 0.85)
			+ col_core * ((core_glow * 1.20 + crack * dome_mask * 0.55 + sp_ice * 0.45 + flash * exp(-r * 3.4)) * core_strength);
	}

	COLOR = vec4(acc * edge_fade * active_env * intensity, 1.0);
}
"""

static var _back_shader: Shader
static var _glow_shader: Shader

var preset_index: int = 0
var looping: bool = true

var _backing: ColorRect
var _glow: ColorRect
var _particles: Control
var _sim_t: float = 0.0
var _phase: float = 0.0
var _prev_phase: float = 0.0
var _params: Dictionary = {}
var _pool: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


static func preset_count() -> int:
	return PRESETS.size()


static func get_preset(idx: int) -> Dictionary:
	return PRESETS[clampi(idx, 0, PRESETS.size() - 1)]


static func get_params(idx: int) -> Dictionary:
	var preset: Dictionary = get_preset(idx)
	return EnergyPillar.get_custom_params(String(preset.get("id", "")), PARAM_SPECS, preset)


static func set_saved_params(idx: int, vals: Dictionary) -> void:
	var id: String = String(get_preset(idx).get("id", ""))
	EnergyPillar.set_custom_params(id, PARAM_SPECS, vals)


static func reset_saved_params(idx: int) -> Dictionary:
	var preset: Dictionary = get_preset(idx)
	return EnergyPillar.reset_custom_params(String(preset.get("id", "")), PARAM_SPECS, preset)


static func _tint_color(base: Color, hue_shift: float, sat_mul: float) -> Color:
	return Color.from_hsv(fposmod(base.h + hue_shift, 1.0), clampf(base.s * sat_mul, 0.0, 1.0), base.v, base.a)


func _init(p_preset := 0) -> void:
	preset_index = clampi(p_preset, 0, PRESETS.size() - 1)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _back_shader == null:
		_back_shader = Shader.new()
		_back_shader.code = _BACK_SHADER_CODE
	if _glow_shader == null:
		_glow_shader = Shader.new()
		_glow_shader.code = _GLOW_SHADER_CODE

	_backing = ColorRect.new()
	_backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bmat := ShaderMaterial.new()
	bmat.shader = _back_shader
	_backing.material = bmat
	add_child(_backing)

	_glow = ColorRect.new()
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var gmat := ShaderMaterial.new()
	gmat.shader = _glow_shader
	_glow.material = gmat
	add_child(_glow)

	_particles = Control.new()
	_particles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_particles.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pmat := CanvasItemMaterial.new()
	pmat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_particles.material = pmat
	_particles.draw.connect(_draw_particles)
	add_child(_particles)

	apply_preset(preset_index)


func apply_preset(idx: int) -> void:
	preset_index = clampi(idx, 0, PRESETS.size() - 1)
	_params = get_params(preset_index)
	_apply_shader_params()
	_init_pool()
	replay()


func apply_params(vals: Dictionary) -> void:
	for k in vals:
		_params[k] = float(vals[k])
	_apply_shader_params()
	_resize_pool(clampi(int(round(float(_params.get("particle_count", 56.0)))), 0, MAX_PARTICLES))
	var freeze_val: float = float(_params.get("freeze_phase", 0.0))
	if freeze_val > 0.005:
		_phase = clampf(freeze_val, 0.02, 0.95)
		_sync_shader_time()


func current_params() -> Dictionary:
	return _params.duplicate()


func _apply_shader_params() -> void:
	var p: Dictionary = PRESETS[preset_index]
	var style_val: int = int(p.get("style", 0))
	var hue_shift: float = float(_params.get("hue_shift", 0.0))
	var sat_mul: float = float(_params.get("saturation", 1.0))

	var primary_col: Color = _tint_color(p.get("primary", Color.WHITE), hue_shift, sat_mul)
	var secondary_col: Color = _tint_color(p.get("secondary", Color.GRAY), hue_shift, sat_mul)
	var core_col: Color = _tint_color(p.get("core", Color.WHITE), hue_shift, sat_mul)
	var back_col: Color = _tint_color(p.get("back", Color.BLACK), hue_shift, sat_mul)

	var inten: float = float(_params.get("intensity", 1.22))
	var rad_val: float = float(_params.get("blast_radius", 1.0))
	var spike_val: float = float(_params.get("spike_power", 1.0))
	var ring_val: float = float(_params.get("ring_power", 1.0))
	var soft_val: float = float(_params.get("softness", 0.85))
	var back_a: float = float(_params.get("backing_alpha", 0.92))
	var core_val: float = float(_params.get("core_strength", 1.0))

	if is_instance_valid(_backing) and _backing.material is ShaderMaterial:
		var bm := _backing.material as ShaderMaterial
		bm.set_shader_parameter("style", style_val)
		bm.set_shader_parameter("blast_radius", rad_val)
		bm.set_shader_parameter("spike_power", spike_val)
		bm.set_shader_parameter("softness", soft_val)
		bm.set_shader_parameter("backing_alpha", back_a)
		bm.set_shader_parameter("back_col", Vector3(back_col.r, back_col.g, back_col.b))

	if is_instance_valid(_glow) and _glow.material is ShaderMaterial:
		var gm := _glow.material as ShaderMaterial
		gm.set_shader_parameter("style", style_val)
		gm.set_shader_parameter("intensity", inten)
		gm.set_shader_parameter("blast_radius", rad_val)
		gm.set_shader_parameter("spike_power", spike_val)
		gm.set_shader_parameter("ring_power", ring_val)
		gm.set_shader_parameter("softness", soft_val)
		gm.set_shader_parameter("core_strength", core_val)
		gm.set_shader_parameter("col_primary", Vector3(primary_col.r, primary_col.g, primary_col.b))
		gm.set_shader_parameter("col_secondary", Vector3(secondary_col.r, secondary_col.g, secondary_col.b))
		gm.set_shader_parameter("col_core", Vector3(core_col.r, core_col.g, core_col.b))


func replay() -> void:
	_sim_t = 0.0
	var freeze_val: float = float(_params.get("freeze_phase", 0.0))
	_phase = clampf(freeze_val, 0.02, 0.95) if freeze_val > 0.005 else 0.01
	_prev_phase = _phase
	_respawn_all_burst()
	_sync_shader_time()


func _init_pool() -> void:
	_pool.clear()
	var count: int = clampi(int(round(float(_params.get("particle_count", 56.0)))), 0, MAX_PARTICLES)
	for i in count:
		_pool.append(_spawn_particle(true))


func _resize_pool(target_count: int) -> void:
	while _pool.size() < target_count:
		_pool.append(_spawn_particle(true))
	if _pool.size() > target_count:
		_pool.resize(target_count)


func _respawn_all_burst() -> void:
	for i in _pool.size():
		_pool[i] = _spawn_particle(false)


func _spawn_particle(random_phase: bool) -> Dictionary:
	var ang: float = _rng.randf_range(-PI + 0.08, -0.08)
	var spd: float = _rng.randf_range(0.28, 0.95)
	var is_streak: bool = _rng.randf() < 0.55
	var p: Dictionary = {
		"u": 0.5 + _rng.randf_range(-0.04, 0.04),
		"v": 0.76 + _rng.randf_range(-0.03, 0.01),
		"vx": cos(ang) * spd * 0.82,
		"vy": sin(ang) * spd,
		"age": _rng.randf_range(0.0, 0.45) if random_phase else 0.0,
		"life": _rng.randf_range(0.45, 1.05),
		"sz": _rng.randf_range(1.6, 3.8),
		"streak": _rng.randf_range(16.0, 44.0) if is_streak else 0.0,
		"phase": _rng.randf() * TAU,
		"hot": _rng.randf(),
	}
	return p


func _process(d: float) -> void:
	var speed_mul: float = maxf(0.05, float(_params.get("speed", 1.0)))
	var sd: float = d * speed_mul
	_sim_t += sd
	var freeze_val: float = float(_params.get("freeze_phase", 0.0))
	var frozen: bool = freeze_val > 0.005

	if frozen:
		_phase = clampf(freeze_val, 0.02, 0.95)
	else:
		var raw_p: float = _sim_t / CYCLE_DUR
		_phase = fposmod(raw_p, 1.0) if looping else clampf(raw_p, 0.0, 1.0)
		if looping and _phase < _prev_phase:
			_respawn_all_burst()
	_prev_phase = _phase
	_sync_shader_time()

	var step_dt: float = sd * (0.28 if frozen else 1.0)
	for i in _pool.size():
		var p: Dictionary = _pool[i]
		var life_val: float = float(p["life"])
		var age_val: float = float(p["age"]) + step_dt / maxf(0.1, life_val)
		if age_val >= 1.0:
			if frozen:
				_pool[i] = _spawn_particle(false)
			else:
				p["age"] = 1.0
				_pool[i] = p
		else:
			var drag_k: float = maxf(0.0, 1.0 - 2.3 * step_dt)
			var vx_val: float = float(p["vx"]) * drag_k
			var vy_val: float = float(p["vy"]) * drag_k + 0.36 * step_dt
			p["vx"] = vx_val
			p["vy"] = vy_val
			p["u"] = float(p["u"]) + vx_val * step_dt
			p["v"] = float(p["v"]) + vy_val * step_dt
			p["age"] = age_val
			_pool[i] = p

	if is_instance_valid(_particles):
		_particles.queue_redraw()


func _sync_shader_time() -> void:
	if is_instance_valid(_backing) and _backing.material is ShaderMaterial:
		var bm := _backing.material as ShaderMaterial
		bm.set_shader_parameter("phase", _phase)
		bm.set_shader_parameter("t", _sim_t)
	if is_instance_valid(_glow) and _glow.material is ShaderMaterial:
		var gm := _glow.material as ShaderMaterial
		gm.set_shader_parameter("phase", _phase)
		gm.set_shader_parameter("t", _sim_t)


func _draw_particles() -> void:
	var rect_sz: Vector2 = _particles.size
	if rect_sz.x <= 1.0 or rect_sz.y <= 1.0:
		return
	var preset: Dictionary = PRESETS[preset_index]
	var hue_shift: float = float(_params.get("hue_shift", 0.0))
	var sat_mul: float = float(_params.get("saturation", 1.0))
	var c_prim: Color = _tint_color(preset.get("primary", Color.WHITE), hue_shift, sat_mul)
	var c_core: Color = _tint_color(preset.get("core", Color.WHITE), hue_shift, sat_mul)
	var rad_mul: float = maxf(0.4, float(_params.get("blast_radius", 1.0)))
	var sz_mul: float = float(_params.get("particle_size", 1.0))
	var glow_t: Texture2D = Vfx.glow_tex()

	for p in _pool:
		var tt: float = float(p["age"])
		if tt >= 1.0:
			continue
		var u_scaled: float = 0.5 + (float(p["u"]) - 0.5) * rad_mul
		var v_scaled: float = 0.77 + (float(p["v"]) - 0.77) * rad_mul
		if u_scaled < 0.05 or u_scaled > 0.95 or v_scaled < 0.05 or v_scaled > 0.90:
			continue
		var env_x: float = clampf((u_scaled - 0.05) / 0.10, 0.0, 1.0) * clampf((0.95 - u_scaled) / 0.10, 0.0, 1.0)
		var env_y: float = clampf((v_scaled - 0.05) / 0.10, 0.0, 1.0) * clampf((0.90 - v_scaled) / 0.10, 0.0, 1.0)
		var fade: float = sin(tt * PI) * (1.0 - tt * 0.45) * env_x * env_y
		var tw: float = 0.72 + 0.28 * sin(_sim_t * 10.0 + float(p["phase"]))
		var alpha: float = clampf(fade * tw, 0.0, 1.0)
		if alpha <= 0.02:
			continue

		var pos := Vector2(u_scaled * rect_sz.x, v_scaled * rect_sz.y)
		var sz: float = maxf(1.2, float(p["sz"]) * (rect_sz.x / 680.0) * sz_mul)
		var col: Color = c_prim.lerp(c_core, float(p["hot"]))
		var streak_len: float = float(p["streak"]) * (rect_sz.x / 680.0) * sz_mul * (1.0 - tt * 0.5)

		if streak_len > 1.5:
			var ang: float = Vector2(float(p["vx"]) * rect_sz.x, float(p["vy"]) * rect_sz.y).angle()
			_particles.draw_set_transform(pos, ang, Vector2.ONE)
			var w_outer: float = streak_len * 1.3
			var h_outer: float = sz * 4.2
			_particles.draw_texture_rect(glow_t, Rect2(Vector2(-w_outer * 0.5, -h_outer * 0.5), Vector2(w_outer, h_outer)), false, Color(col, alpha * 0.44))
			var w_inner: float = streak_len * 0.8
			var h_inner: float = sz * 1.75
			_particles.draw_texture_rect(glow_t, Rect2(Vector2(-w_inner * 0.5, -h_inner * 0.5), Vector2(w_inner, h_inner)), false, Color(c_core, alpha * 0.85))
		else:
			_particles.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var halo: float = sz * 4.2
			_particles.draw_texture_rect(glow_t, Rect2(pos - Vector2(halo, halo), Vector2(halo * 2.0, halo * 2.0)), false, Color(c_prim, alpha * 0.45))
			var core_r: float = sz * 1.65
			_particles.draw_texture_rect(glow_t, Rect2(pos - Vector2(core_r, core_r), Vector2(core_r * 2.0, core_r * 2.0)), false, Color(col, alpha * 0.88))

	_particles.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
