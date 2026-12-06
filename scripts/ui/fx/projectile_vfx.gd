class_name ProjectileVfx
extends Control
## Seven procedural 2D stylized projectile VFX built for gl_compatibility (no 2D HDR required):
## 1. Dual-layer ColorRect shaders: a soft dark backing wake (blend_mix) topped by an additive
##    glow shader (blend_add) with 3-tier fake-HDR falloff and feathered boundaries.
## 2. An additive particle overlay drawn via _draw() exclusively with soft layered Vfx.glow_tex().
## Parameters are tuned live and persisted via EnergyPillar's shared parameter store.

enum Style {
	HYDRO_WAVE_JET,
	CRYO_FROST_COMET,
	SOLAR_FLAME_JET,
	THUNDER_VOLT_SPEAR,
	EMERALD_HELIX_LANCE,
	NEBULA_VOID_RIBBON,
	PLASMA_LASER_LANCE,
}

const PRESETS: Array[Dictionary] = [
	{
		"id": "hydro_wave_jet",
		"name": "Hydro Wave Jet",
		"style": Style.HYDRO_WAVE_JET,
		"desc": "Flowing azure-white water ribbon bolt with S-wave liquid tendrils, droplets & launch halo.",
		"primary": Color(0.18, 0.62, 1.0),
		"secondary": Color(0.06, 0.28, 0.85),
		"core": Color(0.94, 0.98, 1.0),
		"back": Color(0.02, 0.05, 0.14),
		"intensity": 1.18,
		"softness": 0.85,
		"turbulence": 1.05,
		"particle_count": 46,
	},
	{
		"id": "cryo_frost_comet",
		"name": "Cryo Frost Comet",
		"style": Style.CRYO_FROST_COMET,
		"desc": "Wide glacial cyan-white comet head tapering into a frost-arc tail with icy motes.",
		"primary": Color(0.24, 0.90, 1.0),
		"secondary": Color(0.06, 0.48, 0.88),
		"core": Color(0.95, 1.0, 1.0),
		"back": Color(0.02, 0.08, 0.14),
		"intensity": 1.22,
		"softness": 0.85,
		"turbulence": 1.0,
		"particle_count": 52,
	},
	{
		"id": "solar_flame_jet",
		"name": "Solar Flame Jet",
		"style": Style.SOLAR_FLAME_JET,
		"desc": "Roaring cel-shaded gold-orange fire stream with licking flame tongues & hot embers.",
		"primary": Color(1.0, 0.68, 0.12),
		"secondary": Color(0.95, 0.22, 0.04),
		"core": Color(1.0, 0.98, 0.76),
		"back": Color(0.14, 0.03, 0.01),
		"intensity": 1.20,
		"softness": 0.78,
		"turbulence": 1.15,
		"collar_glow": 0.65,
		"particle_count": 58,
	},
	{
		"id": "thunder_volt_spear",
		"name": "Thunder Volt Spear",
		"style": Style.THUNDER_VOLT_SPEAR,
		"desc": "Piercing golden lightning spear wrapped in twin jagged electric zig-zag arcs.",
		"primary": Color(1.0, 0.88, 0.18),
		"secondary": Color(0.95, 0.48, 0.05),
		"core": Color(1.0, 0.99, 0.88),
		"back": Color(0.11, 0.08, 0.01),
		"intensity": 1.24,
		"softness": 0.72,
		"turbulence": 1.15,
		"particle_count": 48,
	},
	{
		"id": "emerald_helix_lance",
		"name": "Emerald Helix Lance",
		"style": Style.EMERALD_HELIX_LANCE,
		"desc": "Neon-green piercing laser spear encircled by twin 3D spiral energy coils & launch ring.",
		"primary": Color(0.16, 0.96, 0.36),
		"secondary": Color(0.04, 0.56, 0.18),
		"core": Color(0.88, 1.0, 0.90),
		"back": Color(0.01, 0.09, 0.03),
		"intensity": 1.20,
		"softness": 0.78,
		"turbulence": 1.0,
		"collar_glow": 1.2,
		"particle_count": 42,
	},
	{
		"id": "nebula_void_ribbon",
		"name": "Nebula Void Ribbon",
		"style": Style.NEBULA_VOID_RIBBON,
		"desc": "Undulating violet-magenta arcane stream carved with Voronoi cellular pockets & wisps.",
		"primary": Color(0.82, 0.24, 1.0),
		"secondary": Color(0.42, 0.08, 0.84),
		"core": Color(0.98, 0.90, 1.0),
		"back": Color(0.08, 0.02, 0.14),
		"intensity": 1.18,
		"softness": 0.82,
		"turbulence": 1.05,
		"collar_glow": 0.8,
		"particle_count": 50,
	},
	{
		"id": "plasma_laser_lance",
		"name": "Plasma Laser Lance",
		"style": Style.PLASMA_LASER_LANCE,
		"desc": "High-velocity magenta needle lance with sleek speed streaks & glowing star collar.",
		"primary": Color(1.0, 0.22, 0.72),
		"secondary": Color(0.62, 0.06, 0.48),
		"core": Color(1.0, 0.94, 0.98),
		"back": Color(0.11, 0.02, 0.08),
		"intensity": 1.24,
		"softness": 0.75,
		"turbulence": 0.95,
		"collar_glow": 1.35,
		"particle_count": 54,
	},
]

const PARAM_SPECS: Array[Dictionary] = [
	{"key": "intensity", "group": "Glow & Beam", "label": "Glow Intensity", "min": 0.2, "max": 2.5, "step": 0.02, "default": 1.18},
	{"key": "beam_length", "group": "Glow & Beam", "label": "Trail Length", "min": 0.45, "max": 1.20, "step": 0.02, "default": 1.0},
	{"key": "beam_width", "group": "Glow & Beam", "label": "Bolt Thickness", "min": 0.45, "max": 1.75, "step": 0.02, "default": 1.0},
	{"key": "softness", "group": "Glow & Beam", "label": "Edge Softness", "min": 0.3, "max": 2.2, "step": 0.05, "default": 0.85},
	{"key": "backing_alpha", "group": "Glow & Beam", "label": "Dark Backing", "min": 0.0, "max": 1.0, "step": 0.02, "default": 0.85},
	{"key": "speed", "group": "Motion & Detail", "label": "Flow Speed", "min": 0.0, "max": 3.0, "step": 0.05, "default": 1.0},
	{"key": "turbulence", "group": "Motion & Detail", "label": "Wave / Coil", "min": 0.0, "max": 2.0, "step": 0.05, "default": 1.0},
	{"key": "core_strength", "group": "Motion & Detail", "label": "Head & Core", "min": 0.2, "max": 2.0, "step": 0.05, "default": 1.0},
	{"key": "collar_glow", "group": "Motion & Detail", "label": "Launch Ring", "min": 0.0, "max": 2.0, "step": 0.05, "default": 1.0},
	{"key": "flip_dir", "group": "Motion & Detail", "label": "Flip Direction", "min": 0.0, "max": 1.0, "step": 1.0, "default": 0.0, "int": true},
	{"key": "particle_count", "group": "Particles", "label": "Spark Amount", "min": 0.0, "max": 180.0, "step": 2.0, "default": 44.0, "int": true},
	{"key": "particle_size", "group": "Particles", "label": "Spark Size", "min": 0.3, "max": 2.5, "step": 0.05, "default": 1.0},
	{"key": "hue_shift", "group": "Color & Scale", "label": "Hue Shift", "min": -0.5, "max": 0.5, "step": 0.01, "default": 0.0},
	{"key": "saturation", "group": "Color & Scale", "label": "Saturation", "min": 0.0, "max": 1.5, "step": 0.02, "default": 1.0},
	{"key": "scale_factor", "group": "Color & Scale", "label": "Display Scale", "min": 0.4, "max": 1.4, "step": 0.05, "default": 1.0},
]

const MAX_PARTICLES := 180

const _NOISE_GLSL := """
float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	float h1 = hash21(p);
	float h2 = hash21(p + vec2(37.2, 19.7));
	return vec2(h1, h2);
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
		p = p * 2.05 + vec2(13.4, 29.1);
		a *= 0.5;
	}
	return v;
}

float voronoi_edge(vec2 p) {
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
	return sqrt(md2) - sqrt(md1);
}

float sd_seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(0.0001, dot(ba, ba)), 0.0, 1.0);
	return length(pa - ba * h);
}
"""

const _BACK_SHADER_CODE := "shader_type canvas_item;\n" + _NOISE_GLSL + """
uniform int style = 0;
uniform float t = 0.0;
uniform float appear = 1.0;
uniform float beam_length = 1.0;
uniform float beam_width = 1.0;
uniform float softness = 0.85;
uniform float turbulence = 1.0;
uniform float backing_alpha = 0.85;
uniform float flip_dir = 0.0;
uniform vec3 back_col = vec3(0.03, 0.04, 0.12);

void fragment() {
	vec2 uv = UV;
	if (flip_dir > 0.5) {
		uv.x = 1.0 - uv.x;
	}
	float soft = clamp(softness, 0.3, 2.2);
	float edge_fade = smoothstep(0.0, 0.08, uv.x) * smoothstep(1.0, 0.92, uv.x)
		* smoothstep(0.0, 0.13, uv.y) * smoothstep(1.0, 0.87, uv.y);

	float x_end = mix(0.18, 0.84, appear);
	float x_start = max(0.08, x_end - 0.68 * clamp(beam_length, 0.45, 1.20));
	float span = max(0.08, x_end - x_start);
	float s = clamp((uv.x - x_start) / span, 0.0, 1.0);
	float axial_mask = smoothstep(x_start - 0.06, x_start + 0.04, uv.x)
		* (1.0 - smoothstep(x_end - 0.02, x_end + 0.09, uv.x));

	float w_mul = max(0.35, beam_width);
	float dy = (uv.y - 0.5) / w_mul;
	float wave = 0.0;
	if (style == 0 || style == 5) {
		wave = 0.055 * turbulence * (1.0 - s * 0.65) * sin(s * 7.5 + t * 4.5);
	} else if (style == 2) {
		wave = 0.03 * turbulence * (1.0 - s * 0.5) * sin(s * 9.0 + t * 5.2);
	}

	float mist = fbm3(vec2(uv.x * 6.5 + t * 2.2, uv.y * 5.5));
	float half_h = mix(0.09, 0.20, pow(s, 0.55)) + 0.05 * mist;
	if (style == 1) {
		half_h = mix(0.08, 0.24, smoothstep(0.25, 0.92, s)) + 0.04 * mist;
	} else if (style == 3 || style == 6) {
		half_h = mix(0.09, 0.16, s) + 0.04 * mist;
	}

	float d = abs(dy - wave);
	float blur_w = (0.10 + 0.08 * soft);
	float alpha = (1.0 - smoothstep(half_h - blur_w * 0.4, half_h + blur_w, d)) * axial_mask;
	alpha = clamp(alpha * 0.88, 0.0, 0.90) * edge_fade * appear * clamp(backing_alpha, 0.0, 1.0);
	vec3 col = mix(back_col * 0.55, back_col * 1.25, mist);
	COLOR = vec4(col, alpha);
}
"""

const _GLOW_SHADER_CODE := "shader_type canvas_item;\nrender_mode blend_add;\n" + _NOISE_GLSL + """
uniform int style = 0;
uniform float t = 0.0;
uniform float appear = 1.0;
uniform float intensity = 1.18;
uniform float beam_length = 1.0;
uniform float beam_width = 1.0;
uniform float softness = 0.85;
uniform float turbulence = 1.0;
uniform float core_strength = 1.0;
uniform float collar_glow = 1.0;
uniform float flip_dir = 0.0;
uniform vec3 col_primary = vec3(0.2, 0.65, 1.0);
uniform vec3 col_secondary = vec3(0.06, 0.3, 0.85);
uniform vec3 col_core = vec3(0.95, 0.98, 1.0);

void fragment() {
	vec2 uv = UV;
	if (flip_dir > 0.5) {
		uv.x = 1.0 - uv.x;
	}
	float soft = clamp(softness, 0.3, 2.2);
	float aa = 0.025 + 0.065 * soft;
	float edge_fade = smoothstep(0.0, 0.14, uv.x) * smoothstep(1.0, 0.86, uv.x)
		* smoothstep(0.0, 0.18, uv.y) * smoothstep(1.0, 0.82, uv.y);

	float x_end = mix(0.20, 0.83, appear);
	float x_start = max(0.09, x_end - 0.68 * clamp(beam_length, 0.45, 1.20));
	float span = max(0.08, x_end - x_start);
	float s_raw = (uv.x - x_start) / span;
	float s = clamp(s_raw, 0.0, 1.0);

	float w_mul = max(0.35, beam_width);
	float dy = (uv.y - 0.5) / w_mul;
	float aspect = 760.0 / 360.0;

	// Nose aerodynamic taper beyond x_end
	float nose_fade = 1.0 - smoothstep(0.95, 1.13, s_raw);
	float tail_fade = smoothstep(-0.04, 0.08, s_raw);
	float in_span = tail_fade * nose_fade;

	vec3 acc = vec3(0.0);

	// Optional perspective launch collar ring at x_start
	if (collar_glow > 0.01) {
		vec2 rc = vec2((uv.x - x_start) * aspect * 2.1, dy * 1.15);
		float r_len = length(rc);
		float ring_r = 0.13 + 0.03 * (1.0 - appear);
		float ring_d = abs(r_len - ring_r);
		float ring = exp(-pow(ring_d / (0.016 + 0.022 * soft), 2.0)) * (0.65 + 0.35 * sin(t * 9.0));
		vec2 sc = vec2((uv.x - x_start) * aspect, dy);
		float star_core = exp(-dot(sc, sc) * (160.0 / (0.65 + 0.35 * soft))) * 1.25;
		float star_cross = exp(-abs(sc.x) * 44.0) * exp(-abs(sc.y) * 10.0)
			+ exp(-abs(sc.y) * 44.0) * exp(-abs(sc.x) * 14.0);
		acc += (col_primary * ring * 0.95 + col_core * (star_core + star_cross * 0.45)) * collar_glow;
	}

	if (style == 0) {
		// HYDRO_WAVE_JET: sleek liquid wave ribbon + tendrils + bright water head
		float wave = 0.060 * turbulence * (1.0 - s * 0.72) * sin(s * 8.5 + t * 5.4);
		float y_rel = dy - wave;
		float nose_cap = sqrt(max(0.0, 1.0 - pow(max(0.0, (s_raw - 0.80) / 0.26), 2.0)));
		float env = mix(0.024, 0.125, pow(s, 0.62)) * mix(1.0, nose_cap, smoothstep(0.78, 0.95, s_raw));
		float n_flow = fbm3(vec2(s * 5.2 + t * 3.1, y_rel * 7.0));
		float ribbon_f = (env + (n_flow - 0.45) * 0.055 * (1.0 - s * 0.5) * turbulence) - abs(y_rel);
		float body = smoothstep(-aa * 0.9, aa * 0.5, ribbon_f) * in_span;
		float core_h = env * 0.56 * mix(0.45, 1.15, smoothstep(0.25, 0.92, s));
		float core = smoothstep(-aa * 0.55, aa * 0.35, core_h - abs(y_rel)) * in_span;

		// Detached sweeping liquid wisp ribbons above & below
		float w1_y = 0.095 * (0.4 + 0.6 * s) * sin(s * 6.5 + t * 4.4 + 1.1) + 0.055;
		float w2_y = -0.090 * (0.4 + 0.6 * s) * sin(s * 7.2 + t * 4.9 + 2.8) - 0.048;
		float wisp = (exp(-pow((dy - w1_y) / (0.016 + 0.014 * soft), 2.0))
			+ exp(-pow((dy - w2_y) / (0.016 + 0.014 * soft), 2.0))) * smoothstep(0.10, 0.65, s) * (1.0 - smoothstep(0.82, 1.02, s_raw));
		float halo = exp(-pow(y_rel / (env * 1.85 + 0.07 * soft), 2.0)) * in_span * 0.42;

		acc += col_secondary * (halo + wisp * 0.55)
			+ col_primary * (body * 0.95 + wisp * 0.72)
			+ col_core * (core * 1.12 * core_strength);
	} else if (style == 1) {
		// CRYO_FROST_COMET: wide luminous comet head + tapering tail + crackling frost arcs
		float head_bulge = smoothstep(0.28, 0.88, s) * sqrt(max(0.0, 1.0 - pow(max(0.0, (s_raw - 0.78) / 0.27), 2.0)));
		float env = mix(0.018, 0.170, head_bulge) + 0.025 * smoothstep(0.0, 0.35, s) * (1.0 - head_bulge);
		float n_ice = fbm3(vec2(s * 6.0 + t * 2.4, dy * 6.5));
		float body = smoothstep(-aa * 1.0, aa * 0.5, env + (n_ice - 0.5) * 0.03 - abs(dy)) * in_span;
		float hot_core = exp(-pow(dy / max(0.015, env * 0.68), 2.0)) * smoothstep(0.22, 0.96, s) * nose_fade;

		// Crackling frost filaments wrapping around comet
		float ridge = 1.0 - abs(vnoise(vec2(s * 12.0 + t * 4.2, dy * 8.0)) * 2.0 - 1.0);
		float arc1_y = sin(s * 10.5 + t * 4.6) * (env * 1.15 + 0.03) * turbulence;
		float arc2_y = cos(s * 8.2 + t * 3.8 + 1.4) * (env * 0.95 + 0.02) * turbulence;
		float filament = (exp(-pow((dy - arc1_y) / (0.011 + 0.010 * soft), 2.0))
			+ exp(-pow((dy - arc2_y) / (0.011 + 0.010 * soft), 2.0))) * (0.45 + 0.55 * pow(ridge, 2.0)) * in_span;

		// Icy tail droplet orb near x_start
		vec2 orb_p = vec2((uv.x - (x_start + 0.035)) * aspect, dy);
		float tail_orb = exp(-dot(orb_p, orb_p) * 260.0) * 1.05;
		float halo = exp(-pow(dy / (env * 1.7 + 0.08 * soft), 2.0)) * in_span * 0.45;

		acc += col_secondary * (halo + tail_orb * 0.6)
			+ col_primary * (body * 0.88 + filament * 0.78 + tail_orb * 0.85)
			+ col_core * ((hot_core * 1.05 + filament * 0.48) * core_strength);
	} else if (style == 2) {
		// SOLAR_FLAME_JET: roaring cel-shaded flame tongues with 3 stepped heat tiers
		float sway = 0.035 * turbulence * (1.0 - s * 0.6) * sin(s * 9.0 + t * 6.0);
		float y_rel = dy - sway;
		float nose_cap = sqrt(max(0.0, 1.0 - pow(max(0.0, (s_raw - 0.76) / 0.28), 2.0)));
		float base_h = mix(0.05, 0.165, pow(s, 0.52)) * mix(1.0, nose_cap, smoothstep(0.74, 0.94, s_raw));

		float f1 = fbm3(vec2(s * 5.8 + t * 3.8, y_rel * 6.2 + sin(s * 7.0 + t * 4.5) * 0.35 * turbulence));
		float f2 = fbm3(vec2(s * 10.5 + t * 5.6, y_rel * 9.0 - 2.3));
		float flame_n = f1 * 0.68 + f2 * 0.32;
		float field = (1.0 - abs(y_rel) / max(0.02, base_h * (0.72 + 0.75 * flame_n))) * in_span;
		field += (flame_n - 0.48) * 0.58 * (1.0 - s * 0.45) * in_span * smoothstep(1.02, 0.84, s_raw);

		float outer_band = smoothstep(0.20 - aa * 0.6, 0.20 + aa * 0.6, field);
		float mid_band = smoothstep(0.46 - aa * 0.5, 0.46 + aa * 0.5, field);
		float hot_band = smoothstep(0.72 - aa * 0.45, 0.72 + aa * 0.45, field + s * 0.16);
		float heat_halo = exp(-pow(y_rel / (base_h * 1.15 + 0.055 * soft), 2.0)) * in_span * 0.34;

		acc += col_secondary * (heat_halo + outer_band * 0.92)
			+ col_primary * (mid_band * 1.05)
			+ col_core * (hot_band * 1.10 * core_strength);
	} else if (style == 3) {
		// THUNDER_VOLT_SPEAR: central spear + 2 connected multi-segment zig-zag lightning bolts
		float spear_h = mix(0.008, 0.045, sin(s * 3.14159)) * (0.65 + 0.35 * s);
		float spear = exp(-pow(dy / max(0.008, spear_h * (0.75 + 0.25 * soft)), 2.0)) * in_span;
		float aura = exp(-pow(dy / (0.13 + 0.06 * soft), 2.0)) * in_span * 0.38;

		float tick = floor(t * 14.0);
		vec2 p_uv = vec2(s * aspect * 0.68, dy);
		float min_d1 = 10.0;
		float min_d2 = 10.0;
		for (int i = 0; i < 9; i++) {
			float fi = float(i) / 9.0;
			float fn = float(i + 1) / 9.0;
			float env0 = sin(fi * 3.14159);
			float env1 = sin(fn * 3.14159);
			float amp = 0.22 * max(0.15, turbulence);
			float y0a = (hash21(vec2(float(i), tick * 1.37)) - 0.5) * 2.0 * amp * env0;
			float y1a = (hash21(vec2(float(i + 1), tick * 1.37)) - 0.5) * 2.0 * amp * env1;
			min_d1 = min(min_d1, sd_seg(p_uv, vec2(fi * aspect * 0.68, y0a), vec2(fn * aspect * 0.68, y1a)));

			float y0b = (hash21(vec2(float(i) + 17.0, tick * 1.73 + 5.1)) - 0.5) * 2.0 * amp * 0.85 * env0;
			float y1b = (hash21(vec2(float(i + 1) + 17.0, tick * 1.73 + 5.1)) - 0.5) * 2.0 * amp * 0.85 * env1;
			min_d2 = min(min_d2, sd_seg(p_uv, vec2(fi * aspect * 0.68, y0b), vec2(fn * aspect * 0.68, y1b)));
		}
		float bolt_w = 0.011 + 0.010 * soft;
		float arc_glow = (exp(-min_d1 / (bolt_w * 2.4)) + exp(-min_d2 / (bolt_w * 2.2)) * 0.78) * in_span;
		float arc_core = (exp(-pow(min_d1 / (bolt_w * 0.82), 2.0)) + exp(-pow(min_d2 / (bolt_w * 0.72), 2.0)) * 0.75) * in_span;

		acc += col_secondary * (aura + arc_glow * 0.48)
			+ col_primary * (spear * 0.85 + arc_glow * 0.95)
			+ col_core * ((spear * 0.95 + arc_core * 1.15) * core_strength);
	} else if (style == 4) {
		// EMERALD_HELIX_LANCE: sharp central spear + twin 3D spiral energy rings
		float spear_taper = mix(0.012, 0.068, pow(s, 0.75)) * (1.0 - smoothstep(0.84, 1.08, s_raw));
		float spear = exp(-pow(dy / max(0.008, spear_taper * (0.7 + 0.3 * soft)), 2.0)) * in_span;
		float core_line = exp(-pow(dy / max(0.006, spear_taper * 0.38), 2.0)) * in_span;

		float freq = 18.0 * max(0.35, turbulence);
		float ph1 = s * freq - t * 8.2;
		float ph2 = ph1 + 3.14159;
		float rad = mix(0.115, 0.045, s) * (0.65 + 0.35 * turbulence);
		float y_h1 = sin(ph1) * rad;
		float z_h1 = 0.55 + 0.45 * cos(ph1);
		float y_h2 = sin(ph2) * rad * 0.82;
		float z_h2 = 0.55 + 0.45 * cos(ph2);

		float hw = 0.013 + 0.011 * soft;
		float h1 = exp(-pow((dy - y_h1) / hw, 2.0)) * z_h1 * in_span * smoothstep(0.02, 0.14, s);
		float h2 = exp(-pow((dy - y_h2) / (hw * 0.85), 2.0)) * z_h2 * 0.75 * in_span * smoothstep(0.02, 0.14, s);
		float aura = exp(-pow(dy / (0.11 + 0.05 * soft), 2.0)) * in_span * 0.36;

		acc += col_secondary * (aura + (h1 + h2) * 0.4)
			+ col_primary * (spear * 0.92 + (h1 + h2) * 1.05)
			+ col_core * ((core_line * 1.15 + (h1 * z_h1 + h2 * z_h2) * 0.55) * core_strength);
	} else if (style == 5) {
		// NEBULA_VOID_RIBBON: undulating ribbon + Voronoi cellular scale pockets
		float wave = 0.068 * turbulence * (1.0 - s * 0.62) * sin(s * 6.2 + t * 3.8);
		float y_rel = dy - wave;
		float nose_cap = sqrt(max(0.0, 1.0 - pow(max(0.0, (s_raw - 0.78) / 0.27), 2.0)));
		float env = mix(0.042, 0.135, pow(s, 0.55)) * mix(1.0, nose_cap, smoothstep(0.76, 0.94, s_raw));

		float v_edge = voronoi_edge(vec2(s * 9.5 + t * 2.1, y_rel * 10.5));
		float cell_web = 1.0 - smoothstep(0.06, 0.24 + 0.08 * soft, v_edge);
		float cell_hole = smoothstep(0.12, 0.38, v_edge);
		float body_mask = smoothstep(-aa * 0.85, aa * 0.45, env - abs(y_rel)) * in_span;
		float carved_body = body_mask * mix(1.0, 0.42 + 0.58 * (1.0 - cell_hole), 1.0 - s * 0.58);
		float core_head = exp(-pow(y_rel / max(0.015, env * 0.55), 2.0)) * smoothstep(0.32, 0.98, s) * nose_fade;
		float halo = exp(-pow(y_rel / (env * 1.75 + 0.07 * soft), 2.0)) * in_span * 0.42;

		acc += col_secondary * (halo + body_mask * 0.35)
			+ col_primary * (carved_body * 0.95 + cell_web * body_mask * 0.65)
			+ col_core * ((core_head * 1.15 + cell_web * body_mask * 0.42) * core_strength);
	} else {
		// PLASMA_LASER_LANCE: ultra-fast needle diamond spear + parallel speed streaks
		float diamond = mix(0.012, 0.092, smoothstep(0.35, 0.82, s)) * (1.0 - smoothstep(0.82, 1.10, s_raw));
		float spine = exp(-pow(dy / max(0.008, (diamond + 0.018) * (0.72 + 0.28 * soft)), 2.0)) * in_span;
		float needle = exp(-pow(dy / max(0.005, diamond * 0.44 + 0.006), 2.0)) * in_span;

		// Stretched horizontal speed-line streaks flanking the core
		float lane = floor((dy + 0.5) * 44.0);
		float lane_f = fract((dy + 0.5) * 44.0) - 0.5;
		float lane_n = vnoise(vec2(s * 2.8 + t * 5.8, lane * 3.17));
		float speed_lines = exp(-pow(lane_f / (0.28 + 0.14 * soft), 2.0))
			* smoothstep(0.45, 0.88, lane_n)
			* exp(-pow(dy / (0.14 * (0.65 + 0.35 * turbulence)), 2.0)) * in_span;

		float halo = exp(-pow(dy / (0.12 + 0.05 * soft), 2.0)) * in_span * 0.38;
		acc += col_secondary * (halo + speed_lines * 0.45)
			+ col_primary * (spine * 0.95 + speed_lines * 0.92)
			+ col_core * ((needle * 1.20 + speed_lines * 0.35) * core_strength);
	}

	float burst_pulse = 1.0 + 0.35 * (1.0 - appear) * appear * 4.0;
	COLOR = vec4(acc * edge_fade * appear * intensity * burst_pulse, 1.0);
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
	_resize_pool(clampi(int(round(float(_params.get("particle_count", 44.0)))), 0, MAX_PARTICLES))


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

	var inten: float = float(_params.get("intensity", 1.18))
	var b_len: float = float(_params.get("beam_length", 1.0))
	var b_wid: float = float(_params.get("beam_width", 1.0))
	var soft_val: float = float(_params.get("softness", 0.85))
	var turb_val: float = float(_params.get("turbulence", 1.0))
	var back_a: float = float(_params.get("backing_alpha", 0.85))
	var core_val: float = float(_params.get("core_strength", 1.0))
	var collar_val: float = float(_params.get("collar_glow", 1.0))
	var flip_val: float = float(_params.get("flip_dir", 0.0))

	if is_instance_valid(_backing) and _backing.material is ShaderMaterial:
		var bm := _backing.material as ShaderMaterial
		bm.set_shader_parameter("style", style_val)
		bm.set_shader_parameter("beam_length", b_len)
		bm.set_shader_parameter("beam_width", b_wid)
		bm.set_shader_parameter("softness", soft_val)
		bm.set_shader_parameter("turbulence", turb_val)
		bm.set_shader_parameter("backing_alpha", back_a)
		bm.set_shader_parameter("flip_dir", flip_val)
		bm.set_shader_parameter("back_col", Vector3(back_col.r, back_col.g, back_col.b))

	if is_instance_valid(_glow) and _glow.material is ShaderMaterial:
		var gm := _glow.material as ShaderMaterial
		gm.set_shader_parameter("style", style_val)
		gm.set_shader_parameter("intensity", inten)
		gm.set_shader_parameter("beam_length", b_len)
		gm.set_shader_parameter("beam_width", b_wid)
		gm.set_shader_parameter("softness", soft_val)
		gm.set_shader_parameter("turbulence", turb_val)
		gm.set_shader_parameter("core_strength", core_val)
		gm.set_shader_parameter("collar_glow", collar_val)
		gm.set_shader_parameter("flip_dir", flip_val)
		gm.set_shader_parameter("col_primary", Vector3(primary_col.r, primary_col.g, primary_col.b))
		gm.set_shader_parameter("col_secondary", Vector3(secondary_col.r, secondary_col.g, secondary_col.b))
		gm.set_shader_parameter("col_core", Vector3(core_col.r, core_col.g, core_col.b))


func replay() -> void:
	_age = 0.0
	_appear = 0.0
	_sync_shader_time()


func _init_pool() -> void:
	_pool.clear()
	var count: int = clampi(int(round(float(_params.get("particle_count", 44.0)))), 0, MAX_PARTICLES)
	for i in count:
		_pool.append(_spawn_particle(true))


func _resize_pool(target_count: int) -> void:
	while _pool.size() < target_count:
		_pool.append(_spawn_particle(true))
	if _pool.size() > target_count:
		_pool.resize(target_count)


func _spawn_particle(random_phase: bool) -> Dictionary:
	var age_val: float = _rng.randf() if random_phase else 0.0
	var b_len: float = clampf(float(_params.get("beam_length", 1.0)), 0.45, 1.20)
	var x_start: float = maxf(0.10, 0.83 - 0.68 * b_len)
	var u0: float = _rng.randf_range(x_start, 0.84) if random_phase else _rng.randf_range(0.55, 0.85)
	var spread_y: float = 0.13 if preset_index != Style.PLASMA_LASER_LANCE else 0.09
	var v0: float = 0.5 + _rng.randfn() * spread_y
	var is_streak: bool = _rng.randf() < (0.65 if preset_index in [Style.THUNDER_VOLT_SPEAR, Style.PLASMA_LASER_LANCE, Style.EMERALD_HELIX_LANCE] else 0.40)
	var p: Dictionary = {
		"u": clampf(u0, 0.08, 0.90),
		"v": clampf(v0, 0.14, 0.86),
		"vx": -_rng.randf_range(0.45, 1.15),
		"vy": _rng.randf_range(-0.14, 0.14),
		"age": age_val,
		"life": _rng.randf_range(0.35, 0.95),
		"sz": _rng.randf_range(1.6, 3.4),
		"streak": _rng.randf_range(18.0, 52.0) if is_streak else 0.0,
		"phase": _rng.randf() * TAU,
		"hot": _rng.randf(),
	}
	if preset_index == Style.SOLAR_FLAME_JET:
		p["vy"] = _rng.randf_range(-0.22, 0.12)
	return p


func _process(d: float) -> void:
	_age += d
	var speed_mul: float = maxf(0.0, float(_params.get("speed", 1.0)))
	var sd: float = d * speed_mul
	_sim_t += sd
	var raw_a: float = clampf(_age / 0.30, 0.0, 1.0)
	_appear = 1.0 - pow(1.0 - raw_a, 3.0)
	_sync_shader_time()

	if sd > 0.0:
		for i in _pool.size():
			var p: Dictionary = _pool[i]
			var life_val: float = float(p["life"])
			var age_val: float = float(p["age"]) + sd / maxf(0.1, life_val)
			var u_val: float = float(p["u"]) + float(p["vx"]) * sd
			var v_val: float = float(p["v"]) + float(p["vy"]) * sd
			if age_val >= 1.0 or u_val < 0.07 or v_val < 0.08 or v_val > 0.92:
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
	var preset: Dictionary = PRESETS[preset_index]
	var hue_shift: float = float(_params.get("hue_shift", 0.0))
	var sat_mul: float = float(_params.get("saturation", 1.0))
	var c_prim: Color = _tint_color(preset.get("primary", Color.WHITE), hue_shift, sat_mul)
	var c_core: Color = _tint_color(preset.get("core", Color.WHITE), hue_shift, sat_mul)
	var bw: float = maxf(0.35, float(_params.get("beam_width", 1.0)))
	var sz_mul: float = float(_params.get("particle_size", 1.0))
	var flipped: bool = float(_params.get("flip_dir", 0.0)) > 0.5
	var glow_t: Texture2D = Vfx.glow_tex()

	for p in _pool:
		var tt: float = float(p["age"])
		if tt >= 1.0:
			continue
		var u_norm: float = float(p["u"])
		if flipped:
			u_norm = 1.0 - u_norm
		var v_norm: float = clampf(0.5 + (float(p["v"]) - 0.5) * bw, 0.08, 0.92)
		var env_x: float = clampf((u_norm - 0.06) / 0.10, 0.0, 1.0) * clampf((0.94 - u_norm) / 0.10, 0.0, 1.0)
		var env_y: float = clampf((v_norm - 0.08) / 0.12, 0.0, 1.0) * clampf((0.92 - v_norm) / 0.12, 0.0, 1.0)
		var fade: float = sin(tt * PI) * _appear * env_x * env_y
		var tw: float = 0.65 + 0.35 * sin(_sim_t * 9.0 + float(p["phase"]))
		var alpha: float = clampf(fade * tw, 0.0, 1.0)
		if alpha <= 0.02:
			continue

		var pos := Vector2(u_norm * rect_sz.x, v_norm * rect_sz.y)
		var sz: float = maxf(1.2, float(p["sz"]) * (rect_sz.y / 360.0) * sz_mul)
		var col: Color = c_prim.lerp(c_core, float(p["hot"]))
		var streak_len: float = float(p["streak"]) * (rect_sz.x / 760.0) * sz_mul

		if streak_len > 1.0:
			var vx_val: float = float(p["vx"]) * (-1.0 if flipped else 1.0)
			var vy_val: float = float(p["vy"])
			var ang: float = Vector2(vx_val * rect_sz.x, vy_val * rect_sz.y).angle()
			_particles.draw_set_transform(pos, ang, Vector2.ONE)
			var w_outer: float = streak_len * 1.35
			var h_outer: float = sz * 4.2
			_particles.draw_texture_rect(glow_t, Rect2(Vector2(-w_outer * 0.5, -h_outer * 0.5), Vector2(w_outer, h_outer)), false, Color(col, alpha * 0.42))
			var w_inner: float = streak_len * 0.85
			var h_inner: float = sz * 1.8
			_particles.draw_texture_rect(glow_t, Rect2(Vector2(-w_inner * 0.5, -h_inner * 0.5), Vector2(w_inner, h_inner)), false, Color(c_core, alpha * 0.82))
		else:
			_particles.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var halo: float = sz * 4.0
			_particles.draw_texture_rect(glow_t, Rect2(pos - Vector2(halo, halo), Vector2(halo * 2.0, halo * 2.0)), false, Color(c_prim, alpha * 0.44))
			var core_r: float = sz * 1.65
			_particles.draw_texture_rect(glow_t, Rect2(pos - Vector2(core_r, core_r), Vector2(core_r * 2.0, core_r * 2.0)), false, Color(col, alpha * 0.86))

	_particles.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
