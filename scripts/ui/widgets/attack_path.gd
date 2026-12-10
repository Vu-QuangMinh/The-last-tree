class_name AttackPath
extends Node2D
## An enemy's blow shows its way first (the user 2026-12-02, after the Canrholt trailer: "attacks have a path"): while the enemy winds
## up, a curved line draws itself from it to your HP, a dark core inside a glow of the enemy's colour, its tip a bright point; when the
## blow goes (fire()) the whole line flashes white-hot and fades as the hit travels along it. In the fight's effect layer.

var from := Vector2.ZERO
var to := Vector2.ZERO
var col := Color(1.0, 0.35, 0.3)
var _k := 0.0  # how much of the way is drawn (0..1)
var _flash := 0.0
var _alpha := 1.0
var _age := 0.0
var _pts := PackedVector2Array()
var _norms := PackedVector2Array()


static func make(parent: Node, p_from: Vector2, p_to: Vector2, p_col: Color, draw_in: float) -> AttackPath:
	var p := AttackPath.new()
	p.from = p_from
	p.to = p_to
	p.col = p_col
	p.z_index = 63
	parent.add_child(p)
	p._build()
	var tw := p.create_tween()
	tw.tween_property(p, "_k", 1.0, maxf(0.05, draw_in)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return p


## The arc: it rises above the straight line between them, the way a thrown thing flies.
func _build() -> void:
	var d := to - from
	var side := d.orthogonal().normalized()
	if side.x * d.x < 0.0 and absf(d.x) > 1.0:
		side = -side
	if absf(d.x) <= 1.0:
		side = Vector2.RIGHT
	var ctrl := (from + to) / 2.0 + side * d.length() * 0.28
	_pts.clear()
	_norms.clear()
	for i in 33:
		var t := float(i) / 32.0
		_pts.append(from.lerp(ctrl, t).lerp(ctrl.lerp(to, t), t))
	for i in _pts.size():
		var prev_p: Vector2 = _pts[maxi(0, i - 1)]
		var next_p: Vector2 = _pts[mini(_pts.size() - 1, i + 1)]
		var tang: Vector2 = (next_p - prev_p).normalized()
		_norms.append(tang.orthogonal())


## The blow goes: the line flashes HDR white-hot and fades smoothly.
func fire() -> void:
	_k = 1.0
	_flash = 1.0
	var tw := create_tween()
	tw.tween_property(self, "_flash", 0.0, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_alpha", 0.0, 0.34).set_delay(0.05).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(queue_free)


func _process(d: float) -> void:
	_age += d
	queue_redraw()


func _draw_tapered_ribbon(n: int, max_half_w: float, c: Color, tip_sharpness := 1.0) -> void:
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	var denom: float = maxf(1.0, float(n - 1))
	for i in n:
		var u: float = float(i) / denom
		# Taper smoothly: thin at origin, sleek belly along body, sharp needle toward impact tip
		var profile: float = sin(clampf(u, 0.0, 1.0) * PI)
		var w: float = maxf(0.5, max_half_w * pow(profile, 0.55) * lerpf(0.65, 1.15, pow(u, 0.7 * tip_sharpness)))
		var p: Vector2 = _pts[i]
		var nrm: Vector2 = _norms[i]
		top.append(p + nrm * w)
		bot.append(p - nrm * w)
	bot.reverse()
	var poly := top + bot
	if poly.size() >= 3:
		draw_colored_polygon(poly, c)


func _draw() -> void:
	var n := int(round(_k * (_pts.size() - 1))) + 1
	if n < 2:
		return
	var gtex: Texture2D = Vfx.glow_tex()
	var pulse := 0.86 + 0.14 * sin(_age * 14.0)
	var hot := col.lerp(Color.WHITE, 0.42 + 0.55 * _flash)
	var hdr_col := Color(hot.r * (1.28 + 0.55 * _flash), hot.g * (1.28 + 0.55 * _flash), hot.b * (1.28 + 0.55 * _flash), 1.0)
	var thin_k: float = lerpf(1.0, 0.55, 1.0 - _alpha)

	# 1. Soft dark backing ribbon so the threat telegraph reads sharply against bright stages
	_draw_tapered_ribbon(n, (11.0 + 3.0 * _flash) * thin_k, Color(0.04, 0.015, 0.025, 0.52 * _alpha * (1.0 - _flash * 0.6)))
	# 2. Outer luminous feathered glow along curve (soft overlapping glow sprites, zero hard edges)
	var glow_step: int = 2
	for i in range(0, n, glow_step):
		var u: float = float(i) / maxf(1.0, float(n - 1))
		var p: Vector2 = _pts[i]
		var ang: float = _norms[i].angle() - PI * 0.5
		var seg_r: float = (20.0 + 10.0 * _flash) * sin(clampf(u, 0.05, 0.98) * PI) * thin_k
		draw_set_transform(p, ang, Vector2.ONE)
		draw_texture_rect(gtex, Rect2(-seg_r * 1.4, -seg_r * 0.72, seg_r * 2.8, seg_r * 1.44), false, Color(col.r * 1.15, col.g * 1.15, col.b * 1.15, 0.24 * _alpha * pulse))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 3. Crisp tapered color body + incandescent HDR core
	_draw_tapered_ribbon(n, (5.2 + 3.5 * _flash) * thin_k, Color(hdr_col.r, hdr_col.g, hdr_col.b, 0.88 * _alpha))
	_draw_tapered_ribbon(n, (1.9 + 2.2 * _flash) * thin_k, Color(1.55, 1.50, 1.42, (0.72 + 0.28 * _flash) * _alpha))

	# 4. Flowing energy pulses racing from enemy toward target
	for b in 3:
		var fu: float = fposmod(_age * 1.65 + float(b) / 3.0, 1.0)
		var fidx: float = fu * float(n - 1)
		var i0: int = clampi(int(floor(fidx)), 0, n - 1)
		var i1: int = clampi(i0 + 1, 0, n - 1)
		var bp: Vector2 = _pts[i0].lerp(_pts[i1], fidx - float(i0))
		var bang: float = _norms[i0].angle() - PI * 0.5
		var b_env: float = sin(fu * PI)
		var br: float = (13.0 + 6.0 * _flash) * b_env * thin_k
		draw_set_transform(bp, bang, Vector2.ONE)
		draw_texture_rect(gtex, Rect2(-br * 1.9, -br * 0.42, br * 3.8, br * 0.84), false, Color(1.5, 1.42, 1.32, 0.78 * _alpha * b_env))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 5. Razor-sharp glowing tip flare (replaces hard draw_circle)
	var tip: Vector2 = _pts[n - 1]
	var tip_ang: float = _norms[n - 1].angle() - PI * 0.5
	var tip_r: float = (22.0 + 18.0 * _flash) * thin_k
	draw_set_transform(tip, tip_ang, Vector2.ONE)
	draw_texture_rect(gtex, Rect2(-tip_r * 1.45, -tip_r * 0.42, tip_r * 2.9, tip_r * 0.84), false, Color(hdr_col.r, hdr_col.g, hdr_col.b, 0.82 * _alpha))
	draw_texture_rect(gtex, Rect2(-tip_r * 0.55, -tip_r * 1.15, tip_r * 1.1, tip_r * 2.3), false, Color(hdr_col.r, hdr_col.g, hdr_col.b, 0.45 * _alpha))
	draw_texture_rect(gtex, Rect2(-tip_r * 0.62, -tip_r * 0.62, tip_r * 1.24, tip_r * 1.24), false, Color(1.65, 1.58, 1.45, 0.96 * _alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
