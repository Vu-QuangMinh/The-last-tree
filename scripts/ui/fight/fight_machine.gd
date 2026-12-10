class_name FightMachine
extends RefCounted
## The Essence machine: launching, rolling, the tube and the tray (moved out of fight_screen.gd, docs/plan_dot3_kien_truc.md L15): the code is unchanged except that FightScreen's own members are reached through `scr.`.

var scr: FightScreen


func _init(p_owner: FightScreen) -> void:
	scr = p_owner


var _tube_hold_until := 0  # ticks: the tube rests, empty, until then (2 s after a launch)
var _tube_sync_pending := false
var _pending: Array = []  # balls a spell gave "for next turn": they lie in the tray on top of the machine; at the next spawn they go down with the others
var _tray_phys: _TrayPhysics  # Dec 9 arc: 1D billiard-style rigid body physics inside the wooden bag channel


## 1D rigid-body physics for marbles emerging from the left brass pipe hole and rolling right into the Dec 9 arc wooden bag tray.
## Orbs never pass through one another; elastic collisions transfer momentum and play crisp billiard clack SFX.
class _TrayPhysics extends Node:
	const GRAV_RIGHT := 640.0  # gentle rightward tilt/drift so all settled orbs collect neatly on the right side
	const ROLL_DRAG := 1.45  # exponential rolling resistance
	const RESTITUTION := 0.84  # billiard-like elastic restitution between orbs
	const WALL_BOUNCE := 0.32  # wooden right-wall bounce
	const SUBSTEPS := 4
	const SETTLE_SPEED := 14.0
	const SETTLE_HOLD := 0.22
	const MAX_RUN_SECS := 4.8
	const RISE_SECS := 0.22  # coming up out of the hole
	const RISE_DEPTH := 44.0  # px under its resting place: fully hidden inside the hole
	const POP := 7.0  # px it jumps over the rim before it drops into the channel
	const HOP_SECS := 0.16
	## Hides whatever of the orb is below the hole's front rim, and keeps it dark while it is deep inside.
	const HOLE_SHADER := """
shader_type canvas_item;
uniform vec2 hole_c;
uniform float hole_r;
uniform float wide;  // half width of the opening: grows to the orb's own as it clears the rim (no notches at its sides)
uniform float lit;
varying vec2 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	float edge = hole_r * (1.0 - length((wp - hole_c) / vec2(wide, hole_r)));
	COLOR.a *= max(smoothstep(-0.7, 0.7, edge), 1.0 - smoothstep(-1.0, 1.0, wp.y - hole_c.y));
	float lip = mix(0.35, 1.0, max(smoothstep(0.0, 9.0, edge), step(wp.y, hole_c.y)));
	COLOR.rgb *= mix(0.22, 1.0, lit) * mix(lip, 1.0, lit * lit);
}
"""
	static var _hole_shader: Shader

	var owner_m: FightMachine
	var bodies: Array = []  # [{ic, uid, x, vx, rot, hop_t}]
	var rising: Array = []  # [{ic, uid, speed, t}]: still coming up out of the hole, not rolling yet
	var active := false
	var pending_emerge := 0
	var _settle_t := 0.0
	var _run_t := 0.0
	var _clack_cd := {}  # pair key -> last ticks_msec
	var _wall_cd := 0
	var _row_y := 0.0
	var _hole_x := 0.0
	var _left_min := 0.0
	var _right_max := 467.5

	func configure(m: FightMachine) -> void:
		owner_m = m
		_row_y = PuppetLayout.AXIS_Y - FightScreen.BAG_PX * 0.5
		_hole_x = DecHud.D9A_BAG_HOLE.x - NewUiLayout.BAG_AT.x - FightScreen.BAG_PX * 0.5
		_left_min = DecHud.D9A_BAG_HOLE_X - NewUiLayout.BAG_AT.x - FightScreen.BAG_PX * 0.15
		_right_max = DecHud.D9A_BAG_RIGHT_WALL - NewUiLayout.BAG_AT.x - FightScreen.BAG_PX

	func _orb_diam(count: int) -> float:
		var span := maxf(1.0, _right_max - _left_min)
		return minf(FightScreen.BAG_PX + 1.5, span / maxf(1.0, float(count - 1)))

	func _has_uid(uid: int) -> bool:
		for b in bodies + rising:
			if int(b.uid) == uid:
				return true
		return false

	## Registers existing stationary orbs already resting in the bag so incoming orbs physically collide with them.
	func sync_existing(scr: FightScreen, exclude_uids: Dictionary) -> void:
		if scr == null or scr._stock_row == null:
			return
		for uid_k in scr._bag_icons.keys():
			var uid := int(uid_k)
			if exclude_uids.has(uid) or _has_uid(uid):
				continue
			var ic: ElementIcon = scr._bag_icons.get(uid)
			if ic == null or not is_instance_valid(ic) or ic.is_queued_for_deletion():
				continue
			if ic.modulate.a < 0.05:
				continue
			if ic.has_meta("slide"):
				var old_tw: Tween = ic.get_meta("slide")
				if old_tw != null and old_tw.is_valid():
					old_tw.kill()
			ic.set_meta("rolling", true)
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bodies.append({
				"ic": ic,
				"uid": uid,
				"x": clampf(ic.position.x, _left_min, _right_max),
				"vx": 0.0,
				"rot": ic.rotation,
				"hop_t": 1.0,
			})

	## One orb comes up out of the left brass pipe hole, then rolls off to the right.
	func emerge_orb(ic: ElementIcon, uid: int, speed: float) -> void:
		if ic == null or not is_instance_valid(ic) or ic.is_queued_for_deletion():
			pending_emerge = maxi(0, pending_emerge - 1)
			return
		# Orbs still near the hole get out of the way
		var diam := _orb_diam(bodies.size() + 1)
		for b in bodies:
			if is_instance_valid(b.ic) and float(b.x) < _hole_x + diam:
				b.vx = maxf(float(b.vx), speed * 0.92)
		if _hole_shader == null:
			_hole_shader = Shader.new()
			_hole_shader.code = HOLE_SHADER
		var mat := ShaderMaterial.new()
		mat.shader = _hole_shader
		mat.set_shader_parameter("hole_r", DecHud.D9A_BAG_HOLE_R)
		ic.material = mat
		ic.set_meta("rolling", true)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var r := {"ic": ic, "uid": uid, "speed": speed, "t": 0.0}
		rising.append(r)
		_pose_rising(r)
		ic.visible = true
		ic.modulate.a = 1.0
		active = true
		_settle_t = 0.0
		_run_t = 0.0

	func _pose_rising(r: Dictionary) -> void:
		var ic: ElementIcon = r.ic
		var u := minf(1.0, float(r.t) / RISE_SECS)
		var e := 1.0 - pow(1.0 - u, 2.4)
		ic.pivot_offset = ic.size * 0.5
		ic.position = Vector2(_hole_x, _row_y + lerpf(RISE_DEPTH, -POP, e))
		ic.rotation = lerpf(-1.1, 0.0, e)
		ic.scale = Vector2.ONE * lerpf(0.88, 1.05, e)
		var mat := ic.material as ShaderMaterial
		var hole := Vector2(_hole_x, _row_y) + Vector2.ONE * FightScreen.BAG_PX * 0.5
		mat.set_shader_parameter("hole_c", owner_m.scr._stock_row.get_global_transform() * hole)
		mat.set_shader_parameter("lit", smoothstep(0.1, 0.85, u))
		mat.set_shader_parameter("wide", lerpf(DecHud.D9A_BAG_HOLE_R, FightScreen.BAG_PX * 0.5 + 3.0, smoothstep(0.3, 0.65, u)))

	func _step_rising(dt: float) -> void:
		for r in rising.duplicate():
			if not is_instance_valid(r.ic) or r.ic.is_queued_for_deletion():
				rising.erase(r)
				pending_emerge = maxi(0, pending_emerge - 1)
				continue
			r.t = float(r.t) + dt
			_pose_rising(r)
			if float(r.t) < RISE_SECS:
				continue
			var ic: ElementIcon = r.ic
			ic.material = null
			rising.erase(r)
			pending_emerge = maxi(0, pending_emerge - 1)
			bodies.append({"ic": ic, "uid": r.uid, "x": _hole_x, "vx": r.speed, "rot": 0.0, "hop_t": 0.0})
			var roll_sfx := "wooden_ball_roll" if Audio.has_sfx("wooden_ball_roll") else "sfx_ball_roll"
			Audio.play(roll_sfx, -11.0, randf_range(0.95, 1.08))

	func _play_clack(uid_a: int, uid_b: int, rel_v: float) -> void:
		var now := Time.get_ticks_msec()
		var key := "%d_%d" % [mini(uid_a, uid_b), maxi(uid_a, uid_b)]
		if now - int(_clack_cd.get(key, 0)) < 40:
			return
		_clack_cd[key] = now
		var db := lerpf(-14.0, -1.0, clampf((rel_v - 45.0) / 560.0, 0.0, 1.0))
		var sfx := "sfx_billiard_clack" if Audio.has_sfx("sfx_billiard_clack") else "sfx_ball_clack"
		Audio.play(sfx, db, randf_range(0.93, 1.09))

	func _play_wall(vx: float) -> void:
		var now := Time.get_ticks_msec()
		if now - _wall_cd < 50:
			return
		_wall_cd = now
		var db := lerpf(-15.0, -5.0, clampf((vx - 60.0) / 600.0, 0.0, 1.0))
		var sfx := "wooden_ball_colide" if Audio.has_sfx("wooden_ball_colide") else "sfx_ball_clack"
		Audio.play(sfx, db, randf_range(0.92, 1.05))

	func _process(delta: float) -> void:
		if not active or owner_m == null or not owner_m._screen_alive():
			return
		var dt := minf(delta, 0.05)
		_run_t += dt
		_step_rising(dt)
		# An orb put back into the Bag while others roll joins them, so they push apart instead of overlapping
		for uid in owner_m.scr._bag_icons:
			var back: ElementIcon = owner_m.scr._bag_icons[uid]
			if is_instance_valid(back) and not back.has_meta("rolling") and back.modulate.a >= 0.05 and not _has_uid(int(uid)):
				if back.has_meta("slide") and (back.get_meta("slide") as Tween).is_valid():
					(back.get_meta("slide") as Tween).kill()
				back.set_meta("rolling", true)
				back.mouse_filter = Control.MOUSE_FILTER_IGNORE
				bodies.append({"ic": back, "uid": int(uid), "x": clampf(back.position.x, _left_min, _right_max), "vx": 0.0, "rot": 0.0, "hop_t": 1.0})
		# Prune freed / externally removed orbs
		var alive: Array = []
		for b in bodies:
			var ic: ElementIcon = b.ic
			if is_instance_valid(ic) and not ic.is_queued_for_deletion() and ic.get_parent() == owner_m.scr._stock_row:
				alive.append(b)
		bodies = alive
		if bodies.is_empty() and pending_emerge <= 0:
			_finish()
			return

		var n := bodies.size()
		var diam := _orb_diam(maxi(2, n))
		var radius := maxf(12.0, FightScreen.BAG_PX * 0.5)
		var sub_dt := dt / float(SUBSTEPS)
		var drag_k := exp(-ROLL_DRAG * sub_dt)

		for _s in SUBSTEPS:
			# 1. Integrate forces & positions
			for b in bodies:
				var vx: float = float(b.vx)
				vx += GRAV_RIGHT * sub_dt
				vx *= drag_k
				var x: float = float(b.x) + vx * sub_dt
				var rot: float = float(b.rot) + (vx * sub_dt) / radius
				# Right wall collision
				if x > _right_max:
					x = _right_max
					if vx > 70.0:
						_play_wall(vx)
					vx = -vx * WALL_BOUNCE if vx > 38.0 else 0.0
				# Left boundary (once emerged past the hole, cannot bounce back into the pipe)
				var min_x := _hole_x if float(b.hop_t) < 0.99 else _left_min
				if x < min_x:
					x = min_x
					if vx < 0.0:
						vx = -vx * 0.25
				b.x = x
				b.vx = vx
				b.rot = rot

			# 2. Sort left-to-right and resolve elastic billiard collisions (multiple passes for clean domino chains)
			bodies.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.x) < float(b.x))
			for _pass in 3:
				for i in range(n - 1):
					var a: Dictionary = bodies[i]
					var b: Dictionary = bodies[i + 1]
					var dist := float(b.x) - float(a.x)
					if dist < diam:
						var pen := diam - dist
						# Positional separation without penetrating the right wall
						if float(b.x) >= _right_max - 0.2:
							a.x = float(b.x) - diam
						else:
							var half_p := pen * 0.5
							a.x = maxf(_hole_x, float(a.x) - half_p)
							b.x = minf(_right_max, float(b.x) + half_p)
						var v1 := float(a.vx)
						var v2 := float(b.vx)
						var rel_v := v1 - v2
						if rel_v > 0.0:
							if rel_v > 48.0:
								_play_clack(int(a.uid), int(b.uid), rel_v)
							# 1D equal-mass elastic billiard impulse
							var new_v1 := 0.5 * ((1.0 - RESTITUTION) * v1 + (1.0 + RESTITUTION) * v2)
							var new_v2 := 0.5 * ((1.0 + RESTITUTION) * v1 + (1.0 - RESTITUTION) * v2)
							a.vx = new_v1
							b.vx = new_v2
						if float(b.x) >= _right_max - 0.2 and absf(float(b.vx)) < 18.0 and absf(float(a.vx)) < 18.0:
							a.vx = 0.0
							b.vx = 0.0

		# 3. Apply transforms (a fresh orb drops from the rim into the channel with one small bounce)
		var all_calm := pending_emerge <= 0
		for i in n:
			var b: Dictionary = bodies[i]
			var ic: ElementIcon = b.ic
			var h := minf(1.0, float(b.hop_t) + dt / HOP_SECS)
			b.hop_t = h
			var lift := POP * (1.0 - pow(h / 0.65, 2.0)) if h < 0.65 else 2.0 * sin((h - 0.65) / 0.35 * PI)
			ic.position = Vector2(float(b.x), _row_y - lift)
			ic.rotation = float(b.rot)
			ic.scale = Vector2.ONE * lerpf(1.05, 1.0, h)
			var expected_right := _right_max - float(n - 1 - i) * diam
			if absf(float(b.vx)) > SETTLE_SPEED or absf(float(b.x) - expected_right) > 4.0 or h < 1.0:
				all_calm = false

		if all_calm:
			_settle_t += dt
			if _settle_t >= SETTLE_HOLD:
				_finish()
		else:
			_settle_t = 0.0
			if _run_t >= MAX_RUN_SECS and pending_emerge <= 0:
				_finish()

	func _finish() -> void:
		active = false
		var scr := owner_m.scr
		bodies.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.x) < float(b.x))
		# Update _bag_order to reflect actual physical left-to-right arrival order on the right side
		var phys_order: Array = []
		for b in bodies:
			var uid := int(b.uid)
			if not phys_order.has(uid):
				phys_order.append(uid)
			var ic: ElementIcon = b.ic
			if is_instance_valid(ic) and not ic.is_queued_for_deletion():
				ic.remove_meta("rolling")
				ic.remove_meta("goal")  # (it stopped wherever physics left it: the resort below must slide it to its real place)
				ic.mouse_filter = Control.MOUSE_FILTER_STOP
				ic.scale = Vector2.ONE
				ic.modulate.a = 1.0
				ic.position.y = _row_y
				# Gently upright the orb icon once rolling has stopped
				var target_rot := roundf(ic.rotation / TAU) * TAU
				var tw := ic.create_tween()
				tw.tween_property(ic, "rotation", target_rot, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
				tw.tween_callback(func() -> void:
					if is_instance_valid(ic):
						ic.rotation = 0.0)
		for u in scr._bag_order:
			if not phys_order.has(u):
				phys_order.append(u)
		scr._bag_order = phys_order
		bodies.clear()
		scr._launching = maxi(0, scr._launching - 1)
		if scr._launching == 0:
			scr._h_hud._resort_bag()


## The Bag strip's top-left on the screen.
func _bag_at() -> Vector2:
	return NewUiLayout.BAG_AT


## The Chant strip's top-left, from the Bag strip's.
func _chant_at() -> Vector2:
	return NewUiLayout.CHANT_AT


func _place(c: Control, r: Rect2) -> void:
	c.position = r.position
	c.custom_minimum_size = r.size
	c.size = r.size


## Where the k-th resting Essence of the bag sits (local to _stock_row) when there are n of them: Cirus lays them in one
## row from the strip's left end, squeezing together (even overlapping) when there are more than fit before the crank.
func _bag_slot(k: int, n: int) -> Vector2:
	if not scr._h_hud._circus_strips():
		return Vector2(minf(scr._stock_row.size.x - FightScreen.BAG_PX, k * (FightScreen.BAG_PX + FightScreen.BAG_GAP)), 0)
	if scr._h_hud._puppet_strips():
		if UiSkin.is_dec9_arc():
			# Dec 9 arc: resting orbs pack cleanly against the RIGHT wall of the wooden bag channel (away from the left pipe hole)
			var x_min := (DecHud.D9A_BAG_HOLE_X - NewUiLayout.BAG_AT.x) + FightScreen.BAG_PX * 0.15
			var x_max := DecHud.D9A_BAG_RIGHT_WALL - NewUiLayout.BAG_AT.x - FightScreen.BAG_PX
			var step := minf(FightScreen.BAG_PX + 2.0, (x_max - x_min) / maxf(1.0, float(n - 1)))
			return Vector2(x_max - float(n - 1 - k) * step, PuppetLayout.AXIS_Y - FightScreen.BAG_PX / 2.0)
		var proom := NewUiLayout.REST_END - PuppetLayout.REST_X - FightScreen.BAG_PX
		var pstep := minf(NewUiLayout.RING_STEP, proom / maxf(1.0, n - 1))
		return Vector2(PuppetLayout.REST_X + minf(k * pstep, proom), PuppetLayout.AXIS_Y - FightScreen.BAG_PX / 2.0)
	return Vector2(minf(scr._stock_row.size.x - FightScreen.BAG_PX, k * (FightScreen.BAG_PX + FightScreen.BAG_GAP)), 0)


## A rolling ball may not go through the ones in front of it (smaller x, on the same row): it stays one ball's width behind the nearest.
func _no_overlap(ic: Control, x: float, ahead: Array, gap := -1.0) -> float:
	if gap < 0.0:
		gap = FightScreen.BAG_PX + 3.0
	for o in ahead:
		if is_instance_valid(o) and o.position.x < ic.position.x - 1.0:  # (strictly in front: balls that wait at the same spot do not count)
			x = maxf(x, o.position.x + gap)
	return x


## Syncs next turn's Essence onto the slot-machine reels (after a launch, rests for 2 s).
func _sync_tube() -> void:
	if not _screen_alive():  # (a timer below can fire after the screen is gone: F5 in the test room rebuilds it)
		return
	if not scr._h_hud._puppet_strips() or scr.fight == null or scr._tube_prep:
		return
	if Time.get_ticks_msec() < _tube_hold_until:  # (the tube is resting after a launch)
		if not _tube_sync_pending:
			_tube_sync_pending = true
			scr.get_tree().create_timer((_tube_hold_until - Time.get_ticks_msec()) / 1000.0 + 0.05).timeout.connect(func():
				_tube_sync_pending = false
				_sync_tube())
		return
	_sync_reels()


## A spell that gives Essence for next turn: flies from the card into the slot-machine tray.
func _stash_flight(ev: Dictionary, from: Vector2) -> float:
	if scr._h_hud._puppet_strips():
		return _stash_to_machine(ev, from)
	return 0.0


## Puppet Stage: Essence a Lens (or the Storm Crown) gives back leave their chant slot, fly to the top funnel and come out of the port like any bonus Essence: the
## Bag's own ball (hidden until then) makes the whole trip. The one whose home is furthest left goes first (the balls cannot pass each other).
func _refund_flight(ev: Dictionary) -> void:
	if not scr._h_hud._puppet_strips() or scr._stock_row == null:
		return
	var uids: Array = ev.uids
	scr._keep_bag_order = true  # (the refunded balls roll to the back of the Bag: nothing is placed ahead of time or sorted until the next spawn)
	for u in uids:
		scr._flying[u] = true
	scr._h_hud._refresh_stock()
	var by_home: Array = range(mini(ev.els.size(), uids.size()))  # (never more than there are new Essence)
	by_home.sort_custom(func(x: int, y: int) -> bool: return float(scr._bag_target.get(uids[x], Vector2.ZERO).x) < float(scr._bag_target.get(uids[y], Vector2.ZERO).x))
	for k in by_home.size():
		var i: int = by_home[k]
		var uid: int = uids[i]
		var slot: int = clampi(int(ev.slots[i]) if i < ev.slots.size() else scr.fight.chant.size() - 1, 0, maxi(0, scr.fight.chant.size() - 1))
		scr._flying.erase(uid)
		var real: ElementIcon = scr._bag_icons.get(uid)
		if real != null and is_instance_valid(real):
			real.set_meta("rolling", true)
			real.modulate.a = 0.0
			scr._bonus_from = scr._h_hud._chant_slot_center(slot)
			_tube_launch([[real, scr._bag_target.get(uid, real.position), uid]])
		else:
			scr._h_hud._refresh_stock()
		await scr._h_anim._wait(0.18)
	await scr._h_anim._wait(0.5)


func _stash_step(u: float, ic: ElementIcon, a: Vector2, b: Vector2) -> void:
	if not is_instance_valid(ic):
		return
	var arc := Vector2(0, -150.0 * sin(u * PI))  # up and over, then down into the tube
	ic.position = a.lerp(b, u * u * (3.0 - 2.0 * u)) + arc
	ic.rotation = -u * TAU * 1.5
	ic.scale = Vector2.ONE * lerpf(0.4, 1.0, minf(1.0, u * 2.0))
	var al := minf(1.0, u * 14.0)
	ic.modulate = Color(1, 1, 1, al).lerp(Color(1.6, 1.6, 1.6, al), 1.0 - u)


## Wait until nothing is rolling any more (the Essence of a launch, or going into the tube): effects that land ON the Essence
## (Freeze, Hex...) start after that.
func _rolls_done() -> void:
	var t0 := Time.get_ticks_msec()
	while (scr._launching > 0 or scr._rolling_in > 0) and Time.get_ticks_msec() - t0 < 7000:
		await FightWait.frame(scr)


## A batch of new Essence launches from the Puppet slot machine into the Bag strip.
func _tube_launch(balls: Array) -> void:
	if balls.is_empty() or not scr._h_hud._puppet_strips():
		return
	_puppet_launch(balls)


## A ball rolling to its place: a steady speed, and only the last quarter of the trip slows to a stop. (The old quadratic ease-out slowed every ball
## down from the start; the ones behind were held back by the one in front, so the whole line seemed to stall on the way before it settled.)
func _roll_ease(u: float) -> float:
	var f := 0.25
	var c := 1.0 / (1.0 - f / 2.0)
	if u <= 1.0 - f:
		return c * u
	var w := 1.0 - u
	return c * (1.0 - f) + c * (f / 2.0 - w * w / (2.0 * f))


func _roll_ball(balls: Array, j: int, from_x: float, t: float, delay: float) -> void:
	if not is_instance_valid(balls[j][0]):
		return  # (freed before its turn to roll)
	var ic: ElementIcon = balls[j][0]
	var uid: int = balls[j][2]
	var turns := roundf(maxf(0.0, from_x - balls[j][1].x) / (PI * FightScreen.BAG_PX))  # whole turns, so it comes to rest the right way up
	scr._launching += 1
	await FightWait.seconds(scr, delay)
	if not is_instance_valid(ic) or ic.is_queued_for_deletion():
		scr._launching -= 1
		return
	scr._h_anim._ball_sound("roll", -8.0, randf_range(0.95, 1.05))
	var goal_x: float = scr._bag_target.get(uid, balls[j][1]).x
	# (with many balls in the Bag the places are closer than a ball is wide: the gap that ball keeps is never more than the distance between two places)
	var slot_gap := minf(FightScreen.BAG_PX + 3.0, absf(_bag_slot(1, maxi(2, scr._bag_order.size())).x - _bag_slot(0, maxi(2, scr._bag_order.size())).x))
	var others: Array = []
	for k in balls.size():
		if k != j:
			others.append(balls[k][0])
	if scr._stock_row != null:  # (the balls of another launch that are still rolling count too: a refund sends its balls one at a time)
		for c in scr._stock_row.get_children():
			if c is ElementIcon and c != ic and c.has_meta("rolling") and not others.has(c):
				others.append(c)
	var tw := ic.create_tween()
	tw.tween_method(func(u: float) -> void:
		if is_instance_valid(ic):
			var e := _roll_ease(u)  # (the same curve for the slide and the spin, so the ball really rolls instead of skidding)
			ic.position.x = _no_overlap(ic, lerpf(from_x, goal_x, e), others, slot_gap)
			ic.rotation = -TAU * turns * e, 0.0, 1.0, t)
	await tw.finished
	scr._launching -= 1
	if not is_instance_valid(ic) or ic.is_queued_for_deletion():
		return
	ic.rotation = 0.0
	ic.remove_meta("rolling")
	ic.mouse_filter = Control.MOUSE_FILTER_STOP
	ic.position = scr._bag_target.get(uid, ic.position)
	scr._h_anim._ball_sound("hit", -3.0 if j > 0 else -8.0, randf_range(0.95, 1.08))
	if j > 0:  # the ball it hit rocks a little
		var prev = balls[j - 1][0]  # (untyped: the ball it hit may have been freed meanwhile, e.g. stolen out of the bag, and a typed variable cannot hold that)
		if is_instance_valid(prev) and not prev.has_meta("rolling"):
			var rock: Tween = prev.create_tween()
			rock.tween_property(prev, "position:x", prev.position.x - 4.0, 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			rock.tween_property(prev, "position:x", prev.position.x, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	if scr._launching == 0:
		scr._h_hud._resort_bag()  # (Puppet Stage: the shooting is over, now the balls swap into their types)


## An Essence inside the machine's glass, and lying in its tray, is drawn this much smaller than in the Bag.
func _ball_k() -> float:
	return FightScreen.SLOT_BALL_SCALE


func _tray_k() -> float:
	return FightScreen.TRAY_SCALE


## The reels at rest show next turn's draw (in the Bag's order, three at most): what is about to spawn.
func _sync_reels() -> void:
	return  # (the faces on the reels are pictures of what was rolled at the lever: a bonus Essence never changes them; the old body that re-ranked them is in git history before 2026-11-12)


func _path_point(pts: Array, at: float) -> Vector2:
	var acc := 0.0
	for i in pts.size() - 1:
		var seg: float = pts[i].distance_to(pts[i + 1])
		if at <= acc + seg or i == pts.size() - 2:
			return pts[i].lerp(pts[i + 1], clampf((at - acc) / maxf(seg, 0.001), 0.0, 1.0))
		acc += seg
	return pts[pts.size() - 1]


## An Essence's trip to the Bag, set up as one tween on the icon: it starts `delay` seconds from now, mode "reel" (it takes over from the Essence dropping out of a reel: it
## starts in the bottom funnel), "from" (it flies from `from_local` into the top funnel first), "tray" (it lay in the tray at `from_local` and slips into the funnel)
## or "pop" (it pops up over the top funnel), then it falls through the machine,
## goes down the tube, shrinks into the cap at the Bag strip's edge and comes up out of the port. Returns when it is up (seconds from now).
## New UI: how long an Essence's trip takes from the start of `mode` until it has come up out of the circle (see _slot_route).
func _slot_route_time(mode: String, from_local: Vector2) -> float:
	var m := scr._machine
	var pts: Array = [from_local, m.funnel_bottom_in()] if mode == "reel" else _funnel_sink(m)
	if mode == "reel":
		pts = [from_local, Vector2(from_local.x, NewUiLayout.TUBE_ROW_Y)]
	pts.append_array(m.tube_path())
	var fly: float = {"from": 0.5, "pop": 0.28, "tray": 0.2}.get(mode, 0.0)
	return fly + _path_len(pts) / FightScreen.NU_TUBE_SPEED


## A bonus Essence's way from the funnel's mouth to where it enters the tube.
func _funnel_sink(m: SlotMachine) -> Array:
	return [m.funnel_top_mouth(), m.funnel_bottom_in()]


func _path_len(pts: Array) -> float:
	var total := 0.0
	for i in pts.size() - 1:
		total += pts[i].distance_to(pts[i + 1])
	return total


func _slot_route(ic: ElementIcon, delay: float, mode: String, from_local := Vector2.ZERO) -> float:
	var m := scr._machine
	var half := ic.size / 2.0
	var row_y := PuppetLayout.AXIS_Y - FightScreen.BAG_PX / 2.0
	var pts: Array = [from_local, m.funnel_bottom_in()] if mode == "reel" else _funnel_sink(m)
	if mode == "reel":  # (straight down from its reel to the tube's row, so the three come to the tube in the order of the reels)
		pts = [from_local, Vector2(from_local.x, NewUiLayout.TUBE_ROW_Y)]
	pts.append_array(m.tube_path())
	var total := _path_len(pts)
	var dur := total / FightScreen.NU_TUBE_SPEED
	ic.position = Vector2(m.port_center().x + 400.0, row_y)  # (parked out of the way until its turn: it must not count as a ball in front of the others)
	ic.rotation = 0.0
	ic.modulate.a = 0.0
	ic.scale = Vector2.ONE * _ball_k()
	var mouth := m.funnel_top_mouth()
	var tw := ic.create_tween()
	tw.tween_interval(delay)
	var fly := 0.0
	if mode == "from":
		fly = 0.5
		tw.tween_callback(func() -> void:
			if is_instance_valid(ic):
				ic.modulate.a = 1.0
				ic.scale = Vector2.ONE * 0.4)
		tw.tween_method(func(u: float) -> void:
			if is_instance_valid(ic):
				var e := u * u * (3.0 - 2.0 * u)
				ic.position = from_local.lerp(mouth, e) + Vector2(0.0, -110.0 * sin(u * PI)) - half
				ic.rotation = -u * TAU * 1.5
				ic.scale = Vector2.ONE * lerpf(0.4, _ball_k(), minf(1.0, u * 2.0)), 0.0, 1.0, fly)
	elif mode == "pop":
		fly = 0.28
		tw.tween_callback(func() -> void:
			if is_instance_valid(ic):
				ic.modulate.a = 0.0
				ic.scale = Vector2.ONE * 0.3)
		tw.tween_method(func(u: float) -> void:
			if is_instance_valid(ic):
				ic.position = mouth + Vector2(0.0, lerpf(-80.0, 0.0, u * u)) - half
				ic.modulate.a = minf(1.0, u * 4.0)
				ic.scale = Vector2.ONE * lerpf(0.3, _ball_k(), minf(1.0, u * 2.0)), 0.0, 1.0, fly)
	elif mode == "tray":  # (it lay in the tray at from_local: it slips off into the funnel's mouth)
		fly = 0.2
		tw.tween_callback(func() -> void:
			if is_instance_valid(ic):
				ic.modulate.a = 1.0
				ic.scale = Vector2.ONE * _tray_k()
				ic.position = from_local - half)
		tw.tween_method(func(u: float) -> void:
			if is_instance_valid(ic):
				ic.position = from_local.lerp(mouth, u * u) - half
				ic.scale = Vector2.ONE * lerpf(_tray_k(), _ball_k(), u), 0.0, 1.0, fly)
	else:  # (mode "reel": it starts hidden behind the cabinet, where its reel is)
		tw.tween_callback(func() -> void:
			if is_instance_valid(ic):
				ic.position = pts[0] - half
				ic.modulate.a = 1.0)
	tw.tween_method(func(u: float) -> void:
		if is_instance_valid(ic):
			var at := _path_point(pts, u * total)
			ic.position = at - half
			ic.rotation = -u * TAU * maxf(1.0, roundf(total / (PI * FightScreen.BAG_PX)))
			ic.scale = Vector2.ONE * _ball_k()
			if NewUiLayout.dec:  # (hidden under-console tunnel from machine to Bag tray: fade in at the Bag tray's right mouth)
				ic.modulate.a = clampf((NewUiLayout.MOUTH_X + 10.0 - at.x) / 14.0, 0.0, 1.0), 0.0, 1.0, dur)
	return delay + fly + dur  # (the tube is straight: the Essence runs out of its mouth into the Bag tray, where _nu_roll takes it on at the same speed)


## Pull the lever, spin the reels for 2 s and stop them on these Essence (they stay there: next turn they drop out). One sound covers the pull and the return.
func _roll_reels(els: Array) -> void:
	Audio.play("sfx_lever_pull", -2.0)
	scr._machine.lever_pull()
	await FightWait.seconds(scr, 0.3)
	await scr._machine.spin(els, 2.0)
	scr._machine.lever_return()
	scr._machine.busy = false
	scr._reel_shown = els.duplicate()
	scr._reels_armed = true


func _screen_alive() -> bool:
	return is_instance_valid(scr) and scr.is_inside_tree()


## Once the balls of a spawn are all in the Bag (`wait` seconds is when the last one comes up out of the port), the machine rolls next turn's draw: the lever is
## pulled, the reels spin for 2 s and stop on the Essence that will spawn next turn.
func _roll_next_on_reels(wait: float) -> void:
	await FightWait.seconds(scr, wait + 0.4)
	if not _screen_alive():  # (the screen can be gone by now: F5 rebuilds it in the test room)
		return
	var t0 := Time.get_ticks_msec()
	while scr._launching > 0 and Time.get_ticks_msec() - t0 < 8000 and _screen_alive():
		await FightWait.frame(scr)
	if not _screen_alive():
		return
	await FightWait.seconds(scr, 0.3)
	if not _screen_alive() or scr._machine == null or scr.fight == null or scr.fight.over or scr._machine.busy or scr._launching > 0 or Time.get_ticks_msec() < scr._turn_batch_until:
		return
	var ranked: Array = []
	for i in scr.fight.player.next_draw.size():
		var d: Dictionary = scr.fight.player.next_draw[i]
		ranked.append([maxi(0, "FWA".find(d.el) + 1), i, d])
	ranked.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var els: Array = []
	for r in ranked:
		if els.size() < 3:
			els.append(String(r[2].el) + ("|" + String(r[2].sym) if String(r[2].get("sym", "")) != "" else ""))  # (a carving rides on the reel's ball)
	await _roll_reels(els)


## The centre of the k-th Essence lying in the tray (local to the Bag strip): side by side over the funnel's mouth, three to a row, the next row on top.
func _tray_center(k: int) -> Vector2:
	var mouth := scr._machine.funnel_top_mouth()
	var step := FightScreen.BAG_PX * _tray_k() * 0.82
	var row := floori(k / 3.0)
	var col := k % 3
	var x := mouth.x + (col - 1) * step + (step * 0.5 if row % 2 == 1 else 0.0)
	return Vector2(x, mouth.y - FightScreen.BAG_PX * _tray_k() * 0.42 - row * step * 0.8)


## Artifacts that give Essence for next turn: each one shines up briefly, then a ball of light flies from it to the tray
## on top of the machine and materializes there (like a spell's "gain Essence next turn"). Shown once per Essence.
func _stash_artifact_draws(for_turn: int) -> void:
	if not scr._h_hud._puppet_strips() or scr._stock_row == null or scr._arts == null:
		return
	var by_art := {}
	for d in scr.fight.player.next_draw:
		if d.has("from") and not d.get("shown", false):
			d.shown = true
			if not by_art.has(d.from):
				by_art[d.from] = []
			by_art[d.from].append(d.el)
	for id in by_art:
		scr._arts.flash(id)
		var at = scr._arts.chip_center(id)
		if at == null:
			continue
		await scr._h_anim._wait(0.25)  # (it shines up first)
		var before := _pending.size()
		_stash_to_machine({"drawn": by_art[id], "eff": {"op": "draw", "n": by_art[id].size(), "when": "next"}}, at)
		for k in range(before, _pending.size()):
			_pending[k].set_meta("for_turn", for_turn)
		await scr._h_anim._wait(0.2)


func _stash_to_machine(ev: Dictionary, from: Vector2) -> float:
	var els: Array = ev.get("drawn", [])
	if els.is_empty():
		var el: String = ev.eff.get("el", "random")
		for i in int(ev.eff.get("n", 1)):
			els.append(["F", "W", "A"].pick_random() if el == "random" else el)
	var dests := []
	var base_k := _pending.size()
	for i in els.size():
		var ic := ElementIcon.make(els[i], FightScreen.BAG_PX)
		ic.size = Vector2(FightScreen.BAG_PX, FightScreen.BAG_PX)
		ic.pivot_offset = ic.size / 2.0
		ic.temp = ev.eff.get("temp", false)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.scale = Vector2.ONE * _tray_k()
		ic.modulate.a = 0.0  # (it shows when its comet lands)
		var c := _tray_center(base_k + i)
		ic.position = c - ic.size / 2.0
		scr._stock_row.add_child(ic)
		_pending.append(ic)
		dests.append({"body": scr._stock_row.global_position + c, "row": scr._stock_row.global_position + c, "el": els[i], "px": FightScreen.BAG_PX * _tray_k(), "ghost": false})  # (no copy on top: the real one shows behind the tray's front wall)
		# (SpellFx._draw_fx: the i-th comet lands 0.13 s after the one before it, 0.6 s after it set off; it materializes there and this Essence takes over)
		var tw := ic.create_tween()
		tw.tween_interval(i * 0.13 + 0.62)
		tw.tween_callback(func() -> void: scr._h_anim._ball_sound("hit", -9.0, randf_range(1.05, 1.2)))
		tw.tween_property(ic, "modulate:a", 1.0, 0.25)
	return SpellFx.play(scr._fx, "draw", ev.eff, from, dests, Color.WHITE, Vector2.ZERO, scr._h_anim._shake, scr._h_anim._hitstop)


## New balls of the Bag (rolled: [[icon, place, uid]]) come out of the machine. See the block comment above.
## The first hand of a fight: one Essence of each element is in the Bag already when the fight opens; only the rest come out of the machine.
func _puppet_launch(balls: Array) -> void:
	scr._launching += 1
	scr._tube_prep = true
	balls.sort_custom(func(a, b): return a[1].x < b[1].x)
	var first_hand := not scr._spawned_once
	var spawn := Time.get_ticks_msec() < scr._turn_batch_until or first_hand
	scr._keep_bag_order = not spawn  # (a spawn: when its balls are all in, the Bag sorts itself once; a bonus / refund: it keeps its order, the new balls stay at the back)
	scr._turn_batch_until = 0
	scr._spawned_once = true
	var from_pt := scr._bonus_from
	scr._bonus_from = Vector2.INF
	for b in balls:
		var hidden_ic: ElementIcon = b[0]
		hidden_ic.set_meta("rolling", true)
		hidden_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hidden_ic.modulate.a = 0.0
		hidden_ic.position = Vector2(scr._machine.port_center().x + 400.0, PuppetLayout.AXIS_Y - FightScreen.BAG_PX / 2.0)  # (out of the way)
	# who is who. The first hand: one of each element is already in the Bag ("preset"). At a spawn, a ball whose twin lies in the tray (a spell gave it "for next
	# turn") comes from the tray ("tray"); the first three of the others come out of the reels ("reel"); the rest pop over the top funnel ("extra").
	var n := balls.size()
	var role: Array = []
	role.resize(n)
	role.fill("extra")
	if first_hand and not scr.fight.no_release:  # (the marble fight: no free marble of each colour, the Bag starts empty and all 3 come out of the reels, then the lever is pulled again for next turn: the user 2026-11-29)
		for el in ["F", "W", "A"]:
			for j in n:
				if role[j] == "extra" and balls[j][0].el == el:
					role[j] = "preset"
					break
	var twin_of := {}
	if spawn:
		var pool: Array = _pending.filter(func(c): return is_instance_valid(c) and int(c.get_meta("for_turn", scr.fight.turn)) <= scr.fight.turn)  # (not the ones already lying there for the turn after)
		for j in n:
			if role[j] != "extra":
				continue
			for k in pool.size():
				if pool[k].el == balls[j][0].el:
					twin_of[j] = pool[k]
					pool.remove_at(k)
					role[j] = "tray"
					break
	var reel_of := {}  # ball index -> reel
	if spawn:
		var r_i := 0
		for j in n:
			if role[j] == "extra" and r_i < 3:
				role[j] = "reel"
				reel_of[j] = r_i
				r_i += 1
	# The balls come out of the port one after another and cannot pass each other: the first out gets the home furthest left, the next the next one, and so on. The
	# Essence already in the Bag take the first homes; then the reels' balls, then the tray's, then the rest (the order they come out in). Which Essence is which does
	# not change; the ones that swapped homes slide into their types after (_resort_bag).
	var homes: Array = balls.map(func(b): return b[1])
	homes.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var slots_in_order: Array = []  # the places in _bag_order the batch holds
	var batch_uids: Array = balls.map(func(b): return b[2])
	for k in scr._bag_order.size():
		if scr._bag_order[k] in batch_uids:
			slots_in_order.append(k)
	var order: Array = []
	for want in ["preset", "reel", "tray", "extra"]:
		var group: Array = []
		for j in n:
			if role[j] == want:
				group.append(j)
		if want == "reel":
			group.sort_custom(func(a, b): return reel_of[a] < reel_of[b])
		order.append_array(group)
	for k in n:
		var j: int = order[k]
		var uid_j: int = balls[j][2]
		balls[j][1] = homes[k]
		scr._bag_target[uid_j] = homes[k]
		if is_instance_valid(balls[j][0]):
			(balls[j][0] as Control).set_meta("goal", homes[k])
		if k < slots_in_order.size():
			scr._bag_order[slots_in_order[k]] = uid_j
	# the first hand's one of each element: in its place at once, no trip through the machine
	for j in n:
		if role[j] == "preset" and is_instance_valid(balls[j][0]):
			var pic: ElementIcon = balls[j][0]
			pic.remove_meta("rolling")
			pic.mouse_filter = Control.MOUSE_FILTER_STOP
			pic.position = balls[j][1]
			pic.rotation = 0.0
			pic.scale = Vector2.ONE
			pic.modulate.a = 1.0
	# the machine is on the HUD: when the HUD is still below the screen (the fight is being set up) it waits
	while (scr._h_hud._hud_hidden() or not scr._machine_ready) and _screen_alive():
		await FightWait.frame(scr)
	if not _screen_alive() or scr._machine == null:
		scr._launching -= 1
		scr._tube_prep = false
		return
	if spawn:
		var finals: Array = []
		for j in order:
			if role[j] == "reel":
				finals.append(balls[j][0].el)
		while scr._machine.busy and _screen_alive():  # (the reels are still rolling next turn's draw: wait for them)
			await FightWait.frame(scr)
		if scr._reel_shown.is_empty():  # the first hand of a fight: nothing was rolled yet, so the lever is pulled now
			if not finals.is_empty():
				await _roll_reels(finals)
		elif finals != scr._reel_shown:  # (what spawns is not what the reels showed: they show what really spawns)
			scr._machine.set_faces(finals, true)
			await FightWait.seconds(scr, 0.25)
		scr._reel_shown = []
		scr._reels_armed = false
	var gap := 0.26  # (the orbs run one after another, 160 px apart)
	if UiSkin.is_dec9_arc():
		_launch_dec9_arc_physics(balls, order, role, twin_of, from_pt, spawn)
		return
	var emerge: Array = []  # seconds from now until each ball comes up out of the port
	emerge.resize(n)
	emerge.fill(0.0)
	var tray_k := 0
	var extra_k := 0
	var n_tray := role.count("tray")
	# New UI: the balls come up out of the circle one after another, `gap` apart whatever way each one took (the next only starts when the one before has rolled away)
	var nu_next := [0.0]
	var pick_delay := func(_default_d: float, mode: String, from_local: Vector2) -> float:
		var rt := _slot_route_time(mode, from_local)
		var e: float = maxf(nu_next[0], rt)
		nu_next[0] = e + gap
		return e - rt
	for j in order:
		var ic = balls[j][0]  # (untyped: it may have been freed while the reels spun, e.g. the tutorial moved on)
		if not is_instance_valid(ic) or role[j] == "preset":
			continue
		if role[j] == "reel":  # (the real ball falls from behind the cabinet into the bottom funnel; the faces on the reels are only pictures and stay until the next roll)
			var rc: Vector2 = scr._machine.reel_center(reel_of[j])
			emerge[j] = _slot_route(ic, pick_delay.call(reel_of[j] * gap, "reel", rc), "reel", rc)
		elif role[j] == "tray":  # it goes down with the others: it slips off the tray into the funnel (the real ball takes over from the one lying there)
			var lying = twin_of[j]  # (untyped: it may have been freed meanwhile)
			_pending.erase(lying)
			var at: Vector2 = (lying.position + lying.size / 2.0) if is_instance_valid(lying) else scr._machine.funnel_top_mouth()
			var d: float = pick_delay.call(0.45 + tray_k * gap, "tray", at)
			tray_k += 1
			scr.get_tree().create_timer(d).timeout.connect(func() -> void:
				if is_instance_valid(lying):
					lying.queue_free())
			emerge[j] = _slot_route(ic, d, "tray", at)
		else:
			var d0 := (0.45 + (n_tray + extra_k) * gap) if spawn else extra_k * gap
			extra_k += 1
			if from_pt != Vector2.INF and not spawn:
				var fl := from_pt - scr._stock_row.global_position
				emerge[j] = _slot_route(ic, pick_delay.call(d0, "from", fl), "from", fl)
			else:
				emerge[j] = _slot_route(ic, pick_delay.call(d0, "pop", Vector2.ZERO), "pop")
	var port_x: float = scr._machine.port_center().x - FightScreen.BAG_PX / 2.0
	var last_emerge := 0.0
	var rollers: Array = []  # (the balls that roll in; the ones already in the Bag don't)
	for j in order:
		if role[j] != "preset":
			rollers.append(balls[j])
	var nu_b := _nu_brake(port_x, rollers.map(func(b): return b[1])) if not rollers.is_empty() else 0.0
	for r in rollers.size():
		var j: int = balls.find(rollers[r])
		last_emerge = maxf(last_emerge, float(emerge[j]))
		last_emerge = maxf(last_emerge, _nu_roll(rollers[r][0], rollers[r][1], float(emerge[j]), port_x, nu_b, FightScreen.NU_TUBE_SPEED))
	_tube_hold_until = Time.get_ticks_msec() + int((last_emerge + 1.0) * 1000.0)  # the reels show the next draw again a second after the last ball is out
	scr._tube_prep = false
	scr._machine.busy = false  # (the faces of the reels are on their way out)
	scr._launching -= 1
	_sync_tube()  # (it waits for _tube_hold_until)
	if spawn:
		_roll_next_on_reels(last_emerge)  # (as soon as these balls are in the Bag, the lever is pulled for the next turn's draw)
	if rollers.is_empty():
		scr._h_hud._resort_bag()  # (nothing rolled: nothing else will sort the Bag)


## Dec 9 arc physics launch: orbs travel hidden inside the curved brass pipe (with brass tube rolling SFX), then pop out
## of the left outlet hole and roll rightward as 1D billiard rigid bodies (never overlapping, elastic clack collisions)
## collecting on the right side of the tray. Only once rolling finishes does _resort_bag() sort them by color.
func _launch_dec9_arc_physics(balls: Array, order: Array, role: Array, twin_of: Dictionary, from_pt: Vector2, spawn: bool) -> void:
	if _tray_phys == null or not is_instance_valid(_tray_phys):
		_tray_phys = _TrayPhysics.new()
		scr._stock_row.add_child(_tray_phys)
	_tray_phys.configure(self)
	var rollers: Array = []
	var new_uids := {}
	for j in order:
		if role[j] != "preset" and is_instance_valid(balls[j][0]):
			rollers.append(j)
			new_uids[int(balls[j][2])] = true
	if rollers.is_empty():
		scr._tube_prep = false
		scr._machine.busy = false
		scr._launching = maxi(0, scr._launching - 1)
		scr._h_hud._resort_bag()
		return

	_tray_phys.sync_existing(scr, new_uids)
	var was_active := _tray_phys.active
	if not was_active:
		scr._launching += 1  # held until _tray_phys._finish() completes
	_tray_phys.pending_emerge += rollers.size()

	var stagger := 0.24
	var tube_dur := 0.42
	var m := scr._machine
	var mouth := m.funnel_top_mouth()
	var last_emerge := 0.0
	for r_idx in rollers.size():
		var j: int = rollers[r_idx]
		var ic: ElementIcon = balls[j][0]
		var uid: int = int(balls[j][2])
		var r_kind := String(role[j])
		var pre_delay := float(r_idx) * stagger
		var fly_dur := 0.0
		# Hide the orb while it enters the pipe; bonus/tray orbs first hop into the top funnel
		ic.visible = false
		ic.modulate.a = 0.0
		if r_kind == "tray":
			fly_dur = 0.18
			var lying: Variant = twin_of.get(j, null)
			_pending.erase(lying)
			var at: Vector2 = (lying.position + lying.size / 2.0) if is_instance_valid(lying) else mouth
			scr.get_tree().create_timer(pre_delay).timeout.connect(func() -> void:
				if is_instance_valid(lying):
					lying.queue_free()
				if is_instance_valid(ic):
					ic.visible = true
					ic.modulate.a = 1.0
					ic.scale = Vector2.ONE * _tray_k()
					ic.position = at - ic.size * 0.5
					var tw := ic.create_tween()
					tw.tween_property(ic, "position", mouth - ic.size * 0.5, fly_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
					tw.parallel().tween_property(ic, "scale", Vector2.ONE * _ball_k(), fly_dur)
					tw.tween_callback(func() -> void:
						if is_instance_valid(ic):
							ic.visible = false))
		elif r_kind == "extra" and from_pt != Vector2.INF and not spawn:
			fly_dur = 0.42
			var fl := from_pt - scr._stock_row.global_position
			scr.get_tree().create_timer(pre_delay).timeout.connect(func() -> void:
				if is_instance_valid(ic):
					ic.visible = true
					ic.modulate.a = 1.0
					ic.scale = Vector2.ONE * 0.4
					var half := ic.size * 0.5
					var tw := ic.create_tween()
					tw.tween_method(func(u: float) -> void:
						if is_instance_valid(ic):
							var e := u * u * (3.0 - 2.0 * u)
							ic.position = fl.lerp(mouth, e) + Vector2(0.0, -100.0 * sin(u * PI)) - half
							ic.rotation = -u * TAU * 1.4
							ic.scale = Vector2.ONE * lerpf(0.4, _ball_k(), minf(1.0, u * 2.0)), 0.0, 1.0, fly_dur)
					tw.tween_callback(func() -> void:
						if is_instance_valid(ic):
							ic.visible = false))

		var enter_pipe_at := pre_delay + fly_dur
		var emerge_at := enter_pipe_at + tube_dur
		last_emerge = maxf(last_emerge, emerge_at)

		# Play hidden brass-pipe rolling SFX as each orb enters the curved brass tube
		scr.get_tree().create_timer(enter_pipe_at).timeout.connect(func() -> void:
			if _screen_alive():
				_tube_glint(ic.el, tube_dur * 0.65)
				var tsfx := "sfx_brass_tube_roll" if Audio.has_sfx("sfx_brass_tube_roll") else "sfx_tube_roll_loop"
				Audio.play(tsfx, -5.0, randf_range(0.94, 1.07)))

		# Pop up out of the left outlet hole and launch rightward with billiard physics
		var launch_spd := randf_range(430.0, 500.0)
		scr.get_tree().create_timer(emerge_at).timeout.connect(func() -> void:
			if _screen_alive() and is_instance_valid(_tray_phys):
				_tray_phys.emerge_orb(ic, uid, launch_spd)
			elif is_instance_valid(_tray_phys):
				_tray_phys.pending_emerge = maxi(0, _tray_phys.pending_emerge - 1))

	_tube_hold_until = Time.get_ticks_msec() + int((last_emerge + 1.4) * 1000.0)
	scr._tube_prep = false
	scr._machine.busy = false
	scr._launching = maxi(0, scr._launching - 1)
	_sync_tube()
	if spawn:
		_roll_next_on_reels(last_emerge + 0.6)


## A soft light in the orb's colour that runs down the brass tube, so you see it travel from the machine to the hole.
func _tube_glint(el: String, dur: float) -> void:
	var g := Node2D.new()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	g.material = mat
	scr._stock_row.add_child(g)
	var col: Color = ElementIcon.GLOW.get(el, Color(1.0, 0.85, 0.55))
	var at := [0.0]
	g.draw.connect(func() -> void:
		for k in 4:  # (the head and a short fading tail)
			var u: float = at[0] - k * 0.09
			if u < 0.0 or u > 1.0:
				continue
			var path: Array = DecHud.D9A_TUBE_PATH
			var f := u * (path.size() - 1)
			var i := mini(int(f), path.size() - 2)
			var p: Vector2 = path[i].lerp(path[i + 1], f - i)
			var fade := clampf((780.0 - p.y) / 14.0, 0.0, 1.0) * (1.0 - k * 0.22)
			var q := p - scr._stock_row.global_position
			var r := 19.0 - k * 2.5
			g.draw_texture_rect(Vfx.glow_tex(), Rect2(q - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(col.r, col.g, col.b, 0.75 * fade))
			if k == 0:
				g.draw_texture_rect(Vfx.glow_tex(), Rect2(q - Vector2(8, 8), Vector2(16, 16)), false, Color(1.0, 0.9, 0.7, 0.7 * fade)))
	var tw := g.create_tween()
	tw.tween_method(func(u: float) -> void:
		at[0] = u
		g.queue_redraw(), 0.0, 1.3, dur * 1.3)
	tw.tween_callback(g.queue_free)


## ---- New UI: the Essence of the machine run straight out of the tube into the Bag tray ----------------------------------------------------------------------------
## The machine is the Puppet one (see SlotMachine, with `straight`): its Essence fall to the tube's row and run straight left through the tube; out of its mouth they go on along
## the Bag tray at the same speed and slow to a stop at their places (_nu_roll). The Bag is not re-sorted: new orbs stay after the ones that are there.


## How long the last stretch of a launch's rolls is (the same for all of them, see _nu_roll): never more than 1.6 times the shortest way.
func _nu_brake(from_x: float, homes: Array) -> float:
	var shortest := 99999.0
	for h in homes:
		shortest = minf(shortest, absf(from_x - float(h.x)))
	return clampf(shortest * 1.6, 24.0, FightScreen.NU_ROLL_BRAKE)


## One orb rolls from `from_x` to `home` (the places along the Bag strip, so only x changes), `delay` seconds from now. Its speed is a smooth start, a steady run and a
## smooth stop, and it spins by the distance it covers (whole turns, so it lies upright). Supports both right-to-left (New UI / Dec 1..8) and left-to-right (Dec 9).
## Returns when it is in place (seconds from now).
func _nu_roll(ic: ElementIcon, home: Vector2, delay: float, from_x: float, b: float, v0 := 0.0) -> float:
	var delta := from_x - home.x
	var r0 := absf(delta)
	var dir := 1.0 if delta >= 0.0 else -1.0
	scr._launching += 1
	var tw := ic.create_tween()
	tw.tween_interval(delay)
	var dur := 0.0
	if r0 > 1.0:
		var v := v0 if v0 > 0.0 else FightScreen.NU_ROLL_SPEED  # (v0: it comes in already running at that speed, no start-up)
		var a := 0.0 if v0 > 0.0 else FightScreen.NU_ROLL_ACCEL
		var big := r0 + b / 2.0  # (where the "head" starts: soft(big) = r0, so the orb starts exactly where it stands)
		dur = big / v if a == 0.0 else ((a / 2.0 + big / v) if big >= v * a / 2.0 else sqrt(2.0 * a * big / v))
		var turns := roundf(r0 / (PI * FightScreen.BAG_PX))
		tw.tween_callback(func() -> void:
			if is_instance_valid(ic):
				ic.modulate.a = 1.0
				ic.position.x = from_x
				scr._h_anim._ball_sound("roll", -8.0, randf_range(0.95, 1.05)))
		tw.tween_method(func(u: float) -> void:
			if not is_instance_valid(ic):
				return
			var s := v * u if a == 0.0 else (v * u * u / (2.0 * a) if u < a else v * (u - a / 2.0))
			var r := maxf(0.0, big - s)
			var soft := r * r / (2.0 * b) if r < b else r - b / 2.0
			ic.position.x = home.x + dir * soft
			ic.rotation = -dir * TAU * turns * clampf(1.0 - soft / r0, 0.0, 1.0), 0.0, dur, dur)
	tw.tween_callback(func() -> void:
		scr._launching -= 1
		if is_instance_valid(ic):
			ic.modulate.a = 1.0
			ic.rotation = 0.0
			ic.position = home
			ic.remove_meta("rolling")
			ic.mouse_filter = Control.MOUSE_FILTER_STOP
			scr._h_anim._ball_sound("hit", -6.0, randf_range(0.95, 1.08))
		if scr._launching == 0:
			scr._h_hud._resort_bag())
	return delay + dur
