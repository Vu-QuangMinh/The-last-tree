class_name CardFxPrimitives
extends RefCounted
## Shared visual-effect primitives, ramps, and base context for CardFx.

var v: Vfx
var vb: Vfx  # (behind the enemies: made when first needed, as an empty Vfx frees itself)
var back_layer: Control
var m := "ember"
var kit: Dictionary = {}
var k := 1.0
var quick := false
var big := false
var line := false
var bleed := false  # (its debris is blood: Nila's Blades)



func setup_ctx(p_v: Vfx, p_m: String, p_kit: Dictionary, p_quick: bool, p_big: bool, p_line: bool, p_k: float, p_back: Control, p_bleed: bool) -> void:
	v = p_v
	m = p_m
	kit = p_kit
	quick = p_quick
	big = p_big
	line = p_line
	k = p_k
	back_layer = p_back
	bleed = p_bleed


func bk() -> Vfx:
	if vb == null or not is_instance_valid(vb):
		vb = Vfx.make(back_layer, 0) if back_layer != null else v
		vb.shaker = v.shaker
	return vb


func shape() -> int:
	return int(CardFx.MOTIFS[m][0])


func col() -> Color:
	return CardFx.PRISM[randi() % 3] if m == "prism" else CardFx.MOTIFS[m][1]


func lit() -> Color:
	return kit.light if not kit.is_empty() else CardFx.MOTIFS[m][2]


func n(count: int) -> int:
	return maxi(1, int(count * (0.6 if quick else 1.0)))


func slow() -> float:  # (a quick repeat runs faster)
	return 0.7 if quick else 1.0


# ------------------------------------------------------------- the kit's pieces

## One piece of the kit's body (a lick of flame, a puff of steam, a ball of light...).
func kbody(at: Vector2, vel: Vector2, sz: float, life: float, delay := 0.0, back := false) -> Vfx.Item:
	if m == "note" and randf() < 0.12:  # (music leaves note afterimages behind it)
		glyph(["♪", "♫", "♬", "♩"][randi() % 4], at, randi_range(22, 34), lit(), 0.7, vel * 0.3 + Vector2(0, -30), randf_range(-0.6, 0.6), delay)
	var tint: Color = kit.tint
	if m == "prism":
		tint = CardFx.PRISM[randi() % 3]
	var p := (bk() if back else v).sprite(kit.body, at, vel, tint, life, sz, bool(kit.add), delay)
	p.rot = randf() * TAU
	p.spin = randf_range(-2.0, 2.0)
	p.drag = 2.0
	if kit.get("fire", false):
		p.ramp = fire_ramp()
		p.grav = Vector2(0, -randf_range(120, 260))
	elif not bool(kit.add):
		p.size0 = sz * 0.4
		p.grav = Vector2(0, -randf_range(30, 80))
	return p


## A streak of light along its flight (sparks, glints, cut air).
func kstreak(at: Vector2, vel: Vector2, delay := 0.0) -> Vfx.Item:
	var s := v.sprite(STREAKS, at, vel, lit(), randf_range(0.18, 0.38), randf_range(16, 28), true, delay)
	s.face_vel = true
	s.drag = 3.2
	s.grav = Vector2(0, 650)
	s.grow = 0.0
	s.size0 = s.size1
	return s


## Solid debris thrown out (shards, drops, scraps, leaves) in the motif's own shape, falling under gravity.
func kdebris(at: Vector2, vel: Vector2, delay := 0.0) -> Vfx.Item:
	if bleed:  # (blood, not scraps)
		var d := v.part(at, vel, Color(0.75, 0.03, 0.08), randf_range(0.5, 0.9), randf_range(5, 9), Vfx.DROP, delay)
		d.add = false
		d.grav = Vector2(0, 1100)
		d.size1 = d.size0
		return d
	var b := bit(at, vel, randf_range(0.5, 0.9), randf_range(8, 13), delay)
	if not (shape() in [Vfx.SMOKE, Vfx.GLOW, Vfx.SPARK, Vfx.STAR, Vfx.RUNE]) and m != "flame" and m != "sun":
		b.grav = Vector2(0, 1000)
	return b


## What stays a moment after: embers drifting, steam rising, drips, bubbles, glints, scraps, leaves...
func kafter(at: Vector2, dir: Vector2, count: int, delay := 0.0) -> void:
	var kind := String(kit.after)
	for i in n(count):
		var p: Vector2 = at + SpellFx._jit(55)
		var dl := delay + randf() * 0.3
		match kind:
			"embers":
				ember(p, Vector2(randf_range(-140, 140) + dir.x * 70.0, randf_range(-240, -40)), dl)
			"soot":
				if i % 3 == 0:
					soot(p, Vector2(randf_range(-40, 40), -randf_range(40, 100)), randf_range(90, 140), randf_range(1.0, 1.5), dl, true, 0.7)
			"steam":
				if i % 2 == 0:
					var st := v.sprite(SMOKES, p, Vector2(randf_range(-30, 30), -randf_range(60, 130)), Color(1, 1, 1, 0.5), randf_range(0.9, 1.4), randf_range(70, 120), false, dl)
					st.size0 = 20.0
					st.hold = 0.2
			"drips", "bubbles":
				var dr := v.part(p, Vector2(randf_range(-160, 160), -randf_range(150, 380)), col(), randf_range(0.6, 1.0), randf_range(7, 11), Vfx.BUBBLE if kind == "bubbles" else Vfx.DROP, dl)
				dr.add = false
				dr.size1 = dr.size0
				if kind == "bubbles":
					dr.vel *= 0.4
					dr.wobble = 40.0
					dr.drag = 1.5
				else:
					dr.grav = Vector2(0, 1100)
			"streaks":
				var w := v.sprite(STREAKS, p, Vector2(dir.x * randf_range(200, 420) + randf_range(-60, 60), randf_range(-80, 80)), Color(lit(), 0.8), randf_range(0.3, 0.5), randf_range(20, 32), true, dl)
				w.face_vel = true
				w.drag = 2.0
			"paper", "shards", "leaves":
				var sc := kdebris(p, Vector2(randf_range(-120, 120), -randf_range(120, 320)), dl)
				sc.grav = Vector2(0, 420 if kind != "shards" else 900)
				sc.wobble = 50.0 if kind != "shards" else 0.0
				sc.drag = 1.0
			"glints":
				var g := v.sprite(["star_04", "star_07"], p + Vector2(0, -randf_range(0, 80)), Vector2(0, -randf_range(10, 40)), Color(lit(), 0.95), randf_range(0.3, 0.5), randf_range(24, 40), true, dl)
				g.size0 = 4.0
				g.spin = 0.0
			"runes":
				if m == "note":  # (music: note afterimages, not runes, the user 2026-11-28)
					if i % 2 == 0:
						glyph(["♪", "♫", "♬", "♩"][randi() % 4], p, randi_range(24, 38), lit(), randf_range(0.8, 1.2), Vector2(randf_range(-20, 20), -randf_range(50, 100)), randf_range(-0.5, 0.5), dl)
				else:
					var ru := v.part(p, Vector2(randf_range(-15, 15), -randf_range(50, 130)), lit(), randf_range(1.0, 1.6), randf_range(8, 12), Vfx.RUNE, dl)
					ru.wobble = 30.0
					ru.size1 = ru.size0 * 0.6
			"arcs":
				if i % 2 == 0:
					var a := v.sprite(["spark_05", "spark_06"], p, Vector2.ZERO, Color(lit(), 0.9), 0.12, randf_range(50, 90), true, dl)
					a.grow = 0.0
					a.size0 = a.size1


## Light on the stage floor at its feet, and a shockwave lying flat on it.
func floor_hit(feet: Vector2, sz: float, delay := 0.0) -> void:
	var pool := v.sprite("light_01", feet, Vector2.ZERO, Color(lit(), 0.6), 0.7, sz, true, delay)
	pool.aspect = 0.22
	pool.spin = 0.0
	var wave := v.sprite("circle_03", feet, Vector2.ZERO, Color(lit(), 0.6), 0.45, sz * 1.15, true, delay)
	wave.aspect = 0.25
	wave.size0 = 40.0
	wave.spin = 0.0


## The wind-up at the card: the kit's stuff curls in, a twirl closes on it (a quick repeat: a blink).
func wind_up(at: Vector2) -> float:
	if quick:
		v.sprite("light_03", at, Vector2.ZERO, Color(lit(), 0.7), 0.15, 90)
		return 0.04
	var t := 0.2
	for i in 12:
		var ang := randf() * TAU
		var r := randf_range(90.0, 180.0)
		var e := v.part(at + Vector2.from_angle(ang) * r, (-Vector2.from_angle(ang) * r / t).rotated(0.6), lit(), t * randf_range(0.8, 1.1), randf_range(3, 6), Vfx.SPARK, randf() * 0.05)
		e.stretch = 0.4
	var tw := v.sprite(["twirl_01", "twirl_02"], at, Vector2.ZERO, Color(lit(), 0.8), t + 0.05, 150, true)
	tw.size0 = 190.0
	tw.size1 = 40.0
	tw.grow = 0.0
	tw.spin = 9.0
	kbody(at, Vector2(0, -50), 60, t + 0.1)
	return t


## The blow landing, lopsided along its flight: a white-hot pop, the kit's bloom, its body thrown forward,
## streaks and debris, a dim glow and smoke BEHIND the enemy, light pooled on the floor, the aftermath, a freeze
## and a shake as big as the hit. (`scale` < 1: a lighter hit, e.g. one of several.)
func burst(at: Vector2, feet: Vector2, dir: Vector2, scale := 1.0) -> void:
	var kk := k * scale
	var fl := v.sprite("star_06", at, Vector2.ZERO, Color(1, 1, 0.95, 1), 0.1, 150 * kk)  # (sprite sizes are half-widths)
	fl.grow = 0.0
	fl.size0 = 150 * kk
	fl.size1 = 60 * kk
	var bl := v.sprite(kit.bloom, at + dir * 20.0, dir * 50.0, Color(kit.tint, 1.0), 0.55, 160 * kk, bool(kit.add) or bool(kit.get("fire", false)))
	bl.size0 = 60.0
	bl.spin = randf_range(-1.5, 1.5)
	if kit.get("fire", false):
		bl.ramp = fire_ramp()
	if String(kit.bloom[0]).begins_with("muzzle"):  # (a splash: thrown up, not round)
		bl.rot = 0.0
		bl.spin = 0.0
	for i in n(int(8 * scale) + 1):
		var a := dir.angle() + randf_range(-1.1, 1.1) + (0.0 if i % 3 else PI * randf_range(0.6, 1.0))
		kbody(at + SpellFx._jit(20), Vector2.from_angle(a) * randf_range(160, 480) * kk, randf_range(40, 70) * kk, randf_range(0.35, 0.6), randf() * 0.05)
	for i in n(int(14 * scale) + 2):
		kstreak(at, Vector2.from_angle(dir.angle() + randf_range(-0.9, 0.9)) * randf_range(380, 950) * kk)
	for i in n(int(10 * scale) + 1):
		kdebris(at + SpellFx._jit(14), Vector2.from_angle(dir.angle() + randf_range(-1.2, 1.2)) * randf_range(200, 560) * kk, randf() * 0.04)
	bk().sprite("light_02", at, Vector2.ZERO, Color(lit(), 0.5), 0.8, 260 * kk).spin = 0.4
	if kit.get("fire", false) or String(kit.after) == "soot":
		for i in n(int(5 * scale) + 1):
			soot(at + Vector2(randf_range(-90, 90), randf_range(-70, 10)), Vector2(randf_range(-60, 60) + dir.x * 40.0, -randf_range(40, 110)), randf_range(80, 120) * kk, randf_range(1.2, 1.8), 0.1 + randf() * 0.15, true, 0.75)
	floor_hit(feet, 190 * kk)
	if String(kit.get("after", "")) == "drips":  # (water, blood: a real splash, thrown on the way the blow went, 2026-12-03)
		v.splash(at, dir, Color(kit.tint), kk * 1.2)
	kafter(at, dir, int(18 * scale) + 2, 0.05)
	v.hitstop((0.06 + 0.02 * kk) * (0.5 if quick or scale < 1.0 else 1.0))
	v.shake((7.0 + 4.0 * kk) * (0.6 if quick else 1.0) * clampf(scale, 0.5, 1.0))


## Every attack's projectile curves round before it hits (the user, 2026-11-27): it swings out upward, on the
## side AWAY from where it is heading (the longer way round), then comes in on the target. The control point
## of its curve, from the middle of the straight line.
static func swing(from: Vector2, to: Vector2) -> Vector2:
	var d := to - from
	var side := d.orthogonal().normalized()
	if side.y > 0.0:  # (always out over the top, never down into the floor)
		side = -side
	return side * d.length() * randf_range(0.7, 0.85)


## A point on a smooth curve through `pts` (Catmull-Rom), at 0..1 along it.
static func _catmull(pts: Array, t: float) -> Vector2:
	var n_seg := pts.size() - 1
	var f := clampf(t, 0.0, 0.9999) * n_seg
	var i := int(f)
	var u := f - i
	var p0: Vector2 = pts[maxi(0, i - 1)]
	var p1: Vector2 = pts[i]
	var p2: Vector2 = pts[mini(n_seg, i + 1)]
	var p3: Vector2 = pts[mini(n_seg, i + 2)]
	var u2 := u * u
	var u3 := u2 * u
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u3)


## DODGE (the user, 2026-11-28), nothing like a Shield: a gust of wind, white and dusty (built like a fire stream,
## but pale dust), curls from the card into your HP bar and bursts there; from the burst a dust cloud in the shape of a
## pair of angel wings (about a third of a card wide) lifts up a little and drifts apart. ("+1 Dodge" pops, as always.)
const DUST := Color(0.93, 0.92, 0.88)

func _dust(vv: Vfx, at: Vector2, vel: Vector2, sz: float, life: float, a := 0.75, delay := 0.0) -> Vfx.Item:
	var p := vv.sprite(SMOKES, at, vel, Color(DUST, a), life, sz, false, delay)  # (matter, not light: dust shows on the bright stage)
	p.size0 = sz * 0.5
	p.rot = randf() * TAU
	p.spin = randf_range(-1.2, 1.2)
	p.drag = 2.2
	p.hold = 0.25
	return p


## It hurts you as well: a red crackle snaps back onto you.
func backlash(from: Vector2, you: Vector2, t: float) -> void:
	var red := Color(1.0, 0.25, 0.25)
	v.beam(from, you, Color(red, 0.7), 0.25, 8.0, 18.0, t + 0.08)
	var arc := v.sprite(["spark_02", "spark_03"], you, Vector2.ZERO, Color(red, 0.95), 0.3, 200, true, t + 0.1)
	arc.size0 = 120.0
	v.sprite("light_01", you, Vector2.ZERO, Color(red, 0.5), 0.4, 260, true, t + 0.1)
	v.shake(4.0, t + 0.1)


## One small piece of the motif drawn as a shape (a drop, a shard, a scrap of paper...): solid, so it reads on
## the bright painted stage. Fire motifs: a lick of textured flame.
func bit(at: Vector2, vel: Vector2, life: float, sz: float, delay := 0.0) -> Vfx.Item:
	var s := shape()
	sz *= 1.5
	life *= 1.25
	if m == "flame" or m == "sun":
		return flame(at, vel, sz * 1.2, life, delay)
	var p := v.part(at, vel, col(), life, sz, s, delay)
	if not (s in [Vfx.GLOW, Vfx.SPARK, Vfx.STAR, Vfx.RUNE]) or m == "laser":
		p.add = false
		p.col1 = Color(p.col, 0.0)
		p.hold = 0.5
	match s:
		Vfx.SMOKE:
			p.size1 = sz * 2.2
			p.drag = 2.0
		Vfx.SPARK, Vfx.CHEVRON:
			p.stretch = 0.6
			p.drag = 3.0
			p.rot = vel.angle()
		Vfx.SHARD, Vfx.CRYSTAL, Vfx.DROP, Vfx.THORN:
			p.spin = randf_range(-9, 9)
			p.size1 = sz
		Vfx.FLAKE:
			p.wobble = 60.0
			p.spin = randf_range(-5, 5)
			p.size1 = sz
		_:
			p.spin = randf_range(-3, 3)
	return p


# ------------------------------------------------------------- textured, layered (the showcase)

static func ramp(cols: Array, offs: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offs)
	g.colors = PackedColorArray(cols)
	return g


const FLAMES := ["flame_01", "flame_02", "flame_03", "flame_04"]
const SMOKES := ["smoke_01", "smoke_02", "smoke_04", "smoke_05", "smoke_06", "smoke_07", "smoke_08"]
const STREAKS := ["trace_01", "trace_02", "trace_03", "trace_04"]

static func fire_ramp() -> Gradient:  # white-hot, yellow, orange, deep red, gone
	return ramp([Color(1, 1, 0.9, 1), Color(1, 0.85, 0.35, 1), Color(1, 0.45, 0.1, 0.9), Color(0.7, 0.12, 0.04, 0.5), Color(0.25, 0.04, 0.02, 0)],
		[0.0, 0.12, 0.4, 0.72, 1.0])


static func smoke_ramp(a: float) -> Gradient:  # soot that thins out
	return ramp([Color(0.16, 0.12, 0.11, 0.0), Color(0.18, 0.14, 0.12, a), Color(0.3, 0.27, 0.26, a * 0.6), Color(0.4, 0.38, 0.37, 0)],
		[0.0, 0.15, 0.6, 1.0])


## A lick of flame (textured), turning and rising as it burns out.
func flame(at: Vector2, vel: Vector2, sz: float, life: float, delay := 0.0, back := false) -> Vfx.Item:
	var f := (bk() if back else v).sprite(FLAMES, at, vel, Color.WHITE, life, sz, true, delay)
	f.ramp = fire_ramp()
	f.rot = randf() * TAU
	f.spin = randf_range(-2.5, 2.5)
	f.grav = Vector2(0, -randf_range(120, 260))
	f.drag = 2.0
	return f


## A slow puff of soot (drawn as matter, so it darkens what is behind it: that contrast is the depth).
func soot(at: Vector2, vel: Vector2, sz: float, life: float, delay := 0.0, back := false, a := 0.8) -> Vfx.Item:
	var p := (bk() if back else v).sprite(SMOKES, at, vel, Color.WHITE, life, sz, false, delay)
	p.ramp = smoke_ramp(a)
	p.size0 = sz * 0.35
	p.rot = randf() * TAU
	p.spin = randf_range(-0.6, 0.6)
	p.drag = 1.6
	p.grav = Vector2(randf_range(-10, 10), -randf_range(40, 90))
	return p


## A glowing ember that drifts up, wavering, and winks out at its own pace.
func ember(at: Vector2, vel: Vector2, delay := 0.0) -> Vfx.Item:
	var e := v.part(at, vel, Color(1.0, randf_range(0.55, 0.85), 0.25), randf_range(0.8, 1.7), randf_range(2.5, 5.0), Vfx.DOT, delay)
	e.drag = 1.4
	e.grav = Vector2(0, -randf_range(30, 90))
	e.wobble = randf_range(20, 60)
	e.hold = randf_range(0.2, 0.6)
	return e


# ------------------------------------------------------------- the Powers' own signatures (the user, 2026-11-28)
# Each Power has its own shape of motion and a symbol from its name; all are calm-to-grand, centred on you.

## A word or symbol drawn as a Label on the effect (music notes, dice, bats), moving and fading; the effect stays
## alive while it shows.
func glyph(txt: String, at: Vector2, px: int, colr: Color, life: float, vel := Vector2.ZERO, spin := 0.0, delay := 0.0) -> void:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", colr)
	l.add_theme_constant_override("outline_size", maxi(4, px / 8))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size = Vector2(px * 1.6, px * 1.6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.pivot_offset = l.size / 2.0
	l.position = at - l.size / 2.0
	l.modulate.a = 0.0
	v.add_child(l)
	v.emit(at, delay + life, 0.0, Callable())  # (keeps the effect, and so the label, alive)
	var tw := l.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(l, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(l, "position", l.position + vel * life, life).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "rotation", spin * life, life)
	tw.parallel().tween_property(l, "modulate:a", 0.0, life * 0.4).set_delay(life * 0.6)


static var _fist: Texture2D

## A fist, drawn once into a soft white texture (pointing right, knuckles forward): four knuckles over four folded
## fingers, with creases between them, the palm, the thumb wrapped over, the wrist trailing.
static func _fist_tex() -> Texture2D:
	if _fist != null:
		return _fist
	var n_px := 128
	var img := Image.create(n_px, n_px, false, Image.FORMAT_RGBA8)
	var discs := [[88, 40, 12], [92, 56, 12], [92, 72, 12], [88, 88, 12], [74, 40, 12], [76, 56, 12], [76, 72, 12], [74, 88, 12],
		[56, 52, 18], [56, 76, 18], [48, 64, 18], [64, 100, 10], [78, 101, 9], [34, 58, 13], [34, 70, 13], [22, 64, 11]]
	for y in n_px:
		for x in n_px:
			var a := 0.0
			for dsc in discs:
				var dd := Vector2(x - float(dsc[0]), y - float(dsc[1])).length()
				a = maxf(a, clampf((float(dsc[2]) - dd) / 2.5, 0.0, 1.0))
			if a > 0.0 and x > 64 and x < 102 and (absi(y - 48) <= 1 or absi(y - 64) <= 1 or absi(y - 80) <= 1):
				a *= 0.35  # (the creases between the fingers)
			if a > 0.0 and absi(x - 82) <= 1 and y > 32 and y < 96:
				a *= 0.5  # (where the knuckles fold)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_fist = ImageTexture.create_from_image(img)
	return _fist


## DODGE's wings, as smoke (the user, 2026-11-28): puffs of white smoke laid out in the shape of the wings picture
## (assets/Global/Fx/angel_wings.png, sampled once), light and see-through, opening, lifting and drifting apart.
static var _wing_pts: Array = []

static func _wing_points() -> Array:
	if not _wing_pts.is_empty():
		return _wing_pts
	var img: Image = (load("res://assets/Global/Fx/angel_wings.png") as Texture2D).get_image()
	var w := img.get_width()
	var h := img.get_height()
	for y in range(0, h, 14):
		for x in range(0, w, 14):
			if img.get_pixel(x, y).a > 0.6:
				_wing_pts.append(Vector2(float(x) / w - 0.5, float(y) / h - 0.5))
	return _wing_pts


func smoke_wings(c: Vector2) -> void:
	var span := 300.0  # (the pair: about 300 px wide, 150 tall)
	for q in _wing_points():
		var p := c + Vector2(q.x * span, q.y * span * 0.5)
		var out_v := Vector2(q.x * 40.0, -30.0 - randf_range(0, 14))
		var s := v.sprite(SMOKES, p + SpellFx._jit(3), out_v * 0.7, Color(1, 1, 1, 0.24), randf_range(1.9, 2.5), randf_range(9, 13), false, 0.04 + absf(q.x) * 0.12)  # (thin and wispy, and it lingers: the user 2026-11-28)
		s.size0 = 5.0
		s.grow = 0.2
		s.hold = 0.55
		s.drag = 0.6
		s.spin = randf_range(-0.6, 0.6)
