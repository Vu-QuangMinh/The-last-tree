class_name EnergyPillar
extends Control
## Five procedural 2D energy-pillar VFX built for gl_compatibility (no 2D HDR required):
## 1. Dual-layer ColorRect shaders: a dark backing silhouette (blend_mix) topped by an additive
##    glow shader (blend_add) with 3-tier fake-HDR falloff and soft feathered edges.
## 2. An additive particle overlay drawn via _draw() with soft radial glows.
## Parameters can be adjusted live and auto-saved per preset in data/vfx_pillar_params.json.

enum Style { ARCANE_COIL, EMERALD_STREAM, ASTRAL_RIFT, CRIMSON_CORE, GILDED_VOID }

const PRESETS: Array[Dictionary] = [
	{
		"id": "arcane_coil",
		"name": "Arcane Coil",
		"style": Style.ARCANE_COIL,
		"desc": "Soft purple energy column with bright white-violet core, rising curved coils & dark mist.",
		"primary": Color(0.68, 0.22, 1.0),
		"secondary": Color(0.32, 0.08, 0.72),
		"core": Color(0.97, 0.9, 1.0),
		"back": Color(0.05, 0.02, 0.09),
		"intensity": 1.15,
		"particle_count": 24,
	},
	{
		"id": "emerald_stream",
		"name": "Emerald Stream",
		"style": Style.EMERALD_STREAM,
		"desc": "Soft emerald aura with flowing vertical energy shafts, dark mossy smoke & laser streaks.",
		"primary": Color(0.1, 0.92, 0.36),
		"secondary": Color(0.04, 0.45, 0.16),
		"core": Color(0.82, 1.0, 0.88),
		"back": Color(0.02, 0.06, 0.03),
		"intensity": 1.12,
		"particle_count": 32,
	},
	{
		"id": "astral_rift",
		"name": "Astral Rift",
		"style": Style.ASTRAL_RIFT,
		"desc": "Feathered dark-indigo cosmic rift with dual-scrolling blue-violet nebula & soft stars.",
		"primary": Color(0.14, 0.56, 1.0),
		"secondary": Color(0.48, 0.14, 0.95),
		"core": Color(0.78, 0.94, 1.0),
		"back": Color(0.02, 0.02, 0.08),
		"intensity": 1.18,
		"particle_count": 54,
	},
	{
		"id": "crimson_core",
		"name": "Crimson Core",
		"style": Style.CRIMSON_CORE,
		"desc": "Soft magenta-pink aura with intense dual-pole plasma core, feathered walls & sparks.",
		"primary": Color(1.0, 0.14, 0.48),
		"secondary": Color(0.58, 0.04, 0.22),
		"core": Color(1.0, 0.92, 0.96),
		"back": Color(0.08, 0.01, 0.03),
		"intensity": 1.18,
		"particle_count": 64,
	},
	{
		"id": "gilded_void",
		"name": "Gilded Void",
		"style": Style.GILDED_VOID,
		"desc": "Soft golden aura with inverted dark central spine, warm feathered walls & golden dust.",
		"primary": Color(0.98, 0.78, 0.14),
		"secondary": Color(0.58, 0.42, 0.04),
		"core": Color(1.0, 0.96, 0.72),
		"back": Color(0.04, 0.03, 0.01),
		"intensity": 1.08,
		"particle_count": 140,
	},
]

const PARAM_SPECS: Array[Dictionary] = [
	{"key": "intensity", "group": "Glow & Shape", "label": "Glow Intensity", "min": 0.2, "max": 2.5, "step": 0.02, "default": 1.15},
	{"key": "width", "group": "Glow & Shape", "label": "Pillar Width", "min": 0.5, "max": 1.8, "step": 0.02, "default": 1.0},
	{"key": "softness", "group": "Glow & Shape", "label": "Edge Softness", "min": 0.3, "max": 2.5, "step": 0.05, "default": 1.0},
	{"key": "speed", "group": "Glow & Shape", "label": "Flow Speed", "min": 0.0, "max": 3.0, "step": 0.05, "default": 1.0},
	{"key": "backing_alpha", "group": "Glow & Shape", "label": "Dark Backing", "min": 0.0, "max": 1.0, "step": 0.02, "default": 1.0},
	{"key": "core_strength", "group": "Glow & Shape", "label": "Core / Detail", "min": 0.0, "max": 2.0, "step": 0.05, "default": 1.0},
	{"key": "particle_count", "group": "Particles", "label": "Particle Amount", "min": 0.0, "max": 200.0, "step": 2.0, "default": 32.0, "int": true},
	{"key": "particle_size", "group": "Particles", "label": "Particle Size", "min": 0.3, "max": 2.5, "step": 0.05, "default": 1.0},
	{"key": "particle_alpha", "group": "Particles", "label": "Particle Glow", "min": 0.0, "max": 1.8, "step": 0.05, "default": 1.0},
	{"key": "hue_shift", "group": "Color", "label": "Hue Shift", "min": -0.5, "max": 0.5, "step": 0.01, "default": 0.0},
	{"key": "saturation", "group": "Color", "label": "Saturation", "min": 0.0, "max": 1.5, "step": 0.02, "default": 1.0},
	{"key": "scale_factor", "group": "Scale", "label": "Display Scale", "min": 0.4, "max": 1.4, "step": 0.05, "default": 1.0},
]

const MAX_PARTICLES := 200

static var params_file := "res://data/vfx_pillar_params.json"
static var _saved_params: Dictionary = {}
static var _params_loaded: bool = false
static var _loaded_path: String = ""

const _NOISE_GLSL := """
float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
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
		p = p * 2.07 + vec2(17.1, 31.7);
		a *= 0.5;
	}
	return v;
}
"""

const _TEX_NOISE_GLSL := """
uniform sampler2D noise_tex : repeat_enable, filter_linear;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	return texture(noise_tex, p * 0.16).g;
}

float fbm3(vec2 p) {
	return texture(noise_tex, p * 0.14).r;
}
"""

const _BACK_SHADER_CODE := "shader_type canvas_item;\n" + _TEX_NOISE_GLSL + """
uniform int style = 0;
uniform float t = 0.0;
uniform float appear = 1.0;
uniform float width_scale = 1.0;
uniform float softness = 1.0;
uniform float backing_alpha = 1.0;
uniform vec3 back_col = vec3(0.04, 0.02, 0.08);

void fragment() {
	vec2 uv = UV;
	float soft = clamp(softness, 0.3, 2.5);
	float v_feather = clamp(0.10 + 0.14 * soft, 0.08, 0.45);
	float h_feather = clamp(0.04 + 0.06 * soft, 0.04, 0.22);
	float edge_fade = smoothstep(0.0, h_feather, uv.x) * smoothstep(1.0, 1.0 - h_feather, uv.x)
		* smoothstep(0.02, v_feather, uv.y) * smoothstep(0.98, 1.0 - v_feather, uv.y);

	float n1 = fbm3(vec2(uv.x * 7.0, uv.y * 5.0 - t * 0.65));
	float n2 = fbm3(vec2(uv.x * 11.0 + 4.3, uv.y * 8.0 - t * 1.1));
	float mist = (n1 * 0.65 + n2 * 0.35);

	float half_w = 0.25;
	float mist_w = 0.18;
	float core_dark = 0.0;

	if (style == 0) {
		half_w = 0.21 + 0.08 * mist;
		mist_w = 0.18;
	} else if (style == 1) {
		half_w = 0.25 + 0.09 * mist;
		mist_w = 0.19;
	} else if (style == 2) {
		float norm_y = clamp((uv.y - 0.10) / 0.80, 0.0, 1.0);
		float barrel = 1.0 + 0.14 * sin(norm_y * 3.14159);
		half_w = 0.27 * barrel + 0.08 * mist;
		mist_w = 0.17;
		core_dark = 0.92;
	} else if (style == 3) {
		half_w = 0.27 + 0.06 * mist;
		mist_w = 0.16;
		core_dark = 0.78;
	} else {
		half_w = 0.30 + 0.06 * mist;
		mist_w = 0.16;
		float center_spine = exp(-pow((uv.x - 0.5) / (0.12 * max(0.3, width_scale)), 2.0));
		core_dark = mix(0.58, 0.96, center_spine);
	}

	half_w *= max(0.3, width_scale);
	mist_w *= soft;

	float dx = abs(uv.x - 0.5);
	float body_alpha = 1.0 - smoothstep(half_w - mist_w, half_w + mist_w * 0.85, dx);
	if (style == 0 || style == 1) {
		float side_mask = smoothstep(0.02, half_w * 0.7, dx);
		body_alpha *= mix(0.62, 0.92, side_mask);
	} else {
		body_alpha *= max(0.72, core_dark);
	}

	float alpha = clamp(body_alpha, 0.0, 0.94) * edge_fade * appear * clamp(backing_alpha, 0.0, 1.0);
	vec3 col = mix(back_col * 0.5, back_col, mist);
	if (style == 4) {
		float spine = exp(-pow((uv.x - 0.5) / (0.11 * max(0.3, width_scale)), 2.0));
		col = mix(col, vec3(0.01, 0.008, 0.004), spine * 0.9);
	}
	COLOR = vec4(col, alpha);
}
"""

const _GLOW_SHADER_CODE := "shader_type canvas_item;\nrender_mode blend_add;\n" + _TEX_NOISE_GLSL + """
uniform int style = 0;
uniform float t = 0.0;
uniform float appear = 1.0;
uniform float intensity = 1.1;
uniform float width_scale = 1.0;
uniform float softness = 1.0;
uniform float core_strength = 1.0;
uniform vec3 col_primary = vec3(0.68, 0.22, 1.0);
uniform vec3 col_secondary = vec3(0.32, 0.08, 0.72);
uniform vec3 col_core = vec3(0.97, 0.9, 1.0);

void fragment() {
	vec2 uv = UV;
	float soft = clamp(softness, 0.3, 2.5);
	float w_mul = max(0.3, width_scale);
	float v_feather = clamp(0.08 + 0.16 * soft, 0.08, 0.45);
	float h_feather = clamp(0.04 + 0.06 * soft, 0.04, 0.22);
	float edge_fade = smoothstep(0.0, h_feather, uv.x) * smoothstep(1.0, 1.0 - h_feather, uv.x)
		* smoothstep(0.02, v_feather, uv.y) * smoothstep(0.98, 1.0 - v_feather, uv.y);

	float norm_y = clamp((uv.y - 0.10) / 0.80, 0.0, 1.0);
	float body_mask = smoothstep(0.03, v_feather, uv.y) * smoothstep(0.97, 1.0 - v_feather, uv.y);

	vec3 acc = vec3(0.0);

	if (style == 0) {
		float cyl_w = 0.20 * w_mul;
		float ux = (uv.x - 0.5) / cyl_w;
		float in_cyl = 1.0 - smoothstep(max(0.05, 0.90 - 0.22 * soft), 1.02 + 0.22 * soft, abs(ux));
		float cyl_z = sqrt(max(0.0, 1.0 - min(1.0, ux * ux)));

		float core_beam = exp(-pow(ux * (1.75 / mix(0.65, 1.35, (soft - 0.3) / 2.2)), 2.0)) * 1.05
			+ exp(-pow(ux * 4.0, 2.0)) * 0.85;
		float halo_beam = exp(-pow((uv.x - 0.5) / (0.27 * w_mul * (0.7 + 0.3 * soft)), 2.0)) * 0.36;

		float curve_y = uv.y - cyl_z * 0.022;
		float ring_phase = fract(curve_y * 12.5 + t * 0.85);
		float ring_line = exp(-pow((ring_phase - 0.5) / clamp(0.155 * (0.65 + 0.35 * soft), 0.06, 0.35), 2.0)) * in_cyl;
		float rim_l = exp(-pow((abs(ux) - 0.82) / clamp(0.22 * soft, 0.08, 0.45), 2.0)) * 0.55;

		acc = (col_primary * (halo_beam + rim_l)
			+ mix(col_primary, col_core, 0.62) * (core_beam * 0.72 * core_strength)
			+ mix(col_primary, col_core, 0.78) * (ring_line * 0.85 * core_strength)) * body_mask;
	} else if (style == 1) {
		float cyl_w = 0.24 * w_mul;
		float ux = (uv.x - 0.5) / cyl_w;
		float in_cyl = 1.0 - smoothstep(max(0.05, 0.88 - 0.23 * soft), 1.04 + 0.22 * soft, abs(ux));

		float col_id = floor(uv.x * 34.0);
		float col_sub = fract(uv.x * 34.0);
		float col_rnd = hash21(vec2(col_id, 13.7));
		float scroll_v = 0.8 + col_rnd * 1.35;
		float streak_n = vnoise(vec2(col_id * 1.7, uv.y * 4.0 + t * scroll_v));
		float thin_beam = exp(-pow((col_sub - 0.5) / clamp(0.42 * (0.7 + 0.3 * soft), 0.16, 0.65), 2.0))
			* smoothstep(0.38, 0.90, streak_n);

		float smooth_shafts = 0.5 + 0.5 * sin(ux * 12.0 + vnoise(vec2(ux * 3.0, t * 0.5)) * 2.5);
		float center_glow = exp(-pow(ux * 1.6, 2.0)) * 0.82 + exp(-pow(ux * 3.8, 2.0)) * 0.68;
		float side_rim = exp(-pow((abs(ux) - 0.80) / clamp(0.24 * soft, 0.08, 0.48), 2.0)) * 0.52;

		acc = (col_secondary * (in_cyl * 0.52)
			+ col_primary * (center_glow * 0.65 + smooth_shafts * 0.35 * in_cyl + side_rim)
			+ mix(col_primary, col_core, 0.75) * ((thin_beam * 0.95 * in_cyl + exp(-pow(ux * 4.0, 2.0)) * 0.55) * core_strength)) * body_mask;
	} else if (style == 2) {
		float barrel = 1.0 + 0.13 * sin(norm_y * 3.14159);
		float cyl_w = 0.28 * barrel * w_mul;
		float ux = (uv.x - 0.5) / cyl_w;
		float in_rift = 1.0 - smoothstep(max(0.05, 0.82 - 0.24 * soft), 1.02 + 0.20 * soft, abs(ux));

		vec2 neb_uv1 = vec2(uv.x * 4.2, uv.y * 3.6 - t * 0.18);
		vec2 neb_uv2 = vec2(uv.x * 5.8 + 2.4, uv.y * 4.4 + t * 0.14);
		float n_a = fbm3(neb_uv1);
		float n_b = fbm3(neb_uv2);
		float cloud = smoothstep(0.22, 0.82, n_a * 0.7 + n_b * 0.6);
		float hot_cloud = smoothstep(0.48, 0.90, n_a * n_b * 2.15);

		vec2 star_grid = uv * vec2(48.0, 76.0);
		vec2 sid = floor(star_grid);
		vec2 sf = fract(star_grid) - 0.5;
		float sr = hash21(sid);
		float star = 0.0;
		if (sr > 0.84) {
			vec2 soff = vec2(hash21(sid + 1.3), hash21(sid + 7.9)) - 0.5;
			float sd = length(sf - soff * 0.55);
			float tw = 0.45 + 0.55 * sin(t * (2.5 + sr * 4.0) + sr * 40.0);
			star = exp(-sd * sd * (16.0 / (0.6 + 0.4 * soft))) * tw * 1.25;
		}

		float rim_aura = exp(-pow((abs(ux) - 0.84) / clamp(0.25 * soft, 0.1, 0.48), 2.0)) * 0.34;
		vec3 neb_col = mix(col_primary, col_secondary, smoothstep(0.2, 0.8, n_b)) * cloud * 0.95
			+ mix(col_secondary, col_core, 0.45) * hot_cloud * 0.85 * core_strength
			+ col_core * star * core_strength;
		acc = (neb_col * in_rift + col_primary * rim_aura) * body_mask;
	} else if (style == 3) {
		float cyl_w = 0.275 * w_mul;
		float ux = (uv.x - 0.5) / cyl_w;
		float in_cyl = 1.0 - smoothstep(max(0.05, 0.90 - 0.20 * soft), 1.02 + 0.20 * soft, abs(ux));

		float pole = pow(abs(norm_y - 0.5) * 2.0, 2.4);
		float core_w = mix(0.26, 0.54, pole) * (0.75 + 0.25 * soft);
		float core_plasma = exp(-pow(ux / core_w, 2.0)) * (0.9 + 0.65 * pole);
		float white_core = exp(-pow(ux / (core_w * 0.46), 2.0)) * (0.8 + 0.95 * pole);
		float wobble = 0.92 + 0.08 * sin(uv.y * 22.0 - t * 6.0);

		float fresnel = pow(clamp(abs(ux), 0.0, 1.0), 3.0) * in_cyl;
		float glass_rim = exp(-pow((abs(ux) - 0.88) / clamp(0.16 * soft, 0.06, 0.38), 2.0)) * 0.58;

		acc = (col_secondary * (in_cyl * 0.38)
			+ col_primary * (core_plasma * wobble * 0.85 * core_strength + fresnel * 0.58 + glass_rim)
			+ col_core * (white_core * wobble * 0.82 * core_strength)) * body_mask;
	} else {
		float cyl_w = 0.305 * w_mul;
		float ux = (uv.x - 0.5) / cyl_w;
		float in_cyl = 1.0 - smoothstep(max(0.05, 0.90 - 0.22 * soft), 1.02 + 0.22 * soft, abs(ux));

		float spine_suppress = 1.0 - clamp(0.88 * core_strength, 0.0, 0.98) * exp(-pow(ux / 0.42, 2.0));
		float fresnel = pow(clamp(abs(ux), 0.0, 1.0), 2.2) * in_cyl;
		float side_rim = exp(-pow((abs(ux) - 0.85) / clamp(0.18 * soft, 0.07, 0.40), 2.0)) * 0.65;
		float top_bot_spill = pow(abs(norm_y - 0.5) * 2.0, 2.0) * in_cyl * 0.36;

		acc = (col_secondary * (in_cyl * 0.40 * spine_suppress)
			+ col_primary * ((fresnel * 0.58 + side_rim) * spine_suppress + top_bot_spill)) * body_mask;
	}

	float pulse = 1.0 + 0.25 * (1.0 - appear) * appear * 4.0;
	COLOR = vec4(acc * edge_fade * appear * intensity * pulse, 1.0);
}
"""

static var _back_shader: Shader
static var _glow_shader: Shader

var preset_index: int = 0
var looping: bool = true

var _backing: ColorRect
var _glow: ColorRect
var _particles: Control
var _age: float = 0.0
var _sim_t: float = 0.0
var _appear: float = 1.0
var _params: Dictionary = {}
var _pool: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


static func preset_count() -> int:
	return PRESETS.size()


static func get_preset(idx: int) -> Dictionary:
	return PRESETS[clampi(idx, 0, PRESETS.size() - 1)]


static func default_custom_params(specs: Array[Dictionary], preset: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for spec in specs:
		var k: String = String(spec["key"])
		if preset.has(k):
			out[k] = float(preset[k])
		else:
			out[k] = float(spec["default"])
	return out


static func default_params(idx: int) -> Dictionary:
	return default_custom_params(PARAM_SPECS, get_preset(idx))


static func _ensure_loaded() -> void:
	if _params_loaded and _loaded_path == params_file:
		return
	_params_loaded = true
	_loaded_path = params_file
	_saved_params = {}
	if not FileAccess.file_exists(params_file):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(params_file))
	if parsed is Dictionary:
		_saved_params = parsed


static func get_custom_params(id: String, specs: Array[Dictionary], preset: Dictionary) -> Dictionary:
	_ensure_loaded()
	var out: Dictionary = default_custom_params(specs, preset)
	var saved_raw: Variant = _saved_params.get(id, {})
	if saved_raw is Dictionary:
		var saved: Dictionary = saved_raw
		for k in out:
			if saved.has(k):
				out[k] = float(saved[k])
	return out


static func get_params(idx: int) -> Dictionary:
	var preset: Dictionary = get_preset(idx)
	return get_custom_params(String(preset.get("id", "")), PARAM_SPECS, preset)


static func set_custom_params(id: String, specs: Array[Dictionary], vals: Dictionary) -> void:
	_ensure_loaded()
	if id == "":
		return
	var clean: Dictionary = {}
	for spec in specs:
		var k: String = String(spec["key"])
		if vals.has(k):
			clean[k] = snappedf(float(vals[k]), 0.001)
	_saved_params[id] = clean
	_write_params()


static func set_saved_params(idx: int, vals: Dictionary) -> void:
	var id: String = String(get_preset(idx).get("id", ""))
	set_custom_params(id, PARAM_SPECS, vals)


static func reset_custom_params(id: String, specs: Array[Dictionary], preset: Dictionary) -> Dictionary:
	_ensure_loaded()
	_saved_params.erase(id)
	_write_params()
	return default_custom_params(specs, preset)


static func reset_saved_params(idx: int) -> Dictionary:
	var preset: Dictionary = get_preset(idx)
	return reset_custom_params(String(preset.get("id", "")), PARAM_SPECS, preset)


static func _write_params() -> void:
	var gpath: String = ProjectSettings.globalize_path(params_file)
	var dir_path: String = gpath.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir_path):
		DirAccess.make_dir_recursive_absolute(dir_path)
	var f := FileAccess.open(params_file, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_saved_params, "\t") + "\n")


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

	var noise_t: Texture2D = VfxNoise.pack()
	_backing = ColorRect.new()
	_backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bmat := ShaderMaterial.new()
	bmat.shader = _back_shader
	bmat.set_shader_parameter("noise_tex", noise_t)
	_backing.material = bmat
	add_child(_backing)

	_glow = ColorRect.new()
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var gmat := ShaderMaterial.new()
	gmat.shader = _glow_shader
	gmat.set_shader_parameter("noise_tex", noise_t)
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
	_resize_pool(clampi(int(round(float(_params.get("particle_count", 32.0)))), 0, MAX_PARTICLES))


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

	var inten: float = float(_params.get("intensity", 1.1))
	var width_val: float = float(_params.get("width", 1.0))
	var soft_val: float = float(_params.get("softness", 1.0))
	var back_a: float = float(_params.get("backing_alpha", 1.0))
	var core_val: float = float(_params.get("core_strength", 1.0))

	if is_instance_valid(_backing) and _backing.material is ShaderMaterial:
		var bm := _backing.material as ShaderMaterial
		bm.set_shader_parameter("style", style_val)
		bm.set_shader_parameter("width_scale", width_val)
		bm.set_shader_parameter("softness", soft_val)
		bm.set_shader_parameter("backing_alpha", back_a)
		bm.set_shader_parameter("back_col", Vector3(back_col.r, back_col.g, back_col.b))

	if is_instance_valid(_glow) and _glow.material is ShaderMaterial:
		var gm := _glow.material as ShaderMaterial
		gm.set_shader_parameter("style", style_val)
		gm.set_shader_parameter("intensity", inten)
		gm.set_shader_parameter("width_scale", width_val)
		gm.set_shader_parameter("softness", soft_val)
		gm.set_shader_parameter("core_strength", core_val)
		gm.set_shader_parameter("col_primary", Vector3(primary_col.r, primary_col.g, primary_col.b))
		gm.set_shader_parameter("col_secondary", Vector3(secondary_col.r, secondary_col.g, secondary_col.b))
		gm.set_shader_parameter("col_core", Vector3(core_col.r, core_col.g, core_col.b))


func replay() -> void:
	_age = 0.0
	_appear = 0.0
	_sync_shader_time()


func _init_pool() -> void:
	_pool.clear()
	var count: int = clampi(int(round(float(_params.get("particle_count", 32.0)))), 0, MAX_PARTICLES)
	for i in count:
		_pool.append(_spawn_particle(true))


func _resize_pool(target_count: int) -> void:
	while _pool.size() < target_count:
		_pool.append(_spawn_particle(true))
	if _pool.size() > target_count:
		_pool.resize(target_count)


func _spawn_particle(random_phase: bool) -> Dictionary:
	var age_val: float = _rng.randf() if random_phase else 0.0
	var p: Dictionary = {
		"u": 0.5,
		"v": 0.5,
		"vy": -0.25,
		"vx": 0.0,
		"age": age_val,
		"life": _rng.randf_range(0.8, 1.8),
		"sz": _rng.randf_range(1.5, 3.5),
		"len": 0.0,
		"phase": _rng.randf() * TAU,
		"hot": _rng.randf(),
	}
	match preset_index:
		Style.ARCANE_COIL:
			p["u"] = 0.5 + _rng.randf_range(-0.24, 0.24)
			p["v"] = _rng.randf_range(0.14, 0.86) if random_phase else _rng.randf_range(0.62, 0.86)
			p["vy"] = -_rng.randf_range(0.28, 0.58)
			p["life"] = _rng.randf_range(0.55, 1.1)
			p["len"] = _rng.randf_range(24.0, 56.0)
			p["sz"] = _rng.randf_range(1.6, 2.8)
		Style.EMERALD_STREAM:
			p["u"] = 0.5 + _rng.randf_range(-0.29, 0.29)
			p["v"] = _rng.randf_range(0.14, 0.86) if random_phase else _rng.randf_range(0.66, 0.86)
			p["vy"] = -_rng.randf_range(0.42, 0.95)
			p["life"] = _rng.randf_range(0.45, 0.95)
			p["len"] = _rng.randf_range(28.0, 68.0)
			p["sz"] = _rng.randf_range(1.6, 3.0)
		Style.ASTRAL_RIFT:
			p["u"] = 0.5 + _rng.randfn() * 0.12
			p["v"] = _rng.randf_range(0.14, 0.86)
			p["vy"] = -_rng.randf_range(0.02, 0.07)
			p["vx"] = _rng.randf_range(-0.015, 0.015)
			p["life"] = _rng.randf_range(1.4, 2.8)
			p["sz"] = _rng.randf_range(1.2, 2.8)
		Style.CRIMSON_CORE:
			p["u"] = 0.5 + _rng.randfn() * 0.08
			p["v"] = _rng.randf_range(0.14, 0.86) if random_phase else _rng.randf_range(0.55, 0.86)
			p["vy"] = -_rng.randf_range(0.12, 0.38)
			p["vx"] = _rng.randf_range(-0.02, 0.02)
			p["life"] = _rng.randf_range(0.7, 1.5)
			p["len"] = _rng.randf_range(14.0, 34.0) if _rng.randf() < 0.28 else 0.0
			p["sz"] = _rng.randf_range(1.3, 2.8)
		Style.GILDED_VOID:
			var near_end: bool = _rng.randf() < 0.24
			p["u"] = 0.5 + (_rng.randf_range(-0.26, 0.26) if near_end else _rng.randfn() * 0.08)
			p["v"] = _rng.randf_range(0.14, 0.86)
			p["vy"] = -_rng.randf_range(0.03, 0.11)
			p["vx"] = _rng.randf_range(-0.02, 0.02)
			p["life"] = _rng.randf_range(1.2, 2.6)
			p["sz"] = _rng.randf_range(1.2, 3.2)
	p["u"] = clampf(float(p["u"]), 0.14, 0.86)
	return p


func _process(d: float) -> void:
	_age += d
	var speed_mul: float = maxf(0.0, float(_params.get("speed", 1.0)))
	var sd: float = d * speed_mul
	_sim_t += sd
	_appear = clampf(_age / 0.35, 0.0, 1.0)
	_appear = 1.0 - pow(1.0 - _appear, 3.0)
	_sync_shader_time()

	if sd > 0.0:
		for i in _pool.size():
			var p: Dictionary = _pool[i]
			var life_val: float = float(p["life"])
			var age_val: float = float(p["age"]) + sd / maxf(0.1, life_val)
			var v_val: float = float(p["v"]) + float(p["vy"]) * sd
			var u_val: float = float(p["u"]) + float(p["vx"]) * sd
			if age_val >= 1.0 or v_val < 0.08:
				if looping:
					_pool[i] = _spawn_particle(false)
				else:
					p["age"] = 1.0
			else:
				p["age"] = age_val
				p["u"] = u_val
				p["v"] = v_val
				_pool[i] = p

	if is_instance_valid(_particles):
		_particles.queue_redraw()


func _sync_shader_time() -> void:
	if is_instance_valid(_backing) and _backing.material is ShaderMaterial:
		var bm := _backing.material as ShaderMaterial
		bm.set_shader_parameter("t", _sim_t)
		bm.set_shader_parameter("appear", _appear)
	if is_instance_valid(_glow) and _glow.material is ShaderMaterial:
		var gm := _glow.material as ShaderMaterial
		gm.set_shader_parameter("t", _sim_t)
		gm.set_shader_parameter("appear", _appear)


func _draw_particles() -> void:
	var rect_sz: Vector2 = _particles.size
	if rect_sz.x <= 1.0 or rect_sz.y <= 1.0:
		return
	var p_alpha: float = float(_params.get("particle_alpha", 1.0))
	if p_alpha <= 0.005:
		return

	var preset: Dictionary = PRESETS[preset_index]
	var hue_shift: float = float(_params.get("hue_shift", 0.0))
	var sat_mul: float = float(_params.get("saturation", 1.0))
	var c_prim: Color = _tint_color(preset.get("primary", Color.WHITE), hue_shift, sat_mul)
	var c_core: Color = _tint_color(preset.get("core", Color.WHITE), hue_shift, sat_mul)
	var width_val: float = maxf(0.3, float(_params.get("width", 1.0)))
	var sz_mul: float = float(_params.get("particle_size", 1.0))
	var glow_t: Texture2D = Vfx.glow_tex()

	for p in _pool:
		var tt: float = float(p["age"])
		if tt >= 1.0:
			continue
		var v_norm: float = float(p["v"])
		var env_top: float = clampf((v_norm - 0.08) / 0.16, 0.0, 1.0)
		var env_bot: float = clampf((0.92 - v_norm) / 0.16, 0.0, 1.0)
		var vert_env: float = env_top * env_top * (3.0 - 2.0 * env_top) * env_bot * env_bot * (3.0 - 2.0 * env_bot)
		var fade: float = sin(tt * PI) * _appear * vert_env
		var tw: float = 0.65 + 0.35 * sin(_sim_t * 7.5 + float(p["phase"]))
		var alpha: float = clampf(fade * tw * p_alpha, 0.0, 1.0)
		if alpha <= 0.02:
			continue

		var u_scaled: float = clampf(0.5 + (float(p["u"]) - 0.5) * width_val, 0.06, 0.94)
		var pos := Vector2(u_scaled * rect_sz.x, v_norm * rect_sz.y)
		var sz: float = float(p["sz"]) * (rect_sz.x / 360.0) * sz_mul
		sz = maxf(1.0, sz)
		var col: Color = c_prim.lerp(c_core, float(p["hot"]))

		var streak_len: float = float(p["len"]) * (rect_sz.y / 540.0)
		if streak_len > 1.0:
			var w_outer: float = sz * 4.5
			var h_outer: float = streak_len * 1.35
			_particles.draw_texture_rect(glow_t, Rect2(pos - Vector2(w_outer * 0.5, h_outer * 0.5), Vector2(w_outer, h_outer)), false, Color(col, alpha * 0.42))
			var w_inner: float = sz * 1.9
			var h_inner: float = streak_len * 0.9
			_particles.draw_texture_rect(glow_t, Rect2(pos - Vector2(w_inner * 0.5, h_inner * 0.5), Vector2(w_inner, h_inner)), false, Color(c_core, alpha * 0.78))
		else:
			var halo: float = sz * 4.2
			_particles.draw_texture_rect(glow_t, Rect2(pos - Vector2(halo, halo), Vector2(halo * 2.0, halo * 2.0)), false, Color(c_prim, alpha * 0.42))
			var core_r: float = sz * 1.65
			_particles.draw_texture_rect(glow_t, Rect2(pos - Vector2(core_r, core_r), Vector2(core_r * 2.0, core_r * 2.0)), false, Color(col, alpha * 0.85))
