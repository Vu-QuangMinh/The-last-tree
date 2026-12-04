class_name CardFxSpecials
extends CardFxFamilies
## Bespoke named-card visual effects (extracted from card_fx.gd).


## WATER GUN (the user 2026-12-03): water gathers on the card, drawn in from all round into a ball that swells and wobbles; then
## the ball is shot like a cannonball, high up and down onto the enemy, stretching as it flies and shedding drops, and
## bursts there in a splash (Vfx.splash: a crown of drops, a spray of every size, mist, drops splashing where they fall).
func water_cannon(from: Vector2, foes: Array) -> float:
	var wcol: Color = kit.tint
	var gather := 0.5 * slow()
	var ball_at := from + Vector2(0, -90)  # (the ball sits above the card, not over it)
	for i in n(28):  # (the water drawn in from all round)
		var ang := randf() * TAU
		var r := randf_range(120.0, 220.0)
		var dl := randf() * gather * 0.6
		var life := gather - dl + 0.02
		var d := v.part(ball_at + Vector2.from_angle(ang) * r, -Vector2.from_angle(ang) * r / life, wcol.lerp(Color.WHITE, randf() * 0.25), life, randf_range(3.0, 6.5), Vfx.DROP, dl)
		d.size1 = 2.0
		d.col1 = Color(wcol, 0.9)
	var ball := v.part(ball_at, Vector2.ZERO, wcol, gather, 4.0, Vfx.DROP)  # (the ball swelling on the card)
	ball.size1 = 50.0  # (the user 2026-12-04: 3x, then half of that)
	ball.col1 = wcol
	ball.wobble = 18.0
	v.glow(ball_at, 170.0, Color(lit(), 0.35), gather)
	var dur := 0.85 * slow()
	for f in foes:
		var at: Vector2 = f.at
		var feet: Vector2 = f.feet
		var dist := ball_at.distance_to(at)
		var bend := Vector2(0.0, -(dist * 0.75 + 420.0))  # (a high lob, like a cannonball, its top under the curtain)
		var land_dir := (at - ((ball_at + at) / 2.0 + bend)).normalized()
		var mv := v.move(ball_at, at, dur, 0.0, wcol, 0.0, gather,
			func(vv: Vfx, it: Vfx.Item, d: float) -> void:
				# (the ball: one frame of it. It wobbles like jelly as it flies, the user 2026-12-04: its size pulses, and the way it is
				# stretched swings to and fro and grows and shrinks, each on a beat of its own)
				var wob_sz := 50.0 * (1.0 + 0.12 * sin(it.age * 21.0))
				var wob_dir := it.dir.rotated(0.55 * sin(it.age * 14.0))
				var b := vv.part(it.pos, wob_dir * (180.0 + 160.0 * (0.5 + 0.5 * sin(it.age * 17.0 + 1.3))), wcol, d * 1.05, wob_sz, Vfx.DROP)  # (one frame only: never two balls at once)
				b.size1 = wob_sz
				b.phase = 0.5  # (the same shape every frame: only the wobble changes it)
				b.col1 = wcol
				if randf() < 0.6:  # (it sheds drops as it flies)
					var s := vv.part(it.pos + SpellFx._jit(30), -it.dir * randf_range(40, 140) + Vector2(randf_range(-50, 50), -randf_range(0, 60)), wcol, randf_range(0.35, 0.6), randf_range(2.5, 5.0), Vfx.DROP)
					s.grav = Vector2(0, 1100)
					s.size1 = 1.5
				if randf() < 0.3:
					vv.part(it.pos, Vector2.ZERO, Color(wcol.lightened(0.4), 0.35), 0.2, 6.0, Vfx.DOT),
			func(_vv: Vfx, p: Vector2) -> void: water_impact(p, feet, land_dir))
		mv.bend = bend
	return gather + dur


## The water ball lands (the user 2026-12-04: water, not light): no flash, no glow, no freeze. It smashes: two heavy
## halves thrown out sideways, a big splash (Vfx.splash), heavy chunks thrown up that fall and splash again where
## they land, water running down the enemy, a wave spreading on the floor, and a shake.
func water_impact(at: Vector2, feet: Vector2, dir: Vector2) -> void:
	var wcol: Color = kit.tint
	var deep := wcol.darkened(0.15)
	var land := func(vv: Vfx, p: Vector2) -> void:
		vv._splat(p, wcol, 1.0)
	for sgn in [-1.0, 1.0]:  # (the ball smashed flat: its two halves thrown out sideways)
		var h := v.part(at, Vector2(sgn * randf_range(420.0, 580.0), -randf_range(80.0, 180.0)), wcol, 0.5, 44.0, Vfx.DROP)
		h.grav = Vector2(0, 1500)
		h.drag = 1.0
		h.size1 = 12.0
		h.col1 = Color(wcol, 0.8)
		h.on_die = land
	v.splash(at, dir, wcol, 2.6)
	for i in 10:  # (heavy chunks thrown up and out)
		var c := v.part(at + SpellFx._jit(40), Vector2.from_angle(-PI / 2.0 + randf_range(-1.3, 1.3)) * randf_range(350.0, 780.0), deep,
			randf_range(0.6, 1.0), randf_range(11.0, 20.0), Vfx.DROP, randf() * 0.06)
		c.grav = Vector2(0, 1600)
		c.drag = 0.4
		c.size1 = c.size0 * 0.5
		c.col1 = Color(deep, 0.8)
		c.on_die = land
	for i in 12:  # (water running down it)
		var r := v.part(at + Vector2(randf_range(-80.0, 80.0), randf_range(-50.0, 40.0)), Vector2(randf_range(-15.0, 15.0), randf_range(40.0, 120.0)), wcol,
			randf_range(0.7, 1.2), randf_range(3.0, 6.0), Vfx.DROP, 0.15 + randf() * 0.5)
		r.grav = Vector2(0, 500)
		r.size1 = 1.5
	v.ring(feet, 10.0, 170.0, Color(wcol.lightened(0.25), 0.55), 0.7, 5.0, 0.12, 0.25)  # (the wave on the floor)
	v.ring(feet, 6.0, 110.0, Color(wcol.lightened(0.4), 0.45), 0.55, 3.0, 0.25, 0.25)
	v.shake(12.0)


## ALCOHOL (the user, 2026-11-28): two shows. First the Power (+1 Power): the fire radiating up round you, as Adam's
## Finger. Then the price (3 Burn on YOU): a fireball swoops from the card into your own HP bar and bursts there.
func alcohol(from: Vector2, you: Vector2) -> float:
	var t := radiate(from, you)
	var start := t + 0.35
	var dur := 0.6 * slow()
	var bend := swing(from, you) * 0.8
	var mv := v.move(from, you, dur, 0.0, Color(1, 0.5, 0.1), 0.0, start,
		func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
			flame(it.pos + SpellFx._jit(8), -it.dir * 40.0, randf_range(50, 72), randf_range(0.16, 0.26))
			var core := vv.sprite("light_03", it.pos, Vector2.ZERO, Color(1, 0.95, 0.8, 0.9), 0.06, 24)
			core.grow = 0.0
			core.size1 = core.size0
			if randf() < 0.45:
				soot(it.pos - it.dir * 20.0, -it.dir * 40.0 + Vector2(0, -20), randf_range(30, 50), 0.8, 0.0, false, 0.45),
		func(vv: Vfx, p: Vector2) -> void:
			var fl := vv.sprite("star_06", p, Vector2.ZERO, Color(1, 0.9, 0.7, 1), 0.1, 110)
			fl.grow = 0.0
			fl.size1 = 40.0
			var ball := vv.sprite(["fire_01", "fire_02"], p, Vector2(0, -40), Color.WHITE, 0.5, 160)
			ball.ramp = fire_ramp()
			ball.size0 = 50.0
			for i in n(10):
				flame(p + SpellFx._jit(30), Vector2(randf_range(-260, 260), -randf_range(80, 320)), randf_range(40, 70), randf_range(0.35, 0.6))
			for i in n(14):
				ember(p + SpellFx._jit(40), Vector2(randf_range(-140, 140), -randf_range(60, 240)), randf() * 0.2)
			vv.flash(Color(1.0, 0.35, 0.1, 0.18), 0.35)  # (it burns YOU: a red-orange wash)
			vv.hitstop(0.05)
			vv.shake(9.0))
	mv.bend = bend
	mv.swoop = true
	return start + dur

## ADAM'S FIST (the user, 2026-11-28): the fireball is a fist of fire, knuckles first, flying the swooping arc, and
## it punches in: the burst thrown hard along the blow.
const FIST := [  # (where its flames burn, in its own frame: x along the flight, y across; ~1 = 1 px at scale 1)
	[18, -18, 10], [20, -6, 11], [20, 6, 11], [18, 18, 10],  # the knuckles
	[6, -18, 10], [7, -6, 10], [7, 6, 10], [6, 18, 10],  # the folded fingers
	[-8, -12, 13], [-9, 0, 14], [-8, 12, 13],  # the palm
	[2, 27, 9], [12, 25, 8],  # the thumb, wrapped over
	[-24, -6, 10], [-24, 6, 10], [-36, 0, 9]]  # the wrist, trailing


func fire_fist(from: Vector2, foes: Array) -> float:
	var t0 := wind_up(from)
	var dur := 0.7 * slow()
	for f in foes:
		var at: Vector2 = f.at
		var feet: Vector2 = f.feet
		var bend := swing(from, at)
		var dir := (at - ((from + at) / 2.0 + bend)).normalized()
		var mv := v.move(from, at, dur, 0.0, Color(1, 0.5, 0.1), 0.0, t0,
			func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
				var rot := it.dir.angle()
				var sz := 62.0 * k  # (half its size: the fist is about 125 px)
				var glow := vv.part(it.pos, Vector2.ZERO, Color(0.85, 0.18, 0.02, 0.6), 0.09, sz * 1.15)  # (its heat, a little bigger)
				glow.tex = _fist_tex()
				glow.rot = rot
				glow.size1 = glow.size0
				var body := vv.part(it.pos, Vector2.ZERO, Color(1.0, 0.55, 0.15, 0.9), 0.06, sz)  # (the fist of fire: knuckles first)
				body.tex = _fist_tex()
				body.rot = rot
				body.size1 = body.size0
				for j in 3:  # (flames licking off it, left behind)
					var q: Array = FIST[randi() % FIST.size()]
					var p: Vector2 = it.pos + Vector2(float(q[0]), float(q[1])).rotated(rot) * (sz / 64.0) * 1.9
					flame(p, -it.dir * randf_range(80, 200) + Vector2(0, -60), randf_range(18, 30), randf_range(0.18, 0.3))
				if randf() < 0.4:
					soot(it.pos - it.dir * sz * 1.2, -it.dir * 50.0 + Vector2(0, -20), randf_range(30, 50), 0.8, 0.0, false, 0.45),
			func(vv: Vfx, p: Vector2) -> void:
				_fire_burst(p, feet, dir)
				vv.flare(p, 700.0, Color(1, 0.6, 0.2, 0.95), 0.3)  # (the punch: a streak of light along the blow)
				for i in n(10):
					flame(p + dir * 20.0, (dir.rotated(randf_range(-0.35, 0.35))) * randf_range(500, 900), randf_range(50, 80), randf_range(0.3, 0.5))
				vv.hitstop(0.08)
				vv.shake(14.0))
		mv.bend = bend
		mv.swoop = true
	return t0 + dur


## AIR (the user, 2026-11-28): a red wind blows through all your cards, left to right, the classic wind: it dips down,
## swings up, curls round in a loop and keeps going right, off the row. Each card flutters as it passes.
func red_wind(from: Vector2, row: Array) -> float:
	var red := Color(1.0, 0.28, 0.22)
	var x0 := from.x - 300.0
	var x1 := from.x + 300.0
	var yc := from.y
	var cards := row.filter(func(x): return x is Control and is_instance_valid(x) and (x as Control).is_visible_in_tree())
	if not cards.is_empty():
		x0 = 1e9
		x1 = -1e9
		var ys := 0.0
		for cd0 in cards:
			var r := (cd0 as Control).get_global_rect()
			x0 = minf(x0, r.position.x)
			x1 = maxf(x1, r.end.x)
			ys += r.get_center().y
		yc = ys / cards.size()
	x0 -= v.global_position.x
	x1 -= v.global_position.x
	var w := x1 - x0
	var lc := Vector2(x0 + 0.42 * w, yc - 20.0)  # (the loop's middle)
	var pts := [Vector2(x0 - 140, yc - 10), Vector2(x0 + 0.1 * w, yc + 45), Vector2(x0 + 0.24 * w, yc - 45),
		lc + Vector2(30, 25), lc + Vector2(48, -30), lc + Vector2(0, -62), lc + Vector2(-46, -25), lc + Vector2(-28, 28), lc + Vector2(26, 42),
		Vector2(x0 + 0.66 * w, yc + 10), Vector2(x0 + 0.86 * w, yc - 28), Vector2(x1 + 180, yc - 5)]
	var dur := 1.15 * slow()
	var last := [pts[0]]
	var top := CanvasLayer.new()  # (the wind blows THROUGH the cards: drawn over them, not behind)
	top.layer = 4
	v.get_tree().root.add_child(top)
	var wv := Vfx.make(top, 0)
	wv.tree_exited.connect(top.queue_free)
	wv.emit(pts[0], dur, 0.0, func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
		var p := _catmull(pts, it.t())
		var dv: Vector2 = p - last[0]
		last[0] = p
		var steps := maxi(1, int(dv.length() / 6.0))  # (a ribbon: fill the gap since the last frame)
		for s in steps:
			var q: Vector2 = p - dv * (float(s) / steps)
			var rib := vv.part(q, Vector2.ZERO, Color(0.75, 0.08, 0.06, 0.9), 0.5, 11.0)  # (its body: solid dark red, it shows on the wood)
			rib.add = false
			rib.size1 = 3.0
			var hot := vv.part(q, Vector2.ZERO, Color(red, 0.95), 0.35, 6.0)  # (its bright core)
			hot.size1 = 1.5
		if dv.length_squared() > 0.1:
			var sk := vv.sprite(STREAKS, p + SpellFx._jit(14), dv.normalized() * 160.0, Color(1, 0.7, 0.65, 0.95), 0.35, 26)
			sk.face_vel = true
			sk.drag = 4.0
			sk.grow = 0.0
			sk.size1 = sk.size0
		if randf() < 0.5:  # (red dust swept along)
			var du := vv.part(p + SpellFx._jit(10), dv.normalized() * randf_range(60, 160) + SpellFx._jit(30), Color(0.85, 0.3, 0.25, 0.7), randf_range(0.4, 0.7), randf_range(3, 6), Vfx.DOT)
			du.add = false
			du.drag = 2.0)
	for cd in cards:  # (each card flutters as the wind reaches it)
		var cc := cd as Control
		var cx: float = cc.get_global_rect().get_center().x - v.global_position.x
		var when := clampf((cx - x0) / maxf(1.0, w), 0.0, 1.0) * dur * 0.85 + 0.08
		cc.pivot_offset = cc.size / 2.0
		var tw := cc.create_tween()
		tw.tween_interval(when)
		tw.tween_property(cc, "rotation", 0.1, 0.07).set_trans(Tween.TRANS_SINE)
		tw.tween_property(cc, "rotation", -0.06, 0.12).set_trans(Tween.TRANS_SINE)
		tw.tween_property(cc, "rotation", 0.0, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	return dur * 0.6


## STUN (the user, 2026-11-28): a flash grenade, one of the most violent things on the screen. A small glowing canister
## is lobbed onto the enemy (onto the middle of them all, when it stuns them all), sits blinking for a beat, and goes
## off: the whole screen whites out, a huge star of light and a long flare, shockwaves racing out, white sparks
## everywhere, a long freeze and a hard shake; then a white haze lingers and stun stars circle the stunned.
func flashbang(from: Vector2, foes: Array) -> float:
	if foes.is_empty():
		return 0.0
	var at: Vector2 = foes[0].at
	var feet: Vector2 = foes[0].feet
	if foes.size() > 1:  # (all of them: it lands in their middle)
		var sum := Vector2.ZERO
		var fsum := Vector2.ZERO
		for f in foes:
			sum += f.at
			fsum += f.feet
		at = sum / foes.size()
		feet = fsum / foes.size()
	var dur := 0.5 * slow()
	var bend := swing(from, at) * 0.7
	var fuse := 0.0 if quick else 0.16
	var mv := v.move(from, at, dur, 0.0, Color.WHITE, 0.0, 0.0,
		func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
			var core := vv.sprite("light_03", it.pos, Vector2.ZERO, Color(1, 1, 1, 0.95), 0.06, 16)
			core.grow = 0.0
			core.size1 = core.size0
			var gl := vv.part(it.pos, Vector2.ZERO, Color(lit(), 0.6), 0.2, 26.0)
			gl.size1 = 4.0
			if randf() < 0.6:
				var sp := vv.part(it.pos, -it.dir * randf_range(60, 160) + SpellFx._jit(40), Color(1, 1, 0.9), randf_range(0.2, 0.35), randf_range(2.5, 4.0), Vfx.SPARK)
				sp.drag = 3.0,
		func(vv: Vfx, p: Vector2) -> void:
			for b in 3:  # (the fuse: it blinks, faster and faster)
				var bl := vv.sprite("light_01", p, Vector2.ZERO, Color(1, 1, 1, 0.9), 0.05, 50.0 + b * 15.0, true, b * fuse / 3.0)
				bl.grow = 0.0
				bl.size1 = bl.size0
			vv.emit(p, 0.01, fuse, Callable(), func(v2: Vfx, q: Vector2) -> void: _bang(v2, q, feet, foes)))
	mv.bend = bend
	mv.swoop = true
	return dur + fuse


func _bang(vv: Vfx, at: Vector2, feet: Vector2, foes: Array) -> void:
	var kk := 1.25 if big else 1.0
	vv.flash(Color(1, 1, 1, 0.92), 0.55)  # (the whiteout: the whole screen)
	vv.flash(Color(1, 0.98, 0.9, 0.35), 1.2, 0.08)  # (and the haze it leaves, fading slowly)
	var st := vv.sprite("star_09", at, Vector2.ZERO, Color(1, 1, 1, 1), 0.35, 520 * kk)
	st.size0 = 160.0
	st.spin = 0.5
	var st2 := vv.sprite("star_08", at, Vector2.ZERO, Color(1, 1, 0.95, 0.9), 0.5, 420 * kk)
	st2.size0 = 100.0
	st2.spin = -0.4
	vv.flare(at, 1400.0 * kk, Color(1, 1, 1, 0.95), 0.45)
	vv.glow(at, 700.0 * kk, Color(1, 1, 0.95, 0.8), 0.7)
	for r in 3:  # (shockwaves racing out, one after another)
		var w := vv.sprite("circle_03", at, Vector2.ZERO, Color(1, 1, 1, 0.75 - r * 0.2), 0.4 + r * 0.08, (620.0 + r * 160.0) * kk, true, r * 0.05)
		w.size0 = 30.0
		w.spin = 0.0
	var fw := vv.sprite("circle_02", feet, Vector2.ZERO, Color(1, 1, 1, 0.7), 0.5, 700 * kk)  # (along the floor)
	fw.aspect = 0.22
	fw.size0 = 40.0
	fw.spin = 0.0
	for i in n(60):  # (white-hot sparks everywhere)
		var sp := vv.sprite(STREAKS, at, Vector2.from_angle(randf() * TAU) * randf_range(500, 1500) * kk, Color(1, 1, 0.92), randf_range(0.2, 0.45), randf_range(18, 34))
		sp.face_vel = true
		sp.drag = 3.5
		sp.grow = 0.0
		sp.size1 = sp.size0
	for i in n(16):  # (slower glowing motes, then the smoke of it)
		var e := vv.part(at + SpellFx._jit(40), Vector2.from_angle(randf() * TAU) * randf_range(80, 260), Color(1, 1, 0.85), randf_range(0.8, 1.4), randf_range(3, 6), Vfx.DOT)
		e.drag = 1.5
		e.grav = Vector2(0, -40)
	for i in n(6):
		var sm := vv.sprite(SMOKES, at + SpellFx._jit(60), Vector2(randf_range(-60, 60), -randf_range(30, 80)), Color(0.85, 0.85, 0.85, 0.5), randf_range(1.0, 1.5), randf_range(90, 140), false, 0.1)
		sm.size0 = 40.0
	for f in foes:  # (stun stars circling each one's head)
		var head: Vector2 = Vector2(f.at) + Vector2(0, -110)
		for s in 5:
			var a0 := s * TAU / 5.0
			vv.emit(head, 1.3, 0.25, func(v2: Vfx, it: Vfx.Item, _d: float) -> void:
				var ang := a0 + it.age * 6.0
				var star := v2.sprite("star_04", head + Vector2(cos(ang) * 55.0, sin(ang) * 18.0), Vector2.ZERO, Color(1, 0.92, 0.4, 0.95 * (1.0 - it.t())), 0.05, 16)
				star.grow = 0.0
				star.size1 = star.size0)
	vv.hitstop(0.16 if not quick else 0.08)
	vv.shake(26.0 * kk if not quick else 14.0)


func dodge_gust(from: Vector2, hp: Vector2) -> float:
	var dur := 0.42 * slow()
	var bend := swing(from, hp) * 0.6
	var mv := v.move(from, hp, dur, 0.0, DUST, 0.0, 0.0,
		func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
			_dust(vv, it.pos + SpellFx._jit(12), -it.dir * randf_range(60, 160) + SpellFx._jit(40), randf_range(22, 34), randf_range(0.3, 0.45), 0.45)  # (the gust's body: light white dust, streaks of wind through it)
			var w := vv.sprite(STREAKS, it.pos, -it.dir * randf_range(200, 380), Color(1, 1, 1, 0.8), 0.22, randf_range(18, 28))
			w.face_vel = true
			w.drag = 3.0
			w.grow = 0.0
			w.size1 = w.size0
			var tw := vv.sprite("twirl_02", it.pos, Vector2.ZERO, Color(1, 1, 1, 0.35), 0.15, 46)
			tw.spin = 10.0,
		func(vv: Vfx, p: Vector2) -> void: _wings(vv, p))
	mv.bend = bend
	mv.swoop = true
	return dur


## Where the gust lands: a soft white puff (no shake, nothing heavy), and a pair of angel wings (the user's picture,
## 2026-11-28: drawn feathered wings, assets/Global/Fx/angel_wings.png) opening over your HP bar, lifting gently, fading.
func _wings(vv: Vfx, at: Vector2) -> void:
	var puff := vv.sprite("circle_02", at, Vector2.ZERO, Color(1, 1, 1, 0.5), 0.35, 90)
	puff.aspect = 0.35
	puff.size0 = 20.0
	puff.spin = 0.0
	vv.glow(at, 110.0, Color(1, 1, 1, 0.35), 0.3)
	for i in n(8):
		_dust(vv, at + SpellFx._jit(12), Vector2(randf_range(-90, 90), -randf_range(10, 50)), randf_range(18, 28), randf_range(0.5, 0.8), 0.45)
	var c := at + Vector2(0, -100)
	smoke_wings(c)  # (the wings, in smoke: the user 2026-11-28)
	for i in n(12):  # (a few motes lifting off the feathers as they fade)
		var mote := vv.part(c + Vector2(randf_range(-120, 120), randf_range(-20, 50)), Vector2(randf_range(-10, 10), -randf_range(25, 60)), Color(1, 1, 1, 0.8), randf_range(0.7, 1.1), randf_range(2.0, 3.5), Vfx.DOT, 0.6 + randf() * 0.4)
		mote.drag = 0.5


## SPARK: a churning, smoking fireball. Embers are sucked into the card, it flies in an arc trailing soot and
## sparks, and bursts lopsided along its flight: a white-hot pop, a blooming fireball, flames thrown forward,
## soot rolling up behind the enemy, light pooled on the floor, embers drifting for a second after.
func fire_bolt(from: Vector2, dests: Array) -> float:
	var orange := Color(1.0, 0.5, 0.12)
	var t0 := 0.05 if quick else 0.22
	if not quick:
		for i in 16:  # the wind-up: embers drawn in on a curve, uneven
			var ang := randf() * TAU
			var r := randf_range(90.0, 190.0)
			var e := v.part(from + Vector2.from_angle(ang) * r, (-Vector2.from_angle(ang) * r / t0).rotated(0.6), Color(1, 0.7, 0.3), t0 * randf_range(0.8, 1.1), randf_range(3, 6), Vfx.SPARK, randf() * 0.05)
			e.stretch = 0.4
		var tw := v.sprite(["twirl_01", "twirl_02"], from, Vector2.ZERO, Color(orange, 0.8), t0 + 0.05, 150, true)
		tw.size0 = 190.0
		tw.size1 = 40.0
		tw.grow = 0.0
		tw.spin = 9.0
		flame(from + Vector2(0, 10), Vector2(0, -60), 70, t0 + 0.1)
	var dur := 0.78 * (0.7 if quick else 1.0)
	for d in dests:
		var at: Vector2 = d.body
		var feet: Vector2 = d.get("feet", at + Vector2(0, 110))
		var bend := swing(from, at)
		var dir := (at - ((from + at) / 2.0 + bend)).normalized()
		var mv := v.move(from, at, dur, 0.0, orange, 0.0, t0,
			func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
				var wob := it.dir.orthogonal() * sin(it.age * 55.0) * 6.0
				var hp := it.pos + wob
				flame(hp + SpellFx._jit(10), -it.dir * 40.0, randf_range(70, 100), randf_range(0.18, 0.28))  # its churning body
				var core := vv.sprite("light_03", hp, Vector2.ZERO, Color(1, 0.95, 0.8, 0.9), 0.07, 34)
				core.grow = 0.0
				if randf() < 0.55:
					soot(hp - it.dir * 24.0, -it.dir * 50.0 + Vector2(0, -20), randf_range(50, 85), randf_range(0.7, 1.1), 0.0, false, 0.55)
				if randf() < 0.5:
					var sp := vv.sprite(STREAKS, hp, -it.dir * randf_range(150, 320) + SpellFx._jit(90), Color(1, 0.75, 0.35), randf_range(0.2, 0.35), randf_range(14, 22))
					sp.face_vel = true
					sp.aspect = 1.0
					sp.drag = 3.0,
			func(_vv: Vfx, p: Vector2) -> void: _fire_burst(p, feet, dir))
		mv.bend = bend
		mv.swoop = true
	return t0 + dur


func _fire_burst(at: Vector2, feet: Vector2, dir: Vector2) -> void:
	var kk := k
	var flash := v.sprite("star_06", at, Vector2.ZERO, Color(1, 1, 0.92, 1), 0.1, 160 * kk)  # 1: the white-hot pop (a frame or two)
	flash.grow = 0.0
	flash.size0 = 160 * kk
	flash.size1 = 60 * kk
	var pop := v.sprite("light_01", at, Vector2.ZERO, Color(1, 0.9, 0.6, 0.9), 0.18, 160 * kk)
	pop.size0 = 60.0
	var ball := v.sprite(["fire_01", "fire_02"], at + dir * 20.0, dir * 60.0, Color.WHITE, 0.55, 230 * kk)  # 2: the fireball blooms
	ball.ramp = fire_ramp()
	ball.size0 = 60.0
	ball.spin = randf_range(-1.5, 1.5)
	for i in n(9):  # 3: flames thrown forward, lopsided along its flight
		var a := dir.angle() + randf_range(-1.1, 1.1) + (0.0 if i % 3 else PI * randf_range(0.6, 1.0))
		flame(at + SpellFx._jit(20), Vector2.from_angle(a) * randf_range(180, 520) * kk, randf_range(60, 110) * kk, randf_range(0.35, 0.6), randf() * 0.05)
	for i in n(16):  # sparks, mostly forward
		var a := dir.angle() + randf_range(-0.9, 0.9)
		var sp := v.sprite(STREAKS, at, Vector2.from_angle(a) * randf_range(400, 1000) * kk, Color(1, 0.8, 0.4), randf_range(0.18, 0.4), randf_range(16, 30))
		sp.face_vel = true
		sp.drag = 3.5
		sp.grav = Vector2(0, 700)
		sp.grow = 0.0
		sp.size0 = sp.size1
	var sc := v.sprite(["scorch_01", "scorch_02"], at, Vector2.ZERO, Color(1, 0.6, 0.2, 0.9), 0.3, 240 * kk, true, 0.02)
	sc.size0 = 120.0
	# depth: a big dim glow and rolling soot BEHIND the enemy, light pooled on the floor at its feet
	bk().sprite("light_02", at, Vector2.ZERO, Color(1, 0.45, 0.1, 0.55), 0.8, 420 * kk).spin = 0.4
	for i in n(6):
		soot(at + Vector2(randf_range(-90, 90), randf_range(-70, 10)), Vector2(randf_range(-60, 60) + dir.x * 40.0, -randf_range(40, 110)), randf_range(150, 220) * kk, randf_range(1.2, 1.8), 0.1 + randf() * 0.15, true, 0.85)
	for i in 3:
		soot(at + dir * 30.0 + SpellFx._jit(30), Vector2(dir.x * 70.0, -randf_range(60, 120)), randf_range(110, 160), randf_range(1.0, 1.4), 0.14 + i * 0.07, false, 0.55)
	var pool := v.sprite("light_01", feet, Vector2.ZERO, Color(1, 0.55, 0.15, 0.7), 0.7, 260 * kk)
	pool.aspect = 0.22
	pool.spin = 0.0
	var wave := v.sprite("circle_03", feet, Vector2.ZERO, Color(1, 0.7, 0.35, 0.7), 0.45, 300 * kk)  # the shockwave lies on the floor
	wave.aspect = 0.25
	wave.size0 = 40.0
	wave.spin = 0.0
	for i in n(22):  # 4: the aftermath: embers drifting up for a second or so
		ember(at + SpellFx._jit(50), Vector2(randf_range(-140, 140) + dir.x * 80.0, randf_range(-260, -40)), randf() * 0.3)
	v.hitstop((0.06 + 0.02 * kk) * (0.5 if quick else 1.0))
	v.shake((7.0 + 4.0 * kk) * (0.6 if quick else 1.0))


## SPLASH: calm. Blobs of water arc gently from the card, unevenly; at you, water wells up: a slow swirl round
## you on the floor, a soft rippling ring, droplets thrown up that fall back, bubbles and glints drifting up.
func water_aura(from: Vector2, you: Vector2) -> float:
	var blue := Color(0.35, 0.7, 1.0)
	var t := 0.0
	for i in n(7):
		var dl := i * randf_range(0.03, 0.06)
		var dur := randf_range(0.45, 0.6)
		var mv := v.move(from + SpellFx._jit(30), you + Vector2(randf_range(-140, 140), randf_range(-20, 10)), dur, randf_range(60, 200), blue, 0.0, dl,
			func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
				var b := vv.sprite("circle_05", it.pos, Vector2.ZERO, Color(blue, 0.55), 0.18, 26)
				b.grow = 0.0
				b.size1 = 8.0
				if randf() < 0.3:
					var dr := vv.part(it.pos, Vector2(randf_range(-30, 30), 40), Color(0.75, 0.9, 1.0), 0.4, 4.0, Vfx.DROP)
					dr.grav = Vector2(0, 500))
		mv.accel = false
		t = maxf(t, dl + dur)
	t *= 0.8
	var ring := v.sprite("circle_02", you, Vector2.ZERO, Color(0.6, 0.85, 1.0, 0.85), 1.2, 520)  # a soft ripple on the floor
	ring.aspect = 0.3
	ring.size0 = 60.0
	ring.spin = 0.0
	ring.delay = t
	ring.hold = 0.2
	var ring2 := v.sprite("circle_04", you, Vector2.ZERO, Color(0.5, 0.8, 1.0, 0.6), 1.4, 420)
	ring2.aspect = 0.3
	ring2.size0 = 30.0
	ring2.spin = 0.0
	ring2.delay = t + 0.28
	var sw := v.sprite(["twirl_02", "twirl_03"], you + Vector2(0, -10), Vector2.ZERO, Color(0.45, 0.8, 1.0, 0.75), 1.3, 470, true, t)  # the swirl
	sw.aspect = 0.4
	sw.spin = 2.2
	sw.hold = 0.3
	var glow := v.sprite("light_02", you + Vector2(0, -30), Vector2.ZERO, Color(0.3, 0.6, 1.0, 0.35), 1.4, 520, true, t)
	glow.spin = 0.3
	for i in n(22):  # droplets thrown up, falling back
		var dr := v.part(you + Vector2(randf_range(-160, 160), 0), Vector2(randf_range(-120, 120), -randf_range(260, 520)), Color(0.6, 0.85, 1.0), randf_range(0.6, 0.9), randf_range(9, 14), Vfx.DROP, t + randf() * 0.25)
		dr.grav = Vector2(0, 1100)
		dr.size1 = dr.size0
		dr.add = false
	v.emit(you, 1.1, t, func(vv: Vfx, _it: Vfx.Item, d: float) -> void:
		if randf() < 14.0 * d:  # bubbles, each at its own pace
			var b := vv.part(you + Vector2(randf_range(-200, 200), randf_range(-10, 30)), Vector2(0, -randf_range(50, 120)), Color(0.75, 0.92, 1.0), randf_range(0.9, 1.5), randf_range(6, 12), Vfx.BUBBLE)
			b.wobble = randf_range(25, 50)
			b.size1 = b.size0
		if randf() < 6.0 * d:  # glints
			var g := vv.sprite(["star_04", "star_07"], you + Vector2(randf_range(-190, 190), randf_range(-90, 10)), Vector2.ZERO, Color(0.85, 0.95, 1.0, 0.9), 0.35, randf_range(26, 40))
			g.size0 = 4.0
			g.spin = 0.0)
	return t


# ------------------------------------------------------------- 2026-11-28, second batch (the user's notes)

## A charging cast (Geyser, Elize's Hesitation before their 3rd Charge): its stuff gathers into the card, quietly.
func charging(from: Vector2) -> float:
	for i in n(14):
		var a := randf() * TAU
		var r := randf_range(90.0, 160.0)
		kbody(from + Vector2.from_angle(a) * r, -Vector2.from_angle(a) * r / 0.4, randf_range(22, 34), 0.4, randf() * 0.15)
	var ring := v.sprite("circle_02", from, Vector2.ZERO, Color(lit(), 0.7), 0.45, 40)
	ring.size0 = 150.0
	ring.grow = 0.0
	ring.spin = 0.0
	v.glow(from, 140.0, Color(lit(), 0.55), 0.5, 0.3)
	return 0.35


## Blood drawn out of your HP bar: drops arc up to `to`, each trailing drips (Bite's blood, in reverse).
func _draw_blood(hp: Vector2, to: Vector2, count: int, dur: float) -> float:
	var last := 0.0
	for i in count:
		var dl := i * 0.045
		var mv := v.move(hp + Vector2(randf_range(-70, 70), randf_range(-8, 8)), to + SpellFx._jit(10), dur, 0.0, Color(0.8, 0.05, 0.1), 0.0, dl,
			func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
				var dr := vv.part(it.pos, Vector2.ZERO, Color(0.75, 0.04, 0.08), 0.08, 8.0, Vfx.DROP)
				dr.add = false
				dr.rot = it.dir.angle() + PI / 2.0
				dr.size1 = dr.size0
				if randf() < 0.3:
					var drip := vv.part(it.pos, Vector2(randf_range(-20, 20), 30), Color(0.6, 0.02, 0.05), 0.5, 3.5, Vfx.DROP)
					drip.add = false
					drip.grav = Vector2(0, 700)
					drip.size1 = drip.size0)
		mv.bend = Vector2(randf_range(-160, 160), -randf_range(60, 180))
		mv.swoop = true
		last = dl + dur
	var cut := v.sprite(["dirt_01", "dirt_03"], hp, Vector2.ZERO, Color(0.75, 0.05, 0.1, 0.9), 0.35, 70, false)  # (a spatter where it is drawn from)
	cut.size0 = 30.0
	v.flash(Color(0.6, 0.0, 0.0, 0.1), 0.25)
	return last


## EMBRACING THE PAIN: drops of blood are drawn out of your HP bar onto the card; they merge into a ball of white-blue
## light, which slaps back down into your HP bar as Shield.
func embrace(from: Vector2, hp: Vector2) -> float:
	var t := _draw_blood(hp, from, n(9), 0.45)
	var red := v.sprite("light_03", from, Vector2.ZERO, Color(0.9, 0.1, 0.15, 0.9), 0.3, 50, true, t - 0.1)
	red.size0 = 20.0
	var ball := v.sprite("light_03", from, Vector2.ZERO, Color(0.85, 0.95, 1.0, 1.0), 0.35, 46, true, t + 0.1)  # (it turns to light)
	ball.size0 = 10.0
	var ring := v.sprite("circle_02", from, Vector2.ZERO, Color(0.7, 0.85, 1.0, 0.9), 0.3, 30, true, t)
	ring.size0 = 120.0
	ring.grow = 0.0
	ring.spin = 0.0
	var go := t + 0.4
	var mv := v.move(from, hp, 0.32, 0.0, Color(0.7, 0.85, 1.0), 0.0, go,
		func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
			var b := vv.sprite("light_03", it.pos, Vector2.ZERO, Color(0.85, 0.95, 1.0, 1.0), 0.06, 40)
			b.grow = 0.0
			b.size1 = b.size0
			var g := vv.part(it.pos, Vector2.ZERO, Color(0.5, 0.75, 1.0, 0.6), 0.2, 50.0)
			g.size1 = 6.0,
		func(vv: Vfx, p: Vector2) -> void:  # (the slap: a dome of Shield)
			var dome := vv.sprite("circle_02", p + Vector2(0, -50), Vector2.ZERO, Color(0.55, 0.8, 1.0, 0.9), 0.6, 150)
			dome.aspect = 0.7
			dome.size0 = 40.0
			dome.spin = 0.0
			vv.glow(p, 260.0, Color(0.6, 0.85, 1.0, 0.6), 0.4)
			vv.ring(p, 10.0, 220.0, Color(0.8, 0.9, 1.0), 0.35, 9.0)
			vv.burst(p, 22, Color(0.8, 0.92, 1.0), Vector2(200, 520), Vector2(0.25, 0.5), Vector2(4, 8), Vfx.SPARK, 0.0, PI, -PI / 2.0)
			vv.shake(7.0))
	mv.swoop = true
	mv.bend = Vector2(0, -160)
	return go + 0.32


## FULL GLASS: blood is drawn from your HP bar into a ball over the card that spins, twisting, water-like and dripping
## (a rasengan of blood), then is shot at the enemy and bursts there.
func full_glass(from: Vector2, hp: Vector2, foes: Array) -> float:
	var ball_at := from + Vector2(0, -150)
	var t := _draw_blood(hp, ball_at, n(10), 0.45)
	var spin := 0.55
	v.emit(ball_at, spin + 0.1, t - 0.1, func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
		var core := vv.sprite("light_03", ball_at, Vector2.ZERO, Color(1.0, 0.25, 0.25, 0.9), 0.06, 48.0 + 26.0 * it.t())
		var body := vv.part(ball_at, Vector2.ZERO, Color(0.6, 0.02, 0.06, 0.85), 0.06, 40.0 + 20.0 * it.t())  # (a body of dark blood under its light)
		body.add = false
		body.size1 = body.size0
		core.grow = 0.0
		core.size1 = core.size0
		for s in 4:  # (red streams whirling round it, in rings tilted every way)
			var ang := it.age * 22.0 + s * TAU / 4.0
			var tilt := s * 0.8
			var q := ball_at + Vector2(cos(ang) * 78.0, sin(ang) * 26.0).rotated(tilt)
			var d := vv.part(q, Vector2.ZERO, Color(0.85, 0.05, 0.1), 0.14, 10.0, Vfx.DROP)
			d.add = false
			d.rot = ang + tilt
			d.size1 = 3.0
		if randf() < 0.4:  # (droplets flung off and falling)
			var dr := vv.part(ball_at + SpellFx._jit(30), Vector2(randf_range(-120, 120), -randf_range(0, 80)), Color(0.7, 0.03, 0.08), 0.6, 4.0, Vfx.DROP)
			dr.add = false
			dr.grav = Vector2(0, 900)
			dr.size1 = dr.size0)
	var tw := v.sprite(["twirl_01", "twirl_02"], ball_at, Vector2.ZERO, Color(1.0, 0.25, 0.25, 0.8), spin, 110, true, t)
	tw.spin = 16.0
	var go := t + spin
	for f in foes:
		var at: Vector2 = f.at
		var feet: Vector2 = f.feet
		var dir := (at - ball_at).normalized()
		var mv := v.move(ball_at, at, 0.32, 0.0, Color(0.9, 0.1, 0.1), 0.0, go,
			func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
				var core := vv.sprite("light_03", it.pos, Vector2.ZERO, Color(1.0, 0.3, 0.3, 0.95), 0.06, 64)
				core.grow = 0.0
				core.size1 = core.size0
				var dr := vv.part(it.pos + SpellFx._jit(10), -it.dir * 80.0, Color(0.7, 0.03, 0.08), 0.4, 4.0, Vfx.DROP)
				dr.add = false
				dr.grav = Vector2(0, 700),
			func(_vv: Vfx, p: Vector2) -> void: burst(p, feet, dir, 1.1))
		mv.accel = true
	return go + 0.32


## FOREST FIRE: a fireball into the target; then fireballs leap from it to every other enemy (the Burn spreads).
func forest_fire(from: Vector2, foes: Array, all_at: Array) -> float:
	var t := bolt(from, foes)
	if foes.is_empty():
		return t
	var src: Vector2 = foes[0].at
	var k2 := 0
	for p in all_at:
		var at := Vector2(p)
		if at.distance_to(src) < 40.0:
			continue
		var feet := at + Vector2(0, 110)
		var dl := t + 0.15 + k2 * 0.08
		k2 += 1
		var dir := (at - src).normalized()
		var mv := v.move(src, at, 0.38, 0.0, Color(1, 0.5, 0.1), 0.0, dl,
			func(_vv: Vfx, it: Vfx.Item, _d: float) -> void:
				flame(it.pos + SpellFx._jit(6), -it.dir * 40.0, randf_range(40, 60), randf_range(0.15, 0.24)),
			func(_vv: Vfx, q: Vector2) -> void: burst(q, feet, dir, 0.6))
		mv.bend = Vector2(0, -170)
		mv.swoop = true
	return t + (0.55 if k2 > 0 else 0.0)


## CLEANSING FLAME (was Desperate Drop): a flame leaves the card, twists once round your HP bar (the dark of your bad
## statuses is torn off and burnt away), loops off to the far left of the stage and sweeps across them all as before.
func cleansing(from: Vector2, hp: Vector2, foes: Array) -> float:
	var left := Vector2(80, 420)
	if not foes.is_empty():
		left.y = Vector2(foes[0].at).y
	var pts := [from, hp + Vector2(90, -60), hp + Vector2(0, -95), hp + Vector2(-110, -30), hp + Vector2(-60, 40), hp + Vector2(70, 30),
		hp + Vector2(120, -60), Vector2(hp.x - 120, hp.y - 260), Vector2(160, left.y + 80), left]
	var dur := 1.05 * slow()
	v.emit(from, dur, 0.0, func(_vv: Vfx, it: Vfx.Item, _d: float) -> void:
		var p := _catmull(pts, it.t())
		flame(p + SpellFx._jit(6), Vector2(0, -40), randf_range(40, 56), randf_range(0.2, 0.3))
		var core := v.sprite("light_03", p, Vector2.ZERO, Color(1, 0.95, 0.75, 0.9), 0.05, 20)
		core.grow = 0.0
		core.size1 = core.size0)
	for i in n(10):  # (the dark torn off you and burnt)
		var w := v.sprite(SMOKES, hp + Vector2(randf_range(-90, 90), randf_range(-20, 20)), Vector2(randf_range(-60, 60), -randf_range(60, 140)), Color(0.15, 0.05, 0.2, 0.8), 0.6, randf_range(40, 60), false, 0.2 + randf() * 0.2)
		w.size0 = 20.0
	v.glow(hp, 220.0, Color(1, 0.85, 0.5, 0.6), 0.4, 0.45)
	v.flash(Color(1, 0.8, 0.5, 0.12), 0.3, 0.45)
	for i in n(14):
		var g := v.part(hp + Vector2(randf_range(-100, 100), 0), Vector2(randf_range(-20, 20), -randf_range(60, 160)), Color(1, 0.95, 0.7), 0.7, 3.0, Vfx.DOT, 0.5 + randf() * 0.2)
		g.drag = 0.5
	v.emit(left, 0.01, dur, Callable(), func(_vv: Vfx, _p: Vector2) -> void: sweep(left, foes))
	return dur + 0.45


## GEYSER, when it goes off (3 Charges): the biggest blast in the game. The stage drops away under the enemies and
## water explodes up through all of them: a white-blue flash, towering jets, a wall of spray, mist rolling, rings
## racing out, a long freeze, the hardest shake, then it rains down over everything.
func geyser_blast(_from: Vector2, foes: Array, all_at: Array) -> float:
	var spots: Array = []
	for p in all_at:
		spots.append(Vector2(p))
	if spots.is_empty():
		for f in foes:
			spots.append(Vector2(f.at))
	if spots.is_empty():
		spots = [Vector2(960, 420)]
	var cx := 0.0
	for p in spots:
		cx += Vector2(p).x
	cx /= spots.size()
	var floor_y: float = Vector2(spots[0]).y + 120.0
	var t := 0.45
	for i in n(16):  # (it rumbles: water seeping up from the floor first)
		var dr := v.part(Vector2(randf_range(cx - 600, cx + 600), floor_y), Vector2(0, -randf_range(60, 200)), Color(0.5, 0.8, 1.0), 0.4, 5.0, Vfx.DROP, randf() * t)
		dr.add = false
		dr.grav = Vector2(0, 600)
	v.shake(6.0, 0.0)
	v.shake(8.0, 0.2)
	v.flash(Color(0.85, 0.95, 1.0, 0.85), 0.5, t)
	v.flash(Color(0.2, 0.5, 0.9, 0.25), 1.5, t + 0.1)
	for p in spots + [Vector2(cx, Vector2(spots[0]).y)]:  # (towering jets under each one, and one in the middle)
		var base := Vector2(Vector2(p).x, floor_y)
		for j in 6:
			var js := randf_range(220, 320)
			var jet := v.sprite(["muzzle_01", "muzzle_02", "muzzle_04", "muzzle_05"], base + Vector2(randf_range(-60, 60), -js * 1.6 * 0.75), Vector2(0, -120), Color(0.6, 0.85, 1.0, 0.95), 0.6, js, true, t + j * 0.06)
			jet.rot = randf_range(-0.2, 0.2)
			jet.spin = 0.0
			jet.aspect = 1.6
	var star := v.sprite("star_09", Vector2(cx, floor_y - 150), Vector2.ZERO, Color(1, 1, 1, 1), 0.45, 800, true, t)
	star.size0 = 200.0
	star.spin = 0.4
	v.flare(Vector2(cx, floor_y - 120), 1900.0, Color(0.85, 0.95, 1.0, 1.0), 0.5, t)
	for r in 4:
		var w := v.sprite("circle_03", Vector2(cx, floor_y), Vector2.ZERO, Color(0.8, 0.92, 1.0, 0.8 - r * 0.15), 0.6 + r * 0.1, 1100.0 + r * 200.0, true, t + r * 0.07)
		w.aspect = 0.25
		w.size0 = 60.0
		w.spin = 0.0
	for i in n(170):  # (a wall of spray, thrown high, falling back)
		var p := Vector2(randf_range(cx - 650, cx + 650), floor_y - randf_range(0, 60))
		var dr := v.part(p, Vector2(randf_range(-260, 260), -randf_range(600, 1500)), Color(0.45, 0.75, 1.0) if i % 3 else Color(0.85, 0.95, 1.0), randf_range(0.9, 1.6), randf_range(5, 11), Vfx.DROP, t + randf() * 0.25)
		dr.add = false
		dr.grav = Vector2(0, 1300)
		dr.size1 = dr.size0
	for i in n(18):  # (mist rolling out)
		var mist := v.sprite(SMOKES, Vector2(randf_range(cx - 700, cx + 700), floor_y - randf_range(0, 200)), Vector2(randf_range(-160, 160), -randf_range(20, 90)), Color(0.85, 0.92, 1.0, 0.55), randf_range(1.4, 2.2), randf_range(160, 260), false, t + 0.1 + randf() * 0.3)
		mist.size0 = 60.0
	v.emit(Vector2(cx, 0), 1.6, t + 0.6, func(vv: Vfx, _it: Vfx.Item, d: float) -> void:  # (then it rains down)
		for j in int(ceil(90.0 * d)) + 1:
			var rd := vv.part(Vector2(randf_range(0, 1920), -20), Vector2(randf_range(-30, 30), randf_range(900, 1300)), Color(0.6, 0.8, 1.0, 0.8), 1.2, randf_range(4, 7), Vfx.DROP)
			rd.add = false
			rd.size1 = rd.size0)
	v.hitstop(0.2)
	v.shake(34.0, t)
	v.shake(18.0, t + 0.3)
	return t + 0.1


# ------------------------------------------------------------- 2026-11-28, third batch (the user's notes)

## HEMOMANCY (was Embracing the Pain): drops of blood are drawn out of your HP bar onto the card (your HP drops as they
## are drawn); there they gather and spin into a ball, which turns to white-blue light, turns a while, then glides
## back down into your HP bar as Shield, like a Shield card's light.
func hemomancy(from: Vector2, hp: Vector2) -> float:
	var ball_at := from + Vector2(0, -120)
	var t := _draw_blood(hp, ball_at, n(10), 0.45)
	var gather := 0.75
	v.emit(ball_at, gather, t - 0.1, func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
		var u := it.t()
		var colr := Color(0.85, 0.08, 0.12).lerp(Color(0.8, 0.92, 1.0), clampf((u - 0.35) / 0.4, 0.0, 1.0))  # (blood, then light)
		var core := vv.sprite("light_03", ball_at, Vector2.ZERO, Color(colr, 0.95), 0.06, 36.0 + 18.0 * u)
		core.grow = 0.0
		core.size1 = core.size0
		for s in 3:  # (streams whirling round it as it gathers)
			var ang := it.age * 16.0 + s * TAU / 3.0
			var q := ball_at + Vector2(cos(ang) * 60.0, sin(ang) * 20.0).rotated(s * 1.0)
			var d := vv.part(q, Vector2.ZERO, colr, 0.14, 8.0, Vfx.DROP if u < 0.5 else Vfx.GLOW)
			d.add = u >= 0.5
			d.rot = ang
			d.size1 = 3.0)
	var tw := v.sprite(["twirl_01", "twirl_02"], ball_at, Vector2.ZERO, Color(0.75, 0.9, 1.0, 0.6), gather, 90, true, t + 0.2)
	tw.spin = 9.0
	var go := t + gather
	var mv := v.move(ball_at, hp, 0.6, 0.0, Color(0.7, 0.85, 1.0), 0.0, go,  # (it glides down, gracefully)
		func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
			var b := vv.sprite("light_03", it.pos, Vector2.ZERO, Color(0.85, 0.95, 1.0, 1.0), 0.08, 46)
			b.grow = 0.0
			b.size1 = b.size0
			var g := vv.part(it.pos, Vector2.ZERO, Color(0.5, 0.75, 1.0, 0.5), 0.3, 50.0)
			g.size1 = 6.0
			if randf() < 0.5:
				var s := vv.part(it.pos + SpellFx._jit(10), Vector2(0, 30), Color(0.85, 0.95, 1.0), 0.5, 3.0, Vfx.STAR)
				s.spin = 4.0,
		func(vv: Vfx, p: Vector2) -> void:
			vv.glow(p, 220.0, Color(0.6, 0.85, 1.0, 0.5), 0.5)
			var rg := vv.sprite("circle_02", p, Vector2.ZERO, Color(0.7, 0.88, 1.0, 0.8), 0.6, 200)
			rg.aspect = 0.32
			rg.size0 = 30.0
			rg.spin = 0.0)
	mv.swoop = true
	mv.bend = Vector2(-140, -120)
	return go + 0.6


## HEAT CENTER: flames are drawn out of the other enemies and pour into the chosen one, which flares up.
func heat_center(from: Vector2, foes: Array, all_at: Array) -> float:
	var t0 := wind_up(from)
	if foes.is_empty():
		return t0
	var at: Vector2 = foes[0].at
	var feet: Vector2 = foes[0].feet
	var pull := 0.55
	for p in all_at:
		var src := Vector2(p)
		if src.distance_to(at) < 40.0:
			continue
		v.glow(src, 200.0, Color(1, 0.45, 0.1, 0.5), 0.5, t0)
		for i in n(12):
			var mv := v.move(src + SpellFx._jit(40), at + SpellFx._jit(30), pull, randf_range(-120, 160), Color(1, 0.5, 0.1), 0.0, t0 + i * 0.03,
				func(_vv: Vfx, it: Vfx.Item, _d: float) -> void: flame(it.pos, Vector2(0, -30), randf_range(28, 40), 0.16))
			mv.accel = true
	v.emit(at, 0.01, t0 + pull + 0.2, Callable(), func(_vv: Vfx, p: Vector2) -> void: burst(p, feet, Vector2.UP))
	return t0 + pull + 0.2


## CYCLONE: ice shards, one for each time it deals damage, are made over the card, then each flies to the enemy on a
## path of its own, point first, and shatters on it.
static var _shard_tex: Texture2D

func ice_shards(from: Vector2, foes: Array, hits: int) -> float:
	if _shard_tex == null:
		_shard_tex = load("res://assets/Global/Fx/ice_shard.png")
	if foes.is_empty():
		return 0.0
	var at: Vector2 = foes[0].at
	var feet: Vector2 = foes[0].feet
	var count := clampi(hits, 1, 12)
	var made := 0.35
	var last := 0.0
	for i in count:
		var spot := from + Vector2((i - (count - 1) / 2.0) * 44.0, -150.0 - 18.0 * absf(i - (count - 1) / 2.0))
		var form := v.part(spot, Vector2.ZERO, Color(0.85, 0.95, 1.0, 1.0), made + i * 0.06, 46.0, Vfx.GLOW, i * 0.06)  # (it forms, pointing up)
		form.tex = _shard_tex
		form.aspect = 1.0
		form.size0 = 10.0
		form.size1 = 46.0
		form.grow = 0.6
		form.rot = 0.0
		v.glow(spot, 60.0, Color(0.7, 0.9, 1.0, 0.6), 0.3, i * 0.06)
		var dl := made + i * 0.09
		var dur := randf_range(0.38, 0.5)
		var dir := (at - spot).normalized()
		var mv := v.move(spot, at + SpellFx._jit(20), dur, 0.0, Color(0.8, 0.95, 1.0), 0.0, dl,
			func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
				var sh := vv.part(it.pos, Vector2.ZERO, Color(0.9, 0.97, 1.0, 1.0), 0.04, 46.0, Vfx.GLOW)
				sh.tex = _shard_tex
				sh.rot = it.dir.angle() + PI / 2.0  # (point first: its tip is at the top of the picture)
				sh.size1 = sh.size0
				var trl := vv.part(it.pos - it.dir * 30.0, -it.dir * 60.0, Color(0.75, 0.9, 1.0, 0.5), 0.25, 14.0)
				trl.size1 = 2.0,
			func(vv: Vfx, p: Vector2) -> void:
				vv.glow(p, 120.0, Color(0.8, 0.95, 1.0, 0.8), 0.2)
				for j in 8:
					var c := vv.part(p, Vector2.from_angle(dir.angle() + randf_range(-1.2, 1.2)) * randf_range(150, 420), Color(0.8, 0.94, 1.0), randf_range(0.35, 0.6), randf_range(6, 10), Vfx.CRYSTAL)
					c.add = false
					c.grav = Vector2(0, 900)
					c.spin = randf_range(-10, 10)
				vv.shake(3.0))
		mv.bend = (at - spot).orthogonal().normalized() * randf_range(-260, 260) + Vector2(0, -randf_range(60, 200))  # (each its own way)
		mv.swoop = true
		last = maxf(last, dl + dur)
	v.emit(at, 0.01, last, Callable(), func(_vv: Vfx, p: Vector2) -> void: burst(p, feet, Vector2.DOWN, 0.7))
	return last


## IMPLOSION: an orb of light for each marble you own, each its marble's colour, circles the enemy slowly, then faster
## and tighter, until they all crash into it at once: a violent explosion.
func orbs_implode(from: Vector2, foes: Array, bag: Array) -> float:
	if foes.is_empty():
		return 0.0
	var at: Vector2 = foes[0].at
	var feet: Vector2 = foes[0].feet
	var cols := {"F": Color(1.0, 0.5, 0.2), "W": Color(0.35, 0.65, 1.0), "A": Color(0.55, 1.0, 0.75)}
	var count := clampi(bag.size(), 1, 40)
	var go := 0.45
	var orbit := 1.3 * slow()
	for i in count:
		var colr: Color = cols.get(String(bag[i]) if i < bag.size() else "F", Color(1, 1, 0.8))
		var a0 := i * TAU / count
		var start := from + SpellFx._jit(30)
		v.move(start, at + Vector2(cos(a0) * 230.0, sin(a0) * 90.0), go, randf_range(-80, 160), colr, 0.0, i * 0.01,
			func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
				var g := vv.part(it.pos, Vector2.ZERO, Color(colr, 0.7), 0.15, 16.0)
				g.size1 = 4.0)
		v.emit(at, orbit, go + i * 0.01, func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
			var tt := it.t()
			var ang := a0 + 2.0 * tt + 9.0 * tt * tt * tt  # (slowly round, then faster and faster)
			var r := 1.0 - tt * tt * tt
			var p := at + Vector2(cos(ang) * 230.0 * r, sin(ang) * 90.0 * r)
			var o := vv.part(p, Vector2.ZERO, Color(colr.lerp(Color.WHITE, 0.4), 1.0), 0.05, 12.0)
			o.size1 = o.size0
			var h := vv.part(p, Vector2.ZERO, Color(colr, 0.45), 0.22, 26.0)
			h.size1 = 4.0)
	var hit := go + orbit
	v.emit(at, 0.01, hit, Callable(), func(vv: Vfx, p: Vector2) -> void:
		burst(p, feet, Vector2.UP, 1.4)
		vv.flash(Color(1, 1, 1, 0.5), 0.3)
		vv.flare(p, 1100.0, Color(1, 1, 1, 0.95), 0.35)
		for c in cols.values():
			vv.ring(p, 10.0, 360.0, c, 0.45, 10.0)
		vv.hitstop(0.12)
		vv.shake(20.0))
	return hit


## LASER BEAM, electronic: targeting lines lock on, the emitter charges with crackling arcs, then a thin white-hot
## core fires inside a pulsing sheath, with scan-line bands racing along it, the beam flickering and jittering like a
## glitching signal, sparks of current peeling off, a hard impact with a lens flare and a scorch.
func laser(from: Vector2, foes: Array) -> float:
	if foes.is_empty():
		return 0.0
	var at: Vector2 = foes[0].at
	var feet: Vector2 = foes[0].feet
	var red := Color(0.25, 0.75, 1.0)  # (the sheath: electric blue)
	var cyan := Color(0.4, 0.95, 1.0)
	var mag := Color(1.0, 0.3, 0.9)  # (the other half of the RGB split in its glitches)
	var t0 := 0.45 * slow()
	for i in 3:  # (targeting: thin lines sweep in and lock onto it)
		var off := Vector2(randf_range(-260, 260), randf_range(-160, 160))
		var lk := v.beam(from, at + off * (1.0 - i * 0.35), Color(red, 0.5), 0.12, 2.0, 0.0, i * 0.08)
		lk.w0 = 2.0
	var ret := v.sprite("magic_03", at, Vector2.ZERO, Color(red, 0.9), t0, 70, true, 0.05)
	ret.size0 = 200.0
	ret.grow = 0.0
	ret.spin = 3.0
	v.emit(from, t0, 0.0, func(vv: Vfx, _it: Vfx.Item, _d: float) -> void:  # (the emitter charges: arcs crackling round it)
		if randf() < 0.6:
			var arc := vv.beam(from + SpellFx._jit(50), from + SpellFx._jit(50), Color(cyan, 0.9), 0.06, 2.0, 12.0)
			arc.w0 = 2.0
		var g := vv.part(from, Vector2.ZERO, Color(red, 0.5), 0.1, 40.0)
		g.size1 = 50.0)
	var fire := 0.55
	v.emit(from, fire, t0, func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
		var flick := 0.75 + 0.25 * sin(it.age * 90.0) + randf_range(-0.1, 0.1)  # (it flickers)
		var jit := Vector2(randf_range(-3, 3), randf_range(-3, 3))
		var sheath := vv.beam(from + jit, at + jit, Color(red, 0.55 * flick), 0.05, 26.0 * flick, 0.0)
		sheath.w0 = 26.0 * flick
		var core := vv.beam(from, at, Color(1, 0.95, 0.95, 0.95), 0.05, 6.0, 0.0)
		core.w0 = 6.0
		if randf() < 0.5:  # (a glitch: a short offset slice of the beam)
			var u := randf()
			var a := from.lerp(at, u)
			var b := from.lerp(at, minf(1.0, u + 0.12))
			var sh := (at - from).orthogonal().normalized() * randf_range(-12, 12)
			var gl := vv.beam(a + sh, b + sh, Color(cyan, 0.8), 0.05, 4.0, 0.0)
			gl.w0 = 4.0
			var gl2 := vv.beam(a - sh, b - sh, Color(mag, 0.6), 0.05, 3.0, 0.0)
			gl2.w0 = 3.0
		for k2 in 3:  # (scrolling noise: short bright dashes running down the beam, like a shader's scrolling texture)
			var u2 := fmod(it.age * 4.5 + k2 * 0.33 + randf_range(0.0, 0.05), 1.0)
			var dsh := vv.beam(from.lerp(at, u2), from.lerp(at, minf(1.0, u2 + 0.05)), Color(1, 1, 1, 0.9), 0.04, 10.0 * flick, 0.0)
			dsh.w0 = 10.0 * flick
		if randf() < 0.35:  # (a crackle of current along it)
			var u3 := randf() * 0.8
			var arc2 := vv.beam(from.lerp(at, u3), from.lerp(at, u3 + 0.2), Color(cyan, 0.9), 0.05, 2.0, 18.0)
			arc2.w0 = 2.0
		var band := from.lerp(at, fmod(it.age * 3.5, 1.0))  # (scan bands racing along it)
		var bd := vv.part(band, Vector2.ZERO, Color(0.85, 1, 1, 0.9), 0.08, 22.0)
		bd.size1 = 8.0
		if randf() < 0.7:  # (current peeling off)
			var p := from.lerp(at, randf())
			var sp := vv.part(p, (at - from).orthogonal().normalized() * randf_range(-260, 260), Color(cyan, 0.95), 0.2, 3.0, Vfx.SPARK)
			sp.drag = 4.0)
	v.emit(at, 0.01, t0 + 0.03, Callable(), func(vv: Vfx, p: Vector2) -> void:
		burst(p, feet, (p - from).normalized())
		vv.flare(p, 900.0, Color(0.6, 0.95, 1.0, 0.95), 0.35)
		for k4 in 7:  # (current arcing out of the hit)
			var arc3 := vv.beam(p, p + Vector2.from_angle(randf() * TAU) * randf_range(60, 140), Color(cyan, 0.95), 0.12, 2.5, 16.0, k4 * 0.03)
			arc3.w0 = 2.5
		var sc := vv.sprite(["scorch_01", "scorch_02"], p, Vector2.ZERO, Color(0.3, 0.8, 1.0, 0.8), 0.6, 170)
		sc.size0 = 60.0)
	v.shake(5.0, t0)
	v.shake(5.0, t0 + 0.25)
	return t0 + 0.05


## RAIN OF PAIN: steel needles rain down on the enemy, glinting, each striking with a spark.
func needles(from: Vector2, foes: Array) -> float:
	var t0 := wind_up(from) * 0.6
	var last := t0
	for f in foes:
		var at: Vector2 = f.at
		var feet: Vector2 = f.feet
		for i in n(12):
			var dl := t0 + i * randf_range(0.03, 0.06)
			var start := at + Vector2(randf_range(-160, 40), -620)
			var tgt := at + Vector2(randf_range(-60, 60), randf_range(-50, 60))
			var mv := v.move(start, tgt, 0.22, 0.0, Color(0.85, 0.88, 0.95), 0.0, dl,
				func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
					var nd := vv.sprite("trace_06", it.pos, it.dir * 10.0, Color(0.9, 0.93, 1.0, 1.0), 0.05, 26)
					nd.face_vel = true
					nd.aspect = 1.0
					nd.grow = 0.0
					nd.size1 = nd.size0
					var trl := vv.sprite("trace_02", it.pos - it.dir * 26.0, it.dir * 10.0, Color(0.75, 0.8, 0.9, 0.5), 0.1, 30)
					trl.face_vel = true
					trl.grow = 0.0
					trl.size1 = trl.size0,
				func(vv: Vfx, p: Vector2) -> void:
					vv.glow(p, 50.0, Color(1, 1, 1, 0.9), 0.1)
					vv.burst(p, 6, Color(1, 0.95, 0.8), Vector2(150, 400), Vector2(0.1, 0.2), Vector2(2, 4), Vfx.SPARK, 0.0, 1.6, -PI / 2.0)
					vv.shake(2.0))
			mv.accel = true
			last = maxf(last, dl + 0.22)
		v.emit(at, 0.01, last, Callable(), func(vv: Vfx, p: Vector2) -> void:  # (the last needle: a ring of steel sparks, nothing else: the user 2026-11-28)
			vv.glow(p, 120.0, Color(0.85, 0.9, 1.0, 0.6), 0.15)
			vv.burst(feet, 10, Color(0.9, 0.93, 1.0), Vector2(150, 380), Vector2(0.12, 0.25), Vector2(2, 4), Vfx.SPARK, 0.0, 1.4, -PI / 2.0))
	return last


## SET FIRE TO THE RAIN: rain falls round you, and each drop bursts into flame as it lands.
func fire_rain(from: Vector2, you: Vector2) -> float:
	var t := SpellFx._stream(v, from, you + Vector2(0, -320), Vector2(100, 20), Color(0.5, 0.75, 1.0), n(6), 0.0, 0.35)
	v.emit(you, 1.0, t, func(vv: Vfx, _it: Vfx.Item, d: float) -> void:
		if randf() > 22.0 * d:
			return
		var x := randf_range(-260, 260)
		var mv := vv.move(you + Vector2(x, -380), you + Vector2(x + randf_range(-20, 20), randf_range(-10, 20)), randf_range(0.3, 0.42), 0.0, Color(0.5, 0.75, 1.0), 0.0, 0.0,
			func(v2: Vfx, it: Vfx.Item, _d: float) -> void:
				var dr := v2.part(it.pos, Vector2(0, 40), Color(0.55, 0.8, 1.0), 0.06, 15.0, Vfx.DROP)
				dr.add = false
				dr.size1 = dr.size0
				var st := v2.part(it.pos - Vector2(0, 14), Vector2(0, 40), Color(0.6, 0.85, 1.0, 0.45), 0.08, 6.0)  # (its streak)
				st.size1 = 2.0,
			func(v2: Vfx, p: Vector2) -> void:  # (it lands: and bursts into flame)
				var sp2 := v2.part(p, Vector2(0, -60), Color(0.7, 0.9, 1.0, 0.9), 0.12, 14.0)  # (the splash: a blink of water, then fire)
				sp2.size1 = 30.0
				var f := v2.sprite(FLAMES, p + Vector2(0, -24), Vector2(0, -140), Color.WHITE, 0.55, randf_range(60, 85), true, 0.06)
				f.ramp = fire_ramp()
				v2.glow(p, 120.0, Color(1, 0.5, 0.15, 0.5), 0.35, 0.06)
				for j in 5:
					ember(p, Vector2(randf_range(-90, 90), -randf_range(60, 160)))
				var rp := v2.sprite("circle_03", p, Vector2.ZERO, Color(1, 0.6, 0.25, 0.6), 0.3, 50, true)
				rp.aspect = 0.3
				rp.spin = 0.0)
		mv.accel = true)
	v.glow(you, 300.0, Color(1, 0.5, 0.2, 0.25), 1.2, t)
	return t


## The infuse cards (Aole's Magic, Insight of the Pianist) use the old game's infuse: see FightAnim._fuse_on_card.

## ELEMENTAL CORE (the user, 2026-11-28): three balls leave the card: one hits the enemy, and two come to you, a
## blue one for the Shield and a green one for the heal (they land on your HP bar; the shield / heal mist follows).
func elem_core(from: Vector2, foes: Array, hp: Vector2) -> float:
	var t := bolt(from, foes) if not foes.is_empty() else 0.0
	var dur := 0.6 * slow()
	for j in 2:
		var colr := Color(0.4, 0.7, 1.0) if j == 0 else Color(0.4, 1.0, 0.5)
		var to := hp + Vector2(-50.0 if j == 0 else 50.0, 0.0)
		var mv := v.move(from, to, dur, 0.0, colr, 0.0, 0.12 + j * 0.1,
			func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
				var c := vv.part(it.pos, Vector2.ZERO, Color(colr.lerp(Color.WHITE, 0.5), 1.0), 0.06, 13.0)
				c.size1 = c.size0
				var h := vv.part(it.pos, Vector2.ZERO, Color(colr, 0.5), 0.25, 30.0)
				h.size1 = 4.0
				if randf() < 0.5:
					var s := vv.part(it.pos + SpellFx._jit(8), -it.dir * 60.0, colr.lerp(Color.WHITE, 0.4), 0.3, 3.0, Vfx.DOT)
					s.drag = 2.0,
			func(vv: Vfx, q: Vector2) -> void:
				vv.glow(q, 140.0, Color(colr.lerp(Color.WHITE, 0.4), 0.85), 0.2)
				vv.ring(q, 6.0, 90.0, colr, 0.3, 5.0, 0.0, 0.4))
		mv.bend = swing(from, to) * -1.0 if j == 0 else swing(from, to)
		mv.swoop = true
		t = maxf(t, 0.12 + j * 0.1 + dur)
	return t


## GLASS CANNON (the user, 2026-11-28): each marble of your chant spins faster and faster (FightAnim spins the marble
## itself) and turns into a crackling ball of electricity in its own colour; then, one by one from left to right, the
## balls shoot at the enemy. marbles: [[where, letter], ...].
func glass_cannon(from: Vector2, foes: Array, marbles: Array) -> float:
	if foes.is_empty():
		return 0.0
	var at: Vector2 = foes[0].at
	var cols := {"F": Color(1.0, 0.5, 0.2), "W": Color(0.35, 0.65, 1.0), "A": Color(0.55, 1.0, 0.75)}
	var row := marbles.duplicate()
	if row.is_empty():
		row = [[from, "F"]]
	row.sort_custom(func(a, b): return Vector2(a[0]).x < Vector2(b[0]).x)
	var spin := 0.55
	var charge := 0.3
	var last := 0.0
	for i in row.size():
		var p: Vector2 = row[i][0]
		var colr: Color = cols.get(String(row[i][1]), Color(0.8, 0.9, 1.0))
		v.emit(p, spin, 0.0, func(vv: Vfx, it: Vfx.Item, _d: float) -> void:  # (streaks whirling round it, faster and faster)
			var tt := it.t()
			var ang := it.age * (8.0 + 46.0 * tt)
			for k2 in 3:
				var q := p + Vector2.from_angle(ang + k2 * TAU / 3.0) * (30.0 - 8.0 * tt)
				var s := vv.part(q, Vector2.ZERO, Color(colr.lerp(Color.WHITE, 0.35), 0.4 + 0.6 * tt), 0.12, 5.0 + 6.0 * tt)
				s.size1 = 2.0)
		v.glow(p, 110.0, Color(colr, 0.45), spin, 0.0)
		v.ring(p, 4.0, 60.0, colr.lerp(Color.WHITE, 0.4), 0.25, 4.0, spin)  # (it bursts into energy)
		var launch := spin + charge + i * 0.16
		v.emit(p, launch - spin, spin, func(vv: Vfx, _it: Vfx.Item, _d: float) -> void:  # (the ball, crackling, waiting its turn)
			var c := vv.part(p + SpellFx._jit(2), Vector2.ZERO, Color(1, 1, 1, 0.95), 0.05, 12.0)
			c.size1 = 12.0
			var h := vv.part(p, Vector2.ZERO, Color(colr, 0.6), 0.06, 32.0)
			h.size1 = 28.0
			if randf() < 0.55:
				var arc := vv.beam(p, p + Vector2.from_angle(randf() * TAU) * randf_range(22, 42), Color(colr.lerp(Color(0.75, 0.95, 1.0), 0.5), 0.95), 0.05, 2.0, 8.0)
				arc.w0 = 2.0)
		var fly := 0.32
		var mv := v.move(p, at + SpellFx._jit(22), fly, randf_range(-140, 140), colr, 0.0, launch,
			func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
				var c := vv.part(it.pos, Vector2.ZERO, Color(1, 1, 1, 0.95), 0.06, 12.0)
				c.size1 = 6.0
				var h := vv.part(it.pos, Vector2.ZERO, Color(colr, 0.55), 0.2, 26.0)
				h.size1 = 4.0
				if randf() < 0.6:
					var arc := vv.beam(it.pos, it.pos + Vector2.from_angle(randf() * TAU) * 30.0, Color(0.75, 0.95, 1.0, 0.9), 0.05, 2.0, 8.0)
					arc.w0 = 2.0,
			func(vv: Vfx, q: Vector2) -> void:
				vv.glow(q, 200.0, Color(colr.lerp(Color.WHITE, 0.4), 0.9), 0.2)
				vv.ring(q, 10.0, 140.0, colr, 0.3, 6.0)
				vv.burst(q, 14, Color(0.8, 0.95, 1.0), Vector2(250, 600), Vector2(0.15, 0.3), Vector2(3, 6), Vfx.SPARK)
				for k5 in 5:
					var a2 := vv.beam(q, q + Vector2.from_angle(randf() * TAU) * randf_range(50, 110), Color(0.7, 0.95, 1.0, 0.95), 0.1, 2.5, 14.0)
					a2.w0 = 2.5
				vv.shake(4.0))
		mv.accel = true
		last = launch + fly
	return last
