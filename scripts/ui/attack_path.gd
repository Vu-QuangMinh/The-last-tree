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
var _pts := PackedVector2Array()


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


## The arc: it rises above the straight line between them (a third of their distance), the way a thrown thing flies.
func _build() -> void:
	var d := to - from
	var side := d.orthogonal().normalized()
	if side.x * d.x < 0.0 and absf(d.x) > 1.0:
		side = -side
	if absf(d.x) <= 1.0:
		side = Vector2.RIGHT
	var ctrl := (from + to) / 2.0 + side * d.length() * 0.28  # (a clear curve, bowing out to the side it is coming from)
	_pts.clear()
	for i in 33:
		var t := i / 32.0
		_pts.append(from.lerp(ctrl, t).lerp(ctrl.lerp(to, t), t))


## The blow goes: the line flashes and fades.
func fire() -> void:
	_k = 1.0
	_flash = 1.0
	var tw := create_tween()
	tw.tween_property(self, "_flash", 0.0, 0.18)
	tw.parallel().tween_property(self, "_alpha", 0.0, 0.35).set_delay(0.05)
	tw.tween_callback(queue_free)


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	var n := int(round(_k * (_pts.size() - 1))) + 1
	if n < 2:
		return
	var part := _pts.slice(0, n)
	var hot := col.lerp(Color.WHITE, 0.5 + 0.5 * _flash)
	var pulse := 0.85 + 0.15 * sin(Time.get_ticks_msec() / 70.0)
	draw_polyline(part, Color(col, 0.3 * _alpha * pulse), 34.0 + 12.0 * _flash, true)  # (the glow round it)
	draw_polyline(part, Color(hot, 0.85 * _alpha), 12.0, true)
	draw_polyline(part, Color(0.05, 0.02, 0.03, 0.9 * _alpha * (1.0 - _flash)), 4.5, true)  # (the dark core: it reads against the sky)
	var tip := part[part.size() - 1]
	draw_circle(tip, 7.0 + 5.0 * _flash, Color(1.0, 0.95, 0.85, 0.9 * _alpha))
	draw_circle(tip, 14.0 + 10.0 * _flash, Color(hot, 0.3 * _alpha))
