class_name EnemyHpBar
extends Control
## Enemy HP bar rendered as the animated glass blood-tube (sloshing liquid, surface waves, meniscus shine, rising bubbles,
## spring recoil on hits, and glossy glass capsule — moved here from the player's HUD while the player uses the Noel candy bar).

const W := 214.0
const H := 34.0
const FILL_INSET := Rect2(7.0, 5.0, 200.0, 24.0)  # inner glass channel in W x H logical px
const LIQUID_RED := Color(0.58, 0.03, 0.05)
const LIQUID_BLUE := Color(0.08, 0.48, 0.98)
const LIQUID_TRACK := Color(0.06, 0.03, 0.03, 0.65)
const SLOSH_K := 90.0
const SLOSH_C := 7.0
const WAVE_AMP_REST := 0.85
const WAVE_AMP_HIT := 2.0
const WAVE_SPEED_REST := 0.55
const WAVE_SPEED_HIT := 1.9
const AGITATE_HOLD := 1.6
const AGITATE_FADE := 1.8
const WAVE_AMP_MAX := 2.4
const LIQUID_LEVEL := 4.5  # px below top of channel (room for surface ripple)

var hp := 0
var max_hp := 1
var shield := 0

var _xr := 0.0  # current red liquid right end (px of channel)
var _vr := 0.0
var _xs := 0.0  # current shield right end (extends past _xr for enemies: total = max(max_hp, hp + shield))
var _vs := 0.0
var _wave_t := 0.0
var _agit := 0.0
var _hold := 0.0
var _flash := 0.0
var _started := false
var _since_draw := 0.0
var _pill_rect := Rect2()
var _pill_pts := PackedVector2Array()
var _pill_moved := PackedVector2Array()
var _clip_in := PackedVector2Array()


static func make(p_hp: int, p_max: int, p_shield: int) -> EnemyHpBar:
	var b := EnemyHpBar.new()
	b.hp = maxi(0, p_hp)
	b.max_hp = maxi(1, p_max)
	b.shield = maxi(0, p_shield)
	b.custom_minimum_size = Vector2(W, H)
	b.size = b.custom_minimum_size
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b._wave_t = randf() * 10.0  # (each enemy's tube ripples out of phase)
	return b


func set_values(p_hp: int, p_max: int, p_shield: int) -> void:
	var nhp := maxi(0, p_hp)
	var nmax := maxi(1, p_max)
	var nsh := maxi(0, p_shield)
	if _started and (nhp < hp or nsh < shield):
		_hit()
	hp = nhp
	max_hp = nmax
	shield = nsh
	queue_redraw()


func _hit() -> void:
	_agit = 1.0
	_hold = AGITATE_HOLD
	_flash = 1.0


func _channel() -> Rect2:
	var sx := size.x / W
	var sy := size.y / H
	return Rect2(FILL_INSET.position.x * sx, FILL_INSET.position.y * sy, FILL_INSET.size.x * sx, FILL_INSET.size.y * sy)


func _targets() -> Vector2:
	var ch := _channel()
	var total := float(maxi(max_hp, hp + shield))
	var hp_px := ch.size.x * clampf(float(hp) / maxf(1.0, total), 0.0, 1.0)
	var sh_end := ch.size.x * clampf(float(hp + shield) / maxf(1.0, total), 0.0, 1.0)
	return Vector2(hp_px, sh_end)


func _process(d: float) -> void:
	var dt := minf(d, 0.05)
	var tgt := _targets()
	if not _started:
		_started = true
		_xr = tgt.x
		_xs = tgt.y
	_vr += (-SLOSH_K * (_xr - tgt.x) - SLOSH_C * _vr) * dt
	_xr += _vr * dt
	_vs += (-SLOSH_K * (_xs - tgt.y) - SLOSH_C * _vs) * dt
	_xs += _vs * dt
	if _hold > 0.0:
		_hold -= dt
		_agit = 1.0
	else:
		_agit = maxf(0.0, _agit - dt / AGITATE_FADE)
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - dt * 3.0)
	_wave_t += dt * (WAVE_SPEED_REST + WAVE_SPEED_HIT * _agit)
	_since_draw += d
	# the liquid's polygons are costly: a calm tube is redrawn 30 times a second, a shaken one every frame
	if is_visible_in_tree() and (_agit > 0.0 or _since_draw >= 1.0 / 30.0):
		_since_draw = 0.0
		queue_redraw()


func _ensure_pill() -> void:
	var ch := _channel()
	if _pill_rect == ch and not _pill_pts.is_empty():
		return
	_pill_rect = ch
	var r := ch.size.y * 0.5
	var out := PackedVector2Array()
	# Full capsule pill (rounded both left and right ends to fit inside the glass capsule)
	for k in range(0, 11):
		var a := PI * 0.5 + PI * float(k) / 10.0
		out.append(Vector2(r, r) + Vector2(cos(a), sin(a)) * r)
	for k in range(0, 11):
		var a := -PI * 0.5 + PI * float(k) / 10.0
		out.append(Vector2(ch.size.x - r, r) + Vector2(cos(a), sin(a)) * r)
	_pill_pts = out
	_pill_moved = PackedVector2Array()
	for q in out:
		_pill_moved.append(q + ch.position)
	var clips := Geometry2D.offset_polygon(_pill_moved, -1.2)
	_clip_in = clips[0] if not clips.is_empty() else _pill_moved


func _surface_y(x: float, v: float) -> float:
	var amp := minf(WAVE_AMP_REST + WAVE_AMP_HIT * _agit + minf(absf(v) * 0.008, 0.7), WAVE_AMP_MAX)
	return LIQUID_LEVEL + amp * (sin(x * 0.095 + _wave_t * 3.4) + 0.55 * sin(x * 0.22 - _wave_t * 4.6) + 0.3 * sin(x * 0.048 + _wave_t * 1.7)) / 1.85


func _edge_dx(y: float, phase: float, v: float) -> float:
	var amp := 0.45 * (WAVE_AMP_REST + WAVE_AMP_HIT * _agit) + minf(absf(v) * 0.01, 0.8)
	return amp * (sin(y * 0.34 + _wave_t * 3.6 + phase) + 0.5 * sin(y * 0.75 - _wave_t * 5.3 + phase * 2.0)) * 0.65


func _liquid_body(x0: float, x1: float, h: float, wave_l: bool, ph_l: float, vl: float, wave_r: bool, ph_r: float, vr: float, v_surf: float) -> PackedVector2Array:
	var top := LIQUID_LEVEL
	var pts := PackedVector2Array()
	var n := maxi(2, ceili((x1 - x0) / 6.0))
	for k in n + 1:
		var x := lerpf(x0, x1, float(k) / float(n))
		pts.append(Vector2(x, _surface_y(x, v_surf)))
	for k in 7:
		var y := lerpf(top, h, float(k) / 6.0)
		pts.append(Vector2(x1 + (_edge_dx(y, ph_r, vr) if wave_r else 0.0), y))
	for k in 7:
		var y := lerpf(h, top, float(k) / 6.0)
		pts.append(Vector2(x0 + (_edge_dx(y, ph_l, vl) if wave_l else 0.0), y))
	return pts


func _draw_clipped_liquid(pts: PackedVector2Array, col: Color, ch: Rect2) -> void:
	if pts.size() < 3:
		return
	for part in Geometry2D.intersect_polygons(pts, _pill_pts):
		var moved := PackedVector2Array()
		var cols := PackedColorArray()
		for q in part:
			moved.append(q + ch.position)
			var shade := lerpf(1.22, 0.72, clampf(q.y / maxf(ch.size.y, 1.0), 0.0, 1.0))
			cols.append(Color(col.r * shade, col.g * shade, col.b * shade, col.a))
		if moved.size() >= 3 and not Geometry2D.triangulate_polygon(moved).is_empty():
			draw_polygon(moved, cols)


func _draw() -> void:
	_ensure_pill()
	var r := Rect2(Vector2.ZERO, size)
	var ch := _channel()
	var iw := ch.size.x
	var h := ch.size.y

	# 1. Glass tube lower backing (reuse player's painted glass tube layers when available)
	var lower := UiSkin.tex("nu_hp_lower")
	if lower != null:
		draw_texture_rect(lower, r, false)
	draw_colored_polygon(_pill_moved, LIQUID_TRACK)

	# 2. Sloshing red blood liquid + blue shield liquid
	var xr := clampf(_xr, 0.0, iw)
	var xs := clampf(_xs, xr, iw)
	var has_shield := xs - xr > 0.5
	var vsf := maxf(absf(_vr), absf(_vs))
	var tint := Color.WHITE.lerp(Color(1.5, 1.3, 1.3), _flash * 0.7)
	if xr > 0.5:
		_draw_clipped_liquid(_liquid_body(0.0, xr, h, false, 0.0, 0.0, not has_shield, 0.0, _vr, vsf), LIQUID_RED * tint, ch)
	if has_shield:
		_draw_clipped_liquid(_liquid_body(xr, xs, h, true, 1.7, _vr, true, 0.0, _vs, vsf), LIQUID_BLUE * tint, ch)

	# 3. Surface meniscus shine + rising bubbles
	var total_end := xs if has_shield else xr
	if total_end > 2.0:
		var segs: Array = [[0.0, xr]]
		if has_shield:
			segs.append([xr, xs])
		for sg in segs:
			var x0: float = float(sg[0]) + (2.0 if float(sg[0]) > 0.5 else 0.0)
			var x1: float = float(sg[1]) - 2.0
			if x1 - x0 < 2.0:
				continue
			var n := maxi(2, ceili((x1 - x0) / 6.0))
			var tops := PackedVector2Array()
			for k in n + 1:
				var x := lerpf(x0, x1, float(k) / float(n))
				tops.append(Vector2(x + ch.position.x, _surface_y(x, vsf) + ch.position.y))
			for part in Geometry2D.intersect_polyline_with_polygon(tops, _clip_in):
				if part.size() >= 2:
					draw_polyline(part, Color(1.0, 1.0, 1.0, 0.52), 1.3, true)
			var band := PackedVector2Array(tops)
			for k in range(tops.size() - 1, -1, -1):
				band.append(tops[k] + Vector2(0.0, 3.5))
			for part in Geometry2D.intersect_polygons(band, _clip_in):
				var cols := PackedColorArray()
				for q in part:
					var under := q.y - (_surface_y(q.x - ch.position.x, vsf) + ch.position.y)
					cols.append(Color(1.0, 1.0, 1.0, 0.28 * clampf(1.0 - under / 3.5, 0.0, 1.0)))
				if part.size() >= 3 and not Geometry2D.triangulate_polygon(part).is_empty():
					draw_polygon(part, cols)
		for i in 5:
			var life := fmod(_wave_t * (0.13 + 0.03 * i) + i * 0.217, 1.0)
			var bx := fmod(i * 0.413 + 0.08, 1.0) * maxf(total_end - 6.0, 1.0) + 3.0 + 1.8 * sin(_wave_t * 1.4 + i * 2.1)
			var by := lerpf(h - 2.5, LIQUID_LEVEL + 3.0, life)
			if bx < total_end - 2.5:
				draw_circle(Vector2(bx, by) + ch.position, 0.85 + 0.45 * fmod(i * 0.37, 1.0), Color(1.0, 1.0, 1.0, 0.36 * sin(life * PI)))

	# 4. Glass capsule gloss & metallic rim overlay
	var gloss := UiSkin.tex("nu_hp_gloss")
	if gloss != null and gloss.get_width() > 2:
		var gr := Rect2(r.position + Vector2(2.5, 1.5), r.size - Vector2(5.0, 3.0))
		draw_texture_rect(gloss, gr, false, Color(1, 1, 1, 0.82))
	else:
		# Crisp procedural glass tube sheen if theme lacks nu_hp_gloss
		var hi_pts := PackedVector2Array([
			ch.position + Vector2(h * 0.5, 2.5),
			ch.position + Vector2(iw - h * 0.5, 2.5),
		])
		draw_polyline(hi_pts, Color(1.0, 1.0, 1.0, 0.42), 2.2, true)
	var upper := UiSkin.tex("nu_hp_upper")
	if upper != null:
		draw_texture_rect(upper, r, false, Color(0.84, 0.94, 1.15) if shield > 0 else Color.WHITE)
	else:
		var rim := _pill_moved.duplicate()
		rim.append(_pill_moved[0])
		draw_polyline(rim, Color(0.85, 0.72, 0.48, 0.9) if shield <= 0 else LIQUID_BLUE.lightened(0.45), 2.0, true)

	# 5. Centered HP / Shield readout
	var font: Font = UiTheme.title_font()
	var txt := "%d / %d" % [hp, max_hp] + ("  +%d" % shield if shield > 0 else "")
	var ty := size.y * 0.5 + 6.0
	draw_string_outline(font, Vector2(0.0, ty), txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, 5, Color(0.08, 0.03, 0.02, 0.95))
	draw_string(font, Vector2(0.0, ty), txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, Color.WHITE)


## A damage number rises from the bar ("Blocked" when only its Shield was hit).
static func pop(holder: Control, at: Vector2, lost: int) -> void:
	var k := clampf(float(lost) / 20.0, 0.0, 1.0)
	var l := UiTheme.label(("-%d" % lost) if lost > 0 else "Blocked", int(lerpf(38.0, 70.0, k)) if lost > 0 else 34, Color(1.0, 0.9, 0.45).lerp(Color(1.0, 0.45, 0.3), k) if lost > 0 else Color(0.6, 0.85, 1.0))
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.04, 0.02))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.z_index = 60
	holder.add_child(l)
	l.top_level = true
	l.position = holder.get_global_transform() * at - Vector2(40, 30)
	l.pivot_offset = Vector2(40, 20)
	l.scale = Vector2.ONE * (1.6 + 0.6 * k)
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y - 80.0, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.6)
	tw.chain().tween_callback(l.queue_free)
