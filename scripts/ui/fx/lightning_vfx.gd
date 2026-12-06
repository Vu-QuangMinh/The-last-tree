class_name LightningVfx
extends Control
## Three procedural 2D stylized lightning-strike VFX built for gl_compatibility (no 2D HDR required):
## 1. Dual-layer ColorRect shaders: dark stormy upward plume backing (blend_mix) topped by an additive
##    glow shader (blend_add) with a 12-segment jagged trunk, forked branches & ground splash spikes.
## 2. An additive particle overlay drawn via _draw() exclusively with soft layered Vfx.glow_tex().

enum Style { SKY_THUNDER_STRIKE, TEMPEST_FORKED_BOLT, VOID_OBLIVION_BOLT }

const PRESETS: Array[Dictionary] = [
	{
		"id": "sky_thunder_strike",
		"name": "Sky Thunder Strike",
		"style": Style.SKY_THUNDER_STRIKE,
		"desc": "Diagonal cyan-blue stepped anime thunderbolt with dark storm plume & ground splash spikes.",
		"primary": Color(0.18, 0.78, 1.0),
		"secondary": Color(0.06, 0.34, 0.88),
		"core": Color(0.94, 0.99, 1.0),
		"back": Color(0.04, 0.08, 0.16),
		"intensity": 1.24,
		"slant": 0.28,
		"jaggedness": 1.05,
		"branch_power": 0.85,
		"ground_splash": 1.25,
		"particle_count": 56,
	},
	{
		"id": "tempest_forked_bolt",
		"name": "Tempest Forked Bolt",
		"style": Style.TEMPEST_FORKED_BOLT,
		"desc": "Heavy golden-amber sky thunderbolt with wide forked side branches & crater flare.",
		"primary": Color(1.0, 0.82, 0.18),
		"secondary": Color(0.92, 0.42, 0.05),
		"core": Color(1.0, 0.99, 0.86),
		"back": Color(0.12, 0.08, 0.02),
		"intensity": 1.24,
		"slant": -0.08,
		"jaggedness": 1.15,
		"branch_power": 1.40,
		"ground_splash": 1.10,
		"particle_count": 62,
	},
	{
		"id": "void_oblivion_bolt",
		"name": "Void Oblivion Bolt",
		"style": Style.VOID_OBLIVION_BOLT,
		"desc": "Twin intertwined violet-magenta rift bolts crashing down with arcane ground shards.",
		"primary": Color(0.76, 0.24, 1.0),
		"secondary": Color(0.38, 0.06, 0.78),
		"core": Color(0.98, 0.92, 1.0),
		"back": Color(0.09, 0.02, 0.15),
		"intensity": 1.26,
		"slant": 0.16,
		"jaggedness": 1.20,
		"branch_power": 1.25,
		"ground_splash": 1.20,
		"particle_count": 64,
	},
]

const PARAM_SPECS: Array[Dictionary] = [
	{"key": "intensity", "group": "Bolt & Arcs", "label": "Glow Intensity", "min": 0.2, "max": 2.5, "step": 0.02, "default": 1.22},
	{"key": "bolt_width", "group": "Bolt & Arcs", "label": "Bolt Thickness", "min": 0.4, "max": 2.0, "step": 0.02, "default": 1.0},
	{"key": "jaggedness", "group": "Bolt & Arcs", "label": "Jaggedness", "min": 0.1, "max": 2.0, "step": 0.05, "default": 1.0},
	{"key": "branch_power", "group": "Bolt & Arcs", "label": "Side Branches", "min": 0.0, "max": 2.0, "step": 0.05, "default": 1.0},
	{"key": "slant", "group": "Bolt & Arcs", "label": "Strike Slant", "min": -0.55, "max": 0.55, "step": 0.02, "default": 0.28},
	{"key": "ground_splash", "group": "Bolt & Arcs", "label": "Ground Splash", "min": 0.0, "max": 2.0, "step": 0.05, "default": 1.15},
	{"key": "speed", "group": "Timing & Backing", "label": "Strike & Flicker", "min": 0.0, "max": 3.0, "step": 0.05, "default": 1.0},
	{"key": "softness", "group": "Timing & Backing", "label": "Glow Softness", "min": 0.3, "max": 2.2, "step": 0.05, "default": 0.85},
	{"key": "backing_alpha", "group": "Timing & Backing", "label": "Storm Backing", "min": 0.0, "max": 1.0, "step": 0.02, "default": 0.90},
	{"key": "particle_count", "group": "Particles", "label": "Spark Amount", "min": 0.0, "max": 180.0, "step": 2.0, "default": 56.0, "int": true},
	{"key": "particle_size", "group": "Particles", "label": "Spark Size", "min": 0.3, "max": 2.5, "step": 0.05, "default": 1.0},
	{"key": "hue_shift", "group": "Color & Scale", "label": "Hue Shift", "min": -0.5, "max": 0.5, "step": 0.01, "default": 0.0},
	{"key": "saturation", "group": "Color & Scale", "label": "Saturation", "min": 0.0, "max": 1.5, "step": 0.02, "default": 1.0},
	{"key": "scale_factor", "group": "Color & Scale", "label": "Display Scale", "min": 0.4, "max": 1.4, "step": 0.05, "default": 1.0},
]

const MAX_PARTICLES := 180

const _BOLT_GLSL := """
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
		p = p * 2.06 + vec2(14.7, 25.3);
		a *= 0.5;
	}
	return v;
}

float sd_seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(0.0001, dot(ba, ba)), 0.0, 1.0);
	return length(pa - ba * h);
}

vec2 bolt_vertex(int idx, float top_x, float bot_x, float jag, float tick, float seed_off) {
	float f = float(idx) / 12.0;
	float y = mix(0.08, 0.80, f);
	float base_x = mix(top_x, bot_x, f);
	float env = sin(f * 3.14159);
	float step_j = (hash21(vec2(float(idx), tick + seed_off)) - 0.5) * 2.0;
	float step_big = (hash21(vec2(floor(float(idx) * 0.5), tick * 0.5 + seed_off + 9.1)) - 0.5) * 2.0;
	float off_x = (step_j * 0.62 + step_big * 0.48) * 0.145 * jag * env;
	return vec2(base_x + off_x, y);
}

float splash_spikes(vec2 p_rel, float splash_scale, float tick, float soft) {
	float r = length(p_rel);
	float ang = atan(-p_rel.y, p_rel.x + 0.0001);
	if (ang < 0.16 || ang > 2.98) {
		return 0.0;
	}
	float sec = ((ang - 0.16) / 2.82) * 14.0;
	float sid = floor(sec);
	float sf = fract(sec) - 0.5;
	float rnd = hash21(vec2(sid, tick * 0.35 + 4.2));
	float tip = (0.14 + 0.24 * rnd) * max(0.2, splash_scale);
	float prog = clamp(r / max(0.03, tip), 0.0, 1.0);
	float hw = mix(0.26, 0.012, pow(prog, 0.8));
	float aa = 0.05 + 0.05 * soft;
	float in_a = 1.0 - smoothstep(hw, hw + aa, abs(sf));
	float in_r = smoothstep(0.01, 0.05, r) * (1.0 - smoothstep(tip - 0.03, tip + 0.02, r));
	return in_a * in_r * smoothstep(0.15, 0.45, rnd);
}
"""

const _BACK_SHADER_CODE := "shader_type canvas_item;\n" + _BOLT_GLSL + """
uniform float t = 0.0;
uniform float surge = 1.0;
uniform float slant = 0.28;
uniform float ground_splash = 1.15;
uniform float softness = 0.85;
uniform float backing_alpha = 0.90;
uniform vec3 back_col = vec3(0.04, 0.08, 0.16);

void fragment() {
	vec2 uv = UV;
	float soft = clamp(softness, 0.3, 2.2);
	float vig = 1.0 - smoothstep(0.58, 0.96, length((uv - 0.5) * 2.0));
	float edge_fade = smoothstep(0.0, 0.15, uv.x) * smoothstep(1.0, 0.85, uv.x)
		* smoothstep(0.0, 0.12, uv.y) * smoothstep(1.0, 0.88, uv.y) * vig;

	float top_x = 0.5 + slant * 0.40;
	float bot_x = 0.5 - slant * 0.20;
	float axis_x = mix(top_x, bot_x, clamp((uv.y - 0.08) / 0.72, 0.0, 1.0));

	float mist = fbm3(vec2(uv.x * 5.2, uv.y * 4.5 + t * 0.9));
	float bolt_shadow = exp(-pow((uv.x - axis_x) / (0.14 + 0.06 * soft), 2.0))
		* smoothstep(0.08, 0.25, uv.y) * smoothstep(0.90, 0.76, uv.y);

	// Upward dark stormy jagged impact plume behind the splash
	vec2 gp = vec2((uv.x - bot_x) * (580.0 / 660.0), uv.y - 0.80);
	float plume_w = mix(0.24, 0.34, clamp(ground_splash * 0.5, 0.0, 1.0));
	float plume_h = clamp((0.82 - uv.y) / 0.48, 0.0, 1.0);
	float jag_edge = (mist - 0.45) * 0.14;
	float plume = (1.0 - smoothstep(plume_w * (1.0 - plume_h * 0.45) + jag_edge - 0.06, plume_w + 0.10 + 0.05 * soft, abs(gp.x)))
		* smoothstep(0.88, 0.78, uv.y) * smoothstep(0.26, 0.62, uv.y);
	float base_crack = exp(-pow(gp.x / 0.30, 2.0)) * exp(-pow(gp.y / 0.06, 2.0));

	float mask = max(bolt_shadow * 0.78, max(plume * 0.92, base_crack * 0.85));
	float alpha = clamp(mask, 0.0, 0.92) * edge_fade * (0.65 + 0.35 * surge) * clamp(backing_alpha, 0.0, 1.0);
	vec3 col = mix(back_col * 0.5, back_col * 1.35, mist);
	COLOR = vec4(col, alpha);
}
"""

const _GLOW_SHADER_CODE := "shader_type canvas_item;\nrender_mode blend_add;\n" + _BOLT_GLSL + """
uniform int style = 0;
uniform float t = 0.0;
uniform float surge = 1.0;
uniform float intensity = 1.22;
uniform float bolt_width = 1.0;
uniform float jaggedness = 1.0;
uniform float branch_power = 1.0;
uniform float slant = 0.28;
uniform float ground_splash = 1.15;
uniform float softness = 0.85;
uniform vec3 col_primary = vec3(0.18, 0.78, 1.0);
uniform vec3 col_secondary = vec3(0.06, 0.34, 0.88);
uniform vec3 col_core = vec3(0.94, 0.99, 1.0);

void fragment() {
	vec2 uv = UV;
	float soft = clamp(softness, 0.3, 2.2);
	float vig = 1.0 - smoothstep(0.58, 0.96, length((uv - 0.5) * 2.0));
	float edge_fade = smoothstep(0.0, 0.15, uv.x) * smoothstep(1.0, 0.85, uv.x)
		* smoothstep(0.0, 0.12, uv.y) * smoothstep(1.0, 0.88, uv.y) * vig;

	float aspect = 580.0 / 660.0;
	vec2 p = vec2(uv.x * aspect, uv.y);
	float top_x = 0.5 + slant * 0.40;
	float bot_x = 0.5 - slant * 0.20;
	float tick = floor(t * 14.0);
	float jag = max(0.08, jaggedness);
	float bw = max(0.35, bolt_width) * (0.85 + 0.32 * surge);

	// Main 12-segment stepped trunk
	float trunk_glow = 0.0;
	float trunk_core = 0.0;
	float aura_dist = 10.0;
	vec2 prev_v = bolt_vertex(0, top_x, bot_x, jag, tick, 1.3);
	for (int i = 1; i <= 12; i++) {
		vec2 cur_v = bolt_vertex(i, top_x, bot_x, jag, tick, 1.3);
		float d = sd_seg(p, vec2(prev_v.x * aspect, prev_v.y), vec2(cur_v.x * aspect, cur_v.y));
		float f = float(i) / 12.0;
		// Anime lightning swells dramatically near impact and varies per segment
		float seg_var = 0.75 + 0.55 * hash21(vec2(float(i), tick + 23.1));
		float seg_w = mix(0.008, 0.023, pow(f, 1.25)) * bw * seg_var;
		trunk_glow = max(trunk_glow, exp(-d / (seg_w * (1.85 + 0.75 * soft))));
		trunk_core = max(trunk_core, exp(-pow(d / (seg_w * 0.72), 2.0)));
		aura_dist = min(aura_dist, d);
		prev_v = cur_v;
	}

	// Optional second intertwined rift bolt for VOID_OBLIVION_BOLT
	float twin_glow = 0.0;
	float twin_core = 0.0;
	if (style == 2) {
		vec2 pv2 = bolt_vertex(0, top_x - 0.06, bot_x, jag * 1.15, tick, 41.7);
		for (int i = 1; i <= 12; i++) {
			vec2 cv2 = bolt_vertex(i, top_x - 0.06, bot_x, jag * 1.15, tick, 41.7);
			float d2 = sd_seg(p, vec2(pv2.x * aspect, pv2.y), vec2(cv2.x * aspect, cv2.y));
			float w2 = 0.011 * bw;
			twin_glow = max(twin_glow, exp(-d2 / (w2 * (1.7 + 0.6 * soft))));
			twin_core = max(twin_core, exp(-pow(d2 / (w2 * 0.65), 2.0)));
			pv2 = cv2;
		}
	}

	// Three forked side branches splitting off nodes 3, 6, 9
	float br_glow = 0.0;
	float br_core = 0.0;
	if (branch_power > 0.02) {
		for (int b = 0; b < 3; b++) {
			int anchor_idx = 3 + b * 3;
			vec2 root = bolt_vertex(anchor_idx, top_x, bot_x, jag, tick, 1.3);
			float side_dir = (b == 1) ? -1.0 : 1.0;
			if (hash21(vec2(float(b), tick + 71.0)) > 0.65) {
				side_dir = -side_dir;
			}
			vec2 bp0 = root;
			for (int k = 1; k <= 4; k++) {
				float fk = float(k) / 4.0;
				float jx = (hash21(vec2(float(b * 7 + k), tick + 19.3)) - 0.35) * 0.08 * jag;
				vec2 bp1 = bp0 + vec2((side_dir * 0.055 + jx) * (0.65 + 0.35 * branch_power), 0.048);
				float db = sd_seg(p, vec2(bp0.x * aspect, bp0.y), vec2(bp1.x * aspect, bp1.y));
				float wb = mix(0.009, 0.003, fk) * bw;
				br_glow = max(br_glow, exp(-db / (wb * (1.8 + 0.6 * soft))) * (1.0 - fk * 0.45));
				br_core = max(br_core, exp(-pow(db / max(0.002, wb * 0.62), 2.0)) * (1.0 - fk * 0.4));
				bp0 = bp1;
			}
		}
		br_glow *= clamp(branch_power, 0.0, 1.8);
		br_core *= clamp(branch_power, 0.0, 1.8);
	}

	// Ground impact fracture line & upward splash spikes at (bot_x, 0.80)
	vec2 gp = vec2((uv.x - bot_x) * aspect, uv.y - 0.80);
	float splash_mask = 0.0;
	float fracture = 0.0;
	float impact_glow = 0.0;
	if (ground_splash > 0.01) {
		splash_mask = splash_spikes(gp, ground_splash, tick, soft) * clamp(ground_splash, 0.0, 1.8);
		float crack_y = (vnoise(vec2(uv.x * 26.0, tick * 0.25)) - 0.5) * 0.025;
		float crack_len = 0.20 * clamp(ground_splash, 0.4, 1.6);
		float in_crack = exp(-pow(gp.x / crack_len, 2.0));
		fracture = exp(-pow((gp.y - crack_y) / (0.012 + 0.010 * soft), 2.0)) * in_crack * clamp(ground_splash, 0.0, 1.6);
		impact_glow = exp(-dot(gp * vec2(0.85, 1.85), gp * vec2(0.85, 1.85)) * 18.0) * clamp(ground_splash, 0.0, 1.6);
	}

	float aura = exp(-aura_dist / (0.052 + 0.032 * soft)) * 0.34;
	float sky_glow = exp(-dot(p - vec2(top_x * aspect, 0.12), p - vec2(top_x * aspect, 0.12)) * 34.0) * 0.28;

	vec3 acc = col_secondary * (aura + sky_glow + impact_glow * 0.85 + splash_mask * 0.55)
		+ col_primary * (trunk_glow * 1.05 + twin_glow * 0.85 + br_glow * 0.88 + splash_mask * 1.15 + fracture * 0.95)
		+ col_core * (trunk_core * 1.25 + twin_core * 0.95 + br_core * 0.80 + fracture * 0.85 + impact_glow * 0.65);

	float flicker = 0.84 + 0.16 * hash21(vec2(tick, 91.7));
	float surge_mul = 0.78 + 0.52 * surge;
	COLOR = vec4(acc * edge_fade * intensity * flicker * surge_mul, 1.0);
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
var _surge_age: float = 0.0
var _surge: float = 1.0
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
	var bw_val: float = float(_params.get("bolt_width", 1.0))
	var jag_val: float = float(_params.get("jaggedness", 1.0))
	var br_val: float = float(_params.get("branch_power", 1.0))
	var slant_val: float = float(_params.get("slant", 0.28))
	var splash_val: float = float(_params.get("ground_splash", 1.15))
	var soft_val: float = float(_params.get("softness", 0.85))
	var back_a: float = float(_params.get("backing_alpha", 0.90))

	if is_instance_valid(_backing) and _backing.material is ShaderMaterial:
		var bm := _backing.material as ShaderMaterial
		bm.set_shader_parameter("slant", slant_val)
		bm.set_shader_parameter("ground_splash", splash_val)
		bm.set_shader_parameter("softness", soft_val)
		bm.set_shader_parameter("backing_alpha", back_a)
		bm.set_shader_parameter("back_col", Vector3(back_col.r, back_col.g, back_col.b))

	if is_instance_valid(_glow) and _glow.material is ShaderMaterial:
		var gm := _glow.material as ShaderMaterial
		gm.set_shader_parameter("style", style_val)
		gm.set_shader_parameter("intensity", inten)
		gm.set_shader_parameter("bolt_width", bw_val)
		gm.set_shader_parameter("jaggedness", jag_val)
		gm.set_shader_parameter("branch_power", br_val)
		gm.set_shader_parameter("slant", slant_val)
		gm.set_shader_parameter("ground_splash", splash_val)
		gm.set_shader_parameter("softness", soft_val)
		gm.set_shader_parameter("col_primary", Vector3(primary_col.r, primary_col.g, primary_col.b))
		gm.set_shader_parameter("col_secondary", Vector3(secondary_col.r, secondary_col.g, secondary_col.b))
		gm.set_shader_parameter("col_core", Vector3(core_col.r, core_col.g, core_col.b))


func replay() -> void:
	_surge_age = 0.0
	_surge = 1.0
	for i in _pool.size():
		_pool[i] = _spawn_particle(false)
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


func _spawn_particle(random_phase: bool) -> Dictionary:
	var slant_val: float = float(_params.get("slant", 0.28))
	var top_x: float = 0.5 + slant_val * 0.40
	var bot_x: float = 0.5 - slant_val * 0.20
	var from_ground: bool = _rng.randf() < 0.72
	var u0: float
	var v0: float
	var vx0: float
	var vy0: float
	if from_ground:
		u0 = bot_x + _rng.randf_range(-0.18, 0.18)
		v0 = 0.80 + _rng.randf_range(-0.04, 0.02)
		var ang: float = _rng.randf_range(-PI + 0.18, -0.18)
		var spd: float = _rng.randf_range(0.32, 0.95)
		vx0 = cos(ang) * spd * 0.75
		vy0 = sin(ang) * spd
	else:
		var frac: float = _rng.randf_range(0.15, 0.78)
		u0 = lerpf(top_x, bot_x, frac) + _rng.randf_range(-0.08, 0.08)
		v0 = lerpf(0.08, 0.80, frac)
		vx0 = _rng.randf_range(-0.35, 0.35)
		vy0 = _rng.randf_range(-0.25, 0.35)

	return {
		"u": clampf(u0, 0.08, 0.92),
		"v": clampf(v0, 0.08, 0.86),
		"vx": vx0,
		"vy": vy0,
		"age": _rng.randf() if random_phase else 0.0,
		"life": _rng.randf_range(0.28, 0.80),
		"sz": _rng.randf_range(1.4, 3.2),
		"streak": _rng.randf_range(16.0, 46.0) if _rng.randf() < 0.65 else 0.0,
		"phase": _rng.randf() * TAU,
		"hot": _rng.randf(),
	}


func _process(d: float) -> void:
	var speed_mul: float = maxf(0.0, float(_params.get("speed", 1.0)))
	var sd: float = d * speed_mul
	_sim_t += sd
	_surge_age += d
	if looping and _surge_age >= 1.15:
		_surge_age = fposmod(_surge_age, 1.15)
	_surge = exp(-_surge_age * 4.5)
	_sync_shader_time()

	if sd > 0.0:
		for i in _pool.size():
			var p: Dictionary = _pool[i]
			var life_val: float = float(p["life"])
			var age_val: float = float(p["age"]) + sd / maxf(0.1, life_val)
			var u_val: float = float(p["u"]) + float(p["vx"]) * sd
			var v_val: float = float(p["v"]) + float(p["vy"]) * sd
			if age_val >= 1.0 or u_val < 0.06 or u_val > 0.94 or v_val < 0.06 or v_val > 0.88:
				if looping:
					_pool[i] = _spawn_particle(false)
				else:
					p["age"] = 1.0
					_pool[i] = p
			else:
				p["age"] = age_val
				p["u"] = u_val
				p["v"] = v_val
				p["vy"] = float(p["vy"]) + 0.55 * sd
				_pool[i] = p

	if is_instance_valid(_particles):
		_particles.queue_redraw()


func _sync_shader_time() -> void:
	if is_instance_valid(_backing) and _backing.material is ShaderMaterial:
		var bm := _backing.material as ShaderMaterial
		bm.set_shader_parameter("t", _sim_t)
		bm.set_shader_parameter("surge", _surge)
	if is_instance_valid(_glow) and _glow.material is ShaderMaterial:
		var gm := _glow.material as ShaderMaterial
		gm.set_shader_parameter("t", _sim_t)
		gm.set_shader_parameter("surge", _surge)


func _draw_particles() -> void:
	var rect_sz: Vector2 = _particles.size
	if rect_sz.x <= 1.0 or rect_sz.y <= 1.0:
		return
	var preset: Dictionary = PRESETS[preset_index]
	var hue_shift: float = float(_params.get("hue_shift", 0.0))
	var sat_mul: float = float(_params.get("saturation", 1.0))
	var c_prim: Color = _tint_color(preset.get("primary", Color.WHITE), hue_shift, sat_mul)
	var c_core: Color = _tint_color(preset.get("core", Color.WHITE), hue_shift, sat_mul)
	var sz_mul: float = float(_params.get("particle_size", 1.0))
	var glow_t: Texture2D = Vfx.glow_tex()

	for p in _pool:
		var tt: float = float(p["age"])
		if tt >= 1.0:
			continue
		var u_norm: float = float(p["u"])
		var v_norm: float = float(p["v"])
		var env_x: float = clampf((u_norm - 0.06) / 0.10, 0.0, 1.0) * clampf((0.94 - u_norm) / 0.10, 0.0, 1.0)
		var env_y: float = clampf((v_norm - 0.06) / 0.10, 0.0, 1.0) * clampf((0.88 - v_norm) / 0.10, 0.0, 1.0)
		var fade: float = sin(tt * PI) * (0.72 + 0.28 * _surge) * env_x * env_y
		var tw: float = 0.60 + 0.40 * sin(_sim_t * 14.0 + float(p["phase"]))
		var alpha: float = clampf(fade * tw, 0.0, 1.0)
		if alpha <= 0.02:
			continue

		var pos := Vector2(u_norm * rect_sz.x, v_norm * rect_sz.y)
		var sz: float = maxf(1.2, float(p["sz"]) * (rect_sz.x / 580.0) * sz_mul)
		var col: Color = c_prim.lerp(c_core, float(p["hot"]))
		var streak_len: float = float(p["streak"]) * (rect_sz.y / 660.0) * sz_mul

		if streak_len > 1.5:
			var ang: float = Vector2(float(p["vx"]) * rect_sz.x, float(p["vy"]) * rect_sz.y).angle()
			_particles.draw_set_transform(pos, ang, Vector2.ONE)
			var w_outer: float = streak_len * 1.3
			var h_outer: float = sz * 4.0
			_particles.draw_texture_rect(glow_t, Rect2(Vector2(-w_outer * 0.5, -h_outer * 0.5), Vector2(w_outer, h_outer)), false, Color(col, alpha * 0.44))
			var w_inner: float = streak_len * 0.85
			var h_inner: float = sz * 1.75
			_particles.draw_texture_rect(glow_t, Rect2(Vector2(-w_inner * 0.5, -h_inner * 0.5), Vector2(w_inner, h_inner)), false, Color(c_core, alpha * 0.86))
		else:
			_particles.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var halo: float = sz * 4.2
			_particles.draw_texture_rect(glow_t, Rect2(pos - Vector2(halo, halo), Vector2(halo * 2.0, halo * 2.0)), false, Color(c_prim, alpha * 0.45))
			var core_r: float = sz * 1.65
			_particles.draw_texture_rect(glow_t, Rect2(pos - Vector2(core_r, core_r), Vector2(core_r * 2.0, core_r * 2.0)), false, Color(col, alpha * 0.88))

	_particles.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
