class_name CardVfxOverlays
extends RefCounted
## Specialized SpellCard VFX overlays built for gl_compatibility:
## 1. GrayscaleOverlay: turns the card silhouette black-and-white when durability reaches 0,
##    while sibling VFX nodes rendered after it keep 100% of their original color.
## 2. DurabilityRift: cuts power-diagram cracks (reusing PuppetShatter.tile_seeded) that widen
##    each time durability drops, filled with live Astral Rift VFX using saved game parameters.
## 3. ChargeBorder: wraps Emerald Stream VFX around the card perimeter with saved parameters,
##    scaling Glow Intensity evenly from 0.3 (1 charge) to 1.0 (max charge).
## 4. ReadyBorder: wraps Gilded Void VFX around the card perimeter with saved parameters
##    when the card's chant combo matched and it is ready to activate (charges > 0).


static func compute_charge_intensity(charge_count: int, charge_at: int) -> float:
	if charge_count <= 0 or charge_at < 2:
		return 0.0
	var max_stored: int = maxi(1, charge_at - 1)
	if max_stored <= 1:
		return 1.0
	var frac: float = clampf(float(charge_count - 1) / float(max_stored - 1), 0.0, 1.0)
	return lerpf(0.3, 1.0, frac)


static func _view_uv_rect(view: Dictionary, key: String, fallback: Rect2) -> Vector4:
	var raw: Variant = view.get(key, fallback)
	var r: Rect2 = raw if raw is Rect2 else fallback
	return Vector4(
		r.position.x / SpellCard.STUDIO_W,
		r.position.y / SpellCard.STUDIO_H,
		r.end.x / SpellCard.STUDIO_W,
		r.end.y / SpellCard.STUDIO_H
	)


# ------------------------------------------------------------------ 1. Grayscale Overlay (Durability 0)

class GrayscaleOverlay extends Control:
	const _SHADER_CODE := "shader_type canvas_item;\nuniform sampler2D screen_tex : hint_screen_texture, filter_linear;\n" + """
uniform sampler2D frame_tex : filter_linear;
uniform bool has_frame = false;
uniform vec4 art_uv_rect = vec4(0.0293, 0.022, 0.9707, 0.715);
uniform vec4 desc_uv_rect = vec4(0.0373, 0.779, 0.9627, 0.974);

void fragment() {
	float in_art = step(art_uv_rect.x, UV.x) * step(UV.x, art_uv_rect.z)
		* step(art_uv_rect.y, UV.y) * step(UV.y, art_uv_rect.w);
	float in_desc = step(desc_uv_rect.x, UV.x) * step(UV.x, desc_uv_rect.z)
		* step(desc_uv_rect.y, UV.y) * step(UV.y, desc_uv_rect.w);
	float card_a = has_frame ? max(texture(frame_tex, UV).a, max(in_art, in_desc)) : 1.0;
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(vec3(lum), card_a);
}
"""
	static var _shader: Shader

	var _copy: BackBufferCopy
	var _rect: ColorRect
	var _mat: ShaderMaterial

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _shader == null:
			_shader = Shader.new()
			_shader.code = _SHADER_CODE

		_copy = BackBufferCopy.new()
		_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT  # (RECT left the shader reading an empty buffer: a black card)
		add_child(_copy)

		_rect = ColorRect.new()
		_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_mat = ShaderMaterial.new()
		_mat.shader = _shader
		_rect.material = _mat
		add_child(_rect)

	func set_card_mask(frame_t: Texture2D, view: Dictionary) -> void:
		if _mat == null:
			return
		_mat.set_shader_parameter("has_frame", frame_t != null)
		if frame_t != null:
			_mat.set_shader_parameter("frame_tex", frame_t)
		_mat.set_shader_parameter("art_uv_rect", CardVfxOverlays._view_uv_rect(view, "art_win", Rect2(22.0, 22.0, 706.0, 693.0)))
		_mat.set_shader_parameter("desc_uv_rect", CardVfxOverlays._view_uv_rect(view, "desc_center", Rect2(28.0, 779.0, 694.0, 195.0)))


# ------------------------------------------------------------------ 2. Durability Astral Rift Cracks

class DurabilityRift extends Control:
	const _BACK_SHADER_CODE := "shader_type canvas_item;\n" + EnergyPillar._NOISE_GLSL + """
uniform sampler2D frame_tex : filter_linear;
uniform bool has_frame = false;
uniform vec4 art_uv_rect = vec4(0.0293, 0.022, 0.9707, 0.715);
uniform vec4 desc_uv_rect = vec4(0.0373, 0.779, 0.9627, 0.974);
uniform float t = 0.0;
uniform float softness = 1.2;
uniform float backing_alpha = 1.0;
uniform vec3 back_col = vec3(0.02, 0.02, 0.08);

void fragment() {
	float in_art = step(art_uv_rect.x, UV.x) * step(UV.x, art_uv_rect.z)
		* step(art_uv_rect.y, UV.y) * step(UV.y, art_uv_rect.w);
	float in_desc = step(desc_uv_rect.x, UV.x) * step(UV.x, desc_uv_rect.z)
		* step(desc_uv_rect.y, UV.y) * step(UV.y, desc_uv_rect.w);
	float card_a = has_frame ? max(texture(frame_tex, UV).a, max(in_art, in_desc)) : 1.0;

	float depth = clamp(COLOR.r, 0.0, 1.0);
	float wall_soft = clamp(0.18 + 0.10 * softness, 0.12, 0.45);
	float wall_mask = smoothstep(0.0, wall_soft, depth);
	float n1 = fbm3(vec2(UV.x * 7.0, UV.y * 5.0 - t * 0.65));
	float n2 = fbm3(vec2(UV.x * 11.0 + 4.3, UV.y * 8.0 - t * 1.1));
	float mist = n1 * 0.65 + n2 * 0.35;
	vec3 col = mix(back_col * 0.35, back_col * 1.15, mist);
	// Slightly darker rim along the fractured edge so cracks pop on both light and dark card art
	float rim_dark = 1.0 - smoothstep(0.0, 0.35, depth);
	col = mix(col, back_col * 0.2, rim_dark * 0.65);
	float alpha = clamp(0.92 * wall_mask * clamp(backing_alpha, 0.0, 1.0) + rim_dark * 0.55, 0.0, 0.96) * card_a;
	COLOR = vec4(col, alpha);
}
"""

	const _GLOW_SHADER_CODE := "shader_type canvas_item;\nrender_mode blend_add;\n" + EnergyPillar._NOISE_GLSL + """
uniform sampler2D frame_tex : filter_linear;
uniform bool has_frame = false;
uniform vec4 art_uv_rect = vec4(0.0293, 0.022, 0.9707, 0.715);
uniform vec4 desc_uv_rect = vec4(0.0373, 0.779, 0.9627, 0.974);
uniform float t = 0.0;
uniform float intensity = 0.98;
uniform float width_scale = 1.0;
uniform float softness = 1.2;
uniform float core_strength = 1.0;
uniform vec3 col_primary = vec3(0.14, 0.56, 1.0);
uniform vec3 col_secondary = vec3(0.48, 0.14, 0.95);
uniform vec3 col_core = vec3(0.78, 0.94, 1.0);

void fragment() {
	float in_art = step(art_uv_rect.x, UV.x) * step(UV.x, art_uv_rect.z)
		* step(art_uv_rect.y, UV.y) * step(UV.y, art_uv_rect.w);
	float in_desc = step(desc_uv_rect.x, UV.x) * step(UV.x, desc_uv_rect.z)
		* step(desc_uv_rect.y, UV.y) * step(UV.y, desc_uv_rect.w);
	float card_a = has_frame ? max(texture(frame_tex, UV).a, max(in_art, in_desc)) : 1.0;

	vec2 uv = UV;
	float soft = clamp(softness, 0.3, 2.5);
	float depth = clamp(COLOR.r, 0.0, 1.0);
	float in_rift = smoothstep(0.0, clamp(0.32 + 0.16 * soft, 0.15, 0.75), depth);

	// Exact Astral Rift (EnergyPillar style == 2) dual-scrolling nebula + twinkling star field
	vec2 neb_uv1 = vec2(uv.x * 4.2, uv.y * 3.6 - t * 0.18);
	vec2 neb_uv2 = vec2(uv.x * 5.8 + 2.4, uv.y * 4.4 + t * 0.14);
	float n_a = fbm3(neb_uv1);
	float n_b = fbm3(neb_uv2);
	float cloud = smoothstep(0.18, 0.80, n_a * 0.7 + n_b * 0.6);
	float hot_cloud = smoothstep(0.44, 0.88, n_a * n_b * 2.2);

	vec2 star_grid = uv * vec2(44.0, 62.0);
	vec2 sid = floor(star_grid);
	vec2 sf = fract(star_grid) - 0.5;
	float sr = hash21(sid);
	float star = 0.0;
	if (sr > 0.78) {
		vec2 soff = vec2(hash21(sid + 1.3), hash21(sid + 7.9)) - 0.5;
		float sd = length(sf - soff * 0.55);
		float tw = 0.45 + 0.55 * sin(t * (2.5 + sr * 4.0) + sr * 40.0);
		star = exp(-sd * sd * (16.0 / (0.6 + 0.4 * soft))) * tw * 1.45;
	}

	float rim_aura = exp(-pow((depth - 0.22) / clamp(0.18 * soft, 0.08, 0.42), 2.0)) * 0.48 * max(0.3, width_scale);
	float center_beam = pow(depth, 1.6) * 0.35;
	vec3 neb_col = mix(col_primary, col_secondary, smoothstep(0.2, 0.8, n_b)) * (cloud * 1.05 + center_beam)
		+ mix(col_secondary, col_core, 0.48) * hot_cloud * 0.95 * core_strength
		+ col_core * star * core_strength;
	vec3 acc = neb_col * in_rift + col_primary * rim_aura;
	COLOR = vec4(acc * intensity * card_a, 1.0);
}
"""

	const CELL_COUNT := 10

	static var _back_shader: Shader
	static var _glow_shader: Shader

	var zoom: float = 1.0
	var dur_lost: int = 0
	var dur_max: int = 0
	var seed_key: String = ""
	var crack_width: float = 0.0

	var _back_mesh: MeshInstance2D
	var _glow_mesh: MeshInstance2D
	var _particles: Control
	var _back_mat: ShaderMaterial
	var _glow_mat: ShaderMaterial

	var _params: Dictionary = {}
	var _sim_t: float = 0.0
	var _pool: Array[Dictionary] = []
	var _segments: Array[PackedVector2Array] = []
	var _rng := RandomNumberGenerator.new()
	var _built_key: String = ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false
		_rng.randomize()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _back_shader == null:
			_back_shader = Shader.new()
			_back_shader.code = _BACK_SHADER_CODE
		if _glow_shader == null:
			_glow_shader = Shader.new()
			_glow_shader.code = _GLOW_SHADER_CODE

		_back_mesh = MeshInstance2D.new()
		_back_mat = ShaderMaterial.new()
		_back_mat.shader = _back_shader
		_back_mesh.material = _back_mat
		add_child(_back_mesh)

		_glow_mesh = MeshInstance2D.new()
		_glow_mat = ShaderMaterial.new()
		_glow_mat.shader = _glow_shader
		_glow_mesh.material = _glow_mat
		add_child(_glow_mesh)

		_particles = Control.new()
		_particles.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_particles.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var pmat := CanvasItemMaterial.new()
		pmat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_particles.material = pmat
		_particles.draw.connect(_draw_particles)
		add_child(_particles)

		resized.connect(_rebuild_if_needed)
		refresh_params()
		_rebuild_if_needed()

	func set_card_mask(frame_t: Texture2D, view: Dictionary) -> void:
		var art_v: Vector4 = CardVfxOverlays._view_uv_rect(view, "art_win", Rect2(22.0, 22.0, 706.0, 693.0))
		var desc_v: Vector4 = CardVfxOverlays._view_uv_rect(view, "desc_center", Rect2(28.0, 779.0, 694.0, 195.0))
		for m in [_back_mat, _glow_mat]:
			if m == null:
				continue
			m.set_shader_parameter("has_frame", frame_t != null)
			if frame_t != null:
				m.set_shader_parameter("frame_tex", frame_t)
			m.set_shader_parameter("art_uv_rect", art_v)
			m.set_shader_parameter("desc_uv_rect", desc_v)

	func configure(p_dur_left: int, p_dur_max: int, p_seed_key: String, p_zoom: float) -> void:
		dur_max = p_dur_max
		dur_lost = maxi(0, p_dur_max - p_dur_left) if (p_dur_max > 0 and p_dur_left >= 0) else 0
		seed_key = p_seed_key
		zoom = p_zoom
		_rebuild_if_needed()

	func refresh_params() -> void:
		_params = EnergyPillar.get_params(EnergyPillar.Style.ASTRAL_RIFT)
		var preset: Dictionary = EnergyPillar.get_preset(EnergyPillar.Style.ASTRAL_RIFT)
		var hue_shift: float = float(_params.get("hue_shift", 0.0))
		var sat_mul: float = float(_params.get("saturation", 1.0))

		var c_prim: Color = EnergyPillar._tint_color(preset.get("primary", Color(0.14, 0.56, 1.0)), hue_shift, sat_mul)
		var c_sec: Color = EnergyPillar._tint_color(preset.get("secondary", Color(0.48, 0.14, 0.95)), hue_shift, sat_mul)
		var c_core: Color = EnergyPillar._tint_color(preset.get("core", Color(0.78, 0.94, 1.0)), hue_shift, sat_mul)
		var c_back: Color = EnergyPillar._tint_color(preset.get("back", Color(0.02, 0.02, 0.08)), hue_shift, sat_mul)

		var inten: float = float(_params.get("intensity", 0.98))
		var width_val: float = float(_params.get("width", 1.0))
		var soft_val: float = float(_params.get("softness", 1.2))
		var back_a: float = float(_params.get("backing_alpha", 1.0))
		var core_val: float = float(_params.get("core_strength", 1.0))

		if _back_mat != null:
			_back_mat.set_shader_parameter("softness", soft_val)
			_back_mat.set_shader_parameter("backing_alpha", back_a)
			_back_mat.set_shader_parameter("back_col", Vector3(c_back.r, c_back.g, c_back.b))
		if _glow_mat != null:
			_glow_mat.set_shader_parameter("intensity", inten)
			_glow_mat.set_shader_parameter("width_scale", width_val)
			_glow_mat.set_shader_parameter("softness", soft_val)
			_glow_mat.set_shader_parameter("core_strength", core_val)
			_glow_mat.set_shader_parameter("col_primary", Vector3(c_prim.r, c_prim.g, c_prim.b))
			_glow_mat.set_shader_parameter("col_secondary", Vector3(c_sec.r, c_sec.g, c_sec.b))
			_glow_mat.set_shader_parameter("col_core", Vector3(c_core.r, c_core.g, c_core.b))
		_resize_pool()

	func _rebuild_if_needed() -> void:
		if dur_max <= 0 or dur_lost <= 0:
			crack_width = 0.0
			visible = false
			set_process(false)
			_built_key = ""
			if _back_mesh != null:
				_back_mesh.mesh = null
			if _glow_mesh != null:
				_glow_mesh.mesh = null
			_segments.clear()
			return

		if dur_max <= 1:
			crack_width = 5.6 * zoom
		else:
			var ratio: float = clampf(float(mini(dur_lost, dur_max) - 1) / float(dur_max - 1), 0.0, 1.0)
			crack_width = lerpf(3.2, 7.2, ratio) * zoom

		if size.x <= 2.0 or size.y <= 2.0 or _back_mesh == null:
			visible = true
			return

		var key: String = "%s|%d|%d|%.1f|%.1f|%.2f" % [seed_key, dur_lost, dur_max, size.x, size.y, zoom]
		if key == _built_key and _back_mesh.mesh != null:
			visible = true
			set_process(true)
			return
		_built_key = key

		var box := Rect2(Vector2.ZERO, size)
		var sv: int = hash(seed_key)
		var half_gap: float = crack_width * 0.5
		var cells_full: Array[PackedVector2Array] = PuppetShatter.tile_seeded(box, CELL_COUNT, sv, 0.0)
		var cells_inset: Array[PackedVector2Array] = PuppetShatter.tile_seeded(box, CELL_COUNT, sv, half_gap)

		var verts := PackedVector2Array()
		var uvs := PackedVector2Array()
		var cols := PackedColorArray()
		_segments.clear()

		var inv_sz := Vector2(1.0 / maxf(1.0, size.x), 1.0 / maxf(1.0, size.y))
		var inset_count: int = cells_inset.size()
		for i in cells_full.size():
			var full_poly: PackedVector2Array = cells_full[i]
			if full_poly.size() < 3:
				continue
			_collect_internal_segments(full_poly, box)
			var inset_poly: PackedVector2Array = _match_inset_cell(full_poly, cells_inset, i if i < inset_count else -1)
			if inset_poly.size() < 3:
				_append_triangulated(full_poly, inset_poly, half_gap, inv_sz, verts, uvs, cols)
				continue

			var mid := Vector2.ZERO
			for pt in inset_poly:
				mid += pt
			mid /= float(inset_poly.size())

			var n_v: int = full_poly.size()
			for k in n_v:
				var a: Vector2 = full_poly[k]
				var b: Vector2 = full_poly[(k + 1) % n_v]
				var tri := PackedVector2Array([mid, a, b])
				var clipped: Array[PackedVector2Array] = Geometry2D.clip_polygons(tri, inset_poly)
				for cp in clipped:
					if cp.size() >= 3 and not Geometry2D.is_polygon_clockwise(cp):
						_append_triangulated(cp, inset_poly, half_gap, inv_sz, verts, uvs, cols)

		var mesh := ArrayMesh.new()
		if verts.size() >= 3:
			var arr: Array = []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = verts
			arr[Mesh.ARRAY_TEX_UV] = uvs
			arr[Mesh.ARRAY_COLOR] = cols
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		_back_mesh.mesh = mesh
		_glow_mesh.mesh = mesh
		visible = true
		set_process(true)
		_resize_pool()

	func _match_inset_cell(full_poly: PackedVector2Array, insets: Array[PackedVector2Array], hint_idx: int) -> PackedVector2Array:
		var fc := Vector2.ZERO
		for pt in full_poly:
			fc += pt
		fc /= float(maxi(1, full_poly.size()))
		if hint_idx >= 0 and hint_idx < insets.size():
			var cand: PackedVector2Array = insets[hint_idx]
			if cand.size() >= 3 and Geometry2D.is_point_in_polygon(cand[0], full_poly):
				return cand
		var best := PackedVector2Array()
		var best_d := INF
		for cand in insets:
			if cand.size() < 3:
				continue
			var cc := Vector2.ZERO
			for pt in cand:
				cc += pt
			cc /= float(cand.size())
			if Geometry2D.is_point_in_polygon(cc, full_poly):
				var dd: float = cc.distance_squared_to(fc)
				if dd < best_d:
					best_d = dd
					best = cand
		return best

	func _collect_internal_segments(poly: PackedVector2Array, box: Rect2) -> void:
		var eps: float = 1.5
		var n_v: int = poly.size()
		for k in n_v:
			var a: Vector2 = poly[k]
			var b: Vector2 = poly[(k + 1) % n_v]
			if a.distance_squared_to(b) < 9.0:
				continue
			var m: Vector2 = (a + b) * 0.5
			if m.x <= box.position.x + eps or m.x >= box.end.x - eps or m.y <= box.position.y + eps or m.y >= box.end.y - eps:
				continue
			_segments.append(PackedVector2Array([a, b]))

	func _append_triangulated(
		poly: PackedVector2Array,
		inset_poly: PackedVector2Array,
		half_gap: float,
		inv_sz: Vector2,
		verts: PackedVector2Array,
		uvs: PackedVector2Array,
		cols: PackedColorArray
	) -> void:
		var idx: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
		if idx.size() < 3:
			return
		var inv_gap: float = 1.0 / maxf(0.5, half_gap)
		for ti in idx:
			var pt: Vector2 = poly[ti]
			verts.append(pt)
			uvs.append(Vector2(pt.x * inv_sz.x, pt.y * inv_sz.y))
			var depth: float = 1.0
			if inset_poly.size() >= 3:
				depth = clampf(_dist_to_polygon_edges(pt, inset_poly) * inv_gap, 0.0, 1.0)
			cols.append(Color(depth, 1.0, 1.0, 1.0))

	static func _dist_to_polygon_edges(pt: Vector2, poly: PackedVector2Array) -> float:
		var best: float = INF
		var n_v: int = poly.size()
		for k in n_v:
			var a: Vector2 = poly[k]
			var b: Vector2 = poly[(k + 1) % n_v]
			var closest: Vector2 = Geometry2D.get_closest_point_to_segment(pt, a, b)
			var dd: float = pt.distance_to(closest)
			if dd < best:
				best = dd
		return best

	func _resize_pool() -> void:
		var raw_cnt: float = float(_params.get("particle_count", 52.0))
		var cap: int = 24 if zoom <= 1.05 else 44
		var target_cnt: int = mini(cap, clampi(int(round(raw_cnt * 0.65)), 0, 64))
		while _pool.size() < target_cnt:
			_pool.append(_spawn_particle(true))
		if _pool.size() > target_cnt:
			_pool.resize(target_cnt)

	func _spawn_particle(random_phase: bool) -> Dictionary:
		var seg_i: int = _rng.randi() % maxi(1, _segments.size())
		return {
			"seg": seg_i,
			"s": _rng.randf(),
			"ds": _rng.randf_range(-0.14, 0.14),
			"age": _rng.randf() if random_phase else 0.0,
			"life": _rng.randf_range(1.2, 2.4),
			"sz": _rng.randf_range(1.1, 2.5),
			"phase": _rng.randf() * TAU,
			"hot": _rng.randf(),
		}

	func _process(d: float) -> void:
		if not visible or _segments.is_empty():
			return
		var speed_mul: float = maxf(0.0, float(_params.get("speed", 0.85)))
		var sd: float = d * speed_mul
		_sim_t += sd
		if _back_mat != null:
			_back_mat.set_shader_parameter("t", _sim_t)
		if _glow_mat != null:
			_glow_mat.set_shader_parameter("t", _sim_t)
		if sd > 0.0:
			for i in _pool.size():
				var p: Dictionary = _pool[i]
				var age_v: float = float(p["age"]) + sd / maxf(0.1, float(p["life"]))
				var s_v: float = float(p["s"]) + float(p["ds"]) * sd
				if age_v >= 1.0 or s_v < 0.0 or s_v > 1.0:
					_pool[i] = _spawn_particle(false)
				else:
					p["age"] = age_v
					p["s"] = s_v
					_pool[i] = p
		if is_instance_valid(_particles):
			_particles.queue_redraw()

	func _draw_particles() -> void:
		if not visible or _segments.is_empty() or _pool.is_empty():
			return
		var p_alpha: float = float(_params.get("particle_alpha", 0.95))
		if p_alpha <= 0.005:
			return
		var preset: Dictionary = EnergyPillar.get_preset(EnergyPillar.Style.ASTRAL_RIFT)
		var hue_shift: float = float(_params.get("hue_shift", 0.0))
		var sat_mul: float = float(_params.get("saturation", 1.0))
		var c_prim: Color = EnergyPillar._tint_color(preset.get("primary", Color(0.14, 0.56, 1.0)), hue_shift, sat_mul)
		var c_core: Color = EnergyPillar._tint_color(preset.get("core", Color(0.78, 0.94, 1.0)), hue_shift, sat_mul)
		var sz_mul: float = float(_params.get("particle_size", 0.95))
		var glow_t: Texture2D = Vfx.glow_tex()
		var seg_cnt: int = _segments.size()

		for p in _pool:
			var tt: float = float(p["age"])
			if tt >= 1.0:
				continue
			var seg: PackedVector2Array = _segments[int(p["seg"]) % seg_cnt]
			var pos: Vector2 = seg[0].lerp(seg[1], float(p["s"]))
			var fade: float = sin(tt * PI)
			var tw: float = 0.65 + 0.35 * sin(_sim_t * 7.5 + float(p["phase"]))
			var alpha: float = clampf(fade * tw * p_alpha, 0.0, 1.0)
			if alpha <= 0.02:
				continue
			var sz: float = maxf(0.9, float(p["sz"]) * zoom * 0.62 * sz_mul)
			var col: Color = c_prim.lerp(c_core, float(p["hot"]))
			var halo: float = sz * 3.6
			_particles.draw_texture_rect(glow_t, Rect2(pos - Vector2(halo, halo), Vector2(halo * 2.0, halo * 2.0)), false, Color(c_prim, alpha * 0.42))
			var core_r: float = sz * 1.45
			_particles.draw_texture_rect(glow_t, Rect2(pos - Vector2(core_r, core_r), Vector2(core_r * 2.0, core_r * 2.0)), false, Color(col, alpha * 0.85))


# ------------------------------------------------------------------ 3. Charge Emerald Stream Border

class ChargeBorder extends Control:
	const PAD_BASE := 20.0

	const _SDF_GLSL := """
float rounded_box_sdf(vec2 p, vec2 half_ext, float r) {
	vec2 q = abs(p) - (half_ext - vec2(r));
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
"""

	const _BACK_SHADER_CODE := "shader_type canvas_item;\n" + EnergyPillar._NOISE_GLSL + _SDF_GLSL + """
uniform float t = 0.0;
uniform float width_scale = 0.88;
uniform float softness = 1.3;
uniform float backing_alpha = 0.02;
uniform vec3 back_col = vec3(0.02, 0.06, 0.03);
uniform vec2 card_size = vec2(180.0, 240.0);
uniform float pad_px = 20.0;
uniform float zoom_px = 1.0;

void fragment() {
	vec2 total_sz = card_size + vec2(pad_px * 2.0);
	vec2 p = (UV - 0.5) * total_sz;
	float soft = clamp(softness, 0.3, 2.5);
	float w_mul = max(0.3, width_scale);

	float edge_fade = smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.86, UV.x)
		* smoothstep(0.0, 0.11, UV.y) * smoothstep(1.0, 0.89, UV.y);

	vec2 half_ext = card_size * 0.5 - vec2(2.5 * zoom_px);
	float corner_r = 10.0 * zoom_px;
	float sd = rounded_box_sdf(p, half_ext, corner_r);

	float ang = atan(p.y, p.x);
	vec2 circ1 = vec2(cos(ang - t * 0.65), sin(ang - t * 0.65)) * 2.4;
	vec2 circ2 = vec2(cos(ang * 2.0 + t * 1.1), sin(ang * 2.0 + t * 1.1)) * 3.1;
	float mist = fbm3(circ1 + vec2(sd * 0.04)) * 0.65 + fbm3(circ2 + vec2(4.3, 1.7)) * 0.35;

	float band_w = (7.5 + 2.5 * mist) * zoom_px * w_mul;
	float mist_w = 5.5 * zoom_px * soft;
	float body_alpha = 1.0 - smoothstep(band_w - mist_w, band_w + mist_w * 0.85, abs(sd));
	float alpha = clamp(body_alpha * 0.85, 0.0, 0.92) * edge_fade * clamp(backing_alpha, 0.0, 1.0);
	vec3 col = mix(back_col * 0.5, back_col, mist);
	COLOR = vec4(col, alpha);
}
"""

	const _GLOW_SHADER_CODE := "shader_type canvas_item;\nrender_mode blend_add;\n" + EnergyPillar._NOISE_GLSL + _SDF_GLSL + """
uniform float t = 0.0;
uniform float intensity = 0.3;
uniform float width_scale = 0.88;
uniform float softness = 1.3;
uniform float core_strength = 1.0;
uniform vec3 col_primary = vec3(0.1, 0.92, 0.36);
uniform vec3 col_secondary = vec3(0.04, 0.45, 0.16);
uniform vec3 col_core = vec3(0.82, 1.0, 0.88);
uniform vec2 card_size = vec2(180.0, 240.0);
uniform float pad_px = 20.0;
uniform float zoom_px = 1.0;

void fragment() {
	vec2 total_sz = card_size + vec2(pad_px * 2.0);
	vec2 p = (UV - 0.5) * total_sz;
	float soft = clamp(softness, 0.3, 2.5);
	float w_mul = max(0.3, width_scale);

	float edge_fade = smoothstep(0.0, 0.15, UV.x) * smoothstep(1.0, 0.85, UV.x)
		* smoothstep(0.0, 0.12, UV.y) * smoothstep(1.0, 0.88, UV.y);

	vec2 half_ext = card_size * 0.5 - vec2(2.5 * zoom_px);
	float corner_r = 10.0 * zoom_px;
	float sd = rounded_box_sdf(p, half_ext, corner_r);

	float band_w = 10.5 * zoom_px * w_mul;
	float ux = sd / band_w;
	float in_cyl = 1.0 - smoothstep(max(0.05, 0.88 - 0.23 * soft), 1.04 + 0.22 * soft, abs(ux));

	// Seamless periodic flow along card perimeter (Emerald Stream style == 1)
	float ang = atan(p.y, p.x);
	float lane = (ux * 0.5 + 0.5) * 14.0;
	float col_id = floor(lane);
	float col_sub = fract(lane);
	float col_rnd = hash21(vec2(col_id, 13.7));
	float scroll_v = 0.8 + col_rnd * 1.35;
	float flow_ang = ang + t * scroll_v * 0.55;
	float streak_n = vnoise(vec2(cos(flow_ang) * 2.8 + col_id * 1.7, sin(flow_ang) * 2.8 + col_id * 0.9));
	float thin_beam = exp(-pow((col_sub - 0.5) / clamp(0.42 * (0.7 + 0.3 * soft), 0.16, 0.65), 2.0))
		* smoothstep(0.38, 0.90, streak_n);

	float wave_n = vnoise(vec2(cos(ang - t * 0.5) * 2.2, sin(ang - t * 0.5) * 2.2));
	float smooth_shafts = 0.5 + 0.5 * sin(ux * 12.0 + wave_n * 2.5);
	float center_glow = exp(-pow(ux * 1.6, 2.0)) * 0.82 + exp(-pow(ux * 3.8, 2.0)) * 0.68;
	float side_rim = exp(-pow((abs(ux) - 0.80) / clamp(0.24 * soft, 0.08, 0.48), 2.0)) * 0.52;

	vec3 acc = col_secondary * (in_cyl * 0.52)
		+ col_primary * (center_glow * 0.65 + smooth_shafts * 0.35 * in_cyl + side_rim)
		+ mix(col_primary, col_core, 0.75) * ((thin_beam * 0.95 * in_cyl + exp(-pow(ux * 4.0, 2.0)) * 0.55) * core_strength);

	COLOR = vec4(acc * edge_fade * intensity, 1.0);
}
"""

	static var _back_shader: Shader
	static var _glow_shader: Shader

	var zoom: float = 1.0
	var card_size: Vector2 = Vector2(SpellCard.W, SpellCard.H)
	var glow_intensity: float = 0.0

	var _backing: ColorRect
	var _glow: ColorRect
	var _particles: Control
	var _back_mat: ShaderMaterial
	var _glow_mat: ShaderMaterial

	var _params: Dictionary = {}
	var _sim_t: float = 0.0
	var _pool: Array[Dictionary] = []
	var _rng := RandomNumberGenerator.new()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false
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
		_back_mat = ShaderMaterial.new()
		_back_mat.shader = _back_shader
		_backing.material = _back_mat
		add_child(_backing)

		_glow = ColorRect.new()
		_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_glow_mat = ShaderMaterial.new()
		_glow_mat.shader = _glow_shader
		_glow.material = _glow_mat
		add_child(_glow)

		_particles = Control.new()
		_particles.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_particles.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var pmat := CanvasItemMaterial.new()
		pmat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_particles.material = pmat
		_particles.draw.connect(_draw_particles)
		add_child(_particles)

		_layout_box()
		refresh_params()

	func _layout_box() -> void:
		var pad: float = PAD_BASE * zoom
		position = Vector2(-pad, -pad)
		size = card_size + Vector2(pad * 2.0, pad * 2.0)
		for m in [_back_mat, _glow_mat]:
			if m == null:
				continue
			m.set_shader_parameter("card_size", card_size)
			m.set_shader_parameter("pad_px", pad)
			m.set_shader_parameter("zoom_px", zoom)

	func configure(p_charge_count: int, p_charge_at: int, p_disabled: bool, p_card_size: Vector2, p_zoom: float) -> void:
		zoom = p_zoom
		card_size = p_card_size
		glow_intensity = 0.0 if p_disabled else CardVfxOverlays.compute_charge_intensity(p_charge_count, p_charge_at)
		var on: bool = glow_intensity > 0.001
		visible = on
		set_process(on)
		_layout_box()
		if on:
			refresh_params()

	func refresh_params() -> void:
		_params = EnergyPillar.get_params(EnergyPillar.Style.EMERALD_STREAM)
		var preset: Dictionary = EnergyPillar.get_preset(EnergyPillar.Style.EMERALD_STREAM)
		var hue_shift: float = float(_params.get("hue_shift", 0.0))
		var sat_mul: float = float(_params.get("saturation", 1.0))

		var c_prim: Color = EnergyPillar._tint_color(preset.get("primary", Color(0.1, 0.92, 0.36)), hue_shift, sat_mul)
		var c_sec: Color = EnergyPillar._tint_color(preset.get("secondary", Color(0.04, 0.45, 0.16)), hue_shift, sat_mul)
		var c_core: Color = EnergyPillar._tint_color(preset.get("core", Color(0.82, 1.0, 0.88)), hue_shift, sat_mul)
		var c_back: Color = EnergyPillar._tint_color(preset.get("back", Color(0.02, 0.06, 0.03)), hue_shift, sat_mul)

		var width_val: float = float(_params.get("width", 0.88))
		var soft_val: float = float(_params.get("softness", 1.3))
		var back_a: float = float(_params.get("backing_alpha", 0.02))
		var core_val: float = float(_params.get("core_strength", 1.0))

		if _back_mat != null:
			_back_mat.set_shader_parameter("width_scale", width_val)
			_back_mat.set_shader_parameter("softness", soft_val)
			_back_mat.set_shader_parameter("backing_alpha", back_a)
			_back_mat.set_shader_parameter("back_col", Vector3(c_back.r, c_back.g, c_back.b))
		if _glow_mat != null:
			_glow_mat.set_shader_parameter("intensity", glow_intensity)
			_glow_mat.set_shader_parameter("width_scale", width_val)
			_glow_mat.set_shader_parameter("softness", soft_val)
			_glow_mat.set_shader_parameter("core_strength", core_val)
			_glow_mat.set_shader_parameter("col_primary", Vector3(c_prim.r, c_prim.g, c_prim.b))
			_glow_mat.set_shader_parameter("col_secondary", Vector3(c_sec.r, c_sec.g, c_sec.b))
			_glow_mat.set_shader_parameter("col_core", Vector3(c_core.r, c_core.g, c_core.b))
		_resize_pool()

	func _resize_pool() -> void:
		var raw_cnt: float = float(_params.get("particle_count", 64.0))
		var cap: int = 28 if zoom <= 1.05 else 48
		var target_cnt: int = mini(cap, clampi(int(round(raw_cnt * 0.7)), 0, 64))
		while _pool.size() < target_cnt:
			_pool.append(_spawn_particle(true))
		if _pool.size() > target_cnt:
			_pool.resize(target_cnt)

	func _spawn_particle(random_phase: bool) -> Dictionary:
		return {
			"s": _rng.randf(),
			"vs": _rng.randf_range(0.08, 0.20),
			"off": _rng.randf_range(-5.0, 5.0),
			"age": _rng.randf() if random_phase else 0.0,
			"life": _rng.randf_range(0.5, 1.05),
			"sz": _rng.randf_range(1.4, 2.7),
			"len": _rng.randf_range(12.0, 28.0),
			"phase": _rng.randf() * TAU,
			"hot": _rng.randf(),
		}

	func _perimeter_point_and_angle(s_norm: float, normal_off: float) -> Array:
		var pad: float = PAD_BASE * zoom
		var inset: float = 2.5 * zoom
		var w: float = maxf(4.0, card_size.x - inset * 2.0)
		var h: float = maxf(4.0, card_size.y - inset * 2.0)
		var perim: float = 2.0 * (w + h)
		var d: float = fposmod(s_norm, 1.0) * perim
		var ox: float = pad + inset
		var oy: float = pad + inset
		var pos := Vector2.ZERO
		var tang_ang := 0.0
		if d < w:
			pos = Vector2(ox + d, oy - normal_off)
			tang_ang = 0.0
		elif d < w + h:
			pos = Vector2(ox + w + normal_off, oy + (d - w))
			tang_ang = PI * 0.5
		elif d < 2.0 * w + h:
			pos = Vector2(ox + w - (d - w - h), oy + h + normal_off)
			tang_ang = PI
		else:
			pos = Vector2(ox - normal_off, oy + h - (d - 2.0 * w - h))
			tang_ang = -PI * 0.5
		return [pos, tang_ang]

	func _process(d: float) -> void:
		if not visible:
			return
		var speed_mul: float = maxf(0.0, float(_params.get("speed", 1.05)))
		var sd: float = d * speed_mul
		_sim_t += sd
		if _back_mat != null:
			_back_mat.set_shader_parameter("t", _sim_t)
		if _glow_mat != null:
			_glow_mat.set_shader_parameter("t", _sim_t)
		if sd > 0.0:
			for i in _pool.size():
				var p: Dictionary = _pool[i]
				var age_v: float = float(p["age"]) + sd / maxf(0.1, float(p["life"]))
				var s_v: float = fposmod(float(p["s"]) + float(p["vs"]) * sd, 1.0)
				if age_v >= 1.0:
					_pool[i] = _spawn_particle(false)
				else:
					p["age"] = age_v
					p["s"] = s_v
					_pool[i] = p
		if is_instance_valid(_particles):
			_particles.queue_redraw()

	func _draw_particles() -> void:
		if not visible or _pool.is_empty():
			return
		var p_alpha: float = float(_params.get("particle_alpha", 0.85)) * clampf(glow_intensity, 0.25, 1.0)
		if p_alpha <= 0.005:
			return
		var preset: Dictionary = EnergyPillar.get_preset(EnergyPillar.Style.EMERALD_STREAM)
		var hue_shift: float = float(_params.get("hue_shift", 0.0))
		var sat_mul: float = float(_params.get("saturation", 1.0))
		var c_prim: Color = EnergyPillar._tint_color(preset.get("primary", Color(0.1, 0.92, 0.36)), hue_shift, sat_mul)
		var c_core: Color = EnergyPillar._tint_color(preset.get("core", Color(0.82, 1.0, 0.88)), hue_shift, sat_mul)
		var width_val: float = maxf(0.3, float(_params.get("width", 0.88)))
		var sz_mul: float = float(_params.get("particle_size", 0.9))
		var glow_t: Texture2D = Vfx.glow_tex()

		for p in _pool:
			var tt: float = float(p["age"])
			if tt >= 1.0:
				continue
			var fade: float = sin(tt * PI)
			var tw: float = 0.65 + 0.35 * sin(_sim_t * 7.5 + float(p["phase"]))
			var alpha: float = clampf(fade * tw * p_alpha, 0.0, 1.0)
			if alpha <= 0.02:
				continue
			var pa: Array = _perimeter_point_and_angle(float(p["s"]), float(p["off"]) * zoom * width_val)
			var pos: Vector2 = pa[0]
			var ang: float = float(pa[1])
			var sz: float = maxf(0.9, float(p["sz"]) * zoom * 0.65 * sz_mul)
			var slen: float = float(p["len"]) * zoom
			var col: Color = c_prim.lerp(c_core, float(p["hot"]))

			_particles.draw_set_transform(pos, ang, Vector2.ONE)
			var w_outer: float = slen * 1.25
			var h_outer: float = sz * 3.8
			_particles.draw_texture_rect(glow_t, Rect2(-w_outer * 0.5, -h_outer * 0.5, w_outer, h_outer), false, Color(col, alpha * 0.42))
			var w_inner: float = slen * 0.85
			var h_inner: float = sz * 1.65
			_particles.draw_texture_rect(glow_t, Rect2(-w_inner * 0.5, -h_inner * 0.5, w_inner, h_inner), false, Color(c_core, alpha * 0.78))
		_particles.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ------------------------------------------------------------------ 4. Ready-to-Active Gilded Void Border

class ReadyBorder extends Control:
	const PAD_BASE := 10.0

	const _SDF_GLSL := """
float rounded_box_sdf(vec2 p, vec2 half_ext, float r) {
	vec2 q = abs(p) - (half_ext - vec2(r));
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
"""

	const _BACK_SHADER_CODE := "shader_type canvas_item;\n" + EnergyPillar._NOISE_GLSL + _SDF_GLSL + """
uniform float t = 0.0;
uniform float width_scale = 1.0;
uniform float softness = 1.0;
uniform float backing_alpha = 1.0;
uniform vec3 back_col = vec3(0.04, 0.03, 0.01);
uniform vec2 card_size = vec2(150.0, 240.0);
uniform float pad_px = 10.0;
uniform float zoom_px = 1.0;

void fragment() {
	vec2 total_sz = card_size + vec2(pad_px * 2.0);
	vec2 p = (UV - 0.5) * total_sz;
	float soft = clamp(softness, 0.3, 2.5);
	float w_mul = max(0.3, width_scale);

	vec2 dist_to_rect = min(UV, 1.0 - UV) * total_sz;
	float edge_fade = smoothstep(0.0, 3.0 * zoom_px, dist_to_rect.x)
		* smoothstep(0.0, 3.0 * zoom_px, dist_to_rect.y);

	vec2 half_ext = card_size * 0.5 + vec2(1.6 * zoom_px);
	float corner_r = 10.0 * zoom_px;
	float sd = rounded_box_sdf(p, half_ext, corner_r);

	float ang = atan(p.y, p.x);
	vec2 circ1 = vec2(cos(ang - t * 0.65), sin(ang - t * 0.65)) * 2.4;
	vec2 circ2 = vec2(cos(ang * 2.0 + t * 1.1), sin(ang * 2.0 + t * 1.1)) * 3.1;
	float mist = fbm3(circ1 + vec2(sd * 0.06)) * 0.65 + fbm3(circ2 + vec2(4.3, 1.7)) * 0.35;

	float band_w = (4.0 + 0.8 * mist) * zoom_px * w_mul;
	float mist_w = 2.2 * zoom_px * soft;
	float ux = sd / max(0.5, band_w);
	float body_alpha = 1.0 - smoothstep(band_w - mist_w, band_w + mist_w * 0.85, abs(sd));

	// Gilded Void (style == 4): dark inverted central spine running just outside the card edge
	float center_spine = exp(-pow(ux / 0.40, 2.0));
	float core_dark = mix(0.58, 0.96, center_spine);
	body_alpha *= max(0.72, core_dark);

	float alpha = clamp(body_alpha, 0.0, 0.94) * edge_fade * clamp(backing_alpha, 0.0, 1.0);
	vec3 col = mix(back_col * 0.5, back_col, mist);
	float spine = exp(-pow(ux / 0.36, 2.0));
	col = mix(col, vec3(0.01, 0.008, 0.004), spine * 0.9);
	COLOR = vec4(col, alpha);
}
"""

	const _GLOW_SHADER_CODE := "shader_type canvas_item;\nrender_mode blend_add;\n" + EnergyPillar._NOISE_GLSL + _SDF_GLSL + """
uniform float t = 0.0;
uniform float intensity = 1.08;
uniform float width_scale = 1.0;
uniform float softness = 1.0;
uniform float core_strength = 1.0;
uniform vec3 col_primary = vec3(0.98, 0.78, 0.14);
uniform vec3 col_secondary = vec3(0.58, 0.42, 0.04);
uniform vec3 col_core = vec3(1.0, 0.96, 0.72);
uniform vec2 card_size = vec2(150.0, 240.0);
uniform float pad_px = 10.0;
uniform float zoom_px = 1.0;

void fragment() {
	vec2 total_sz = card_size + vec2(pad_px * 2.0);
	vec2 p = (UV - 0.5) * total_sz;
	float soft = clamp(softness, 0.3, 2.5);
	float w_mul = max(0.3, width_scale);

	vec2 dist_to_rect = min(UV, 1.0 - UV) * total_sz;
	float edge_fade = smoothstep(0.0, 3.0 * zoom_px, dist_to_rect.x)
		* smoothstep(0.0, 3.0 * zoom_px, dist_to_rect.y);

	vec2 half_ext = card_size * 0.5 + vec2(1.8 * zoom_px);
	float corner_r = 10.0 * zoom_px;
	float sd = rounded_box_sdf(p, half_ext, corner_r);

	float band_w = 4.6 * zoom_px * w_mul;
	float ux = sd / band_w;
	float in_cyl = 1.0 - smoothstep(max(0.05, 0.90 - 0.22 * soft), 1.02 + 0.22 * soft, abs(ux));

	// Gilded Void (style == 4): inverted dark central spine, warm feathered twin walls & flowing perimeter shimmer
	float ang = atan(p.y, p.x);
	float flow1 = fbm3(vec2(cos(ang - t * 0.85) * 2.5, sin(ang - t * 0.85) * 2.5));
	float flow2 = fbm3(vec2(cos(ang * 2.0 + t * 1.15) * 2.1 + 3.7, sin(ang * 2.0 + t * 1.15) * 2.1 + 1.9));
	float flow_mod = 0.78 + 0.44 * (flow1 * 0.65 + flow2 * 0.35);

	float spine_suppress = 1.0 - clamp(0.88 * core_strength, 0.0, 0.98) * exp(-pow(ux / 0.42, 2.0));
	float fresnel = pow(clamp(abs(ux), 0.0, 1.0), 2.2) * in_cyl;
	float side_rim = exp(-pow((abs(ux) - 0.85) / clamp(0.18 * soft, 0.07, 0.40), 2.0)) * 0.65;
	float edge_spill = smoothstep(0.32, 0.92, flow2) * in_cyl * 0.28;

	vec3 acc = col_secondary * (in_cyl * 0.40 * spine_suppress * flow_mod)
		+ col_primary * ((fresnel * 0.58 + side_rim) * spine_suppress * flow_mod + edge_spill)
		+ col_core * (side_rim * smoothstep(0.56, 0.92, flow1) * 0.32 * core_strength);

	COLOR = vec4(acc * edge_fade * intensity, 1.0);
}
"""

	static var _back_shader: Shader
	static var _glow_shader: Shader

	var zoom: float = 1.0
	var card_size: Vector2 = Vector2(SpellCard.W, SpellCard.H)

	var _backing: ColorRect
	var _glow: ColorRect
	var _particles: Control
	var _back_mat: ShaderMaterial
	var _glow_mat: ShaderMaterial

	var _params: Dictionary = {}
	var _sim_t: float = 0.0
	var _pool: Array[Dictionary] = []
	var _rng := RandomNumberGenerator.new()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false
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
		_back_mat = ShaderMaterial.new()
		_back_mat.shader = _back_shader
		_backing.material = _back_mat
		add_child(_backing)

		_glow = ColorRect.new()
		_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_glow_mat = ShaderMaterial.new()
		_glow_mat.shader = _glow_shader
		_glow.material = _glow_mat
		add_child(_glow)

		_particles = Control.new()
		_particles.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_particles.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var pmat := CanvasItemMaterial.new()
		pmat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_particles.material = pmat
		_particles.draw.connect(_draw_particles)
		add_child(_particles)

		_layout_box()
		refresh_params()

	func _layout_box() -> void:
		var pad: float = PAD_BASE * zoom
		position = Vector2(-pad, -pad)
		size = card_size + Vector2(pad * 2.0, pad * 2.0)
		for m in [_back_mat, _glow_mat]:
			if m == null:
				continue
			m.set_shader_parameter("card_size", card_size)
			m.set_shader_parameter("pad_px", pad)
			m.set_shader_parameter("zoom_px", zoom)

	func configure(p_active: bool, p_card_size: Vector2, p_zoom: float) -> void:
		zoom = p_zoom
		card_size = p_card_size
		visible = p_active
		set_process(p_active)
		_layout_box()
		if p_active:
			refresh_params()

	func refresh_params() -> void:
		_params = EnergyPillar.get_params(EnergyPillar.Style.GILDED_VOID)
		var preset: Dictionary = EnergyPillar.get_preset(EnergyPillar.Style.GILDED_VOID)
		var hue_shift: float = float(_params.get("hue_shift", 0.0))
		var sat_mul: float = float(_params.get("saturation", 1.0))

		var c_prim: Color = EnergyPillar._tint_color(preset.get("primary", Color(0.98, 0.78, 0.14)), hue_shift, sat_mul)
		var c_sec: Color = EnergyPillar._tint_color(preset.get("secondary", Color(0.58, 0.42, 0.04)), hue_shift, sat_mul)
		var c_core: Color = EnergyPillar._tint_color(preset.get("core", Color(1.0, 0.96, 0.72)), hue_shift, sat_mul)
		var c_back: Color = EnergyPillar._tint_color(preset.get("back", Color(0.04, 0.03, 0.01)), hue_shift, sat_mul)

		var inten: float = float(_params.get("intensity", 1.08))
		var width_val: float = float(_params.get("width", 1.0))
		var soft_val: float = float(_params.get("softness", 1.0))
		var back_a: float = float(_params.get("backing_alpha", 1.0))
		var core_val: float = float(_params.get("core_strength", 1.0))

		if _back_mat != null:
			_back_mat.set_shader_parameter("width_scale", width_val)
			_back_mat.set_shader_parameter("softness", soft_val)
			_back_mat.set_shader_parameter("backing_alpha", back_a)
			_back_mat.set_shader_parameter("back_col", Vector3(c_back.r, c_back.g, c_back.b))
		if _glow_mat != null:
			_glow_mat.set_shader_parameter("intensity", inten)
			_glow_mat.set_shader_parameter("width_scale", width_val)
			_glow_mat.set_shader_parameter("softness", soft_val)
			_glow_mat.set_shader_parameter("core_strength", core_val)
			_glow_mat.set_shader_parameter("col_primary", Vector3(c_prim.r, c_prim.g, c_prim.b))
			_glow_mat.set_shader_parameter("col_secondary", Vector3(c_sec.r, c_sec.g, c_sec.b))
			_glow_mat.set_shader_parameter("col_core", Vector3(c_core.r, c_core.g, c_core.b))
		_resize_pool()

	func _resize_pool() -> void:
		var raw_cnt: float = float(_params.get("particle_count", 138.0))
		var cap: int = 56 if zoom <= 1.05 else 88
		var target_cnt: int = mini(cap, clampi(int(round(raw_cnt * 0.55)), 0, 96))
		while _pool.size() < target_cnt:
			_pool.append(_spawn_particle(true))
		if _pool.size() > target_cnt:
			_pool.resize(target_cnt)

	func _spawn_particle(random_phase: bool) -> Dictionary:
		var wide: bool = _rng.randf() < 0.24
		return {
			"s": _rng.randf(),
			"vs": _rng.randf_range(0.035, 0.095),
			"off": _rng.randf_range(1.2, 5.8) if wide else _rng.randf_range(1.0, 4.2),
			"voff": _rng.randf_range(-0.9, 0.9),
			"age": _rng.randf() if random_phase else 0.0,
			"life": _rng.randf_range(1.1, 2.4),
			"sz": _rng.randf_range(1.0, 2.2),
			"phase": _rng.randf() * TAU,
			"hot": _rng.randf(),
		}

	func _perimeter_point(s_norm: float, normal_off: float) -> Vector2:
		var pad: float = PAD_BASE * zoom
		var w: float = maxf(4.0, card_size.x)
		var h: float = maxf(4.0, card_size.y)
		var perim: float = 2.0 * (w + h)
		var d: float = fposmod(s_norm, 1.0) * perim
		var ox: float = pad
		var oy: float = pad
		if d < w:
			return Vector2(ox + d, oy - normal_off)
		if d < w + h:
			return Vector2(ox + w + normal_off, oy + (d - w))
		if d < 2.0 * w + h:
			return Vector2(ox + w - (d - w - h), oy + h + normal_off)
		return Vector2(ox - normal_off, oy + h - (d - 2.0 * w - h))

	func _process(d: float) -> void:
		if not visible:
			return
		var speed_mul: float = maxf(0.0, float(_params.get("speed", 1.0)))
		var sd: float = d * speed_mul
		_sim_t += sd
		if _back_mat != null:
			_back_mat.set_shader_parameter("t", _sim_t)
		if _glow_mat != null:
			_glow_mat.set_shader_parameter("t", _sim_t)
		if sd > 0.0:
			for i in _pool.size():
				var p: Dictionary = _pool[i]
				var age_v: float = float(p["age"]) + sd / maxf(0.1, float(p["life"]))
				var s_v: float = fposmod(float(p["s"]) + float(p["vs"]) * sd, 1.0)
				if age_v >= 1.0:
					_pool[i] = _spawn_particle(false)
				else:
					p["age"] = age_v
					p["s"] = s_v
					_pool[i] = p
		if is_instance_valid(_particles):
			_particles.queue_redraw()

	func _draw_particles() -> void:
		if not visible or _pool.is_empty():
			return
		var p_alpha: float = float(_params.get("particle_alpha", 0.95))
		if p_alpha <= 0.005:
			return
		var preset: Dictionary = EnergyPillar.get_preset(EnergyPillar.Style.GILDED_VOID)
		var hue_shift: float = float(_params.get("hue_shift", 0.0))
		var sat_mul: float = float(_params.get("saturation", 1.0))
		var c_prim: Color = EnergyPillar._tint_color(preset.get("primary", Color(0.98, 0.78, 0.14)), hue_shift, sat_mul)
		var c_core: Color = EnergyPillar._tint_color(preset.get("core", Color(1.0, 0.96, 0.72)), hue_shift, sat_mul)
		var width_val: float = maxf(0.3, float(_params.get("width", 1.0)))
		var sz_mul: float = float(_params.get("particle_size", 0.95))
		var glow_t: Texture2D = Vfx.glow_tex()

		for p in _pool:
			var tt: float = float(p["age"])
			if tt >= 1.0:
				continue
			var fade: float = sin(tt * PI)
			var tw: float = 0.65 + 0.35 * sin(_sim_t * 7.5 + float(p["phase"]))
			var alpha: float = clampf(fade * tw * p_alpha, 0.0, 1.0)
			if alpha <= 0.02:
				continue
			var drift: float = float(p["off"]) + sin(_sim_t * 2.4 + float(p["phase"])) * float(p["voff"])
			var pos: Vector2 = _perimeter_point(float(p["s"]), clampf(drift, 0.6, 6.2) * zoom * width_val)
			var sz: float = maxf(0.8, float(p["sz"]) * zoom * 0.42 * sz_mul)
			var col: Color = c_prim.lerp(c_core, float(p["hot"]))
			var halo: float = sz * 2.8
			_particles.draw_texture_rect(glow_t, Rect2(pos - Vector2(halo, halo), Vector2(halo * 2.0, halo * 2.0)), false, Color(c_prim, alpha * 0.42))
			var core_r: float = sz * 1.25
			_particles.draw_texture_rect(glow_t, Rect2(pos - Vector2(core_r, core_r), Vector2(core_r * 2.0, core_r * 2.0)), false, Color(col, alpha * 0.85))
