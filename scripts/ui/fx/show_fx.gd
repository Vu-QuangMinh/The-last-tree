class_name ShowFx
extends Control
## Effects copied from the boss-fight clip the user sent (2026-11-30), each one on its own switch so the user can try
## them and keep what they like. F8 in a fight (dev builds only) opens the panel: every effect by category, a tick to
## turn it on or off (saved as the setting "clipfx_<key>") and a ▶ button that plays it on the first enemy right away.
## The fight calls the static hooks below (cast, impact, big_number, broken, enemy_turn, your_turn, spot_tint); every
## hook checks its switch, so an effect turned off costs nothing. Effects never change the game, they only show.

const GROUPS := [
	["Stage lighting", [
		["wash", "Element colour wash", "The whole stage glows in the card's colour for a moment (Fire orange, Water blue, Air teal)."],
		["tint_spots", "Spotlights in the card's colour", "Big cards: the spotlight beams take the card's colour instead of warm white."],
		["lit", "Enemy lit by the hit", "The enemy is lit in the spell's colour when it lands."],
		["deep", "Deeper night", "The lights go further down when they dim, with a darker vignette."],
	]],
	["Card casts", [
		["sigil", "Floor sigil + light pillar", "Big cards: a magic circle opens on the floor under the target and a column of light rises from it."],
		["shapes", "Shape by element", "Fire sweeps as crescents, Water erupts as a geyser, Air spins as a whirl."],
		["dome", "Finisher dome", "Big cards on enemies: a sphere of energy swells over the target in rings, then bursts."],
		["wipe", "Diagonal cut-in", "Big cards: a white band sweeps across the screen as the card goes off."],
	]],
	["Hits", [
		["bignum", "Huge number on heavy hits", "From 12 damage: a huge number punches in over the enemy with a jolt."],
		["broken", "BROKEN stamp", "Breaking an anti-spell: a red BROKEN stamp across it and green shards."],
	]],
	["Enemies", [
		["flush", "Red flush before its move", "The enemy pulses red while you read what it is about to do."],
		["outline", "Target highlight", "While you aim, the enemy under the arrow brightens with a white ring at its feet."],
	]],
	["Turn flow", [
		["banner", "Turn titles", "\"Your Turn\" / \"Enemy Turn\" fade in when the turn changes."],
	]],
]

const BIG_HIT := 12
const _EL_NAMES := {"F": "Fire", "W": "Water", "A": "Air"}

static var _el := ""  # (the element of the card being cast: impact() reads it)
static var _turn := ""  # (the last turn title shown: "you" or "enemy")

var scr: FightScreen
var _panel: PanelContainer
var _aim_view: EnemyView
var _aim_t := 0.0
var _preview_el := 0
var _force_aim: EnemyView  # (the ▶ of "Target highlight": shown for a moment without aiming)
var _force_until := 0.0


static func on(key: String) -> bool:
	return bool(SaveManager.setting("clipfx_" + key, true))


static func set_on(key: String, value: bool) -> void:
	SaveManager.set_setting("clipfx_" + key, value)
	if key == "deep":
		StageLight.dim_boost = 0.16 if value else 0.0


func _init(p_scr: FightScreen) -> void:
	scr = p_scr
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 120
	StageLight.dim_boost = 0.16 if on("deep") else 0.0
	_turn = ""


# ---------------------------------------------------------------- hooks the fight calls

## The spotlights' colour for a big card (WARM unless "tint_spots" is on).
static func spot_tint(col: Color) -> Color:
	return col.lerp(Color.WHITE, 0.25) if on("tint_spots") else StageLight.WARM


## A card goes off (before it travels): the wash, and for big cards the floor sigil and the cut-in.
static func cast(p: FightScreen, pattern: String, dests: Array, col: Color, dims: bool) -> void:
	_el = _main_element(pattern)
	if dests.is_empty():
		return
	var at: Vector2 = dests[0].get("body", Vector2(960, 400))
	if on("wash"):
		wash(p, at, _el_col(col), 0.42 if dims else 0.26)
	if dims and on("sigil"):
		sigil(p, dests, _el_col(col))
	if dims and on("wipe"):
		wipe(p)


## The card's effect lands.
static func impact(p: FightScreen, dests: Array, col: Color, on_foes: bool, dims: bool) -> void:
	var c := _el_col(col)
	if on("lit") and on_foes:
		lit(p, dests, c)
	if on("shapes") and on_foes:
		shapes(p, dests, _el, c)
	if dims and on_foes and on("dome"):
		dome(p, dests[0].get("body", Vector2(960, 400)), c)


static func big_number(p: FightScreen, v: EnemyView, n: int) -> void:
	if n >= BIG_HIT and on("bignum"):
		huge_number(p, v, n)


static func broken(p: FightScreen, card: Control, words := "BROKEN") -> void:
	if on("broken") and is_instance_valid(card):
		stamp(p, card.get_global_rect().get_center(), words)


static func enemy_turn(p: FightScreen, actor: EnemyView) -> void:
	if on("flush") and actor != null and is_instance_valid(actor.creature):
		flush(actor.creature, FightScreen.TURN_READ_TIME)
	if _turn != "enemy":
		_turn = "enemy"
		if on("banner"):
			title(p, "Enemy Turn", Color(1.0, 0.62, 0.55))


static func your_turn(p: FightScreen) -> void:
	if _turn != "you":
		_turn = "you"
		if on("banner"):
			title(p, "Your Turn", Color(0.85, 0.92, 1.0))


# ---------------------------------------------------------------- the effects

static func _main_element(pattern: String) -> String:
	var best := ""
	var most := 0
	for e: String in ["F", "W", "A"]:
		var k := pattern.count(e)
		if k > most:
			most = k
			best = e
	return best


static func _el_col(fallback: Color) -> Color:
	return Elements.COLORS.get(_el, fallback) if _el != "" else fallback


static func _fx(p: FightScreen, z := 70) -> Vfx:
	return Vfx.make(p._fx, z)


static func _local(p: FightScreen, global: Vector2) -> Vector2:
	return global - p._fx.global_position


const _WASH := """shader_type canvas_item;
render_mode blend_add;
uniform vec3 col = vec3(1.0, 0.5, 0.2);
uniform float a = 0.0;
uniform vec2 at = vec2(960.0, 400.0);
uniform vec2 size = vec2(1920.0, 1080.0);
void fragment() {
	vec2 p = UV * size;
	float near = 1.0 - smoothstep(0.0, 1250.0, length((p - at) * vec2(1.0, 1.3)));
	float floorband = smoothstep(0.32, 0.5, UV.y) * (1.0 - smoothstep(0.58, 0.72, UV.y));
	float k = a * (0.25 + 0.75 * near) * (0.75 + 0.5 * floorband);
	COLOR = vec4(col * k, 1.0);
}
"""


static var _wash_shader: Shader


## The stage takes the colour of the move: an additive glow over everything, strongest near the target and along the
## floor; up in 0.08 s, down over 0.75 s.
static func wash(p: FightScreen, at: Vector2, col: Color, strength: float) -> void:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.z_index = 40
	if _wash_shader == null:
		_wash_shader = Shader.new()
		_wash_shader.code = _WASH
	var m := ShaderMaterial.new()
	m.shader = _wash_shader
	m.set_shader_parameter("col", Vector3(col.r, col.g, col.b))
	m.set_shader_parameter("at", _local(p, at))
	m.set_shader_parameter("size", p._fx.size)
	r.material = m
	p._fx.add_child(r)
	var tw := r.create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("a", v), 0.0, strength, 0.08)
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("a", v), strength, 0.0, 0.75).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(r.queue_free)


## A magic circle opens on the floor under each target and a column of light rises out of it.
static func sigil(p: FightScreen, dests: Array, col: Color) -> void:
	var fx := _fx(p, 60)
	for d: Dictionary in dests:
		var feet := _local(p, d.get("feet", d.get("body", Vector2(960, 500)) + Vector2(0, 120)))
		fx.sigil(feet, 170.0, col.lightened(0.2), 1.3, 6, 0.0, 0.3, 1.4)
		fx.ring(feet, 20.0, 210.0, col, 0.5, 6.0, 0.0, 0.3)
		fx.glow(feet, 260.0, Color(col, 0.7), 1.0)
		fx.beam(feet, feet - Vector2(0, 560), Color(col.lightened(0.4), 0.75), 0.75, 80.0, 0.0, 0.12)
		fx.beam(feet, feet - Vector2(0, 560), Color(1, 1, 1, 0.8), 0.5, 26.0, 0.0, 0.14)
		fx.burst(feet, 22, col.lightened(0.3), Vector2(60, 220), Vector2(0.6, 1.1), Vector2(3, 6), Vfx.GLOW, 0.1, 0.9, -PI / 2.0)


## A white band sweeps across the screen on a slant (the clip's cut-in).
static func wipe(p: FightScreen) -> void:
	var poly := Polygon2D.new()
	var w := 520.0
	poly.polygon = PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w - 700, 1080), Vector2(-700, 1080)])
	poly.color = Color(1.0, 0.97, 0.92, 0.0)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	poly.material = mat
	poly.z_index = 95
	poly.position = Vector2(-600, 0)
	p._fx.add_child(poly)
	var tw := poly.create_tween()
	tw.tween_property(poly, "color:a", 0.85, 0.06)
	tw.parallel().tween_property(poly, "position:x", 2600.0, 0.42).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(poly.queue_free)


## The enemies at these points are lit in the spell's colour for a moment.
static func lit(p: FightScreen, dests: Array, col: Color) -> void:
	for d: Dictionary in dests:
		var body: Vector2 = d.get("body", Vector2.ZERO)
		for v in p._views.values():
			var ev := v as EnemyView
			if ev == null or not is_instance_valid(ev) or not is_instance_valid(ev.creature):
				continue
			if ev.creature.get_global_rect().grow(10.0).has_point(body):
				var cr := ev.creature
				var hot := Color(1.0 + col.r * 0.9, 1.0 + col.g * 0.9, 1.0 + col.b * 0.9)
				var tw := cr.create_tween()
				tw.tween_property(cr, "modulate", hot, 0.05)
				tw.tween_property(cr, "modulate", Color.WHITE, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Each element lands with its own shape: Fire sweeps as crescents, Water bursts up as a geyser, Air spins as a whirl.
static func shapes(p: FightScreen, dests: Array, el: String, col: Color) -> void:
	var fx := _fx(p, 72)
	for d: Dictionary in dests:
		var at := _local(p, d.get("body", Vector2(960, 400)))
		var feet := _local(p, d.get("feet", d.get("body", Vector2(960, 400)) + Vector2(0, 120)))
		match el:
			"F":
				for i in 3:
					var y := -70.0 + i * 70.0
					var dl := i * 0.06
					fx.slash(at + Vector2(-230, y + 60), at + Vector2(230, y - 60), col.lightened(0.15), 0.32, 34.0 - i * 6.0, dl)
					fx.burst(at + Vector2(200, y - 50), 8, Color(1.0, 0.8, 0.4), Vector2(150, 380), Vector2(0.25, 0.5), Vector2(3, 6), Vfx.SPARK, dl + 0.05, 1.2, -0.4)
				fx.glow(at, 240.0, Color(1.0, 0.5, 0.2, 0.8), 0.45)
			"W":
				fx.beam(feet, feet - Vector2(0, 420), Color(col.lightened(0.3), 0.9), 0.55, 90.0)
				fx.beam(feet, feet - Vector2(0, 460), Color(1, 1, 1, 0.75), 0.4, 30.0, 0.0, 0.03)
				fx.burst(feet - Vector2(0, 40), 30, col.lightened(0.4), Vector2(260, 620), Vector2(0.4, 0.8), Vector2(4, 8), Vfx.DROP, 0.0, 0.8, -PI / 2.0)
				fx.ring(feet, 20.0, 220.0, col.lightened(0.3), 0.45, 8.0, 0.0, 0.3)
			"A":
				for i in 4:
					fx.ring(at, 30.0 + i * 25.0, 200.0 + i * 40.0, Color(col.lightened(0.35), 0.8 - i * 0.15), 0.5, 6.0, i * 0.06, 0.45)
				for i in 16:
					var ang := TAU * i / 16.0
					var pos := at + Vector2(cos(ang), sin(ang) * 0.5) * 140.0
					fx.part(pos, Vector2(-sin(ang), cos(ang) * 0.5) * 520.0, col.lightened(0.4), 0.45, 7.0, Vfx.SPARK, i * 0.01)


## The finisher: a sphere of energy swells over the target in rings, holds with its light churning inside, then
## collapses with a flash, a shockwave and sparks.
static func dome(p: FightScreen, at: Vector2, col: Color) -> void:
	var node := _DomeNode.new()
	node.col = col
	node.position = _local(p, at)
	node.z_index = 74
	p._fx.add_child(node)
	var tw := node.create_tween()
	tw.tween_property(node, "r", 270.0, 0.32).from(10.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.45)
	tw.tween_property(node, "r", 330.0, 0.12)
	tw.parallel().tween_property(node, "modulate:a", 0.0, 0.25)
	tw.tween_callback(node.queue_free)
	var fx := _fx(p, 76)
	var c := node.position
	fx.flash(Color(col.lightened(0.5), 0.35), 0.3, 0.86)
	fx.ring(c, 60.0, 520.0, col.lightened(0.4), 0.5, 14.0, 0.86)
	fx.burst(c, 40, col.lightened(0.4), Vector2(300, 900), Vector2(0.3, 0.7), Vector2(4, 9), Vfx.SPARK, 0.86)
	p.get_tree().create_timer(0.86).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p._h_anim._hitstop(0.08)
			p._h_anim._shake(12.0))


class _DomeNode extends Node2D:
	var col := Color.WHITE
	var r := 10.0:
		set(v):
			r = v
			queue_redraw()
	var _t := 0.0

	func _init() -> void:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _draw() -> void:
		var tex := Vfx.glow_tex()
		draw_texture_rect(tex, Rect2(-Vector2(r, r) * 1.25, Vector2(r, r) * 2.5), false, Color(col, 0.55))
		draw_texture_rect(tex, Rect2(-Vector2(r, r) * 0.7, Vector2(r, r) * 1.4), false, Color(col.lightened(0.6), 0.6))
		draw_circle(Vector2.ZERO, r, Color(col, 0.14))
		for i in 4:
			var rr := r * (0.55 + 0.15 * i) + sin(_t * 9.0 + i) * 6.0
			draw_arc(Vector2.ZERO, rr, 0.0, TAU, 72, Color(col.lightened(0.3 + 0.15 * i), 0.5 - i * 0.08), 4.0 + i * 2.0)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 96, Color(1, 1, 1, 0.9), 6.0)
		for i in 10:  # (streaks churning inside)
			var a := _t * (2.0 + i * 0.3) + i * 1.7
			var a2 := a + 0.5
			draw_line(Vector2(cos(a), sin(a)) * r * 0.25, Vector2(cos(a2), sin(a2)) * r * 0.85, Color(1, 1, 1, 0.35), 3.0)


## A huge number punches in over the enemy (the clip's "2051"), then drifts and fades.
static func huge_number(p: FightScreen, v: EnemyView, n: int) -> void:
	if not is_instance_valid(v) or not is_instance_valid(v.creature):
		return
	var k := clampf(float(n - BIG_HIT) / 20.0, 0.0, 1.0)
	var l := UiTheme.heading(str(n), int(lerpf(120.0, 170.0, k)), Color(1.0, 0.42, 0.2))
	l.add_theme_constant_override("outline_size", 22)
	l.add_theme_color_override("font_outline_color", Color(0.18, 0.02, 0.0))
	l.add_theme_constant_override("shadow_offset_x", 6)
	l.add_theme_constant_override("shadow_offset_y", 8)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = Vector2(520, 220)
	l.position = _local(p, v.creature.global_position + v.creature.size * Vector2(0.5, 0.4)) - l.size / 2.0
	l.pivot_offset = l.size / 2.0
	l.rotation = -0.08
	l.z_index = 96
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p._fx.add_child(l)
	l.scale = Vector2.ONE * 2.4
	l.modulate = Color(2.0, 1.8, 1.5)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE * 0.92, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(l, "modulate", Color.WHITE, 0.15)
	tw.tween_property(l, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.55)
	tw.tween_property(l, "position:y", l.position.y - 50.0, 0.4)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)
	var fx := _fx(p, 95)
	fx.glow(l.position + l.size / 2.0, 320.0, Color(1.0, 0.6, 0.3, 0.7), 0.3, 0.08)
	p.get_tree().create_timer(0.1).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p._h_anim._shake(9.0 + 6.0 * k))


## "BROKEN" is stamped across the anti-spell, with green shards flying off.
static func stamp(p: FightScreen, at: Vector2, words := "BROKEN") -> void:
	var l := UiTheme.heading(words, 62, Color(1.0, 0.25, 0.2))
	l.add_theme_constant_override("outline_size", 14)
	l.add_theme_color_override("font_outline_color", Color(0.15, 0.0, 0.0))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = Vector2(420, 110)
	l.position = _local(p, at) - l.size / 2.0
	l.pivot_offset = l.size / 2.0
	l.rotation = -0.22
	l.z_index = 96
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p._fx.add_child(l)
	l.scale = Vector2.ONE * 2.6
	l.modulate.a = 0.0
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(l, "modulate:a", 1.0, 0.08)
	tw.tween_interval(0.7)
	tw.tween_property(l, "modulate:a", 0.0, 0.35)
	tw.tween_callback(l.queue_free)
	var fx := _fx(p, 95)
	var c := _local(p, at)
	fx.burst(c, 22, Color(0.5, 1.0, 0.45), Vector2(220, 620), Vector2(0.4, 0.8), Vector2(6, 12), Vfx.SHARD, 0.12)
	fx.burst(c, 14, Color(0.7, 1.0, 0.6), Vector2(120, 380), Vector2(0.3, 0.6), Vector2(4, 8), Vfx.GLOW, 0.12)
	fx.ring(c, 20.0, 240.0, Color(0.6, 1.0, 0.5), 0.35, 8.0, 0.12)
	p.get_tree().create_timer(0.12).timeout.connect(func() -> void:
		if is_instance_valid(p):
			Audio.play("sfx_glass_clank", -2.0, 0.8)
			p._h_anim._shake(7.0))


## The enemy pulses red while you read its move.
static func flush(cr: Control, sec: float) -> void:
	var tw := cr.create_tween()
	var red := Color(1.45, 0.72, 0.68)
	var beats := maxi(1, int(sec / 0.5))
	for i in beats:
		tw.tween_property(cr, "modulate", red, 0.18).set_trans(Tween.TRANS_SINE)
		tw.tween_property(cr, "modulate", Color(1.12, 0.92, 0.9), 0.28).set_trans(Tween.TRANS_SINE)
	tw.tween_property(cr, "modulate", Color.WHITE, 0.2)


## A light, wide-spaced title fades in for the new turn and out again (it never waits on anything).
static func title(p: FightScreen, text: String, col: Color) -> void:
	var l := UiTheme.heading(text.to_upper(), 46, col)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.08, 0.85))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.size = Vector2(760, 80)
	l.position = Vector2(1100, 150)  # (top right, clear of the anti-spell cards over the enemies)
	l.pivot_offset = l.size / 2.0
	l.z_index = 94
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p._fx.add_child(l)
	l.modulate.a = 0.0
	l.scale = Vector2(1.08, 1.08)
	var tw := l.create_tween()
	tw.tween_property(l, "modulate:a", 1.0, 0.25)
	tw.parallel().tween_property(l, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.7)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)


# ---------------------------------------------------------------- target highlight while aiming

func _process(d: float) -> void:
	_aim_t += d
	var want: EnemyView = null
	if on("outline") and scr.aiming and not scr.aim_cands.is_empty() and scr.aim_i < scr.aim_cands.size():
		var idx := int(scr.aim_cands[scr.aim_i])
		if idx >= 0 and idx < scr.fight.enemies.size():
			want = scr._views.get(scr.fight.enemies[idx])
	if want == null and _aim_t < _force_until and is_instance_valid(_force_aim):
		want = _force_aim
	if want != _aim_view:
		if _aim_view != null and is_instance_valid(_aim_view) and is_instance_valid(_aim_view.creature):
			_aim_view.creature.modulate = Color.WHITE
		_aim_view = want
	if _aim_view != null and is_instance_valid(_aim_view) and is_instance_valid(_aim_view.creature):
		var b := 1.25 + 0.15 * sin(_aim_t * 8.0)
		_aim_view.creature.modulate = Color(b, b, b)
	queue_redraw()


func _draw() -> void:
	if _aim_view == null or not is_instance_valid(_aim_view) or not is_instance_valid(_aim_view.creature):
		return
	var cr := _aim_view.creature
	var feet := cr.global_position + Vector2(cr.size.x / 2.0, cr.size.y * 0.95) - global_position
	var w := cr.size.x * 0.42
	var pulse := 0.6 + 0.4 * sin(_aim_t * 8.0)
	draw_set_transform(feet, 0.0, Vector2(1.0, 0.28))
	draw_arc(Vector2.ZERO, w, 0.0, TAU, 64, Color(1, 1, 1, 0.55 + 0.35 * pulse), 7.0)
	draw_arc(Vector2.ZERO, w * 1.12, 0.0, TAU, 64, Color(1, 1, 1, 0.2 * pulse), 4.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------------------------------------------------------------- the F8 panel

func _unhandled_input(ev: InputEvent) -> void:
	if not UiSkin.dev_keys():
		return
	var k := ev as InputEventKey
	if k != null and k.pressed and not k.echo and k.physical_keycode == KEY_F8:
		get_viewport().set_input_as_handled()
		_toggle_panel()


func _toggle_panel() -> void:
	if _panel != null and is_instance_valid(_panel):
		_panel.queue_free()
		_panel = null
		return
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.1, 0.94)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(16)
	sb.border_color = Color(0.9, 0.75, 0.45, 0.6)
	sb.set_border_width_all(2)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.position = Vector2(1380, 60)
	_panel.custom_minimum_size = Vector2(500, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_panel.add_child(v)
	var top := HBoxContainer.new()
	top.add_child(UiTheme.heading("Clip effects  (F8)", 24, Color(1.0, 0.88, 0.6)))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	for pair in [["All on", true], ["All off", false]]:
		var b := Button.new()
		b.text = String(pair[0])
		var val: bool = pair[1]
		b.pressed.connect(func() -> void:
			for gg: Array in GROUPS:
				for ii: Array in gg[1]:
					set_on(String(ii[0]), val)
			_toggle_panel()
			_toggle_panel())
		top.add_child(b)
	v.add_child(top)
	v.add_child(UiTheme.label("▶ plays it now on the first enemy (cycles Fire / Water / Air).", 14, Color(0.75, 0.75, 0.8)))
	for g: Array in GROUPS:
		var h := UiTheme.heading(String(g[0]), 19, Color(0.95, 0.8, 0.5))
		v.add_child(h)
		for it: Array in g[1]:
			var key := String(it[0])
			var row := HBoxContainer.new()
			var cb := CheckBox.new()
			cb.text = String(it[1])
			cb.add_theme_font_size_override("font_size", 18)
			cb.tooltip_text = String(it[2])
			cb.button_pressed = on(key)
			cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cb.toggled.connect(func(b: bool) -> void: set_on(key, b))
			row.add_child(cb)
			var play := Button.new()
			play.text = "▶"
			play.tooltip_text = String(it[2])
			play.pressed.connect(func() -> void: preview(key))
			row.add_child(play)
			v.add_child(row)
	add_child(_panel)


## Plays one effect now, on the first enemy, whatever its switch says.
func preview(key: String) -> void:
	var views: Array = scr._views.values().filter(func(x): return is_instance_valid(x) and is_instance_valid(x.creature))
	if views.is_empty():
		return
	var v: EnemyView = views[0]
	var els := ["F", "W", "A"]
	_el = els[_preview_el % 3]
	_preview_el += 1
	var col: Color = Elements.COLORS[_el]
	var body := v.creature.global_position + v.creature.size / 2.0
	var dests := [{"body": body, "row": body, "feet": v.creature.global_position + Vector2(v.creature.size.x / 2.0, v.creature.size.y * 0.95)}]
	match key:
		"wash":
			wash(scr, body, col, 0.42)
		"tint_spots", "deep":
			scr._h_anim._spot([Vector3(body.x, body.y, 200.0)], 1.6, col.lerp(Color.WHITE, 0.25) if key == "tint_spots" else StageLight.WARM)
		"lit":
			lit(scr, dests, col)
		"sigil":
			sigil(scr, dests, col)
		"shapes":
			shapes(scr, dests, _el, col)
		"dome":
			dome(scr, body, col)
		"wipe":
			wipe(scr)
		"bignum":
			huge_number(scr, v, 20 + randi() % 30)
		"broken":
			stamp(scr, body)
		"flush":
			flush(v.creature, 1.5)
		"outline":
			_force_aim = v
			_force_until = _aim_t + 2.5
		"banner":
			title(scr, "Your Turn" if _preview_el % 2 == 0 else "Enemy Turn", Color(0.85, 0.92, 1.0) if _preview_el % 2 == 0 else Color(1.0, 0.62, 0.55))
