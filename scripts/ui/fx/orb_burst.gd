class_name OrbBurst
extends Control
## One orb of a card's chant pattern that can be overloaded: Shorten (2026-12-05). `blow()` crams it with energy: it
## shakes harder and harder, cracks spread over it and light pours out of them, then it bursts into glass shards with a
## flash, shockwaves and sparks. The orb is a sphere, not a disc: every crack is a path walked on the surface of a
## unit sphere and projected to the screen, so cracks bunch up and thin out towards the rim, and the ones that run
## round the back disappear behind the ball. The pieces it bursts into are cut from its own picture.

signal pressed
signal burst  # (the moment it explodes)
signal finished  # (the shards have flown)

const CHARGE := 1.35  # seconds of shaking and cracking before it bursts
const HOLD := 0.08  # the white-hot freeze just before the burst (hit-stop)
const SHARD_LIFE := 0.8

var colour := "F"
var radius := 70.0
var hot := true  # (can be clicked)

var _tex: Texture2D
var _col := Color.WHITE
var _t := 0.0  # time since blow(), -1 idle
var _blowing := false
var _gone := false
var _hover := false
var _cracks: Array = []  # [{pts: PackedVector3Array, birth: PackedFloat32Array, w: float}]
var _shards: Array = []  # [{poly, uvs, pos, vel, rot, spin}]
var _shake := Vector2.ZERO
var _swell := 1.0
var _light := Control.new()  # the additive layer: glow in the cracks, the inner light, the rim
var _spark_acc := 0.0
var _fx: Vfx
var _fx_parent: Node
var _beat := 0  # (crack sounds: one at each third of the charge)


static func make(p_colour: String, p_radius := 70.0) -> OrbBurst:
	var o := OrbBurst.new()
	o.colour = p_colour
	o.radius = p_radius
	return o


func _ready() -> void:
	custom_minimum_size = Vector2.ONE * radius * 2.4
	size = custom_minimum_size
	pivot_offset = size / 2.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_tex = UiSkin.tex(String(ElementIcon.ART.get(colour, "essence_any")))
	_col = Elements.COLORS.get(colour, Color(0.9, 0.85, 1.0))
	_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light.material = m
	_light.draw.connect(_draw_light)
	add_child(_light)
	mouse_entered.connect(func(): _hover = true)
	mouse_exited.connect(func(): _hover = false)
	_t = -1.0


func _gui_input(ev: InputEvent) -> void:
	if hot and not _blowing and ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		pressed.emit()


## Overload it. `fx_parent`: where the burst's flash, rings and sparks are drawn (a full-screen node).
func blow(fx_parent: Node) -> void:
	if _blowing:
		return
	_blowing = true
	hot = false
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	_t = 0.0
	_fx_parent = fx_parent
	_make_cracks()
	Audio.play("sfx_glass_clank", -8.0, randf_range(0.95, 1.05))


func blowing() -> bool:
	return _blowing


func centre() -> Vector2:
	return size / 2.0


# ------------------------------------------------------------------ cracks on a sphere

## A tangent direction at p (on the unit sphere), turned by `ang` about p.
static func _turn(p: Vector3, d: Vector3, ang: float) -> Vector3:
	return d.rotated(p, ang).normalized()


## Walk a crack over the sphere from p: each step goes a little way along the surface and veers a little.
func _walk(p: Vector3, d: Vector3, steps: int, step: float, birth0: float, birth1: float, w: float, depth: int) -> void:
	var pts := PackedVector3Array([p])
	var births := PackedFloat32Array([birth0])
	for i in steps:
		d = _turn(p, d, randf_range(-0.55, 0.55))
		p = (p + d * step * randf_range(0.7, 1.3)).normalized()
		d = (d - p * d.dot(p)).normalized()  # (keep it on the surface)
		pts.append(p)
		births.append(lerpf(birth0, birth1, float(i + 1) / steps))
		if depth < 2 and i > 1 and randf() < 0.22:  # a branch splits off
			var side := 1.0 if randf() < 0.5 else -1.0
			_walk(p, _turn(p, d, side * randf_range(0.5, 1.1)), int(steps * randf_range(0.35, 0.6)), step * 0.85,
				births[i + 1], minf(1.0, births[i + 1] + (birth1 - birth0) * 0.6), w * 0.6, depth + 1)
	_cracks.append({"pts": pts, "birth": births, "w": w})


func _make_cracks() -> void:
	_cracks.clear()
	# where the energy breaks through first: somewhere on the face turned to us
	var a := randf() * TAU
	var r := randf_range(0.1, 0.45)
	var p0 := Vector3(cos(a) * r, sin(a) * r, 0.0)
	p0.z = sqrt(maxf(0.0, 1.0 - p0.x * p0.x - p0.y * p0.y))
	var n := randi_range(6, 8)
	for k in n:
		# a tangent at p0, spread evenly round it
		var up := Vector3(0, 0, 1) if absf(p0.z) < 0.99 else Vector3(1, 0, 0)
		var t0 := (up - p0 * up.dot(p0)).normalized()
		var dir := t0.rotated(p0, TAU * k / n + randf_range(-0.3, 0.3))
		_walk(p0, dir, randi_range(9, 15), 0.13, randf_range(0.0, 0.12), randf_range(0.55, 0.85), randf_range(2.6, 3.6), 0)
	# a few hairline cracks that start on their own later, as the orb gives way all over
	for k in 5:
		var q := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(0.2, 1)).normalized()
		var d := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0)
		d = (d - q * d.dot(q)).normalized()
		_walk(q, d, randi_range(4, 7), 0.11, randf_range(0.45, 0.7), randf_range(0.85, 1.0), 1.4, 2)


## A point of the sphere on the screen (and how much it faces us: 0 at the rim, 1 in the middle).
func _proj(p: Vector3) -> Vector3:
	var c := size / 2.0 + _shake
	var r := radius * _swell
	return Vector3(c.x + p.x * r, c.y - p.y * r, p.z)


# ------------------------------------------------------------------ running it

func _process(dt: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if not _blowing:
		_shake = Vector2(0, sin(now * 2.2 + radius) * 3.0)  # (idle: it floats)
		_swell = 1.04 if _hover and hot else 1.0
		queue_redraw()
		_light.queue_redraw()
		return
	_t += dt
	var u := clampf(_t / CHARGE, 0.0, 1.0)
	if not _gone:
		# shaking: smooth, faster and wider as it fills up (trauma squared)
		var amp := 1.5 + 15.0 * u * u
		var f := 18.0 + 40.0 * u
		_shake = Vector2(sin(now * f) + 0.6 * sin(now * f * 2.3 + 1.7), cos(now * f * 1.3) + 0.5 * sin(now * f * 2.9)) * amp * 0.62
		_swell = 1.0 + 0.07 * u * u + 0.015 * sin(now * 50.0) * u
		var b := int(u * 3.0)
		if b > _beat and b < 3:
			_beat = b
			Audio.play("sfx_glass_clank", -10.0 + 3.0 * b, 0.9 + 0.1 * b)
		_leak_sparks(dt, u)
		if _t >= CHARGE + HOLD:
			_explode()
	else:
		for s in _shards:
			s.vel += Vector2(0, 900.0) * dt
			s.vel *= 1.0 - 1.6 * dt
			s.pos += s.vel * dt
			s.rot += s.spin * dt
			s.tum += s.tum_spd * dt
		if _t >= CHARGE + HOLD + SHARD_LIFE:
			set_process(false)
			finished.emit()
	queue_redraw()
	_light.queue_redraw()


## The effect layer (a Vfx frees itself whenever it runs empty, so it is made again when needed).
func _vfx() -> Vfx:
	if not is_instance_valid(_fx) and is_instance_valid(_fx_parent):
		_fx = Vfx.make(_fx_parent, 70)
	return _fx if is_instance_valid(_fx) else null


## Sparks spit out of the cracks while it charges.
func _leak_sparks(dt: float, u: float) -> void:
	if u < 0.2 or _vfx() == null:
		return
	_spark_acc += dt * 40.0 * u * u
	while _spark_acc >= 1.0:
		_spark_acc -= 1.0
		var cr: Dictionary = _cracks.pick_random()
		var g := _grown(u)
		var i := randi() % (cr.pts as PackedVector3Array).size()
		if float(cr.birth[i]) > g or float(cr.pts[i].z) < 0.15:
			continue
		var p := _proj(cr.pts[i])
		var out := Vector2(cr.pts[i].x, -cr.pts[i].y).normalized()
		var at := get_global_transform() * Vector2(p.x, p.y)
		var it := _fx.part(at - _fx.global_position, out.rotated(randf_range(-0.6, 0.6)) * randf_range(120, 380), _hot_col(0.5), randf_range(0.15, 0.35), randf_range(3, 6), Vfx.SPARK)
		it.stretch = 0.6
		it.drag = 3.0


## How far the cracks have grown at charge u (they race at first, then the last ones creep in).
func _grown(u: float) -> float:
	return 1.0 - pow(1.0 - u, 1.6)


## The element colour pushed towards white: hot light.
func _hot_col(k: float) -> Color:
	return _col.lerp(Color.WHITE, k)


func _explode() -> void:
	_gone = true
	burst.emit()
	Audio.play("sfx_glass_break", 0.0, randf_range(0.95, 1.05))
	Audio.play("sfx_explode", -6.0, randf_range(1.05, 1.15))
	_make_shards()
	if _vfx() == null:
		return
	var at := get_global_transform() * (size / 2.0) - _fx.global_position
	_fx.flash(Color(_hot_col(0.7), 0.35), 0.22)
	_fx.glow(at, radius * 5.5, Color(_hot_col(0.6), 0.9), 0.45)
	_fx.glow(at, radius * 2.2, Color(1, 1, 1, 1), 0.2)
	_fx.flare(at, radius * 7.0, Color(_hot_col(0.4), 0.8), 0.35)
	_fx.ring(at, radius * 0.6, radius * 3.6, Color(_hot_col(0.5), 0.9), 0.5, 16.0)
	_fx.ring(at, radius * 0.4, radius * 2.4, Color(1, 1, 1, 0.7), 0.35, 8.0, 0.06)
	_fx.burst(at, 48, _hot_col(0.45), Vector2(500, 1500), Vector2(0.3, 0.75), Vector2(5, 11), Vfx.SPARK)
	_fx.burst(at, 16, _hot_col(0.2), Vector2(120, 420), Vector2(0.6, 1.1), Vector2(10, 20), Vfx.GLOW)
	var dust := _fx.burst(at, 10, Color(_col.lerp(Color(0.5, 0.5, 0.5), 0.5), 0.5), Vector2(60, 200), Vector2(0.7, 1.2), Vector2(40, 70), Vfx.SMOKE)
	for d in dust:
		d.drag = 2.5
	# the screen (the overlay) jolts
	var host := _fx.get_parent() as Control
	if host != null:
		var base := host.position
		var tw := host.create_tween()
		for k in 6:
			tw.tween_property(host, "position", base + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 18.0 * (1.0 - k / 6.0), 0.035)
		tw.tween_property(host, "position", base, 0.05)


## Cut the picture into shards that fit together: jagged lines run from the middle out to the rim, and a jagged ring
## splits each wedge into an inner and an outer piece. Each piece then flies off tumbling (turning over in depth).
func _make_shards() -> void:
	_shards.clear()
	var r := radius * _swell
	var c := size / 2.0 + _shake
	var cuts: Array = []
	var k := randf() * 0.5
	while k < TAU - 0.3 + cuts.size() * 0.0:
		cuts.append(k)
		k += randf_range(0.5, 0.95)
	var m := randf_range(0.42, 0.58)
	var radii := [0.0, m * 0.5, m, (m + 1.0) * 0.5, 1.0]
	var lines: Array = []  # each cut: a jagged line from the middle to the rim
	for a0 in cuts:
		var line := PackedVector2Array()
		for ri in radii.size():
			var rr: float = radii[ri]
			var ang: float = a0 + (randf_range(-0.22, 0.22) if ri > 0 else 0.0)
			line.append(Vector2(cos(ang), sin(ang)) * rr * (randf_range(0.93, 1.0) if ri == 2 else 1.0))
		lines.append(line)
	for i in cuts.size():
		var la: PackedVector2Array = lines[i]
		var lb: PackedVector2Array = lines[(i + 1) % cuts.size()]
		var a0: float = la[4].angle()
		var a1: float = lb[4].angle()
		if a1 <= a0:
			a1 += TAU
		for part in 2:
			var pts := PackedVector2Array()
			if part == 0:
				pts.append_array(la.slice(0, 3))
				pts.append(la[2].lerp(lb[2], 0.5) * randf_range(0.92, 1.06))
				for j in [2, 1]:
					pts.append(lb[j])
			else:
				pts.append_array(la.slice(2, 5))
				for s2 in range(1, 4):  # the rim, curved
					var a := lerpf(a0, a1, s2 / 4.0)
					pts.append(Vector2(cos(a), sin(a)))
				for j in [4, 3, 2]:
					pts.append(lb[j])
				pts.append(la[2].lerp(lb[2], 0.5) * randf_range(0.92, 1.06))
			var ctr := Vector2.ZERO
			for p in pts:
				ctr += p
			ctr /= pts.size()
			var poly := PackedVector2Array()
			var uvs := PackedVector2Array()
			for p in pts:
				poly.append((p - ctr) * r)
				uvs.append(Vector2(0.5, 0.5) + p * 0.5)
			var out := ctr.normalized() if ctr.length() > 0.01 else Vector2.from_angle(randf() * TAU)
			_shards.append({"poly": poly, "uvs": uvs, "pos": c + ctr * r,
				"vel": out * randf_range(300, 700) * (1.25 if part == 1 else 0.75) + Vector2(0, -randf_range(60, 220)),
				"rot": 0.0, "spin": randf_range(-6, 6), "tum": 0.0, "tum_spd": randf_range(6, 14) * (1 if randf() < 0.5 else -1), "ax": randf() * TAU})


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	if _tex == null:
		return
	var r := radius * _swell
	var c := size / 2.0 + _shake
	if not _gone:
		draw_texture_rect(_tex, Rect2(c - Vector2.ONE * r, Vector2.ONE * r * 2.0), false)
		if _blowing:
			_draw_cracks_dark(_grown(clampf(_t / CHARGE, 0.0, 1.0)))
		return
	# the shards: bits of the picture, fading as they fall
	var life := clampf((_t - CHARGE - HOLD) / SHARD_LIFE, 0.0, 1.0)
	var a := 1.0 - life * life
	for s in _shards:
		# tumbling in depth: squashed along its turning axis, darker edge-on, a glint as its face turns to us
		var face := cos(float(s.tum))
		var squash := maxf(0.12, absf(face))
		var tilt := Transform2D(float(s.ax), Vector2.ZERO)
		var xf := Transform2D(float(s.rot), s.pos) * tilt * Transform2D(0.0, Vector2(1.0, squash), 0.0, Vector2.ZERO) * tilt.affine_inverse()
		var poly := PackedVector2Array()
		for p in s.poly:
			poly.append(xf * p)
		var shade := 0.45 + 0.55 * squash
		draw_colored_polygon(poly, Color(shade, shade, shade, a), s.uvs, _tex)
		poly.append(poly[0])
		var glint := pow(squash, 6.0)
		draw_polyline(poly, Color(_hot_col(0.7 + 0.3 * glint), a * (0.5 + 0.5 * glint)), 1.0 + 1.5 * glint, true)


## The cracks in the glass itself (dark, before the light fills them).
func _draw_cracks_dark(g: float) -> void:
	for cr in _cracks:
		var pts: PackedVector3Array = cr.pts
		for i in pts.size() - 1:
			if float(cr.birth[i + 1]) > g:
				break
			var p := _proj(pts[i])
			var q := _proj(pts[i + 1])
			if p.z < 0.0 or q.z < 0.0:
				continue  # (round the back of the ball)
			var face := clampf((p.z + q.z) * 0.5, 0.0, 1.0)
			var w: float = float(cr.w) * (0.35 + 0.65 * face) * (1.0 - 0.5 * float(i) / pts.size())
			draw_line(Vector2(p.x, p.y), Vector2(q.x, q.y), Color(0.05, 0.03, 0.02, 0.75), w + 1.5, true)


func _draw_light() -> void:
	if _gone or _tex == null:
		return
	var r := radius * _swell
	var c := size / 2.0 + _shake
	if not _blowing:
		if _hover and hot:  # (it can be picked: a soft light round it)
			_light.draw_texture_rect(Vfx.glow_tex(), Rect2(c - Vector2.ONE * r * 1.7, Vector2.ONE * r * 3.4), false, Color(_hot_col(0.5), 0.35))
		return
	var u := clampf(_t / CHARGE, 0.0, 1.0)
	var g := _grown(u)
	var white := clampf((_t - CHARGE) / HOLD, 0.0, 1.0)
	# the light swelling inside the ball, and the rim catching it (a sphere lit from within glows at its edge)
	_light.draw_texture_rect(Vfx.glow_tex(), Rect2(c - Vector2.ONE * r * 1.1, Vector2.ONE * r * 2.2), false, Color(_hot_col(0.3), 0.55 * u * u))
	_light.draw_texture_rect(Vfx.glow_tex(), Rect2(c - Vector2.ONE * r * 2.4, Vector2.ONE * r * 4.8), false, Color(_hot_col(0.2), 0.35 * u * u))
	_light.draw_arc(c, r * 0.96, 0, TAU, 64, Color(_hot_col(0.5), 0.5 * u * u), 3.0 + 5.0 * u, true)
	# light pouring out of the cracks: a wide soft glow and a white-hot core, thinner where the ball turns away
	for cr in _cracks:
		var pts: PackedVector3Array = cr.pts
		for i in pts.size() - 1:
			var born := float(cr.birth[i + 1])
			if born > g:
				break
			var lit := clampf((g - born) * 4.0, 0.0, 1.0) * (0.35 + 0.65 * u)
			var p := _proj(pts[i])
			var q := _proj(pts[i + 1])
			if p.z < 0.0 or q.z < 0.0:
				continue
			var face := clampf((p.z + q.z) * 0.5, 0.0, 1.0)
			var w: float = float(cr.w) * (0.35 + 0.65 * face) * (1.0 - 0.5 * float(i) / pts.size())
			var aa := Vector2(p.x, p.y)
			var bb := Vector2(q.x, q.y)
			_light.draw_line(aa, bb, Color(_hot_col(0.25), 0.28 * lit * (0.4 + 0.6 * face)), w * 5.0 + 4.0 * u, true)
			_light.draw_line(aa, bb, Color(_hot_col(0.6), 0.7 * lit), w * 1.8, true)
			_light.draw_line(aa, bb, Color(1, 1, 1, lit * (0.5 + 0.5 * face)), maxf(1.0, w * 0.7), true)
	# the last instant: white-hot all over (hit-stop)
	if white > 0.0:
		_light.draw_texture_rect(_tex, Rect2(c - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, Color(1, 1, 1, white))
		_light.draw_texture_rect(Vfx.glow_tex(), Rect2(c - Vector2.ONE * r * 2.0, Vector2.ONE * r * 4.0), false, Color(1, 1, 1, 0.8 * white))
