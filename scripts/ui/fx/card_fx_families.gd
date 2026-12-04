class_name CardFxFamilies
extends CardFxPrimitives
## Generic motif-driven spell effect families (bolt, slash, shuriken, fall, smite, rise, beam, storm, implode, drain, sweep, hex, aura, shower, radiate, weave, accent).


# ------------------------------------------------------------- the families

## A shaky bolt of the kit flying at each enemy, its body churning, trailing streaks (fire: soot), and it bursts.
func bolt(from: Vector2, foes: Array) -> float:
	var t0 := wind_up(from)
	var dur := (0.7 if line else 0.78) * slow()  # (slow enough to follow: out fast, slow at the bend, fast in)
	for f in foes:
		var at: Vector2 = f.at
		var feet: Vector2 = f.feet
		var bend := swing(from, at)
		var dir := (at - ((from + at) / 2.0 + bend)).normalized()  # (the way it is going when it lands)
		var mv := v.move(from, at, dur, 0.0, lit(), 0.0, t0,
			func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
				var hp := it.pos + it.dir.orthogonal() * sin(it.age * 55.0) * 6.0
				kbody(hp + SpellFx._jit(10), -it.dir * 40.0, randf_range(60, 90) * k, randf_range(0.16, 0.26))
				var core := vv.sprite("light_03", hp, Vector2.ZERO, Color(1, 1, 1, 0.9), 0.07, 34)
				core.grow = 0.0
				if kit.get("fire", false) and randf() < 0.5:
					soot(hp - it.dir * 24.0, -it.dir * 50.0 + Vector2(0, -20), randf_range(35, 55), randf_range(0.7, 1.1), 0.0, false, 0.5)
				if randf() < 0.5:
					kstreak(hp, -it.dir * randf_range(150, 320) + SpellFx._jit(90)),
			func(_vv: Vfx, p: Vector2) -> void: burst(p, feet, dir))
		mv.bend = bend
		mv.swoop = true
	return t0 + dur


## PAPER CUT (the user, 2026-11-28): a throwing star of green light, spinning fast, flies the fireball's arc (out fast,
## slow at the bend, fast in), leaving a trail of fading green light, and slices into the enemy: a cut of green flash.
const CUT_GREEN := Color(0.45, 1.0, 0.55)

func shuriken(from: Vector2, foes: Array) -> float:
	kit = kit.duplicate()  # (all green: its wind-up, its light on the floor)
	kit.light = CUT_GREEN
	kit.tint = CUT_GREEN
	var t0 := wind_up(from) * 0.7
	var dur := 0.78 * slow()
	for f in foes:
		var at: Vector2 = f.at
		var feet: Vector2 = f.feet
		var bend := swing(from, at)
		var dir := (at - ((from + at) / 2.0 + bend)).normalized()
		var mv := v.move(from, at, dur, 0.0, CUT_GREEN, 0.0, t0,
			func(vv: Vfx, it: Vfx.Item, _d: float) -> void: _light_star(vv, it.pos, it.age * 10.0, 1.5),
			func(vv: Vfx, p: Vector2) -> void: _green_cut(vv, p, feet, dir))
		mv.bend = bend
		mv.swoop = true
	return t0 + dur


## The star of green light at `at`, turned `ang`: a four-pointed star with a white-hot middle, a soft green glow, and
## the fading stars it leaves behind (its trail), with a few motes of green dust.
func _light_star(vv: Vfx, at: Vector2, ang: float, sc: float) -> void:
	var s := vv.sprite("star_04", at, Vector2.ZERO, Color(CUT_GREEN, 0.95), 0.16, 30.0 * sc)
	s.rot = ang
	s.spin = 0.0
	s.grow = 0.0
	s.size0 = 30.0 * sc
	s.size1 = 12.0 * sc  # (each copy shrinks and fades as it is left behind: the trail)
	var s2 := vv.sprite("star_04", at, Vector2.ZERO, Color(0.85, 1.0, 0.85, 1.0), 0.04, 30.0 * sc)  # (its sharp white-green body: a clear star, not a ball)
	s2.rot = ang
	s2.spin = 0.0
	s2.grow = 0.0
	s2.size1 = s2.size0
	var g := vv.part(at, Vector2.ZERO, Color(CUT_GREEN, 0.22), 0.1, 16.0 * sc)
	g.size1 = 6.0
	if randf() < 0.4:
		var d := vv.part(at + SpellFx._jit(6), SpellFx._jit(40), Color(0.7, 1.0, 0.7), randf_range(0.3, 0.5), randf_range(2.0, 3.5), Vfx.DOT)
		d.drag = 2.0


## Its impact: a cut of green flash across the enemy (a wide green slash with a white edge), a flash of green light,
## sparks of green flying along the cut, a little green on the floor, a short freeze and a shake.
func _green_cut(vv: Vfx, p: Vector2, feet: Vector2, dir: Vector2) -> void:
	var ang := dir.angle() + PI / 2.0 + randf_range(-0.3, 0.3)
	var cut := vv.sprite(["slash_02", "slash_03"], p, Vector2.ZERO, Color(CUT_GREEN, 1.0), 0.3, 320, true)
	cut.rot = ang
	cut.spin = 0.0
	cut.size0 = 220.0
	cut.hold = 0.35
	var cut2 := vv.sprite("slash_01", p, Vector2.ZERO, Color(0.75, 1.0, 0.75, 0.9), 0.2, 260, true)  # (a brighter inner cut)
	cut2.rot = ang
	cut2.spin = 0.0
	cut2.grow = 0.0
	cut2.size1 = cut2.size0
	var edge := vv.sprite("trace_06", p, Vector2.ZERO, Color(0.92, 1.0, 0.92, 1.0), 0.18, 300, true)  # (the white edge of the cut, a long thin line across it)
	edge.rot = ang + PI / 2.0
	edge.spin = 0.0
	edge.aspect = 1.0
	edge.grow = 0.0
	edge.size1 = edge.size0
	var fl := vv.sprite("star_06", p, Vector2.ZERO, Color(CUT_GREEN.lerp(Color.WHITE, 0.3), 0.85), 0.08, 60)  # (a small pop: the cut is the show)
	fl.grow = 0.0
	fl.size1 = 20.0
	vv.glow(p, 170.0, Color(CUT_GREEN, 0.35), 0.3)
	vv.flash(Color(CUT_GREEN, 0.07), 0.2)
	for i in n(14):
		var sa := ang - PI / 2.0 + (PI if i % 2 == 0 else 0.0) + randf_range(-0.35, 0.35)
		var sp := vv.sprite(STREAKS, p, Vector2.from_angle(sa) * randf_range(350, 800), Color(CUT_GREEN, 0.95), randf_range(0.16, 0.3), randf_range(14, 24))
		sp.face_vel = true
		sp.drag = 4.0
		sp.grow = 0.0
		sp.size1 = sp.size0
	floor_hit(feet, 150)
	vv.hitstop(0.05)
	vv.shake(5.0)


## Real cuts: textured slashes across the enemy at uneven angles and beats, each throwing its stuff along the
## cut; Bite: two jaws snap shut.
func slashes(from: Vector2, foes: Array, count: int) -> float:
	var t0 := wind_up(from) * 0.6
	for f in foes:
		var at: Vector2 = f.at
		var feet: Vector2 = f.feet
		if m == "jaws":
			var top := v.sprite("slash_04", at + Vector2(0, -150), Vector2(0, 900), Color(1, 0.92, 0.9), 0.2, 230, true, t0)
			top.rot = 0.0
			top.spin = 0.0
			top.drag = 6.0
			var bot := v.sprite("slash_01", at + Vector2(0, 150), Vector2(0, -900), Color(1, 0.92, 0.9), 0.2, 230, true, t0)
			bot.rot = 0.0
			bot.spin = 0.0
			bot.drag = 6.0
			v.emit(at, 0.01, t0 + 0.14, Callable(), func(_vv: Vfx, p: Vector2) -> void: burst(p, feet, Vector2.UP))
			continue
		var beat := 0.0
		for i in mini(count, 6):
			var ang := randf_range(-0.6, 0.6) + (PI / 2.0 if i % 2 == 1 else 0.0) + randf_range(-0.3, 0.3)
			beat += randf_range(0.05, 0.1) * slow()
			var dl := t0 + beat
			var cut := v.sprite(["slash_01", "slash_02", "slash_03"], at + SpellFx._jit(25), Vector2.ZERO, Color(lit(), 0.95), 0.22, randf_range(230, 300) * k, true, dl)
			cut.rot = ang
			cut.spin = randf_range(-3, 3)
			cut.size0 = cut.size1 * 0.7
			cut.grow = 0.3
			if m == "wind" or m == "paper":
				var sc := v.sprite("scratch_01", at + SpellFx._jit(20), Vector2.ZERO, Color(lit(), 0.8), 0.25, 200, true, dl)
				sc.rot = ang
				sc.spin = 0.0
			v.emit(at, 0.01, dl, Callable(), func(_vv: Vfx, p: Vector2) -> void:
				for j in n(6):
					kdebris(p + SpellFx._jit(30), Vector2.from_angle(ang + randf_range(-0.4, 0.4)) * randf_range(220, 520))
				kstreak(p, Vector2.from_angle(ang) * 700.0)
				v.hitstop(0.025)
				v.shake(3.0 + 1.5 * k))
		v.emit(at, 0.01, t0 + beat + 0.05, Callable(), func(_vv: Vfx, p: Vector2) -> void: burst(p, feet, Vector2.from_angle(randf() * TAU), 0.75))
	return t0 + 0.1


## The kit rains down on the enemy from the sky, each piece landing with a splash on the floor, then a burst.
func fall(from: Vector2, foes: Array) -> float:
	var t0 := wind_up(from)
	var drop := 0.34 * slow()
	var last := 0.0
	for f in foes:
		var at: Vector2 = f.at
		var feet: Vector2 = f.feet
		var dl := t0
		for i in n(7):
			dl += randf_range(0.03, 0.08)
			var start: Vector2 = at + Vector2(randf_range(-180, 80), -620)
			var tgt: Vector2 = at + Vector2(randf_range(-70, 70), randf_range(-40, 60))
			var mv := v.move(start, tgt, drop, 0.0, lit(), 0.0, dl,
				func(_vv: Vfx, it: Vfx.Item, _d: float) -> void:
					kbody(it.pos, Vector2(0, -60), randf_range(36, 52), 0.14)
					if randf() < 0.4:
						kstreak(it.pos, Vector2(0, -300)),
				func(vv: Vfx, p: Vector2) -> void:
					var rp := vv.sprite("circle_03", Vector2(p.x, feet.y), Vector2.ZERO, Color(lit(), 0.6), 0.3, 120, true)
					rp.aspect = 0.25
					rp.spin = 0.0
					for j in 4:
						kdebris(p, Vector2(randf_range(-260, 260), randf_range(-340, -80)))
					vv.shake(2.5))
			mv.accel = true
		last = maxf(last, dl + drop)
		v.emit(at, 0.01, dl + drop + 0.05, Callable(), func(_vv: Vfx, p: Vector2) -> void: burst(p, feet, Vector2.DOWN))
	return last + 0.05


## A shaft of light from the sky onto the enemy (Chosen One, Sun Burn).
func smite(from: Vector2, foes: Array) -> float:
	var t0 := wind_up(from) + (0.0 if quick else 0.12)
	for f in foes:
		var at: Vector2 = f.at
		var feet: Vector2 = f.feet
		var top := Vector2(at.x + 30, at.y - 330)
		var sh := v.sprite("trace_07", top, Vector2.ZERO, Color(lit(), 0.85), 0.6, 520 * k, true, t0 - 0.1)
		sh.rot = 0.0
		sh.spin = 0.0
		sh.aspect = 1.6
		sh.size0 = 120.0
		sh.hold = 0.3
		var core := v.sprite("trace_06", top, Vector2.ZERO, Color(1, 1, 1, 0.95), 0.35, 420 * k, true, t0)
		core.rot = 0.0
		core.spin = 0.0
		core.aspect = 1.8
		bk().sprite("light_01", at + Vector2(0, -120), Vector2.ZERO, Color(lit(), 0.5), 0.9, 500, true, t0 - 0.1).spin = 0.1
		v.emit(at, 0.01, t0, Callable(), func(_vv: Vfx, p: Vector2) -> void: burst(p, feet, Vector2.DOWN))
	return t0 + 0.05


## It bursts out of the floor under the enemy (Geyser): jets thrown up, again and again, then the blow.
func rise(from: Vector2, foes: Array) -> float:
	var t0 := wind_up(from) + 0.1
	for f in foes:
		var at: Vector2 = f.at
		var feet: Vector2 = f.feet
		var rp := v.sprite("circle_03", feet, Vector2.ZERO, Color(lit(), 0.7), 0.4, 260, true, t0 - 0.12)
		rp.aspect = 0.25
		rp.spin = 0.0
		for j in 5:
			var js := randf_range(120, 160) * k
			var jet := v.sprite(["muzzle_01", "muzzle_02", "muzzle_04", "muzzle_05"], feet + Vector2(randf_range(-50, 50), -js * 1.4 * 0.75), Vector2(0, -60), Color(kit.tint, 0.95), 0.35, js, true, t0 + j * 0.07)
			jet.rot = randf_range(-0.12, 0.12)
			jet.spin = 0.0
			jet.aspect = 1.4  # (its base on the floor: the texture's jet starts low in the picture)
		for j in n(16):
			kdebris(feet + Vector2(randf_range(-40, 40), -10), Vector2(randf_range(-160, 160), -randf_range(600, 1000)), t0 + randf() * 0.3)
		v.emit(at, 0.01, t0 + 0.08, Callable(), func(_vv: Vfx, p: Vector2) -> void: burst(p, feet, Vector2.UP))
	return t0 + 0.1


## A searing beam straight to the enemy (Laser Beam): a white core in a glowing sheath, sparks peeling off it.
func beam(from: Vector2, foes: Array) -> float:
	var t0 := wind_up(from) + (0.0 if quick else 0.1)
	for f in foes:
		var at: Vector2 = f.at
		var feet: Vector2 = f.feet
		v.beam(from, at, Color(lit(), 0.6), 0.5, 50.0 * k, 0.0, t0)
		v.beam(from, at, Color(1, 1, 1, 0.95), 0.4, 14.0 * k, 3.0, t0)
		for j in 6:
			kbody(from.lerp(at, (j + 0.5) / 6.0), Vector2.ZERO, 90, 0.4, t0 + j * 0.015)
		v.emit(from, 0.35, t0, func(_vv: Vfx, _it: Vfx.Item, _d: float) -> void:
			kstreak(from.lerp(at, randf()), (at - from).orthogonal().normalized() * randf_range(-300, 300)))
		v.emit(at, 0.01, t0 + 0.03, Callable(), func(_vv: Vfx, p: Vector2) -> void: burst(p, feet, (p - from).normalized()))
	return t0 + 0.05


## A vortex round the enemy: twirls spin and tighten, its stuff whirls in, then slams.
func storm(from: Vector2, foes: Array) -> float:
	var t0 := wind_up(from)
	var turn := 0.5 * slow()
	for f in foes:
		var at: Vector2 = f.at
		var feet: Vector2 = f.feet
		for j in 2:
			var tw := v.sprite(["twirl_01", "twirl_02", "twirl_03"], at, Vector2.ZERO, Color(lit(), 0.85), turn + 0.1, 380 - j * 90, true, t0 + j * 0.06)
			tw.size0 = 420.0 - j * 90.0
			tw.size1 = 120.0
			tw.grow = 0.0
			tw.aspect = 0.6
			tw.spin = 9.0 if j == 0 else -7.0
		for i in n(14):
			var a0 := i * TAU / 14.0 + randf_range(-0.2, 0.2)
			var r0 := randf_range(160, 230)
			v.emit(at, turn, t0 + randf() * 0.06, func(_vv: Vfx, it: Vfx.Item, _d: float) -> void:
				var tt := it.t()
				var r := lerpf(r0, 30.0, tt * tt)
				var ang := a0 + tt * 7.0
				kbody(at + Vector2(cos(ang) * r, sin(ang) * r * 0.6), Vector2.ZERO, 40.0 * (1.0 - tt * 0.4), 0.1))
		v.emit(at, 0.01, t0 + turn, Callable(), func(_vv: Vfx, p: Vector2) -> void: burst(p, feet, Vector2.DOWN))
	return t0 + turn


## Everything is pulled into the enemy (a darkness gathers, a ring closes), then bursts.
func implode(from: Vector2, foes: Array) -> float:
	var t0 := wind_up(from)
	var pull := 0.4 * slow()
	for f in foes:
		var at: Vector2 = f.at
		var feet: Vector2 = f.feet
		for i in n(20):
			var ang := randf() * TAU
			var r := randf_range(180, 330)
			kbody(at + Vector2.from_angle(ang) * r, -Vector2.from_angle(ang) * r / pull, randf_range(40, 60), pull, t0 + randf() * 0.05)
		var ring := v.sprite("circle_02", at, Vector2.ZERO, Color(lit(), 0.8), pull, 60, true, t0)
		ring.size0 = 520.0
		ring.size1 = 40.0
		ring.grow = 0.0
		ring.spin = 0.0
		var dark := v.sprite("smoke_09", at, Vector2.ZERO, Color(0.05, 0.02, 0.08, 0.6), pull + 0.1, 120, false, t0)
		dark.size0 = 360.0
		dark.grow = 0.0
		dark.spin = 3.0
		v.emit(at, 0.01, t0 + pull, Callable(), func(_vv: Vfx, p: Vector2) -> void: burst(p, feet, Vector2.UP))
	return t0 + pull


## Its stuff is drawn out of the enemy and flows to you (Borrowed Warmth).
func drain(from: Vector2, foes: Array, you: Vector2) -> float:
	var t0 := wind_up(from)
	for f in foes:
		var at: Vector2 = f.at
		bk().sprite("light_02", at, Vector2.ZERO, Color(lit(), 0.5), 0.7, 360, true, t0)
		for i in n(12):
			var mv := v.move(at + SpellFx._jit(50), you + SpellFx._jit(60), randf_range(0.45, 0.6), randf_range(-80, 180), lit(), 0.0, t0 + i * randf_range(0.03, 0.05),
				func(_vv: Vfx, it: Vfx.Item, _d: float) -> void: kbody(it.pos, Vector2.ZERO, 40, 0.18))
			mv.accel = true
	v.sprite("light_01", you, Vector2.ZERO, Color(lit(), 0.5), 0.7, 380, true, t0 + 0.5)
	v.shake(3.0, t0)
	return t0


## A wall of the kit sweeps across every enemy in turn, each answering with a burst.
func sweep(from: Vector2, foes: Array) -> float:
	var t0 := wind_up(from)
	var sorted := foes.duplicate()
	sorted.sort_custom(func(a, b): return Vector2(a.at).x < Vector2(b.at).x)
	var x0 := from.x
	if not sorted.is_empty():
		x0 = minf(from.x, Vector2(sorted[0].at).x - 300.0)
	for i in sorted.size():
		var at: Vector2 = sorted[i].at
		var feet: Vector2 = sorted[i].feet
		var dl := t0 + 0.08 * i * slow()
		v.emit(at, 0.3, dl, func(_vv: Vfx, it: Vfx.Item, _d: float) -> void:
			var x := lerpf(x0, at.x + 140.0, it.t())
			kbody(Vector2(x, at.y + randf_range(-170, 110)), Vector2(randf_range(300, 600), randf_range(-60, 60)), randf_range(70, 120), 0.4))
		v.emit(at, 0.01, dl + 0.26, Callable(), func(_vv: Vfx, p: Vector2) -> void: burst(p, feet, Vector2.RIGHT, 0.7))
	if big:
		v.flash(Color(lit(), 0.12), 0.35, t0 + 0.2)
	return t0 + 0.26 + 0.08 * maxi(0, sorted.size() - 1)


## A curse sinks onto the enemy: motes of the kit spiral down on it, a sigil lies on the floor under it and a mark
## presses in; no big blow. Moth to Flame: moths circle it and settle.
func hex(from: Vector2, foes: Array) -> float:
	var fly := 0.5 * slow()
	for f in foes:
		var at: Vector2 = f.at
		var feet: Vector2 = f.feet
		for i in n(10):
			var a0 := randf() * TAU
			v.move(from + SpellFx._jit(30), at + Vector2.from_angle(a0) * 80.0, fly * randf_range(0.8, 1.0), randf_range(-40, 200), lit(), 0.0, i * randf_range(0.02, 0.04),
				func(_vv: Vfx, it: Vfx.Item, _d: float) -> void:
					if randf() < 0.6:
						kbody(it.pos, Vector2.ZERO, 34, 0.2))
		if m == "moth":
			for i in 7:
				var a0 := i * TAU / 7.0 + randf_range(-0.3, 0.3)
				var sp := randf_range(4.0, 6.0)
				v.emit(at, 1.0, fly, func(_vv: Vfx, it: Vfx.Item, _d: float) -> void:
					var ang := a0 + it.age * sp
					var r := lerpf(160.0, 60.0, it.t())
					var w := v.part(at + Vector2(cos(ang) * r, sin(ang) * r * 0.5 - 40), Vector2.ZERO, col(), 0.08, 12.0, Vfx.FLAKE)
					w.aspect = 0.5 + 0.5 * absf(sin(it.age * 30.0 + a0))
					w.size1 = 12.0)
			bk().sprite("light_01", at, Vector2.ZERO, Color(1.0, 0.6, 0.2, 0.5), 1.1, 360, true, fly)
		var sig := v.sprite(["magic_01", "magic_02"], feet, Vector2.ZERO, Color(lit(), 0.8), 1.0, 260, true, fly - 0.1)
		sig.aspect = 0.3
		sig.size0 = 30.0
		sig.spin = 1.2
		sig.hold = 0.4
		var mark := v.sprite(["magic_03", "magic_04"], at, Vector2.ZERO, Color(lit(), 0.9), 0.5, 200, true, fly - 0.05)
		mark.size0 = 360.0
		mark.grow = 0.0
		mark.size1 = 160.0
		mark.spin = 0.5
		bk().sprite("light_02", at, Vector2.ZERO, Color(lit(), 0.45), 0.7, 360, true, fly)
		kafter(at, Vector2.ZERO, 10, fly)
		v.shake(2.5, fly)
	return fly


## Calm: blobs of the kit arc gently from the card to you; a swirl turns on the floor round you, soft ripples
## spread, and the kit's aftermath rises round you at its own pace. No shake.
func aura(from: Vector2, you: Vector2) -> float:
	var t := 0.0
	for i in n(7):
		var dl := i * randf_range(0.03, 0.06)
		var dur := randf_range(0.42, 0.58)
		v.move(from + SpellFx._jit(30), you + Vector2(randf_range(-140, 140), randf_range(-20, 10)), dur, randf_range(60, 200), lit(), 0.0, dl,
			func(_vv: Vfx, it: Vfx.Item, _d: float) -> void: kbody(it.pos, Vector2.ZERO, 30, 0.18))
		t = maxf(t, dl + dur)
	t *= 0.8
	var ring := v.sprite("circle_02", you, Vector2.ZERO, Color(lit(), 0.8), 1.2, 500 * k, true, t)
	ring.aspect = 0.3
	ring.size0 = 60.0
	ring.spin = 0.0
	ring.hold = 0.2
	var ring2 := v.sprite("circle_04", you, Vector2.ZERO, Color(lit(), 0.55), 1.4, 400 * k, true, t + 0.28)
	ring2.aspect = 0.3
	ring2.size0 = 30.0
	ring2.spin = 0.0
	var sw := v.sprite(["twirl_02", "twirl_03"], you + Vector2(0, -10), Vector2.ZERO, Color(lit(), 0.7), 1.3, 450 * k, true, t)
	sw.aspect = 0.4
	sw.spin = 2.0
	sw.hold = 0.3
	v.sprite("light_02", you + Vector2(0, -30), Vector2.ZERO, Color(lit(), 0.35), 1.4, 500, true, t).spin = 0.3
	if m == "shield" or m == "water":
		var dome := v.sprite("circle_02", you + Vector2(0, -60), Vector2.ZERO, Color(lit(), 0.5), 0.9, 320, true, t + 0.1)
		dome.aspect = 0.7
		dome.spin = 0.0
	for i in n(12):
		kbody(you + Vector2(randf_range(-170, 170), randf_range(-10, 20)), Vector2(randf_range(-30, 30), -randf_range(60, 150)), randf_range(30, 50), randf_range(0.8, 1.2), t + randf() * 0.4)
	kafter(you, Vector2.ZERO, 14, t)
	return t


## A heal card: a ribbon of green light from the card into your HP bar; the heal itself (its event) brings the mist.
func heal_stream(from: Vector2, hp: Vector2) -> float:
	return SpellFx._stream(v, from, hp, Vector2(60, 15), Color(0.45, 1.0, 0.55), n(10), 0.0, 0.4)


## Calm: the kit falls softly round you from above (Rain), rippling on the floor.
func shower(from: Vector2, you: Vector2) -> float:
	var t := SpellFx._stream(v, from, you + Vector2(0, -320), Vector2(100, 20), lit(), n(6), 0.0, 0.35)
	v.emit(you, 0.9, t, func(vv: Vfx, _it: Vfx.Item, d: float) -> void:
		if randf() > 36.0 * d:
			return
		var x := randf_range(-240, 240)
		var mv := vv.move(you + Vector2(x, -360), you + Vector2(x + randf_range(-20, 20), randf_range(-10, 20)), randf_range(0.3, 0.45), 0.0, lit(), 0.0, 0.0,
			func(_v2: Vfx, it: Vfx.Item, _d: float) -> void: kbody(it.pos, Vector2(0, -40), 26, 0.12),
			func(v2: Vfx, p: Vector2) -> void:
				var rp := v2.sprite("circle_03", p, Vector2.ZERO, Color(lit(), 0.6), 0.35, 70, true)
				rp.aspect = 0.3
				rp.spin = 0.0)
		mv.accel = true)
	v.sprite("light_02", you, Vector2.ZERO, Color(lit(), 0.3), 1.2, 520, true, t).spin = 0.2
	var ring := v.sprite("circle_02", you, Vector2.ZERO, Color(lit(), 0.6), 1.0, 460, true, t + 0.4)
	ring.aspect = 0.3
	ring.spin = 0.0
	kafter(you, Vector2.ZERO, 10, t + 0.3)
	return t


## A Power: slow and grand. The stage dims a touch; two magic circles draw on the floor under you as motes spiral
## in; then a pillar of light rises, the kit's aftermath floats up and soft waves roll out. It lingers.
func radiate(from: Vector2, you: Vector2) -> float:
	var pc := lit()
	v.flash(Color(0.05, 0.0, 0.1, 0.22), 1.2, 0.0, false)
	SpellFx._stream(v, from, you, Vector2(80, 20), pc, n(6), 0.0, 0.4)
	var c1 := v.sprite("magic_02", you, Vector2.ZERO, Color(pc, 0.85), 1.9, 300)
	c1.aspect = 0.32
	c1.size0 = 20.0
	c1.spin = 0.5
	c1.hold = 0.55
	var c2 := v.sprite("magic_01", you, Vector2.ZERO, Color(pc.darkened(0.2), 0.8), 1.8, 190, true, 0.12)
	c2.aspect = 0.32
	c2.size0 = 10.0
	c2.spin = -0.9
	c2.hold = 0.55
	for i in 16:
		var a0 := randf() * TAU
		var r0 := randf_range(260, 420)
		v.emit(you, 0.45, randf() * 0.25, func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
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
	v.sprite("light_01", you + Vector2(0, -60), Vector2.ZERO, Color(pc, 0.45), 1.4, 460, true, t).spin = 0.2
	var gl := v.sprite("star_08", you + Vector2(0, -40), Vector2.ZERO, Color(1, 1, 1, 0.95), 0.35, 200, true, t)
	gl.size0 = 40.0
	gl.spin = 0.6
	for w in (1 if quick else 2):
		var wv := v.sprite("circle_01", you, Vector2.ZERO, Color(pc, 0.5 - w * 0.15), 1.5, 520 - w * 120, true, t + w * 0.35)
		wv.aspect = 0.3
		wv.size0 = 80.0
		wv.spin = 0.0
	for i in n(10):
		kbody(you + Vector2(randf_range(-160, 160), randf_range(-10, 20)), Vector2(randf_range(-20, 20), -randf_range(50, 120)), randf_range(30, 46), randf_range(1.0, 1.5), t + randf() * 0.5)
	kafter(you, Vector2.ZERO, 14, t)
	if m == "lightning":
		for i in 3:
			var zap := v.sprite(["spark_05", "spark_06"], you + Vector2(randf_range(-160, 160), -200), Vector2.ZERO, Color(pc, 0.95), 0.18, 300, true, t + 0.15 + i * 0.25)
			zap.rot = 0.0
			zap.spin = 0.0
			zap.aspect = 1.4
	v.shake(3.0, t)
	return t


## A chant trick: a twirl and a circle turn round the card, its stuff flows along the chant, a ripple there.
func weave(from: Vector2, chant: Vector2) -> float:
	var turn := 0.45 * slow()
	var tw := v.sprite(["twirl_01", "twirl_02"], from, Vector2.ZERO, Color(lit(), 0.85), turn + 0.2, 220, true)
	tw.spin = 7.0
	var mg := v.sprite("magic_02" if m == "gear" else "magic_01", from, Vector2.ZERO, Color(lit(), 0.8), turn + 0.3, 200, true)
	mg.spin = 4.0 if m == "gear" else 1.5
	mg.size0 = 40.0
	for i in n(12):
		var a0 := i * TAU / 12.0
		v.emit(from, turn, 0.0, func(_vv: Vfx, it: Vfx.Item, _d: float) -> void:
			var ang := a0 + it.age * 8.0
			kbody(from + Vector2(cos(ang) * 120.0, sin(ang) * 80.0), Vector2.ZERO, 26, 0.12))
	var t := turn * 0.7
	for i in n(12):
		var dl := t + i * randf_range(0.015, 0.03)
		v.move(from + SpellFx._jit(20), chant + Vector2(randf_range(-260, 260), randf_range(-15, 15)), 0.32, randf_range(40, 160), lit(), 0.0, dl,
			func(_vv: Vfx, it: Vfx.Item, _d: float) -> void: kbody(it.pos, Vector2.ZERO, 28, 0.16))
	t += 0.32
	var rp := v.sprite("circle_02", chant, Vector2.ZERO, Color(lit(), 0.7), 0.6, 600, true, t)
	rp.aspect = 0.18
	rp.size0 = 80.0
	rp.spin = 0.0
	v.sprite("light_02", chant, Vector2.ZERO, Color(lit(), 0.35), 0.7, 420, true, t).aspect = 0.4
	kafter(chant, Vector2.ZERO, 8, t)
	return t


## More marbles next turn: a gust round the card (the marble's own flight follows).
func accent(from: Vector2) -> float:
	var tw := v.sprite(["twirl_01", "twirl_03"], from, Vector2.ZERO, Color(lit(), 0.85), 0.5, 260, true)
	tw.spin = 8.0
	for i in n(10):
		kstreak(from + SpellFx._jit(40), Vector2.from_angle(randf_range(-0.5, 0.5) - PI / 2.0) * randf_range(300, 600))
		kbody(from + SpellFx._jit(50), Vector2.from_angle(randf_range(-0.6, 0.6) - PI / 2.0) * randf_range(150, 350), 34, 0.45)
	return 0.0
