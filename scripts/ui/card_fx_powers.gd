class_name CardFxPowers
extends CardFxFamilies
## Power card cast spectacles (extracted from card_fx.gd).


## ADAM'S AWAKENING (the user, 2026-11-28: more than Adam's Finger): a fire ritual. The stage dims; embers stream from
## the card to you; circles of fire draw themselves on the floor under you and a ring of flames lights up round you,
## one by one; then it erupts: a column of fire roars up through you, the floor's shockwave, a flash, a spiral of
## embers climbing, and the heat stays a moment.
func awakening(from: Vector2, you: Vector2) -> float:
	var orange := Color(1.0, 0.5, 0.12)
	v.flash(Color(0.08, 0.02, 0.0, 0.32), 1.8, 0.0, false)
	var t := SpellFx._stream(v, from, you, Vector2(90, 20), orange, n(10), 0.0, 0.42)
	var c1 := v.sprite("magic_02", you, Vector2.ZERO, Color(1, 0.55, 0.15, 0.9), 2.2, 320)
	c1.aspect = 0.32
	c1.size0 = 20.0
	c1.spin = 0.6
	c1.hold = 0.6
	var c2 := v.sprite("magic_01", you, Vector2.ZERO, Color(1, 0.35, 0.08, 0.85), 2.1, 220, true, 0.12)
	c2.aspect = 0.32
	c2.size0 = 10.0
	c2.spin = -1.0
	c2.hold = 0.6
	var c3 := v.sprite("magic_04", you, Vector2.ZERO, Color(1, 0.7, 0.3, 0.6), 2.0, 380, true, 0.25)
	c3.aspect = 0.32
	c3.size0 = 40.0
	c3.spin = 0.25
	c3.hold = 0.5
	for i in 12:  # (the ring of flames lights up round you, one after another)
		var ang := i * TAU / 12.0
		var p := you + Vector2(cos(ang) * 210.0, sin(ang) * 70.0)
		v.emit(p, 1.3, t + i * 0.04, func(_vv: Vfx, _it: Vfx.Item, d: float) -> void:
			if randf() < 26.0 * d:
				flame(p + SpellFx._jit(8), Vector2(0, -randf_range(60, 140)), randf_range(30, 46), randf_range(0.3, 0.5)))
	var erupt := t + 0.55
	v.emit(you, 0.7, erupt, func(_vv: Vfx, _it: Vfx.Item, d: float) -> void:  # (the column of fire)
		for j in int(ceil(60.0 * d)) + 1:
			flame(you + Vector2(randf_range(-60, 60), randf_range(-10, 20)), Vector2(randf_range(-40, 40), -randf_range(700, 1100)), randf_range(55, 85), randf_range(0.45, 0.7)))
	var fl := v.sprite("star_08", you + Vector2(0, -60), Vector2.ZERO, Color(1, 0.95, 0.8, 1.0), 0.3, 300, true, erupt)
	fl.size0 = 60.0
	fl.spin = 0.8
	v.flare(you + Vector2(0, -40), 1100.0, Color(1, 0.6, 0.2, 0.9), 0.4, erupt)
	v.glow(you + Vector2(0, -150), 520.0, Color(orange, 0.6), 1.4, erupt)
	v.flash(Color(1.0, 0.55, 0.2, 0.22), 0.6, erupt)
	for w in 3:
		var wv := v.sprite("circle_03", you, Vector2.ZERO, Color(1, 0.6, 0.25, 0.75 - w * 0.2), 0.6 + w * 0.1, 620 - w * 130, true, erupt + w * 0.08)
		wv.aspect = 0.28
		wv.size0 = 60.0
		wv.spin = 0.0
	for s in 3:  # (embers spiralling up through the heat)
		var a0 := s * TAU / 3.0
		v.emit(you, 1.4, erupt + 0.05, func(_vv: Vfx, it: Vfx.Item, _d: float) -> void:
			var tt := it.t()
			var ang := a0 + tt * 11.0
			var r := lerpf(140.0, 40.0, tt)
			var e := v.part(you + Vector2(cos(ang) * r, sin(ang) * r * 0.35 - tt * 420.0), Vector2.ZERO, Color(1, 0.75, 0.3), 0.25, 5.0, Vfx.DOT)
			e.size1 = 1.5)
	for i in n(30):
		ember(you + SpellFx._jit(120), Vector2(randf_range(-160, 160), -randf_range(120, 360)), erupt + randf() * 0.6)
	v.shake(12.0, erupt)
	return erupt


## HEED MY CALL (a Power): slow and grand. The stage dims a touch; a magic circle draws itself on the floor
## under you while motes spiral in; then light rises in a pillar, runes float up at their own pace and soft
## waves roll out along the floor, and it lingers.
func power_rise(from: Vector2, you: Vector2) -> float:
	var pc := lit()
	var deep := Color(0.55, 0.3, 0.95)
	v.flash(Color(0.05, 0.0, 0.1, 0.25), 1.2, 0.0, false)
	SpellFx._stream(v, from, you, Vector2(80, 20), pc, n(6), 0.0, 0.4)  # (from the card to you)
	var c1 := v.sprite("magic_02", you, Vector2.ZERO, Color(pc, 0.85), 1.9, 300)
	c1.aspect = 0.32
	c1.size0 = 20.0
	c1.spin = 0.5
	c1.hold = 0.55
	var c2 := v.sprite("magic_01", you, Vector2.ZERO, Color(deep, 0.8), 1.8, 190, true, 0.12)
	c2.aspect = 0.32
	c2.size0 = 10.0
	c2.spin = -0.9
	c2.hold = 0.55
	for i in 18:  # motes spiralling in from far off
		var a0 := randf() * TAU
		var r0 := randf_range(260, 420)
		var dl := randf() * 0.25
		v.emit(you, 0.45, dl, func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
			var tt := it.t()
			var r := lerpf(r0, 20.0, tt * tt)
			var ang := a0 + tt * 3.0
			var mo := vv.part(you + Vector2(cos(ang) * r, sin(ang) * r * 0.45 - 30.0), Vector2.ZERO, Color(pc, 0.9), 0.12, 5.0)
			mo.size1 = 1.0)
	var t := 0.5
	var pillar := v.sprite("trace_07", you + Vector2(0, -210), Vector2.ZERO, Color(pc, 0.75), 1.3, 260, true, t)
	pillar.aspect = 2.4
	pillar.rot = 0.0
	pillar.size0 = 60.0
	pillar.spin = 0.0
	pillar.hold = 0.35
	var bloom := v.sprite("light_01", you + Vector2(0, -60), Vector2.ZERO, Color(deep, 0.5), 1.4, 460, true, t)
	bloom.spin = 0.2
	var gl := v.sprite("star_08", you + Vector2(0, -40), Vector2.ZERO, Color(1, 0.95, 1, 0.95), 0.35, 200, true, t)
	gl.size0 = 40.0
	gl.spin = 0.6
	for w in (1 if quick else 2):  # soft waves along the floor
		var wv := v.sprite("circle_01", you, Vector2.ZERO, Color(pc, 0.5 - w * 0.15), 1.5, 520 - w * 120, true, t + w * 0.35)
		wv.aspect = 0.3
		wv.size0 = 80.0
		wv.spin = 0.0
	for i in n(14):  # runes floating up, each at its own pace
		var ru := v.part(you + Vector2(randf_range(-170, 170), randf_range(-20, 20)), Vector2(randf_range(-15, 15), -randf_range(50, 140)), pc.lerp(Color.WHITE, randf() * 0.4), randf_range(1.1, 1.9), randf_range(8, 13), Vfx.RUNE, t + randf() * 0.5)
		ru.wobble = randf_range(15, 40)
		ru.size1 = ru.size0 * 0.6
		ru.hold = 0.4
	v.shake(3.0, t)
	return t


## HEED MY CALL: runes summoned from the edges of the screen spiral in and lock onto you.
func p_heed(from: Vector2, you: Vector2) -> float:
	var pc := Color(0.85, 0.6, 1.0)
	v.flash(Color(0.05, 0.0, 0.1, 0.25), 1.2, 0.0, false)
	var t := 0.75
	for i in n(16):
		var edge := Vector2(randf_range(0, 1920), -40) if i % 3 == 0 else (Vector2(-40, randf_range(0, 900)) if i % 3 == 1 else Vector2(1960, randf_range(0, 900)))
		var dl := randf() * 0.2
		var mv := v.move(edge, you + SpellFx._jit(30), t - dl, randf_range(-200, 200), pc, 0.0, dl,
			func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
				var ru := vv.part(it.pos, Vector2.ZERO, pc.lerp(Color.WHITE, 0.3), 0.18, 12.0, Vfx.RUNE)
				ru.size1 = 6.0
				var g := vv.part(it.pos, Vector2.ZERO, Color(pc, 0.5), 0.2, 22.0)
				g.size1 = 2.0)
		mv.swoop = true
		mv.bend = (you - edge).orthogonal().normalized() * randf_range(-250, 250)
	SpellFx._stream(v, from, you, Vector2(60, 15), pc, n(5), 0.0, 0.35)
	var lock := v.sprite("magic_03", you, Vector2.ZERO, Color(pc, 0.95), 0.6, 120, true, t)
	lock.size0 = 360.0
	lock.grow = 0.0
	lock.spin = 2.0
	var c1 := v.sprite("magic_02", you, Vector2.ZERO, Color(pc, 0.8), 1.4, 260, true, t)
	c1.aspect = 0.32
	c1.size0 = 40.0
	c1.spin = 0.8
	c1.hold = 0.5
	v.glow(you, 300.0, Color(pc, 0.6), 0.6, t)
	v.flare(you, 700.0, Color(pc, 0.8), 0.3, t)
	kafter(you, Vector2.ZERO, 10, t)
	v.shake(4.0, t)
	return t


## ALL-OUT (the user's picture, 2026-11-28): the outline of a red heater shield, a flared cross and a ring on it, lines
## only, appears over your HP bar; it heats up, red to orange to white-hot, shimmering; then it bursts into glowing
## shards (too hot to hold), with a flash, sparks and a puff of smoke.
static func _shield_lines(c: Vector2, k2: float) -> Array:
	var out := []
	var rim := PackedVector2Array()
	for i in 13:  # (the top edge, a little curved)
		var x := lerpf(-78.0, 78.0, i / 12.0)
		rim.append(c + Vector2(x, -92.0 + 8.0 * (1.0 - pow(x / 78.0, 2.0)) * -1.0) * k2)
	for i in 15:  # (down the right side, curving to the point at the bottom)
		var u := i / 14.0
		rim.append(c + Vector2(78.0 * (1.0 - pow(u, 2.2)), -92.0 + u * 192.0) * k2)
	for i in 15:
		var u := 1.0 - i / 14.0
		rim.append(c + Vector2(-78.0 * (1.0 - pow(u, 2.2)), -92.0 + u * 192.0) * k2)
	rim.append(rim[0])
	out.append(rim)
	var inner := PackedVector2Array()  # (a second rim just inside: its border)
	for p in rim:
		inner.append(c + (p - c) * 0.86)
	out.append(inner)
	var flare := func(a: Vector2, b: Vector2) -> PackedVector2Array:  # (a cross arm, flaring at its end)
		var d := (b - a).normalized()
		var nn := d.orthogonal()
		return PackedVector2Array([a + nn * 6.0 * k2, b - d * 14.0 * k2 + nn * 6.0 * k2, b + nn * 13.0 * k2, b - nn * 13.0 * k2, b - d * 14.0 * k2 - nn * 6.0 * k2, a - nn * 6.0 * k2])
	var mid := c + Vector2(0, -12) * k2
	for e in [Vector2(0, -68), Vector2(0, 74), Vector2(-56, -12), Vector2(56, -12)]:
		out.append(flare.call(mid + (c + Vector2(e) * k2 - mid).normalized() * 16.0 * k2, c + Vector2(e) * k2))
	var ring := PackedVector2Array()
	for i in 21:
		ring.append(mid + Vector2.from_angle(i * TAU / 20.0) * 15.0 * k2)
	out.append(ring)
	return out


func p_allout(from: Vector2, you: Vector2) -> float:
	var c := you + Vector2(0, -150)
	var lines := _shield_lines(c, 1.0)
	SpellFx._stream(v, from, c, Vector2(40, 30), Color(0.35, 0.65, 1.0), n(6), 0.0, 0.3)
	var t_on := 0.3
	var t_hot := 0.75
	var t_burst := 1.25
	var sh := Control.new()
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_child(sh)
	var age := [0.0]
	v.emit(c, t_burst, 0.0, func(_vv: Vfx, it: Vfx.Item, _d: float) -> void:
		age[0] = it.age
		sh.queue_redraw())
	sh.draw.connect(func():
		var a: float = age[0]
		if a < t_on or a >= t_burst:
			return
		var show := clampf((a - t_on) / 0.25, 0.0, 1.0)  # (the lines draw themselves in)
		var h := clampf((a - t_hot) / (t_burst - t_hot), 0.0, 1.0)  # (and heat up)
		var colr := Color(0.3, 0.6, 1.0).lerp(Color(1.0, 0.12, 0.08), minf(1.0, h * 1.5)).lerp(Color(1.0, 0.45, 0.3), maxf(0.0, h * 1.5 - 0.6))  # (blue, heating to red: the user 2026-11-28)
		var shimmer := h * 2.5
		for pl in lines:
			var pts: PackedVector2Array = pl
			var nshow := maxi(2, int(pts.size() * show))
			var q := PackedVector2Array()
			for i in nshow:
				q.append(pts[i] + (Vector2(randf_range(-shimmer, shimmer), randf_range(-shimmer, shimmer)) if h > 0.0 else Vector2.ZERO))
			sh.draw_polyline(q, Color(colr, 0.22 + 0.25 * h), 12.0 + 10.0 * h, true)  # (its glow)
			sh.draw_polyline(q, Color(colr, 0.95), 3.5 + 2.0 * h, true)
			if h > 0.5:
				sh.draw_polyline(q, Color(1, 1, 0.9, (h - 0.5) * 2.0), 1.5, true))
	v.glow(c, 260.0, Color(1, 0.3, 0.1, 0.35), t_burst - t_hot, t_hot)
	v.shake(2.0, t_hot + 0.2)
	v.shake(3.0, t_hot + 0.35)
	# it bursts: the lines break into glowing shards, flung out
	for pl in lines:
		var pts: PackedVector2Array = pl
		for i in range(0, pts.size() - 1, 2):
			var p := pts[i]
			var out_v := (p - c).normalized() * randf_range(250, 650) + Vector2(0, -randf_range(80, 260))
			var s := v.part(p, out_v, Color(1, randf_range(0.45, 0.9), 0.2), randf_range(0.5, 0.9), randf_range(6, 11), Vfx.SHARD, t_burst)
			s.grav = Vector2(0, 1000)
			s.spin = randf_range(-14, 14)
			s.size1 = s.size0 * 0.6
	v.flash(Color(1, 0.45, 0.15, 0.3), 0.35, t_burst)
	v.glow(c, 320.0, Color(1, 0.85, 0.6, 0.95), 0.2, t_burst)
	v.ring(c, 20.0, 300.0, Color(1, 0.6, 0.25), 0.4, 10.0, t_burst)
	v.burst(c, 40, Color(1, 0.8, 0.4), Vector2(300, 900), Vector2(0.2, 0.45), Vector2(4, 8), Vfx.SPARK, t_burst)
	for i in n(5):
		soot(c + SpellFx._jit(40), Vector2(randf_range(-60, 60), -randf_range(40, 100)), randf_range(70, 110), randf_range(0.9, 1.3), t_burst + 0.05, false, 0.55)
	v.shake(11.0, t_burst)
	return t_burst


## CROWN OF THORNS (was Flame of Vengeance; the user's picture, 2026-11-28): five strands of light leave the card and snake their own ways
## to a place over your HP bar, where they coil round, weaving over and under each other, into a crown of thorns made
## of light, its spikes standing out; then the crown dissolves down into the bar.
func p_vengeance(from: Vector2, you: Vector2) -> float:
	var gold := Color(1.0, 0.72, 0.35)
	var rc := you + Vector2(0, -95)
	var rx := 125.0
	var ry := 36.0
	var snake := 0.6
	var coil := 0.55
	var t_d := snake + coil + 0.5  # (when it dissolves)
	var strands := 5
	for i in strands:
		var a0 := i * TAU / strands + randf_range(-0.2, 0.2)
		var entry := rc + Vector2(cos(a0) * rx, sin(a0) * ry)
		var side := (entry - from).orthogonal().normalized()
		var pts := [from, from.lerp(entry, 0.3) + side * randf_range(-170, 170), from.lerp(entry, 0.62) + side * randf_range(-150, 150), entry]
		var ph := i * 1.3
		v.emit(from, snake + coil, i * 0.04, func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
			var p: Vector2
			var life: float
			if it.age < snake:  # (snaking over)
				p = _catmull(pts, it.age / snake)
				life = 0.3
			else:  # (coiling round, weaving: in and out, over and under)
				var u := (it.age - snake) / coil
				var ang := a0 + u * TAU * 1.15
				var wv := sin(ang * 4.0 + ph)
				p = rc + Vector2(cos(ang) * (rx + 9.0 * wv), sin(ang) * ry + 7.0 * cos(ang * 4.0 + ph))
				life = t_d - it.age - i * 0.04 + 0.3  # (the crown stays until it dissolves)
			var g := vv.part(p, Vector2.ZERO, Color(gold.lerp(Color.WHITE, 0.3), 0.95), maxf(0.1, life), 5.0)
			g.size1 = 4.0
			g.hold = 0.8
			var h := vv.part(p, Vector2.ZERO, Color(gold, 0.35), maxf(0.1, life), 13.0)
			h.size1 = 9.0
			h.hold = 0.8)
	var tc := snake + coil
	for i in n(24):  # (the thorns stand out from it)
		var ang := randf() * TAU
		var p := rc + Vector2(cos(ang) * rx, sin(ang) * ry)
		var out_d := Vector2(cos(ang), sin(ang) * 0.35).normalized().rotated(randf_range(-0.6, 0.6))
		if randf() < 0.4:
			out_d = out_d.rotated(-PI / 2.0 * signf(out_d.x + 0.01) * randf_range(0.5, 1.0))  # (some up, some down)
		var th := v.part(p + out_d * 4.0, Vector2.ZERO, Color(1.0, 0.85, 0.55), t_d - tc + 0.3, 20.0, Vfx.THORN, tc + randf() * 0.12)
		th.rot = out_d.angle()
		th.grow = 0.3
		th.size1 = randf_range(18, 30)
		th.hold = 0.75
	v.glow(rc, 280.0, Color(gold, 0.4), t_d - tc + 0.3, tc)
	v.flash(Color(1, 0.6, 0.3, 0.08), 0.3, tc)
	for i in n(26):  # (it dissolves down into your HP bar)
		var ang := randf() * TAU
		var p := rc + Vector2(cos(ang) * rx, sin(ang) * ry)
		var mv := v.move(p, you + Vector2(randf_range(-40, 40), 0), 0.35, 0.0, gold, 0.0, t_d + randf() * 0.15,
			func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
				var s := vv.part(it.pos, Vector2.ZERO, Color(1, 0.9, 0.6), 0.15, 4.0)
				s.size1 = 1.0)
		mv.accel = true
	v.glow(you, 200.0, Color(gold, 0.6), 0.4, t_d + 0.35)
	v.ring(you, 10.0, 160.0, gold, 0.35, 7.0, t_d + 0.35)
	return t_d + 0.4


## ADAM'S RESOLVE: Adam's Finger's fire ritual, and in its pillar of light a fist of fire rises and clenches.
func p_resolve(from: Vector2, you: Vector2) -> float:
	var t := radiate(from, you)
	var at := you + Vector2(0, -70)
	var fist := v.part(at, Vector2(0, -420), Color(1.0, 0.55, 0.15, 0.95), 1.3, 70.0, Vfx.GLOW, t)
	fist.tex = _fist_tex()
	fist.rot = -PI / 2.0  # (knuckles up)
	fist.drag = 3.2
	fist.size1 = fist.size0
	fist.hold = 0.6
	var heat := v.part(at, Vector2(0, -420), Color(0.9, 0.2, 0.05, 0.55), 1.3, 82.0, Vfx.GLOW, t)
	heat.tex = _fist_tex()
	heat.rot = -PI / 2.0
	heat.drag = 3.2
	heat.size1 = heat.size0
	v.emit(at, 1.0, t, func(_vv: Vfx, it: Vfx.Item, _d: float) -> void:  # (flames licking off it as it rises)
		var p := at + Vector2(0, -420.0 * (1.0 - exp(-3.2 * it.age)) / 3.2)
		flame(p + Vector2(randf_range(-40, 40), randf_range(-30, 40)), Vector2(0, -80), randf_range(26, 40), randf_range(0.2, 0.32)))
	var clench := t + 0.5
	var top := at + Vector2(0, -125)
	var c2 := v.part(top, Vector2.ZERO, Color(1.0, 0.85, 0.5, 1.0), 0.25, 62.0, Vfx.GLOW, clench)  # (it clenches: a white-hot flash of the fist, a little smaller)
	c2.tex = _fist_tex()
	c2.rot = -PI / 2.0
	c2.size1 = 58.0
	v.ring(top, 10.0, 200.0, Color(1, 0.7, 0.3), 0.35, 8.0, clench)
	v.burst(top, 20, Color(1, 0.8, 0.4), Vector2(200, 500), Vector2(0.2, 0.4), Vector2(4, 7), Vfx.SPARK, clench)
	v.shake(7.0, clench)
	return clench


## FERVOR OF THE FIRST APOSTLE: a golden halo descends onto you through shafts of light from above.
func p_halo(_from: Vector2, you: Vector2) -> float:
	var gold := Color(1.0, 0.86, 0.45)
	for i in 5:  # (the shafts of light)
		var x := you.x + (i - 2) * 70.0 + randf_range(-20, 20)
		var shaft := v.sprite("trace_07", Vector2(x, you.y - 380), Vector2.ZERO, Color(gold, 0.55), 1.4, 420, true, i * 0.06)
		shaft.rot = (i - 2) * 0.06
		shaft.spin = 0.0
		shaft.aspect = 1.5
		shaft.size0 = 200.0
		shaft.hold = 0.5
	var halo := v.part(Vector2(you.x, you.y - 520), Vector2(0, 520), Color(gold, 0.95), 0.9, 70.0)  # (falling, slowing to a stop just over you)
	halo.tex = Vfx.fx_tex("circle_02")
	halo.aspect = 0.32
	halo.drag = 1.8
	halo.size1 = halo.size0
	halo.hold = 0.75
	halo.delay = 0.2
	var hglow := v.part(Vector2(you.x, you.y - 520), Vector2(0, 520), Color(gold, 0.6), 0.9, 110.0)
	hglow.aspect = 0.4
	hglow.drag = 1.8
	hglow.size1 = hglow.size0
	hglow.delay = 0.2
	var t := 0.75
	v.glow(you + Vector2(0, -60), 360.0, Color(gold, 0.45), 1.2, t)
	var gl := v.sprite("star_08", you + Vector2(0, -90), Vector2.ZERO, Color(1, 1, 0.9, 1), 0.4, 200, true, t)
	gl.size0 = 40.0
	gl.spin = 0.5
	for i in n(18):
		var g := v.sprite(["star_04", "star_07"], you + Vector2(randf_range(-180, 180), randf_range(-260, 0)), Vector2(0, randf_range(20, 60)), Color(gold, 0.9), randf_range(0.5, 0.9), randf_range(16, 28), true, t * 0.5 + randf() * 0.6)
		g.size0 = 3.0
		g.spin = 0.0
	return t


## LUDWIG'S PASSION: music notes climb in a waving ribbon, then the whole phrase echoes a second time (it casts twice).
func p_music(from: Vector2, you: Vector2) -> float:
	var red := Color(1.0, 0.6, 0.2)  # (Ludwig: orange, the user 2026-11-28)
	for echo in 2:
		var dl := echo * 0.45
		var a := 1.0 - echo * 0.35
		for st_line in 5:  # (the staff: five thin lines waving up from you)
			var y0 := you.y - 30.0 - st_line * 9.0
			v.emit(you, 0.9, dl, func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
				var tt := it.t()
				var x := lerpf(you.x - 220.0, you.x + 220.0, tt)
				var p := Vector2(x, y0 - 120.0 * tt + 26.0 * sin(tt * 9.0 + echo))
				var dot := vv.part(p, Vector2(0, -20), Color(red, 0.55 * a), 0.4, 3.0)
				dot.size1 = 1.0)
		var notes := ["♪", "♫", "♬", "♩"]
		for i in n(8):
			var tt := (i + 0.5) / 8.0
			var p := Vector2(lerpf(you.x - 200.0, you.x + 200.0, tt), you.y - 60.0 - 120.0 * tt + 26.0 * sin(tt * 9.0 + echo))
			glyph(notes[i % notes.size()], p, 62, Color(red.lerp(Color.WHITE, 0.3 * echo), a), 0.9, Vector2(randf_range(-20, 20), -70), randf_range(-0.6, 0.6), dl + tt * 0.5)
		v.glow(you + Vector2(0, -100), 300.0, Color(red, 0.3 * a), 0.9, dl)
	SpellFx._stream(v, from, you, Vector2(60, 15), red, n(5), 0.0, 0.3)
	return 0.6


## THUNDERSTORM: a storm cloud gathers over the enemies, flickers inside, and one bolt strikes down.
func p_storm(from: Vector2, _you: Vector2, foes_at: Array) -> float:  # (the cast: dark puffs rise from the card to where the cloud gathers; FightAnim keeps the cloud for the whole fight)
	var mid := CardFx.cloud_point(foes_at)
	var t := SpellFx._stream(v, from, mid, Vector2(200, 30), Color(0.3, 0.3, 0.38), n(10), 0.0, 0.5)
	for fk in 3:
		v.glow(mid + Vector2(randf_range(-250, 250), 0), 220.0, Color(0.8, 0.85, 1.0, 0.45), 0.12, t + 0.2 + fk * 0.15)
	return t + 0.3


## CURSE OF THE NIGHT: the stage falls to night, a crescent moon rises, and bats circle the two cards beside it.
func p_night(from: Vector2, row: Array) -> float:
	v.flash(Color(0.02, 0.02, 0.08, 0.55), 2.0, 0.0, false)
	var moon_at := Vector2(1500, 170)
	var moon := v.sprite("circle_05", moon_at + Vector2(0, 80), Vector2(0, -90), Color(1, 0.97, 0.85, 1), 1.9, 90, true, 0.1)
	moon.drag = 1.2
	moon.size0 = 90.0
	moon.grow = 0.0
	moon.hold = 0.7
	var bite := v.sprite("circle_05", moon_at + Vector2(34, 66), Vector2(0, -90), Color(0.03, 0.03, 0.1, 1), 1.9, 84, false, 0.1)  # (night takes a bite: a crescent)
	bite.drag = 1.2
	bite.size0 = 84.0
	bite.grow = 0.0
	bite.hold = 0.7
	v.glow(moon_at, 260.0, Color(0.7, 0.75, 1.0, 0.35), 1.8, 0.2)
	var cards := row.filter(func(x): return x is Control and is_instance_valid(x))
	var me := -1
	var best := 1e9
	for i in cards.size():
		var dd := (cards[i] as Control).get_global_rect().get_center().distance_to(from)
		if dd < best:
			best = dd
			me = i
	var targets := []
	for j in [me - 1, me + 1]:
		if j >= 0 and j < cards.size():
			targets.append((cards[j] as Control).get_global_rect().get_center())
	if targets.is_empty():
		targets = [from + Vector2(-260, 0), from + Vector2(260, 0)]
	for tc in targets:
		for b in 4:  # (bats circling the card)
			var a0 := b * TAU / 4.0
			var sp := randf_range(4.5, 6.0)
			v.emit(tc, 1.6, 0.3 + b * 0.05, func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
				var ang := a0 + it.age * sp
				var p: Vector2 = Vector2(tc) + Vector2(cos(ang) * 120.0, sin(ang) * 50.0 - 30.0)
				var wing := vv.part(p, Vector2.ZERO, Color(0.08, 0.05, 0.1, 0.95), 0.05, 13.0, Vfx.CHEVRON)
				wing.add = false
				wing.rot = PI
				wing.aspect = 0.4 + 0.6 * absf(sin(it.age * 22.0 + a0))  # (its wings flap)
				wing.size1 = wing.size0)
		v.glow(Vector2(tc), 220.0, Color(0.45, 0.2, 0.7, 0.4), 1.4, 0.3)
	return 0.7


## AOLE'S LAST WISH: a shooting star streaks across the sky and falls into you in a shower of sparkles.
func p_wish(_from: Vector2, you: Vector2) -> float:
	var gold := Color(1.0, 0.92, 0.6)
	var start := Vector2(1950, 60)
	var dur := 0.75
	var mv := v.move(start, you, dur, 0.0, gold, 0.0, 0.0,
		func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
			var s := vv.sprite("star_04", it.pos, Vector2.ZERO, Color(1, 1, 0.95, 1), 0.08, 60)
			s.grow = 0.0
			s.size1 = s.size0
			s.rot = it.age * 8.0
			var g := vv.part(it.pos, Vector2.ZERO, Color(gold, 0.6), 0.45, 60.0)
			g.size1 = 6.0
			for j in 3:
				var sp := vv.part(it.pos + SpellFx._jit(6), Vector2(randf_range(-40, 40), randf_range(20, 120)), Color(1, 0.95, 0.75), randf_range(0.4, 0.8), randf_range(3, 5), Vfx.STAR)
				sp.spin = 6.0,
		func(vv: Vfx, p: Vector2) -> void:
			vv.glow(p, 260.0, Color(gold, 0.7), 0.6)
			vv.flare(p, 600.0, Color(1, 1, 0.9, 0.9), 0.3)
			var rg := vv.sprite("circle_02", p, Vector2.ZERO, Color(gold, 0.8), 0.6, 300)
			rg.aspect = 0.32
			rg.size0 = 30.0
			rg.spin = 0.0
			for i in n(30):
				var st := vv.part(p, Vector2(randf_range(-300, 300), -randf_range(100, 420)), Color(1, randf_range(0.85, 1.0), 0.6), randf_range(0.6, 1.1), randf_range(5, 9), Vfx.STAR)
				st.grav = Vector2(0, 420)
				st.spin = randf_range(-6, 6)
			vv.shake(4.0))
	mv.bend = Vector2(-300, -150)
	mv.swoop = true
	return dur


## HOT BLOOD: your HP bar throbs: red heartbeat pulses (lub-dub, lub-dub) out from it, veins of light.
func p_heart(from: Vector2, you: Vector2) -> float:
	var red := Color(1.0, 0.15, 0.15)
	SpellFx._stream(v, from, you, Vector2(60, 15), red, n(5), 0.0, 0.3)
	var t := 0.3
	for beat in [0.0, 0.16, 0.6, 0.76]:
		var bt: float = t + beat
		var big_beat: bool = beat == 0.0 or beat == 0.6
		v.glow(you, 260.0 if big_beat else 180.0, Color(red, 0.6), 0.25, bt)
		var r := v.sprite("circle_03", you, Vector2.ZERO, Color(red, 0.75), 0.4, 360 if big_beat else 240, true, bt)
		r.aspect = 0.5
		r.size0 = 40.0
		r.spin = 0.0
		v.flash(Color(0.8, 0.0, 0.0, 0.12 if big_beat else 0.07), 0.22, bt)
		v.shake(5.0 if big_beat else 3.0, bt)
	for i in 8:  # (veins of light branching from it)
		var a := randf_range(-PI, 0.0)
		var vein := v.beam(you, you + Vector2(cos(a) * randf_range(120, 220), sin(a) * randf_range(60, 120)), Color(1, 0.2, 0.2, 0.8), 1.0, 4.0, 18.0, t)
		vein.w0 = 4.0
	return t + 0.8


## RANDOM THINGS GO!: dice tumble down over you, bounce and land; confetti.
func p_dice(_from: Vector2, you: Vector2) -> float:
	for i in 2:
		var x := you.x + (i * 2 - 1) * 95.0
		var land := Vector2(x, you.y - 60)
		var l := Label.new()
		l.text = "🎲"
		l.add_theme_font_size_override("font_size", 110)
		l.size = Vector2(170, 170)
		l.pivot_offset = l.size / 2.0
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.position = Vector2(x, you.y - 600) - l.size / 2.0
		v.add_child(l)
		v.emit(land, 1.6, 0.0, Callable())
		var tw := l.create_tween()
		tw.tween_interval(i * 0.12)
		tw.tween_property(l, "position:y", land.y - l.size.y / 2.0, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(l, "rotation", TAU * (2.0 + i), 0.5).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.6)
		tw.tween_property(l, "modulate:a", 0.0, 0.4)
	var t := 0.45
	var cols := [Color(1, 0.3, 0.3), Color(1, 0.85, 0.2), Color(0.3, 0.8, 1), Color(0.5, 1, 0.4), Color(1, 0.5, 1)]
	for i in n(50):  # (confetti)
		var c := v.part(you + Vector2(randf_range(-60, 60), -60), Vector2(randf_range(-420, 420), -randf_range(250, 650)), cols[i % cols.size()], randf_range(1.0, 1.6), randf_range(5, 8), Vfx.SHARD, t)
		c.add = false
		c.grav = Vector2(0, 700)
		c.drag = 1.5
		c.spin = randf_range(-14, 14)
		c.wobble = 40.0
		c.size1 = c.size0
	v.glow(you, 220.0, Color(1, 0.9, 0.6, 0.4), 0.5, t)
	v.shake(4.0, t)
	return t + 0.2


## ENDLESS WELL: a well of water opens under you and swirls down; water spirals into it; ripples stay.
func p_well(from: Vector2, you: Vector2) -> float:
	var blue := Color(0.35, 0.7, 1.0)
	SpellFx._stream(v, from, you, Vector2(60, 15), blue, n(6), 0.0, 0.3)
	var hole := v.sprite("circle_05", you, Vector2.ZERO, Color(0.02, 0.06, 0.15, 0.9), 1.6, 150, false, 0.2)  # (the dark mouth of the well)
	hole.aspect = 0.32
	hole.size0 = 10.0
	hole.spin = 0.0
	hole.hold = 0.6
	for wk in 3:
		var sw := v.sprite(["twirl_01", "twirl_02", "twirl_03"], you, Vector2.ZERO, Color(blue, 0.85 - wk * 0.2), 1.5, 250 - wk * 50, true, 0.2 + wk * 0.05)
		sw.aspect = 0.32
		sw.spin = 6.0 + wk * 2.0
		sw.size0 = 40.0
		sw.hold = 0.5
	for i in n(16):  # (water spiralling down into it)
		var a0 := randf() * TAU
		var r0 := randf_range(200, 320)
		v.emit(you, 0.8, 0.3 + randf() * 0.3, func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
			var tt := it.t()
			var r := lerpf(r0, 8.0, tt * tt)
			var ang := a0 + tt * 9.0
			var dr := vv.part(you + Vector2(cos(ang) * r, sin(ang) * r * 0.32), Vector2.ZERO, Color(0.6, 0.85, 1.0), 0.12, 6.0, Vfx.DROP)
			dr.add = false
			dr.size1 = dr.size0)
	for w in 3:
		var rp := v.sprite("circle_02", you, Vector2.ZERO, Color(blue, 0.6 - w * 0.15), 1.2, 300 + w * 80, true, 0.9 + w * 0.25)
		rp.aspect = 0.3
		rp.size0 = 30.0
		rp.spin = 0.0
	return 0.9


## FLAGELLUM OF THE FIRST APOSTLE: a spiked metal chain lashes round you, twice; each lash cracks, and blood spills.
func p_whip(from: Vector2, you: Vector2) -> float:
	var steel := Color(0.72, 0.74, 0.8)
	SpellFx._stream(v, from, you, Vector2(60, 15), steel, n(5), 0.0, 0.3)
	for lash in 2:
		var dl := 0.3 + lash * 0.5
		var sgn := 1.0 if lash == 0 else -1.0
		v.emit(you, 0.34, dl, func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
			var tt := it.t()
			var ang := -PI / 2.0 + sgn * (tt * TAU * 0.95)
			for s in 7:  # (the chain's last stretch: links, one after another, behind its tip)
				var a := ang - sgn * s * 0.12
				var r := 210.0 - s * 4.0
				var p := you + Vector2(cos(a) * r, sin(a) * r * 0.42 - 40.0)
				var lk := vv.sprite("circle_02", p, Vector2.ZERO, steel.darkened(0.1 * (s % 2)), 0.16, 24.0, false)
				lk.grow = 0.0
				lk.size1 = lk.size0
				lk.spin = 0.0
				lk.aspect = 0.55 if s % 2 == 0 else 1.0  # (links, alternately edge-on and face-on)
				lk.rot = a + sgn * PI / 2.0
				var shine := vv.part(p + Vector2(-3, -3), Vector2.ZERO, Color(1, 1, 1, 0.7), 0.1, 4.0)
				shine.size1 = 2.0
				if s % 2 == 1:  # (a spike on every other link)
					var sp := vv.part(p, Vector2.ZERO, steel.lightened(0.2), 0.16, 26.0, Vfx.THORN)
					sp.add = false
					sp.rot = a + sgn * PI
					sp.size1 = sp.size0)
		var end_a := -PI / 2.0 + sgn * TAU * 0.95
		var end := you + Vector2(cos(end_a) * 210.0, sin(end_a) * 88.0 - 40.0)
		var hit := dl + 0.34
		v.glow(end, 130.0, Color(1, 1, 1, 0.8), 0.12, hit)  # (the crack)
		v.burst(end, 12, Color(1, 0.95, 0.85), Vector2(250, 600), Vector2(0.12, 0.25), Vector2(3, 6), Vfx.SPARK, hit)
		for i in n(18):  # (blood spills)
			var dr := v.part(end + SpellFx._jit(10), Vector2(randf_range(-260, 260), -randf_range(60, 320)), Color(0.75, 0.03, 0.08), randf_range(0.6, 1.0), randf_range(4, 8), Vfx.DROP, hit)
			dr.add = false
			dr.grav = Vector2(0, 1100)
			dr.size1 = dr.size0
		var sp2 := v.sprite(["dirt_01", "dirt_03"], end, Vector2.ZERO, Color(0.7, 0.04, 0.08, 0.85), 0.5, 60, false, hit)
		sp2.size0 = 20.0
		v.shake(7.0, hit)
	return 1.15


## ADAM'S RESOLVE: a fist of stone rises out of the floor in front of you and clenches.
func p_stonefist(_from: Vector2, you: Vector2) -> float:
	var stone := Color(0.8, 0.74, 0.66)
	var at := you + Vector2(0, 70)
	var fist := v.part(at, Vector2(0, -700), stone, 1.5, 108.0)
	fist.tex = _fist_tex()
	fist.rot = -PI / 2.0  # (knuckles up)
	fist.add = false
	fist.drag = 4.2  # (it rises fast and slows to a stop)
	fist.size1 = fist.size0
	fist.hold = 0.8
	var shade := v.part(at, Vector2(0, -700), Color(0.2, 0.16, 0.13, 0.75), 1.5, 116.0)  # (its dark edge)
	shade.tex = _fist_tex()
	shade.rot = -PI / 2.0
	shade.add = false
	shade.drag = 4.2
	shade.size1 = shade.size0
	shade.hold = 0.8
	for i in n(16):  # (the floor breaks as it comes up)
		var d := v.part(you + Vector2(randf_range(-60, 60), 20), Vector2(randf_range(-300, 300), -randf_range(150, 450)), Color(0.5, 0.45, 0.4), randf_range(0.5, 0.9), randf_range(6, 11), Vfx.SHARD)
		d.add = false
		d.grav = Vector2(0, 1000)
		d.spin = randf_range(-10, 10)
	for i in n(6):
		var sm := v.sprite(SMOKES, you + SpellFx._jit(40), Vector2(randf_range(-80, 80), -randf_range(20, 60)), Color(0.6, 0.55, 0.5, 0.6), 0.9, randf_range(60, 90), false)
		sm.size0 = 20.0
	var t := 0.55
	v.glow(you + Vector2(0, -100), 260.0, Color(1, 0.85, 0.6, 0.6), 0.3, t)  # (it clenches: a flash and a jolt)
	v.ring(you + Vector2(0, -100), 20.0, 220.0, Color(1, 0.9, 0.7), 0.35, 8.0, t)
	v.shake(9.0, t)
	v.hitstop(0.04)
	return t


## HOT BLOOD: as Adam's Resolve, the ritual and its pillar of light, but a drop of blood rises in it and swells.
static var _drop_tex: Texture2D

func p_hotblood(from: Vector2, you: Vector2) -> float:
	if _drop_tex == null:
		_drop_tex = load("res://assets/Global/Fx/blood_drop.png")
	var t := radiate(from, you)
	var at := you + Vector2(0, -70)
	var dr := v.part(at, Vector2(0, -420), Color(1, 1, 1, 0.97), 1.3, 54.0, Vfx.GLOW, t)
	dr.tex = _drop_tex
	dr.add = false
	dr.drag = 3.2
	dr.size1 = dr.size0
	dr.hold = 0.6
	var hl := v.part(at, Vector2(0, -420), Color(1, 0.25, 0.25, 0.5), 1.3, 70.0, Vfx.GLOW, t)
	hl.drag = 3.2
	hl.size1 = hl.size0
	var beat := t + 0.55
	var top := at + Vector2(0, -125)
	for bk_i in 2:  # (it beats: lub-dub)
		v.ring(top, 10.0, 160.0 + bk_i * 40.0, Color(1, 0.25, 0.25), 0.3, 8.0, beat + bk_i * 0.16)
		v.glow(top, 150.0, Color(1, 0.2, 0.2, 0.55), 0.2, beat + bk_i * 0.16)
	for i in n(14):
		var d := v.part(top + SpellFx._jit(20), Vector2(randf_range(-200, 200), -randf_range(40, 200)), Color(0.75, 0.04, 0.08), randf_range(0.5, 0.8), randf_range(4, 7), Vfx.DROP, beat)
		d.add = false
		d.grav = Vector2(0, 900)
	v.shake(6.0, beat)
	return beat
