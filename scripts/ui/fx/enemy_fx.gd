class_name EnemyFx
extends RefCounted
## How each enemy hits you (the user 2026-11-30: "the animation should match what the enemy IS: a bear would have claws,
## the Fireling would not"). Every enemy has a style; each style is its own show, in three beats like any good attack:
## the warning (the puppet rears back or rises while its colour gathers on it: FightAnim._foe_strike), the strike that
## crosses from the stage to your chant (a fireball, a glob, hail, a lightning bolt...) or lands on it (claws, jaws, a
## slam), and the impact. Elements borrow the textured card effects (CardFx), so an Ember's fire is your Spark's fire.
## strike() returns the time until the blow lands, like SpellFx.play(); positions are the screen's (as SpellFx's).

const STYLE := {
	"rolling_bear": "claw", "enraged_bear": "claw", "yeti": "claw", "scav_vulture": "claw", "yin_yang_beast": "claw",
	"yin_yang_clone": "claw", "pickpocket_imp": "claw",
	"leech_bat": "bite", "cinder_hound": "bite", "rot_snake": "bite", "scav_rat": "bite", "scav_hyena": "bite",
	"bog_fish": "bite", "mimic_chest": "bite", "spiderling_a": "bite", "spiderling_b": "bite",
	"ashling": "fire", "triplet_fire": "fire", "mob_torch": "fire", "forge_spirit": "fire", "forge_spirit_b": "fire",
	"sentinel": "fire", "dragon_head": "fire", "wyvern_fireball": "fire", "dragon_fireball": "fire",
	"iceling": "ice", "frost_hex": "ice", "last_winter": "ice", "blue_sentinel": "ice", "wyvern_head": "ice",
	"zephling": "wind", "gale_sprite": "wind", "triplet_air": "wind",
	"storm_imp": "storm", "storm_rider": "storm",
	"puddle_slime": "water", "tidecaller": "water", "triplet_water": "water", "tide_colossus": "water",
	"purple_slime": "slime", "green_slime": "slime", "yellow_slime": "slime", "giant_slime": "slime", "greenseer": "slime",
	"last_gasp_spore": "slime", "spider_cocoon": "slime",
	"winged_tortoise": "slam", "stone_knight": "slam", "warded_golem": "slam", "anxious_armadillo": "slam",
	"shield_bearer": "slam", "scav_beetle": "slam", "lockwarden": "slam", "dragon_tail": "slam", "wyvern_tail": "slam",
	"tomato_knight": "blade", "mad_soldier": "blade", "headless_horseman": "blade", "samurai_retainer": "blade",
	"mirror_knight": "blade", "woodcutter": "blade",
	"mob_pitchfork": "stab",
	"mob_slingshot": "shot",
	"bramble_back": "thorn", "tree_dweller": "thorn", "briar_hedge": "thorn", "bramble_matron": "thorn",
	"mirror_fairy": "magic", "mirror_wisp": "magic", "invoker": "magic", "inverter": "magic", "corrector": "magic",
	"veiled_eyes": "shadow", "necromancer": "shadow", "echo_wraith": "shadow", "void_archon": "shadow",
	"hush_moth": "moth",
	"pianist": "music",
}

## Each style's colour; some enemies have their own (OWN_COL).
const COL := {
	"claw": Color(1.0, 0.86, 0.72), "bite": Color(1.0, 0.25, 0.25), "fire": Color(1.0, 0.5, 0.15), "ice": Color(0.6, 0.88, 1.0),
	"wind": Color(0.8, 1.0, 0.92), "storm": Color(1.0, 0.95, 0.55), "water": Color(0.3, 0.65, 1.0), "slime": Color(0.5, 0.95, 0.25),
	"slam": Color(1.0, 0.85, 0.6), "blade": Color(0.9, 0.93, 1.0), "stab": Color(1.0, 0.9, 0.7), "shot": Color(0.85, 0.7, 0.5),
	"thorn": Color(0.55, 0.85, 0.3), "magic": Color(0.8, 0.6, 1.0), "shadow": Color(0.6, 0.3, 0.9), "moth": Color(1.0, 0.85, 0.55),
	"music": Color(1.0, 0.6, 0.85), "hit": Color(1.0, 0.85, 0.7),
}
const OWN_COL := {
	"purple_slime": Color(0.75, 0.4, 1.0), "yellow_slime": Color(1.0, 0.85, 0.25), "giant_slime": Color(0.45, 0.9, 0.3),
	"cinder_hound": Color(1.0, 0.45, 0.15), "rot_snake": Color(0.55, 0.9, 0.25), "yeti": Color(0.75, 0.92, 1.0),
	"leech_bat": Color(0.95, 0.15, 0.3), "mirror_fairy": Color(0.85, 0.75, 1.0), "sentinel": Color(1.0, 0.35, 0.25),
	"spider_cocoon": Color(0.92, 0.92, 0.85), "last_gasp_spore": Color(0.7, 0.8, 0.35),
}

## The styles that reach you by flying across (the puppet throws, it doesn't lunge as far), and the ones that rise
## and come down rather than rear back.
const RANGED := ["fire", "ice", "storm", "water", "slime", "shot", "magic", "shadow", "moth", "music", "wind"]
const RISE := ["slam"]


static func style_of(id: String) -> String:
	return String(STYLE.get(id, "hit"))


static func color_of(id: String) -> Color:
	return OWN_COL.get(id, COL.get(style_of(id), COL.hit))


static func _jit(r: float) -> Vector2:
	return Vector2(randf_range(-r, r), randf_range(-r, r))


static func _dest(at: Vector2) -> Dictionary:
	return {"body": at, "row": at, "feet": at + Vector2(0, 40), "rect": Rect2(at - Vector2(180, 50), Vector2(360, 100))}


## The blow itself, from the enemy (`from`) to your chant (`to`): `n` its damage, `heavy` 0..1 how big that is for you.
## Returns the seconds until it lands.
static func strike(layer: Control, id: String, from: Vector2, to: Vector2, n: int, heavy: float, shake: Callable, stop: Callable) -> float:
	var land := _show(layer, id, from, to, n, heavy, shake, stop)
	VfxAtmos.after(layer, style_of(id), to, color_of(id), 1.0 + 0.35 * heavy, land)
	return land


static func _show(layer: Control, id: String, from: Vector2, to: Vector2, n: int, heavy: float, shake: Callable, stop: Callable) -> float:
	var st := style_of(id)
	var col := color_of(id)
	var k := 1.0 + 0.5 * heavy
	var v := Vfx.make(layer, 72)
	v.shaker = shake
	v.stopper = stop
	var d := [_dest(to)]
	match st:
		"claw":
			return _claw(v, to, col, k)
		"bite":
			return _bite(v, to, col, k)
		"fire":
			return CardFx.play(layer, "fire_storm" if heavy > 0.5 else "spark", from, d, to, to, n, shake, stop)
		"ice":
			return CardFx.play(layer, "hail", from, d, to, to, n, shake, stop)
		"wind":
			return CardFx.play(layer, "thousand_cuts", from, d, to, to, n, shake, stop)
		"water":  # (not your whole-screen Geyser: it buried the Bag and halved the frame rate)
			var wet := CardFx.play(layer, "water_gun", from, d, to, to, n, shake, stop)
			if heavy > 0.5:
				v.splash(to, Vector2.UP, col, 1.2, wet, false)
			return wet
		"storm":
			return _lightning(v, from, to, col, k)
		"slime":
			return _glob(v, from, to, col, k)
		"slam":
			return _slam(v, to, col, k)
		"blade":
			return _cleave(v, from, to, col, k)
		"stab":
			return _thrust(v, from, to, col, k)
		"shot":
			return _pebble(v, from, to, col, k)
		"thorn":
			return _thorns(v, from, to, col, k)
		"magic", "shadow", "music":
			return _arcane(v, from, to, col, k, st)
		"moth":
			return CardFx.play(layer, "moth_to_flame", from, d, to, to, n, shake, stop)
	return _thud(v, to, col, k)


# ------------------------------------------------------------------ the shows

## Claws: three tearing rakes across your chant, one after another, white-hot in the middle, leaving glowing gashes.
static func _claw(v: Vfx, at: Vector2, col: Color, k: float) -> float:
	var ang := deg_to_rad(randf_range(-62.0, -48.0)) * (1.0 if randf() < 0.5 else -1.0)
	var dir := Vector2.from_angle(ang)
	var side := dir.orthogonal()
	var reach := 250.0 * k
	for i in 3:
		var off := side * (i - 1) * 38.0 * k + dir * (i - 1) * 10.0
		var a := at + off - dir * reach * 0.5
		var b := at + off + dir * reach * 0.5
		var dl := i * 0.045
		v.slash(a, b, Color(col, 0.95), 0.32, 30.0 * k, dl)
		v.slash(a + dir * 12.0, b - dir * 12.0, Color.WHITE, 0.16, 10.0 * k, dl)
		v.slash(a, b, Color(0.85, 0.08, 0.06, 0.8), 0.9, 9.0 * k, dl + 0.06)  # (the gash, burning red, lingers)
		for s in v.burst(at + off, 10, col.lerp(Color.WHITE, 0.4), Vector2(200, 520), Vector2(0.2, 0.45), Vector2(3, 6), Vfx.SPARK, dl, PI * 0.5, ang):
			s.grav = Vector2(0, 700)
	v.glow(at, 300.0 * k, Color(col, 0.6), 0.45)
	v.glow(at, 120.0 * k, Color.WHITE, 0.12)
	v.flare(at, 420.0 * k, Color(col, 0.8), 0.25)
	v.hitstop(0.05 + 0.04 * (k - 1.0))
	v.shake(9.0 * k, 0.05)
	v.shake(6.0 * k, 0.1)
	return 0.0


## Jaws: two rows of fangs close on your chant from above and below and meet with a crunch.
static func _bite(v: Vfx, at: Vector2, col: Color, k: float) -> float:
	var t := 0.15
	var gap := 110.0 * k
	# the open maw: a dark mouth with a red glow deep in it
	var maw := v.part(at, Vector2.ZERO, Color(0.08, 0.0, 0.02, 0.75), t + 0.12, 150.0 * k)
	maw.add = false
	maw.aspect = 0.55
	maw.size1 = 60.0 * k
	v.glow(at, 200.0 * k, Color(col, 0.45), t + 0.1)
	for row: float in [-1.0, 1.0]:
		for i in 5:
			var u := (i - 2.0) / 2.0
			var fang := 62.0 * k * (1.25 - absf(u) * 0.45)
			var base: float = row * (gap + 26.0 * (1.0 - u * u))
			var p0 := at + Vector2(u * 120.0 * k, base)
			var p1 := at + Vector2(u * 104.0 * k, row * (fang * 0.15))
			for layer in 2:  # (an ivory fang over a darker one, a little wider: it reads at any size)
				var f := v.part(p0, (p1 - p0) / t, Color(1.0, 0.97, 0.9) if layer == 1 else Color(0.35, 0.18, 0.14), t + 0.1, fang * (1.0 if layer == 1 else 1.12), Vfx.THORN)
				f.rot = PI / 2.0 if row < 0.0 else -PI / 2.0
				f.spin = 0.0
				f.drag = 0.0
				f.size1 = f.size0
				f.add = false
				f.hold = 0.85
		v.slash(at + Vector2(-170 * k, row * gap * 0.9), at + Vector2(170 * k, row * gap * 0.9), Color(col, 0.6), t + 0.06, 22.0 * k)
	var hit := at
	v.glow(hit, 160.0 * k, Color.WHITE, 0.14, t)
	v.glow(hit, 320.0 * k, Color(col, 0.6), 0.5, t)
	v.ring(hit, 10.0, 200.0 * k, Color(col.lerp(Color.WHITE, 0.3), 0.9), 0.35, 8.0, t)
	for dr in v.burst(hit, 22, col, Vector2(160, 480), Vector2(0.45, 0.8), Vector2(5, 9), Vfx.DROP, t, PI * 1.1, PI / 2.0):
		dr.grav = Vector2(0, 1100)
		dr.size1 = dr.size0
	v.emit(Vector2.ZERO, t, 0.0, Callable(), func(vv: Vfx, _a: Vector2) -> void:
		vv.hitstop(0.06 + 0.04 * (k - 1.0))
		vv.shake(11.0 * k))
	return t


## A bolt of lightning from the enemy into your chant: it forks, flashes the whole stage and leaves crackling arcs.
static func _lightning(v: Vfx, from: Vector2, to: Vector2, col: Color, k: float) -> float:
	var t := 0.12
	v.glow(from, 160.0, Color(col, 0.8), 0.3)
	v.beam(from, to, Color(col, 0.55), 0.35, 26.0 * k, 34.0, t)
	v.beam(from, to, Color.WHITE, 0.22, 7.0 * k, 34.0, t)
	v.beam(from.lerp(to, 0.5), to + Vector2(randf_range(-160, 160), 40), Color(col, 0.7), 0.2, 5.0, 26.0, t + 0.03)
	v.flash(Color(col, 0.22), 0.2, t)
	v.glow(to, 380.0 * k, Color(col, 0.7), 0.5, t)
	v.flare(to, 520.0 * k, Color.WHITE, 0.3, t)
	v.ring(to, 10.0, 220.0 * k, col, 0.35, 10.0, t)
	v.burst(to, 34, Color.WHITE, Vector2(300, 900), Vector2(0.15, 0.35), Vector2(3, 6), Vfx.SPARK, t)
	for i in 4:
		var a := to + _jit(60)
		v.beam(a, a + _jit(110), Color(col, 0.9), 0.12, 3.0, 18.0, t + 0.1 + i * 0.07)
	v.emit(Vector2.ZERO, t, 0.0, Callable(), func(vv: Vfx, _a: Vector2) -> void:
		vv.hitstop(0.06)
		vv.shake(10.0 * k))
	return t


## A slime's glob: lobbed high, wobbling and dripping on the way, it splats over your chant and drips down.
static func _glob(v: Vfx, from: Vector2, to: Vector2, col: Color, k: float) -> float:
	var dur := 0.5
	var it := v.move(from, to, dur, 300.0, col, 46.0 * k, 0.0,
		func(vv: Vfx, m: Vfx.Item, _d: float) -> void:
			var body := vv.part(m.pos, Vector2.ZERO, Color(col.darkened(0.35), 0.9), 0.05, 34.0 * k, Vfx.BUBBLE)  # (the glob itself: matter, not just light)
			body.size1 = body.size0
			body.add = false
			var g := vv.part(m.pos + _jit(6), _jit(20), Color(col, 0.55), 0.35, 40.0 * k)
			g.size1 = 6.0
			if randf() < 0.5:
				var dr := vv.part(m.pos + _jit(8), Vector2(randf_range(-30, 30), 60), col.lightened(0.2), 0.6, randf_range(6, 10), Vfx.DROP)
				dr.grav = Vector2(0, 900)
				dr.size1 = dr.size0,
		func(vv: Vfx, at: Vector2) -> void:
			vv.glow(at, 170.0 * k, Color(col.lerp(Color.WHITE, 0.6), 0.9), 0.18)
			vv.glow(at, 340.0 * k, Color(col, 0.6), 0.7)
			vv.ring(at + Vector2(0, 30), 10.0, 240.0 * k, col, 0.5, 14.0, 0.0, 0.35)
			for i in 36:
				var ang := randf_range(-PI, 0.0)
				var dr := vv.part(at + _jit(10), Vector2.from_angle(ang) * randf_range(220, 600) * k, col.lerp(Color.WHITE, randf() * 0.3), randf_range(0.5, 0.9), randf_range(6, 11), Vfx.DROP)
				dr.grav = Vector2(0, 1300)
				dr.size1 = dr.size0
			for i in 6:
				var b := vv.part(at + _jit(70), Vector2(randf_range(-20, 20), randf_range(-60, -20)), Color(col, 0.8), randf_range(0.8, 1.4), randf_range(8, 14), Vfx.BUBBLE)
				b.wobble = 20.0
			vv.hitstop(0.045)
			vv.shake(8.0 * k))
	it.swoop = false
	return dur


## A heavy body comes down: a flash, a shockwave flattened along the floor, dust thrown sideways and bits of rubble.
static func _slam(v: Vfx, at: Vector2, col: Color, k: float) -> float:
	v.glow(at, 150.0 * k, Color.WHITE, 0.14)
	v.glow(at, 380.0 * k, Color(col, 0.55), 0.55)
	v.ring(at + Vector2(0, 20), 20.0, 330.0 * k, Color(col, 0.95), 0.45, 16.0, 0.0, 0.3)
	v.ring(at + Vector2(0, 20), 10.0, 220.0 * k, Color.WHITE, 0.3, 6.0, 0.04, 0.3)
	v.flare(at, 600.0 * k, Color(col, 0.7), 0.22)
	for side in [-1.0, 1.0]:
		for s in v.burst(at + Vector2(side * 30, 20), 9, Color(0.55, 0.5, 0.45, 0.75), Vector2(140, 380) * k, Vector2(0.6, 1.1), Vector2(26, 44), Vfx.SMOKE, 0.0, 0.5, PI if side < 0.0 else 0.0):
			s.drag = 3.0
			s.size1 = s.size0 * 1.8
	for r in v.burst(at, 18, Color(0.45, 0.38, 0.32), Vector2(260, 700) * k, Vector2(0.5, 0.9), Vector2(6, 12), Vfx.SHARD, 0.0, PI * 0.9, -PI / 2.0):
		r.grav = Vector2(0, 1500)
		r.spin = randf_range(-14, 14)
		r.size1 = r.size0
	v.hitstop(0.08 + 0.05 * (k - 1.0))
	v.shake(16.0 * k)
	return 0.0


## A blade: a great crescent swept off the enemy's swing crosses the stage and cleaves through your chant.
static func _cleave(v: Vfx, from: Vector2, to: Vector2, col: Color, k: float) -> float:
	var t := 0.16
	var dir := (to - from).normalized()
	var side := dir.orthogonal()
	var it := v.move(from, to, t, 30.0, col, 0.0, 0.0,
		func(vv: Vfx, m: Vfx.Item, _d: float) -> void:
			vv.slash(m.pos - side * 90.0 * k, m.pos + side * 90.0 * k, Color(col, 0.35), 0.12, 18.0 * k),
		func(vv: Vfx, at: Vector2) -> void:
			vv.glow(at, 300.0 * k, Color(col, 0.55), 0.4)
			vv.flare(at, 520.0 * k, Color.WHITE, 0.22)
			vv.burst(at, 26, col.lerp(Color.WHITE, 0.5), Vector2(260, 760), Vector2(0.2, 0.5), Vector2(3, 6), Vfx.SPARK))
	it.accel = true
	return t


## A thrust (a pitchfork, a sting): a fast streak straight at you that pierces with a burst of sparks.
static func _thrust(v: Vfx, from: Vector2, to: Vector2, col: Color, k: float) -> float:
	var t := 0.1
	var a := from.lerp(to, 0.25)
	v.beam(a, to, Color(col, 0.8), 0.22, 16.0 * k, 0.0, 0.0)
	v.beam(a, to, Color.WHITE, 0.14, 5.0, 0.0, 0.0)
	var aim := (to - from).angle()
	v.glow(to, 200.0 * k, Color(col, 0.7), 0.35, t)
	v.ring(to, 6.0, 120.0 * k, Color.WHITE, 0.25, 5.0, t)
	v.burst(to, 24, col.lerp(Color.WHITE, 0.4), Vector2(200, 600), Vector2(0.2, 0.4), Vector2(3, 6), Vfx.SPARK, t, PI * 0.6, aim)
	v.emit(Vector2.ZERO, t, 0.0, Callable(), func(vv: Vfx, _a: Vector2) -> void:
		vv.hitstop(0.04)
		vv.shake(7.0 * k))
	return t


## A slingshot stone: it whistles over in an arc and cracks on your chant in a puff of grit.
static func _pebble(v: Vfx, from: Vector2, to: Vector2, col: Color, k: float) -> float:
	var dur := 0.36
	v.move(from, to, dur, 160.0, col, 12.0, 0.0,
		func(vv: Vfx, m: Vfx.Item, _d: float) -> void:
			var g := vv.part(m.pos, Vector2.ZERO, Color(1, 1, 1, 0.35), 0.18, 8.0)
			g.size1 = 1.0,
		func(vv: Vfx, at: Vector2) -> void:
			vv.glow(at, 140.0, Color.WHITE, 0.12)
			vv.ring(at, 6.0, 120.0 * k, Color(1, 0.95, 0.85), 0.25, 5.0)
			for s in vv.burst(at, 14, col, Vector2(160, 420), Vector2(0.4, 0.7), Vector2(4, 8), Vfx.SHARD, 0.0, PI, -PI / 2.0):
				s.grav = Vector2(0, 1300)
				s.size1 = s.size0
			vv.burst(at, 6, Color(0.7, 0.62, 0.52, 0.6), Vector2(40, 140), Vector2(0.5, 0.9), Vector2(18, 28), Vfx.SMOKE)
			vv.hitstop(0.035)
			vv.shake(6.0 * k))
	return dur


## Thorns: a writhing vine lashes out from the enemy and thorns burst up all around your chant.
static func _thorns(v: Vfx, from: Vector2, to: Vector2, col: Color, k: float) -> float:
	var t := 0.18
	var vine := v.beam(from, to, Color(col.darkened(0.2), 0.9), 0.4, 14.0 * k, 0.0, 0.0)
	vine.wave = 26.0
	for i in 14:
		var ang := -PI / 2.0 + randf_range(-1.2, 1.2)
		var p := to + Vector2(randf_range(-160, 160), randf_range(10, 40))
		var th := v.part(p, Vector2.from_angle(ang) * randf_range(140, 260), col.lerp(Color(0.35, 0.55, 0.2), randf() * 0.5), randf_range(0.45, 0.7), randf_range(14, 24) * k, Vfx.THORN, t + randf() * 0.08)
		th.rot = ang
		th.spin = 0.0
		th.drag = 6.0
		th.size1 = th.size0
	v.glow(to, 280.0 * k, Color(col, 0.55), 0.45, t)
	v.ring(to + Vector2(0, 20), 10.0, 220.0 * k, col, 0.4, 10.0, t, 0.35)
	v.burst(to, 16, Color(0.75, 1.0, 0.5), Vector2(160, 420), Vector2(0.3, 0.6), Vector2(3, 5), Vfx.SPARK, t, PI, -PI / 2.0)
	v.emit(Vector2.ZERO, t, 0.0, Callable(), func(vv: Vfx, _a: Vector2) -> void:
		vv.hitstop(0.045)
		vv.shake(8.0 * k))
	return t


## Magic (and shadow, and the Pianist's music): a sigil turns at the caster, an orb of its colour flies over trailing
## stars (smoke for shadow, notes for music) and bursts into rings and runes.
static func _arcane(v: Vfx, from: Vector2, to: Vector2, col: Color, k: float, st: String) -> float:
	var t0 := 0.14
	v.sigil(from, 90.0, Color(col, 0.9), 0.55, 5, 0.0, 1.0, 1.4)
	v.glow(from, 200.0, Color(col, 0.6), 0.3)
	var shape := Vfx.SMOKE if st == "shadow" else (Vfx.RUNE if st == "music" else Vfx.STAR)
	var dur := 0.38
	var it := v.move(from, to, dur, 120.0, col.lerp(Color.WHITE, 0.3), 20.0 * k, t0,
		func(vv: Vfx, m: Vfx.Item, _d: float) -> void:
			var g := vv.part(m.pos + _jit(6), _jit(30), Color(col, 0.6) if shape != Vfx.SMOKE else Color(0.18, 0.06, 0.25, 0.7), 0.5, randf_range(8, 14) if shape != Vfx.SMOKE else 26.0, shape)
			g.spin = randf_range(-4, 4)
			g.drag = 2.0,
		func(vv: Vfx, at: Vector2) -> void:
			vv.glow(at, 150.0 * k, Color.WHITE, 0.15)
			vv.glow(at, 360.0 * k, Color(col, 0.65), 0.6)
			vv.ring(at, 10.0, 230.0 * k, col, 0.45, 10.0)
			vv.ring(at, 6.0, 140.0 * k, Color.WHITE, 0.28, 4.0, 0.04)
			vv.sigil(at, 120.0 * k, Color(col, 0.8), 0.6, 6, 0.0, 0.45, -1.2)
			vv.burst(at, 18, col.lerp(Color.WHITE, 0.4), Vector2(120, 420), Vector2(0.4, 0.8), Vector2(6, 11), shape if shape != Vfx.SMOKE else Vfx.SPARK)
			if shape == Vfx.SMOKE:
				vv.burst(at, 10, Color(0.15, 0.05, 0.22, 0.75), Vector2(60, 200), Vector2(0.6, 1.1), Vector2(26, 40), Vfx.SMOKE)
			vv.hitstop(0.05)
			vv.shake(8.0 * k))
	it.accel = true
	return t0 + dur


## A plain blow (no style of its own): a hard white impact with a ring and sparks.
static func _thud(v: Vfx, at: Vector2, col: Color, k: float) -> float:
	v.glow(at, 140.0 * k, Color.WHITE, 0.14)
	v.glow(at, 300.0 * k, Color(col, 0.55), 0.45)
	v.ring(at, 10.0, 200.0 * k, col, 0.35, 10.0)
	v.burst(at, 22, col.lerp(Color.WHITE, 0.4), Vector2(220, 640), Vector2(0.2, 0.45), Vector2(3, 6))
	v.hitstop(0.05)
	v.shake(9.0 * k)
	return 0.0
