class_name CraftedVfx
extends Control
## Next-gen AAA-style 2D VFX showcase (Texture/Flipbook + Erosion/ColorRamp Shader + GPUParticles2D).
## Zero per-frame CPU _draw() loops and zero per-pixel FBM/Voronoi shader loops:
## - Single master shader reading pre-baked sheets (flipbook, lightning variants, brush slash, impact ring)
##   combined with a shared seamless RGBA noise pack for UV warp, alpha erosion & thermal color ramping.
## - True GPU particles (GPUParticles2D) for embers, sparks and residual smoke (1 draw call per layer, ~0% CPU).
## Compatible with gl_compatibility right now and ready to gain automatic HDR bloom under Forward+.

enum Style { INFERNO_NOVA_PRO, TEMPEST_STRIKE_PRO, CRIMSON_SLASH_PRO }

const PRESETS: Array[Dictionary] = [
	{
		"id": "inferno_nova_pro",
		"name": "Inferno Nova (Pro)",
		"style": Style.INFERNO_NOVA_PRO,
		"desc": "4x4 blended fire flipbook + noise erosion + thermal ramp + textured shockwave + GPU embers/smoke.",
		"primary": Color(1.0, 0.56, 0.12),
		"secondary": Color(0.86, 0.14, 0.04),
		"core": Color(1.0, 0.98, 0.80),
		"back": Color(0.09, 0.03, 0.02),
		"intensity": 1.32,
		"erosion": 1.0,
		"distortion": 0.85,
		"backing_alpha": 0.90,
		"speed": 1.0,
	},
	{
		"id": "tempest_strike_pro",
		"name": "Tempest Strike (Pro)",
		"style": Style.TEMPEST_STRIKE_PRO,
		"desc": "Pre-baked forked lightning variants (0 shader loops) + Voronoi ground cracks + double-strobe + GPU arcs.",
		"primary": Color(0.24, 0.82, 1.0),
		"secondary": Color(0.08, 0.32, 0.94),
		"core": Color(0.96, 1.0, 1.0),
		"back": Color(0.03, 0.06, 0.14),
		"intensity": 1.36,
		"erosion": 0.85,
		"distortion": 0.70,
		"backing_alpha": 0.86,
		"speed": 1.0,
	},
	{
		"id": "crimson_slash_pro",
		"name": "Crimson Moon Slash (Pro)",
		"style": Style.CRIMSON_SLASH_PRO,
		"desc": "Painterly brush crescent slash with directional wipe, noise-eroded wake, glint & GPU blade sparks.",
		"primary": Color(1.0, 0.18, 0.36),
		"secondary": Color(0.55, 0.04, 0.22),
		"core": Color(1.0, 0.94, 0.95),
		"back": Color(0.08, 0.01, 0.04),
		"intensity": 1.34,
		"erosion": 1.05,
		"distortion": 0.75,
		"backing_alpha": 0.88,
		"speed": 1.0,
	},
]

const PARAM_SPECS: Array[Dictionary] = [
	{"key": "intensity", "group": "Shader & Light", "label": "Glow Intensity", "min": 0.3, "max": 2.5, "step": 0.02, "default": 1.32},
	{"key": "erosion", "group": "Shader & Light", "label": "Edge Erosion", "min": 0.2, "max": 1.8, "step": 0.05, "default": 1.0},
	{"key": "distortion", "group": "Shader & Light", "label": "Noise Warp", "min": 0.0, "max": 2.0, "step": 0.05, "default": 0.8},
	{"key": "backing_alpha", "group": "Shader & Light", "label": "Dark Contrast", "min": 0.0, "max": 1.0, "step": 0.02, "default": 0.88},
	{"key": "speed", "group": "Timing", "label": "Play Speed", "min": 0.15, "max": 2.5, "step": 0.05, "default": 1.0},
	{"key": "freeze_phase", "group": "Timing", "label": "Freeze Phase (0=Loop)", "min": 0.0, "max": 0.96, "step": 0.01, "default": 0.0},
	{"key": "particle_scale", "group": "GPU Particles", "label": "Spark Scale", "min": 0.3, "max": 2.2, "step": 0.05, "default": 1.0},
	{"key": "particle_alpha", "group": "GPU Particles", "label": "Spark Glow", "min": 0.0, "max": 1.8, "step": 0.05, "default": 1.0},
	{"key": "hue_shift", "group": "Color & Scale", "label": "Hue Shift", "min": -0.5, "max": 0.5, "step": 0.01, "default": 0.0},
	{"key": "saturation", "group": "Color & Scale", "label": "Saturation", "min": 0.0, "max": 1.5, "step": 0.02, "default": 1.0},
	{"key": "scale_factor", "group": "Color & Scale", "label": "Display Scale", "min": 0.4, "max": 1.4, "step": 0.05, "default": 1.0},
]

const CYCLE_DUR := 1.45

## Single-pass master shader (normal alpha blend for dark smoke/ink backing + luminous color-ramped
## emissive body composited cleanly in one draw call, zero loops, pure texture lookups).
const _MASTER_SHADER_CODE := """
shader_type canvas_item;

uniform int style = 0;
uniform float phase = 0.25;
uniform float t = 0.0;
uniform float intensity = 1.32;
uniform float erosion = 1.0;
uniform float distortion = 0.8;
uniform float backing_alpha = 0.88;
uniform vec3 col_primary = vec3(1.0, 0.56, 0.12);
uniform vec3 col_secondary = vec3(0.86, 0.14, 0.04);
uniform vec3 col_core = vec3(1.0, 0.98, 0.80);
uniform vec3 col_back = vec3(0.09, 0.03, 0.02);

uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform sampler2D fire_sheet : filter_linear;
uniform sampler2D bolt_sheet : filter_linear;
uniform sampler2D slash_tex : filter_linear;
uniform sampler2D impact_tex : filter_linear;

vec4 sample_flipbook_4x4(sampler2D sheet, vec2 uv, float frame_f) {
	float f_clamped = clamp(frame_f, 0.0, 15.0);
	float f0 = floor(f_clamped);
	float f1 = min(15.0, f0 + 1.0);
	float frac = fract(f_clamped);
	vec2 cell = vec2(0.25, 0.25);
	vec2 uv0 = (vec2(mod(f0, 4.0), floor(f0 * 0.25)) + clamp(uv, 0.002, 0.998)) * cell;
	vec2 uv1 = (vec2(mod(f1, 4.0), floor(f1 * 0.25)) + clamp(uv, 0.002, 0.998)) * cell;
	return mix(texture(sheet, uv0), texture(sheet, uv1), frac);
}

void fragment() {
	vec2 uv = UV;
	float edge_fade = smoothstep(0.0, 0.10, uv.x) * smoothstep(1.0, 0.90, uv.x)
		* smoothstep(0.0, 0.10, uv.y) * smoothstep(1.0, 0.90, uv.y);

	vec3 back_rgb = vec3(0.0);
	float back_a = 0.0;
	vec3 glow_rgb = vec3(0.0);

	if (style == 0) {
		// INFERNO NOVA PRO: Blended 4x4 fire flipbook + noise erosion + thermal ramp + ground shockwave
		float u = clamp(phase / 0.88, 0.0, 1.0);
		float active_env = smoothstep(0.0, 0.025, phase) * (1.0 - smoothstep(0.76, 0.94, phase));
		float snap = 1.0 - pow(1.0 - clamp(u / 0.20, 0.0, 1.0), 3.4);

		// Slight upward-scrolling noise warp for crisp fluid tongues (scaled softly inside frame)
		vec4 n_samp = texture(noise_tex, uv * 1.85 + vec2(0.0, t * 0.45));
		vec2 warp = (n_samp.rg - 0.5) * 0.048 * distortion * (0.35 + 0.65 * u);
		vec2 fb_uv = (uv - vec2(0.5, 0.68)) / mix(0.54, 0.88, snap) + vec2(0.5, 0.64) + warp;
		float in_fb = step(0.004, fb_uv.x) * step(fb_uv.x, 0.996) * step(0.004, fb_uv.y) * step(fb_uv.y, 0.996);
		vec4 fb = sample_flipbook_4x4(fire_sheet, fb_uv, u * 15.0) * in_fb;

		float heat = fb.r;
		float smoke = fb.g;
		float spikes = fb.b;

		// Noise-driven alpha erosion so smoke & fire break into organic wisps as they dissipate
		float erode_cut = smoothstep(0.26, 0.96, u) * 0.78 * erosion;
		float smoke_eroded = smoothstep(erode_cut, erode_cut + 0.24, smoke * (0.68 + 0.55 * n_samp.r));
		float heat_detail = heat * (0.62 + 0.56 * n_samp.g);
		float heat_eroded = smoothstep(erode_cut * 0.70, erode_cut * 0.70 + 0.24, heat_detail);

		// Perspective ground shockwave ring (single texture sample)
		vec2 gp = vec2((uv.x - 0.5) * 0.95, (uv.y - 0.78) * 3.15);
		float ring_scale = mix(0.24, 1.02, 1.0 - pow(1.0 - clamp(u / 0.58, 0.0, 1.0), 2.8));
		vec2 g_uv = gp / max(0.08, ring_scale) + 0.5;
		float in_g = step(0.0, g_uv.x) * step(g_uv.x, 1.0) * step(0.0, g_uv.y) * step(g_uv.y, 1.0);
		vec4 imp = texture(impact_tex, clamp(g_uv, 0.002, 0.998)) * in_g;
		float ring_env = (1.0 - smoothstep(0.22, 0.76, u)) * smoothstep(0.01, 0.05, u);

		// Sculpted thermal color ramp preserving internal turbulent texture (no white blowout)
		float temp = clamp(heat * 0.68 + n_samp.g * 0.36 - u * 0.25, 0.0, 1.0);
		vec3 fire_col = mix(col_secondary * 0.45, col_secondary * 1.15, smoothstep(0.06, 0.38, temp));
		fire_col = mix(fire_col, col_primary * 1.12, smoothstep(0.38, 0.72, temp));
		fire_col = mix(fire_col, col_core, smoothstep(0.76, 0.98, temp) * (1.0 - u * 0.45));

		// Snappy detonation core flash (tight and brief)
		vec2 cp = uv - vec2(0.5, 0.70);
		float flash = exp(-u * 16.0) * exp(-dot(cp, cp) * 24.0) * 1.05;
		float ground_shadow = exp(-pow(gp.x / 0.34, 2.0)) * exp(-pow(gp.y / 0.14, 2.0)) * (1.0 - u * 0.7);

		back_a = clamp(max(smoke_eroded * 0.92, ground_shadow * 0.72), 0.0, 0.94) * backing_alpha * active_env;
		back_rgb = mix(col_back * 0.45, col_back * 1.35 + col_secondary * 0.22, n_samp.r);

		glow_rgb = (fire_col * heat_eroded * 0.98
			+ mix(col_primary, col_core, 0.35) * spikes * 0.90
			+ col_primary * imp.r * ring_env * 1.35
			+ col_core * (imp.g * ring_env * 0.55 + flash)) * active_env * intensity;

	} else if (style == 1) {
		// TEMPEST STRIKE PRO: Pre-baked forked lightning sheet + double-strobe + Voronoi ground cracks
		float u = clamp(phase / 0.82, 0.0, 1.0);
		float strike_in = smoothstep(0.06, 0.11, u);
		float strobe = 1.0 - 0.52 * smoothstep(0.24, 0.30, u) * (1.0 - smoothstep(0.32, 0.39, u));
		float decay = 1.0 - smoothstep(0.40, 0.96, u);
		float bolt_env = strike_in * strobe * decay;

		// Swap between 4 baked bolt variants at 16 Hz (classic crisp Dota 2 / anime thunder strobe)
		float var_idx = mod(floor(t * 16.0), 4.0);
		vec4 n_warp = texture(noise_tex, vec2(uv.x * 2.2, uv.y * 3.0 - t * 2.8));
		vec2 b_uv = vec2((uv.x - 0.5) * 1.15 + 0.5, uv.y) + (n_warp.rg - 0.5) * 0.022 * distortion;
		float in_b = step(0.01, b_uv.x) * step(b_uv.x, 0.99) * step(0.01, b_uv.y) * step(b_uv.y, 0.99);
		vec2 sheet_uv = vec2((var_idx + clamp(b_uv.x, 0.01, 0.99)) * 0.25, clamp(b_uv.y, 0.01, 0.99));
		vec4 bolt = texture(bolt_sheet, sheet_uv) * in_b;

		// Smooth power-curve corona + crisp eroded lightning core
		float erode_b = smoothstep(0.36, 0.96, u) * 0.82 * erosion;
		float core_m = smoothstep(erode_b * 0.6, erode_b * 0.6 + 0.16, bolt.r) * bolt_env;
		float soft_corona = pow(clamp(bolt.g, 0.0, 1.0), 1.65) * bolt_env;
		float aura_halo = pow(clamp(bolt.g, 0.0, 1.0), 3.0) * (0.72 + 0.45 * n_warp.g) * bolt_env;

		// Ground impact crater: shockwave ring + Voronoi fracture veins (from noise_tex.a)
		vec2 gp = vec2((uv.x - 0.5) * 0.95, (uv.y - 0.81) * 3.1);
		float imp_u = clamp((u - 0.09) / 0.72, 0.0, 1.0);
		float ring_r = mix(0.20, 1.02, 1.0 - pow(1.0 - imp_u, 2.8));
		vec2 g_uv = gp / max(0.08, ring_r) + 0.5;
		float in_g = step(0.0, g_uv.x) * step(g_uv.x, 1.0) * step(0.0, g_uv.y) * step(g_uv.y, 1.0);
		vec4 imp = texture(impact_tex, clamp(g_uv, 0.002, 0.998)) * in_g;
		float imp_env = strike_in * (1.0 - smoothstep(0.22, 0.88, imp_u));

		// Voronoi fracture glow radiating around impact point
		float v_edge = texture(noise_tex, gp * 2.4 + vec2(0.15, 0.25)).a;
		float crack = (1.0 - smoothstep(0.02, 0.14, v_edge)) * exp(-dot(gp, gp) * 7.2) * imp_env;

		// Sky anticipation telegraph glow before the strike lands
		vec2 sp = uv - vec2(0.5, 0.12);
		float sky_charge = exp(-dot(sp * vec2(1.4, 2.2), sp * vec2(1.4, 2.2)) * 20.0)
			* smoothstep(0.0, 0.06, u) * (1.0 - smoothstep(0.16, 0.48, u));

		// Soft storm plume backing behind crater & strike
		float storm_back = max(pow(bolt.g, 1.8) * 0.65 * bolt_env, exp(-dot(gp, gp) * 5.8) * 0.85 * imp_env);
		back_a = clamp(storm_back * (0.75 + 0.35 * n_warp.r), 0.0, 0.90) * backing_alpha;
		back_rgb = mix(col_back * 0.45, col_back * 1.35, n_warp.r);

		glow_rgb = (col_secondary * (soft_corona * 0.82 + imp.b * imp_env * 0.72 + sky_charge * 0.75)
			+ col_primary * (aura_halo * 1.15 + imp.r * imp_env * 1.25 + imp.g * imp_env * 0.95 + crack * 1.35 + sky_charge * 0.5)
			+ col_core * (core_m * 1.45 + crack * 0.65 + imp.b * exp(-imp_u * 10.0) * 1.15)) * intensity;

	} else {
		// CRIMSON MOON SLASH PRO: Painterly crescent arc + directional wipe + noise erosion wake + razor glint
		float u = clamp(phase / 0.78, 0.0, 1.0);
		float sweep = smoothstep(0.08, 0.26, u);
		float trail_cut = smoothstep(0.22, 0.94, u);
		float active_env = smoothstep(0.05, 0.11, u) * (1.0 - smoothstep(0.76, 0.98, u));

		vec4 n_s = texture(noise_tex, uv * 2.1 + vec2(-t * 0.95, t * 0.35));
		vec2 s_uv = (uv - 0.5) * mix(1.16, 0.94, sweep) + 0.5 + (n_s.rg - 0.5) * 0.025 * distortion * trail_cut;
		vec4 sl = texture(slash_tex, clamp(s_uv, 0.002, 0.998));

		float core_arc = sl.r;
		float wake_arc = sl.g;
		float arc_prog = sl.b;  // 0 (tail) -> 1 (razor tip)

		// Directional head wipe + noise-eaten tail erosion
		float head_mask = 1.0 - smoothstep(sweep - 0.08, sweep + 0.04, arc_prog);
		float tail_erode = smoothstep(trail_cut - 0.22 * erosion + (n_s.g - 0.5) * 0.28 * erosion,
			trail_cut + 0.16, arc_prog);
		float mask = head_mask * mix(1.0, tail_erode, smoothstep(0.18, 0.38, u)) * active_env;

		// Ink-dark contrast stroke behind the slash (puppet-theatre graphic punch)
		float ink_sil = smoothstep(0.08, 0.42, wake_arc * (0.75 + 0.45 * n_s.r)) * mask;
		back_a = clamp(ink_sil * 0.90, 0.0, 0.92) * backing_alpha;
		back_rgb = mix(col_back * 0.4, col_back * 1.3 + col_secondary * 0.22, n_s.r);

		// Razor-thin anime cross-glint star on the outer blade edge (crisp, never bulky)
		vec2 glint_p = (uv - vec2(0.66, 0.31));
		float g_rot = 0.52;
		vec2 gp2 = vec2(glint_p.x * cos(g_rot) - glint_p.y * sin(g_rot), glint_p.x * sin(g_rot) + glint_p.y * cos(g_rot));
		float glint_star = (exp(-abs(gp2.x) * 115.0) * exp(-abs(gp2.y) * 9.0) * 0.95
			+ exp(-abs(gp2.y) * 125.0) * exp(-abs(gp2.x) * 14.0) * 0.85
			+ exp(-dot(gp2, gp2) * 520.0) * 1.15)
			* smoothstep(0.14, 0.21, u) * (1.0 - smoothstep(0.24, 0.48, u));

		// Anticipation charge glint at the starting tip before the swing
		vec2 pre_p = uv - vec2(0.24, 0.72);
		float pre_glint = exp(-dot(pre_p, pre_p) * 95.0) * smoothstep(0.0, 0.07, u) * (1.0 - smoothstep(0.09, 0.18, u));

		float hot_core = smoothstep(0.24 + trail_cut * 0.42, 0.84, core_arc) * mask;
		float body_wake = smoothstep(0.08 + trail_cut * 0.35 * erosion, 0.72, wake_arc * (0.78 + 0.44 * n_s.g)) * mask;

		glow_rgb = (col_secondary * body_wake * 1.15
			+ col_primary * (body_wake * 0.95 + core_arc * mask * 0.90 + glint_star * 0.65 + pre_glint * 0.85)
			+ col_core * (hot_core * 1.35 + glint_star * 1.15 + pre_glint * 0.75)) * intensity;
	}

	// Soft filmic body + controlled HDR peak headroom (>1.08) so Forward+ WorldEnvironment blooms only hot cores
	vec3 tone_glow = glow_rgb / (vec3(1.0) + glow_rgb * 0.30);
	float raw_lum = max(glow_rgb.r, max(glow_rgb.g, glow_rgb.b));
	float hdr_boost = smoothstep(0.75, 1.65, raw_lum) * 0.58;
	vec3 hdr_glow = tone_glow * (1.0 + hdr_boost);
	float glow_lum = max(tone_glow.r, max(tone_glow.g, tone_glow.b));
	float out_a = clamp(max(back_a, clamp(glow_lum * 1.08, 0.0, 1.0)), 0.0, 1.0) * edge_fade;
	vec3 out_rgb = mix(back_rgb, back_rgb * (1.0 - clamp(glow_lum * 0.55, 0.0, 0.88)) + hdr_glow, clamp(glow_lum + (1.0 - back_a), 0.0, 1.0));
	COLOR = vec4(out_rgb, out_a);
}
"""

static var _master_shader: Shader

var preset_index: int = 0
var looping: bool = true

var _stage_rect: ColorRect
var _mat: ShaderMaterial
var _sparks_gpu: GPUParticles2D
var _smoke_gpu: GPUParticles2D

var _sim_t: float = 0.0
var _phase: float = 0.0
var _prev_phase: float = 0.0
var _params: Dictionary = {}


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


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _master_shader == null:
		_master_shader = Shader.new()
		_master_shader.code = _MASTER_SHADER_CODE

	# Background GPU smoke layer (1 draw call, soft billowing residual)
	_smoke_gpu = GPUParticles2D.new()
	_smoke_gpu.name = "GpuSmoke"
	_smoke_gpu.one_shot = true
	_smoke_gpu.explosiveness = 0.85
	_smoke_gpu.amount = 14
	_smoke_gpu.lifetime = 1.25
	_smoke_gpu.texture = Vfx.fx_tex("smoke_04")
	var sm_pm := ParticleProcessMaterial.new()
	sm_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	sm_pm.emission_sphere_radius = 42.0
	sm_pm.direction = Vector3(0.0, -1.0, 0.0)
	sm_pm.spread = 58.0
	sm_pm.initial_velocity_min = 45.0
	sm_pm.initial_velocity_max = 135.0
	sm_pm.gravity = Vector3(0.0, -45.0, 0.0)
	sm_pm.damping_min = 45.0
	sm_pm.damping_max = 80.0
	sm_pm.angle_min = -180.0
	sm_pm.angle_max = 180.0
	sm_pm.angular_velocity_min = -35.0
	sm_pm.angular_velocity_max = 35.0
	sm_pm.scale_min = 0.28
	sm_pm.scale_max = 0.56
	_smoke_gpu.process_material = sm_pm
	add_child(_smoke_gpu)

	# Single-pass GPU Master Shader rect
	_stage_rect = ColorRect.new()
	_stage_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mat = ShaderMaterial.new()
	_mat.shader = _master_shader
	_mat.set_shader_parameter("noise_tex", VfxNoise.pack())
	_mat.set_shader_parameter("fire_sheet", VfxNoise.pro_tex("vfx_fire_flipbook"))
	_mat.set_shader_parameter("bolt_sheet", VfxNoise.pro_tex("vfx_lightning_sheet"))
	_mat.set_shader_parameter("slash_tex", VfxNoise.pro_tex("vfx_slash_arc"))
	_mat.set_shader_parameter("impact_tex", VfxNoise.pro_tex("vfx_impact_ring"))
	_stage_rect.material = _mat
	add_child(_stage_rect)

	# Foreground additive GPU sparks/embers layer (1 draw call, 0% CPU)
	_sparks_gpu = GPUParticles2D.new()
	_sparks_gpu.name = "GpuSparks"
	_sparks_gpu.one_shot = true
	_sparks_gpu.explosiveness = 0.92
	_sparks_gpu.amount = 48
	_sparks_gpu.lifetime = 0.95
	_sparks_gpu.texture = Vfx.glow_tex()
	var add_cmat := CanvasItemMaterial.new()
	add_cmat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_sparks_gpu.material = add_cmat
	var sp_pm := ParticleProcessMaterial.new()
	sp_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	sp_pm.emission_sphere_radius = 28.0
	sp_pm.direction = Vector3(0.0, -1.0, 0.0)
	sp_pm.spread = 82.0
	sp_pm.initial_velocity_min = 140.0
	sp_pm.initial_velocity_max = 420.0
	sp_pm.gravity = Vector3(0.0, 260.0, 0.0)
	sp_pm.damping_min = 90.0
	sp_pm.damping_max = 170.0
	sp_pm.scale_min = 0.06
	sp_pm.scale_max = 0.22
	_sparks_gpu.process_material = sp_pm
	add_child(_sparks_gpu)

	resized.connect(_layout_particles)
	apply_preset(preset_index)


func apply_preset(idx: int) -> void:
	preset_index = clampi(idx, 0, PRESETS.size() - 1)
	_params = get_params(preset_index)
	_apply_shader_params()
	_configure_gpu_particles()
	replay()


func apply_params(vals: Dictionary) -> void:
	for k in vals:
		_params[k] = float(vals[k])
	_apply_shader_params()
	_configure_gpu_particles()
	var freeze_val: float = float(_params.get("freeze_phase", 0.0))
	if freeze_val > 0.005:
		_phase = clampf(freeze_val, 0.02, 0.96)
		_sync_shader_time()


func current_params() -> Dictionary:
	return _params.duplicate()


func replay() -> void:
	var freeze_val: float = float(_params.get("freeze_phase", 0.0))
	_phase = clampf(freeze_val, 0.02, 0.96) if freeze_val > 0.005 else 0.0
	_prev_phase = _phase
	_sync_shader_time()
	_trigger_gpu_burst()


func _layout_particles() -> void:
	var sz: Vector2 = size
	if sz.x < 4.0 or sz.y < 4.0:
		sz = custom_minimum_size
	var style_val: int = int(PRESETS[preset_index].get("style", 0))
	var origin: Vector2
	match style_val:
		Style.TEMPEST_STRIKE_PRO:
			origin = Vector2(sz.x * 0.5, sz.y * 0.80)
		Style.CRIMSON_SLASH_PRO:
			origin = Vector2(sz.x * 0.54, sz.y * 0.42)
		_:
			origin = Vector2(sz.x * 0.5, sz.y * 0.72)
	if is_instance_valid(_sparks_gpu):
		_sparks_gpu.position = origin
	if is_instance_valid(_smoke_gpu):
		_smoke_gpu.position = origin


func _apply_shader_params() -> void:
	if _mat == null:
		return
	var p: Dictionary = PRESETS[preset_index]
	var style_val: int = int(p.get("style", 0))
	var hue_shift: float = float(_params.get("hue_shift", 0.0))
	var sat_mul: float = float(_params.get("saturation", 1.0))

	var primary_col: Color = _tint_color(p.get("primary", Color.WHITE), hue_shift, sat_mul)
	var secondary_col: Color = _tint_color(p.get("secondary", Color.GRAY), hue_shift, sat_mul)
	var core_col: Color = _tint_color(p.get("core", Color.WHITE), hue_shift, sat_mul)
	var back_col: Color = _tint_color(p.get("back", Color.BLACK), hue_shift, sat_mul)

	_mat.set_shader_parameter("style", style_val)
	_mat.set_shader_parameter("intensity", float(_params.get("intensity", 1.32)))
	_mat.set_shader_parameter("erosion", float(_params.get("erosion", 1.0)))
	_mat.set_shader_parameter("distortion", float(_params.get("distortion", 0.8)))
	_mat.set_shader_parameter("backing_alpha", float(_params.get("backing_alpha", 0.88)))
	_mat.set_shader_parameter("col_primary", Vector3(primary_col.r, primary_col.g, primary_col.b))
	_mat.set_shader_parameter("col_secondary", Vector3(secondary_col.r, secondary_col.g, secondary_col.b))
	_mat.set_shader_parameter("col_core", Vector3(core_col.r, core_col.g, core_col.b))
	_mat.set_shader_parameter("col_back", Vector3(back_col.r, back_col.g, back_col.b))
	_sync_shader_time()


func _configure_gpu_particles() -> void:
	_layout_particles()
	if not is_instance_valid(_sparks_gpu) or not is_instance_valid(_smoke_gpu):
		return
	var p: Dictionary = PRESETS[preset_index]
	var style_val: int = int(p.get("style", 0))
	var hue_shift: float = float(_params.get("hue_shift", 0.0))
	var sat_mul: float = float(_params.get("saturation", 1.0))
	var p_scale: float = float(_params.get("particle_scale", 1.0))
	var p_alpha: float = float(_params.get("particle_alpha", 1.0))
	var spd: float = maxf(0.15, float(_params.get("speed", 1.0)))

	var primary_col: Color = _tint_color(p.get("primary", Color.WHITE), hue_shift, sat_mul)
	var core_col: Color = _tint_color(p.get("core", Color.WHITE), hue_shift, sat_mul)
	var back_col: Color = _tint_color(p.get("back", Color.BLACK), hue_shift, sat_mul)

	_sparks_gpu.speed_scale = spd
	_smoke_gpu.speed_scale = spd
	_sparks_gpu.modulate = Color(1.0, 1.0, 1.0, clampf(p_alpha, 0.0, 1.8))
	_smoke_gpu.modulate = Color(1.0, 1.0, 1.0, clampf(float(_params.get("backing_alpha", 0.88)) * 0.72, 0.0, 1.0))

	var sp_pm := _sparks_gpu.process_material as ParticleProcessMaterial
	if sp_pm != null:
		sp_pm.scale_min = 0.06 * p_scale
		sp_pm.scale_max = 0.21 * p_scale
		match style_val:
			Style.TEMPEST_STRIKE_PRO:
				sp_pm.direction = Vector3(0.0, -1.0, 0.0)
				sp_pm.spread = 88.0
				sp_pm.initial_velocity_min = 180.0
				sp_pm.initial_velocity_max = 480.0
				sp_pm.gravity = Vector3(0.0, 380.0, 0.0)
				sp_pm.emission_sphere_radius = 24.0
			Style.CRIMSON_SLASH_PRO:
				sp_pm.direction = Vector3(0.85, -0.52, 0.0)
				sp_pm.spread = 46.0
				sp_pm.initial_velocity_min = 170.0
				sp_pm.initial_velocity_max = 440.0
				sp_pm.gravity = Vector3(0.0, 120.0, 0.0)
				sp_pm.emission_sphere_radius = 65.0
			_:
				sp_pm.direction = Vector3(0.0, -1.0, 0.0)
				sp_pm.spread = 76.0
				sp_pm.initial_velocity_min = 140.0
				sp_pm.initial_velocity_max = 390.0
				sp_pm.gravity = Vector3(0.0, -90.0, 0.0)
				sp_pm.emission_sphere_radius = 38.0
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.18, 0.65, 1.0])
		ramp.colors = PackedColorArray([
			Color(core_col.r, core_col.g, core_col.b, 1.0),
			Color(primary_col.r, primary_col.g, primary_col.b, 0.95),
			Color(primary_col.r * 0.8, primary_col.g * 0.7, primary_col.b * 0.7, 0.45),
			Color(primary_col.r * 0.4, primary_col.g * 0.3, primary_col.b * 0.3, 0.0),
		])
		var rtex := GradientTexture1D.new()
		rtex.gradient = ramp
		sp_pm.color_ramp = rtex

	var sm_pm := _smoke_gpu.process_material as ParticleProcessMaterial
	if sm_pm != null:
		sm_pm.scale_min = 0.25 * p_scale
		sm_pm.scale_max = 0.52 * p_scale
		_smoke_gpu.visible = style_val != Style.CRIMSON_SLASH_PRO
		var sramp := Gradient.new()
		sramp.offsets = PackedFloat32Array([0.0, 0.22, 0.75, 1.0])
		sramp.colors = PackedColorArray([
			Color(back_col.r, back_col.g, back_col.b, 0.0),
			Color(back_col.r * 1.4, back_col.g * 1.4, back_col.b * 1.4, 0.68),
			Color(back_col.r, back_col.g, back_col.b, 0.35),
			Color(back_col.r, back_col.g, back_col.b, 0.0),
		])
		var stex := GradientTexture1D.new()
		stex.gradient = sramp
		sm_pm.color_ramp = stex


func _trigger_gpu_burst() -> void:
	if is_instance_valid(_sparks_gpu):
		_sparks_gpu.restart()
		_sparks_gpu.emitting = true
	if is_instance_valid(_smoke_gpu) and _smoke_gpu.visible:
		_smoke_gpu.restart()
		_smoke_gpu.emitting = true


func _sync_shader_time() -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("phase", _phase)
	_mat.set_shader_parameter("t", _sim_t)


func _process(delta: float) -> void:
	var spd: float = float(_params.get("speed", 1.0))
	var freeze_val: float = float(_params.get("freeze_phase", 0.0))
	_sim_t += delta * spd
	_prev_phase = _phase

	if freeze_val > 0.005:
		_phase = clampf(freeze_val, 0.02, 0.96)
	else:
		_phase += (delta * spd) / CYCLE_DUR
		if _phase >= 1.0:
			if looping:
				_phase = fposmod(_phase, 1.0)
				_trigger_gpu_burst()
			else:
				_phase = 1.0
				set_process(false)
				return
		elif _prev_phase < 0.08 and _phase >= 0.08 and int(PRESETS[preset_index].get("style", 0)) != Style.INFERNO_NOVA_PRO:
			_trigger_gpu_burst()

	_sync_shader_time()
