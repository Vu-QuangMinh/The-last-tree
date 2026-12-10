class_name StageCurtains
extends Control
## The red silk drapes of the Puppet Stage, drawn together over the backdrop and the floor while the map is up and pulled apart again when a room is entered.
## Each side is two layers of cloth (silk_back behind, silk_mid in front, in Stage/Shared, full-size, scaled here); the right side is the left one mirrored.
## It hangs STRAIGHT (the user 2026-12-10): no parting and no curved edges. The two leading panels (silk_front, a gold band down their inner edge) meet in
## the middle, their gold glinting.
## Every panel is a fine grid bent by a shader: it hangs from its top edge, ripples all the time, its hem trails behind when it is pulled and swings back
## when it stops, and a satin light slides over the folds. They live inside the stage, under its ceiling, and are masked to the shape of the back wall + the
## floor, so the side walls and the lower floor stay in front of them. Without the pictures this does nothing.

const Z := 3  # over the scenery and the floor (z 0), under the map (CEILING_Z - 12) and the ceiling (CEILING_Z)
const TOP := -34.0
const STAGGER := 0.28  # of the whole move: how much later the outermost panel starts than the innermost
const GRID := Vector2i(24, 40)  # cells of a panel's grid
## The left side, back to front: [picture, shut x of its left edge, width, brightness]
const PANELS := [
	["silk_back", -150.0, 500.0, 0.62], ["silk_back", 210.0, 500.0, 0.68], ["silk_back", 450.0, 500.0, 0.74],
	["silk_mid", -90.0, 380.0, 0.9], ["silk_mid", 190.0, 380.0, 0.96], ["silk_mid", 380.0, 380.0, 0.92], ["silk_mid", 570.0, 380.0, 1.0],
	["silk_front", 662.0, 300.0, 1.0],  # (its right edge stops just at the middle; nothing under it reaches further, so the gold always leads)
]
const SHADOW_SHIFT := Vector2(-30.0, 8.0)  # towards the outer side and down (in the panel's own, unmirrored, space)

const _BEND := """
shader_type canvas_item;
uniform float t = 0.0;
uniform float phase = 0.0;
uniform float amp = 3.0;  // px the cloth ripples
uniform float lag = 0.0;  // px the hem is behind the top
uniform float edge = 0.0;  // 1 = a leading panel: its inner edge is crisp and hangs still, so the gold band stays straight
varying vec4 tint;
varying float fold;
void vertex() {
	tint = COLOR;  // (its modulate: the brightness and the warm-up must work on it)
	float h = UV.y;
	float hang = pow(h, 1.3);  // (held at the top)
	float a = h * 3.5 - t * 1.5 + phase + UV.x * 2.6;
	float b = UV.x * 15.0 + h * 0.8 + t * 0.9 + phase * 1.7;
	float c = h * 7.0 - t * 2.3 + UV.x * 7.0 + phase;
	VERTEX.x += (sin(a) * amp + sin(c) * amp * 0.12 + sin(b) * (1.0 + amp * 0.3)) * hang * (1.0 - edge * smoothstep(0.6, 1.0, UV.x));
	VERTEX.x += lag * pow(h, 1.7) + lag * 0.2 * sin(h * 3.14159);
	VERTEX.y += sin(UV.x * 11.0 - t * 1.8 + phase) * (3.0 + amp * 0.35) * smoothstep(0.8, 1.0, h);
	VERTEX.y -= abs(lag) * 0.1 * h * h;
	fold = (cos(a) + cos(b)) * 0.5 * hang * clamp(amp / 16.0 + 0.4, 0.0, 1.0);
}
"""
const CLOTH := _BEND + """
void fragment() {
	vec2 uv = UV;
	uv.x += sin(UV.y * 3.0 - t * 1.1 + phase) * 0.003 * UV.y;
	vec4 col = texture(TEXTURE, uv);
	float lum = dot(col.rgb, vec3(0.299, 0.587, 0.114));
	float band = pow(max(0.0, sin(UV.x * 7.0 + UV.y * 0.5 - t * 0.65 + phase)), 6.0);
	col.rgb *= 1.0 + 0.17 * fold;
	col.rgb += vec3(1.0, 0.42, 0.36) * band * smoothstep(0.08, 0.4, lum) * 0.15;
	float gold = smoothstep(0.4, 0.55, col.g / max(col.r, 0.01)) * smoothstep(0.12, 0.35, col.r);
	float glint = pow(max(0.0, sin(UV.y * 13.0 - t * 2.0 + phase)), 14.0)  // (a light running down the band)
		+ 0.8 * pow(max(0.0, sin(UV.y * 173.0 + UV.x * 90.0) * sin(UV.y * 71.0 - UV.x * 130.0 + t * 2.7)), 8.0);  // (sparkles)
	col.rgb += vec3(1.0, 0.8, 0.38) * gold * edge * (0.08 + glint * 0.5);
	col.a *= smoothstep(0.0, 0.07, UV.x) * max(edge, smoothstep(1.0, 0.93, UV.x));  // (the panels melt into one curtain)
	COLOR = col * tint;
}
"""
const SHADOW := _BEND + """
void fragment() {
	float a = textureLod(TEXTURE, UV, 5.0).a * smoothstep(0.0, 0.07, UV.x) * smoothstep(1.0, 0.93, UV.x);
	COLOR = vec4(0.0, 0.0, 0.0, a * 0.5 * tint.a);
}
"""
static var _shaders := {}  # code -> Shader, shared

var _mask: Polygon2D
var _panels: Array[Dictionary] = []
var _amount := 0.0  # 0 = open (all panels off the sides of the screen), 1 = shut
var _t := 0.0
var _tween: Tween
var _warmed := false


## `poly` = the outline of the back wall and the floor together (the drapes only show inside it).
func setup(poly: PackedVector2Array) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for spec: Array in PANELS:
		if UiSkin.tex(spec[0]) == null:
			return
	_mask = Polygon2D.new()
	_mask.polygon = poly
	_mask.color = Color.WHITE
	_mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_mask.z_index = Z
	add_child(_mask)
	var bottom := 0.0
	for p in poly:
		bottom = maxf(bottom, p.y)
	var h := bottom - TOP - 2.0  # (the hem just touches the floor's front edge)
	for i in PANELS.size():
		for side in 2:
			_panels.append(_panel(PANELS[i], h, side, i * 1.9 + side * 2.7))
	_apply()
	Audio.warm("sfx_curtain")  # (its first load, as the drapes start to move, was a hitch)


func _panel(spec: Array, h: float, side: int, phase: float) -> Dictionary:
	var w: float = spec[2]
	var mesh := _grid(Vector2(w, h))
	var node := _cloth(mesh, UiSkin.tex(spec[0]), CLOTH, phase)
	var light: float = spec[3]
	node.modulate = Color(light, light, light)
	(node.material as ShaderMaterial).set_shader_parameter("edge", 1.0 if spec[0] == "silk_front" else 0.0)
	var shadow := _cloth(mesh, node.texture, SHADOW, phase)
	shadow.show_behind_parent = true  # (it falls on the cloth drawn before this one)
	shadow.position = SHADOW_SHIFT
	(shadow.material as ShaderMaterial).set_shader_parameter("edge", 1.0 if spec[0] == "silk_front" else 0.0)
	node.add_child(shadow)
	_mask.add_child(node)
	var shut: float = spec[1]
	return {"node": node, "mats": [node.material, shadow.material], "w": w, "shut": shut, "side": side,
		"delay": STAGGER * (1.0 - clampf((shut + w) / 1060.0, 0.0, 1.0)),
		"x": 0.0, "last": 0.0, "lag": 0.0, "lag_v": 0.0, "amp": 3.0}


func _cloth(mesh: ArrayMesh, tex: Texture2D, code: String, phase: float) -> MeshInstance2D:
	if not _shaders.has(code):
		var sh := Shader.new()
		sh.code = code
		_shaders[code] = sh
	var m := ShaderMaterial.new()
	m.shader = _shaders[code]
	m.set_shader_parameter("phase", phase)
	var node := MeshInstance2D.new()
	node.mesh = mesh
	node.texture = tex
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	node.material = m
	return node


static func _grid(sz: Vector2) -> ArrayMesh:
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for y in GRID.y + 1:
		for x in GRID.x + 1:
			var uv := Vector2(x / float(GRID.x), y / float(GRID.y))
			uvs.append(uv)
			points.append(uv * sz)
	for y in GRID.y:
		for x in GRID.x:
			var a := y * (GRID.x + 1) + x
			var b := a + GRID.x + 1
			idx.append_array(PackedInt32Array([a, a + 1, b, a + 1, b + 1, b]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func has_art() -> bool:
	return _mask != null


func is_shut() -> bool:
	return _amount >= 0.999


## True while the drapes are being drawn or pulled.
func is_moving() -> bool:
	return _tween != null


func set_x_scale(xs: float) -> void:
	if _mask != null:
		_mask.scale.x = xs


## The panels' places for the current amount: the ones nearest the middle start first, the outer ones follow. An open panel is off the screen and gathered narrow.
func _apply() -> void:
	var shown := _amount > 0.001 or _tween != null
	if _mask != null:
		_mask.visible = shown
	set_process(shown)
	if not shown:
		return
	for p in _panels:
		var k := smoothstep(0.0, 1.0, clampf(_amount * (1.0 + STAGGER) - float(p.delay), 0.0, 1.0))
		var gather := lerpf(0.6, 1.0, k)
		var x := lerpf(-float(p.w) * 0.6 - 150.0, float(p.shut), k)  # (the left side's left edge)
		var mirrored: bool = p.side == 1
		var node: MeshInstance2D = p.node
		node.scale.x = -gather if mirrored else gather
		node.position = Vector2(1920.0 - x if mirrored else x, TOP)
		p.x = node.position.x + (-0.5 if mirrored else 0.5) * float(p.w) * gather  # (its middle, on the screen)


## Everything hangs still where it is (after a jump: no swing from it).
func _settle() -> void:
	for p in _panels:
		p.last = p.x
		p.lag = 0.0
		p.lag_v = 0.0


## The weight of the cloth: the hem follows the top on a soft spring, and the faster it is pulled the more it ripples.
func _process(delta: float) -> void:
	if _mask == null or delta <= 0.0 or (_amount <= 0.0 and _tween == null):
		return
	var dt := minf(delta, 1.0 / 30.0)
	_t += dt
	for p in _panels:
		var v: float = (float(p.x) - float(p.last)) / delta
		p.last = p.x
		var want := clampf(-v * 0.09, -70.0, 70.0)
		p.lag_v += ((want - float(p.lag)) * 20.0 - float(p.lag_v) * 4.2) * dt
		p.lag += float(p.lag_v) * dt
		p.amp = lerpf(float(p.amp), 3.0 + minf(absf(v) * 0.018, 12.0), 1.0 - exp(-dt * 1.6))
		var gather: float = (p.node as MeshInstance2D).scale.x  # (negative on the right: the shader works in the panel's own space)
		for m: ShaderMaterial in p.mats:
			m.set_shader_parameter("t", _t)
			m.set_shader_parameter("amp", p.amp)
			m.set_shader_parameter("lag", float(p.lag) / gather)


func _go(to: float, secs: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_apply()
	_settle()
	_tween.tween_method(func(v: float):
		_amount = v
		_apply(), _amount, to, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _tween.finished
	_tween = null
	_apply()


## The panels are drawn once, shut and almost invisible (alpha just over the renderer's cut-off), before the first move: until then they wait off the screen and are
## never drawn, so the shaders were compiled and the big pictures uploaded in the middle of the first pull, which jerked.
func _warm() -> void:
	if _warmed:
		return
	_warmed = true
	var was := _amount
	_amount = 1.0
	_apply()
	_settle()
	modulate.a = 0.01
	await get_tree().process_frame
	await get_tree().process_frame
	modulate.a = 1.0
	_amount = was
	_apply()
	_settle()


## Draw the drapes together; returns when they have met.
func close(secs := 2.4) -> void:
	if _mask == null or is_shut():
		return
	await _warm()
	Audio.play("sfx_curtain")
	await _go(1.0, secs)


## Pull them apart.
func open(secs := 2.0) -> void:
	if _mask == null or _amount <= 0.0:
		return
	Audio.play("sfx_curtain")
	await _go(0.0, secs)


## Straight to shut / open, no move.
func set_shut(shut: bool) -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	_amount = 1.0 if shut else 0.0
	if _mask != null:
		_apply()
		_settle()
