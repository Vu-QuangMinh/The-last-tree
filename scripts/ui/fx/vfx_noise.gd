class_name VfxNoise
extends RefCounted
## Shared tileable RGBA noise pack & Pro VFX texture cache + one-shot startup shader pre-warmer.
## Replacing per-pixel FBM / Voronoi loops in fragment shaders with lookups into `pack()` cuts
## GPU ALU cost dramatically on gl_compatibility while keeping visual quality intact.
## Channel layout of vfx_noise_pack.png (256x256 seamless):
##   R = soft FBM clouds, G = warped flame/energy flow, B = Voronoi F1 cells, A = Voronoi F2-F1 cracks.

const PRO_DIR := "res://assets/Global/Fx/VfxPro/"

static var _cache: Dictionary = {}
static var _prewarmed: bool = false


static func pack() -> Texture2D:
	return pro_tex("vfx_noise_pack")


static func pro_tex(tex_name: String) -> Texture2D:
	if _cache.has(tex_name):
		return _cache[tex_name] as Texture2D
	var path: String = PRO_DIR + tex_name + ".png"
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null:
		tex = _fallback_noise()
	_cache[tex_name] = tex
	return tex


static func _fallback_noise() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261210
	for y in 64:
		for x in 64:
			var r: float = rng.randf()
			var g: float = rng.randf()
			var b: float = rng.randf()
			var a: float = rng.randf()
			img.set_pixel(x, y, Color(r, g, b, a))
	return ImageTexture.create_from_image(img)


static func _ensure_shader(code: String) -> Shader:
	var sh := Shader.new()
	sh.code = code
	return sh


## Pre-compiles core VFX shaders off-screen for 2 frames at startup so the first spell cast in
## combat does not trigger OpenGL shader compilation hitches.
static func prewarm(parent: Node) -> void:
	if _prewarmed or parent == null or DisplayServer.get_name() == "headless":
		return
	_prewarmed = true

	var noise_t: Texture2D = pack()
	var shaders: Array[Shader] = []

	if EnergyPillar._back_shader == null:
		EnergyPillar._back_shader = _ensure_shader(EnergyPillar._BACK_SHADER_CODE)
	if EnergyPillar._glow_shader == null:
		EnergyPillar._glow_shader = _ensure_shader(EnergyPillar._GLOW_SHADER_CODE)
	shaders.append(EnergyPillar._back_shader)
	shaders.append(EnergyPillar._glow_shader)

	if ProjectileVfx._back_shader == null:
		ProjectileVfx._back_shader = _ensure_shader(ProjectileVfx._BACK_SHADER_CODE)
	if ProjectileVfx._glow_shader == null:
		ProjectileVfx._glow_shader = _ensure_shader(ProjectileVfx._GLOW_SHADER_CODE)
	shaders.append(ProjectileVfx._back_shader)
	shaders.append(ProjectileVfx._glow_shader)

	if ExplosionVfx._back_shader == null:
		ExplosionVfx._back_shader = _ensure_shader(ExplosionVfx._BACK_SHADER_CODE)
	if ExplosionVfx._glow_shader == null:
		ExplosionVfx._glow_shader = _ensure_shader(ExplosionVfx._GLOW_SHADER_CODE)
	shaders.append(ExplosionVfx._back_shader)
	shaders.append(ExplosionVfx._glow_shader)

	if LightningVfx._back_shader == null:
		LightningVfx._back_shader = _ensure_shader(LightningVfx._BACK_SHADER_CODE)
	if LightningVfx._glow_shader == null:
		LightningVfx._glow_shader = _ensure_shader(LightningVfx._GLOW_SHADER_CODE)
	shaders.append(LightningVfx._back_shader)
	shaders.append(LightningVfx._glow_shader)

	if StageLight._veil_shader == null:
		StageLight._veil_shader = _ensure_shader(StageLight._VEIL)
	if StageLight._light_shader == null:
		StageLight._light_shader = _ensure_shader(StageLight._LIGHT)
	shaders.append(StageLight._veil_shader)
	shaders.append(StageLight._light_shader)

	if CraftedVfx._master_shader == null:
		CraftedVfx._master_shader = _ensure_shader(CraftedVfx._MASTER_SHADER_CODE)
	shaders.append(CraftedVfx._master_shader)

	var holder := Control.new()
	holder.name = "VfxShaderPrewarm"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.position = Vector2(-32.0, -32.0)
	holder.size = Vector2(4.0, 4.0)
	holder.modulate = Color(1.0, 1.0, 1.0, 0.01)
	for sh in shaders:
		var cr := ColorRect.new()
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cr.size = Vector2(2.0, 2.0)
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("noise_tex", noise_t)
		cr.material = mat
		holder.add_child(cr)
	parent.add_child(holder)

	var tree: SceneTree = parent.get_tree()
	if tree != null:
		var cleanup := func() -> void:
			if is_instance_valid(holder):
				holder.queue_free()
		tree.create_timer(0.15).timeout.connect(cleanup)
