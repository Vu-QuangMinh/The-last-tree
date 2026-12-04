class_name PuppetShadow
extends Control
## The soft shadow a Puppet Stage enemy throws on the floor behind it: its own silhouette laid down on the boards, dark at the feet and fading towards the head,
## blurred by a shader (one pass, a ring of taps over the picture's alpha, so no outlines stack up). Creature keeps it as a child that draws BEHIND it, and
## feeds it the feet and the head every frame from the puppet's swing, so the shadow sways with the enemy.

const SHADER := """
shader_type canvas_item;
uniform float blur = 0.03;  // radius of the blur, in fractions of the picture
void fragment() {
	float a = texture(TEXTURE, UV).a * 2.0;
	for (int i = 0; i < 8; i++) {
		float ang = 0.78539816 * float(i);
		vec2 d = vec2(cos(ang), sin(ang));
		a += texture(TEXTURE, UV + d * blur * 0.55).a;
		a += texture(TEXTURE, UV + d * blur).a * 0.65;
	}
	a /= 15.2;
	COLOR = vec4(0.0, 0.0, 0.0, smoothstep(0.0, 0.85, a) * COLOR.a);
}
"""

static var _shader: Shader

var tex: Texture2D
var feet := Vector2.ZERO  # the middle of the feet, in the creature's coordinates
var head_dx := 0.0  # how far (px) the head's shadow lies to the right of the feet's
var side := 0.0  # the picture's width
var strength := 1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	material = m


## Called by Creature (from its _draw) with where the puppet stands now.
func place(p_tex: Texture2D, p_feet: Vector2, p_head_dx: float, p_side: float, p_strength := 1.0) -> void:
	var vis := p_tex != null and p_side > 1.0
	if p_tex == tex and vis == visible and feet.distance_squared_to(p_feet) < 0.04 and absf(head_dx - p_head_dx) < 0.1 and absf(side - p_side) < 0.1 and absf(strength - p_strength) < 0.005:
		return
	tex = p_tex
	feet = p_feet
	head_dx = p_head_dx
	side = p_side
	strength = p_strength
	visible = vis
	if visible:
		queue_redraw()


func _draw() -> void:
	if tex == null or side <= 1.0:
		return
	var depth := side * 0.5  # how far back on the floor the head's shadow reaches
	var m := 0.05  # margin around the picture for the blur to fade out in
	var w := side * (1.0 + 2.0 * m)
	var d := depth * (1.0 + 2.0 * m)
	var lean := head_dx
	var near := Color(0, 0, 0, 0.55 * strength)  # (at the feet)
	var far := Color(0, 0, 0, 0.16 * strength)  # (at the head)
	var y0 := -d + depth * m  # (the head end, with its margin)
	var pts := PackedVector2Array([
		feet + Vector2(-w / 2.0 + lean, y0), feet + Vector2(w / 2.0 + lean, y0),
		feet + Vector2(w / 2.0, depth * m), feet + Vector2(-w / 2.0, depth * m)])
	var uv := PackedVector2Array([Vector2(-m, -m), Vector2(1.0 + m, -m), Vector2(1.0 + m, 1.0 + m), Vector2(-m, 1.0 + m)])
	draw_polygon(pts, PackedColorArray([far, far, near, near]), uv, tex)
