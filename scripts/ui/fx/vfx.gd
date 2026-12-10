class_name Vfx
extends Control
## The building blocks of every spell effect: glowing particles, shockwave rings, beams, slashes, magic
## circles, hex shields, screen flashes and projectiles that shed trails. A whole effect is authored up
## front (each piece with its own delay), plays on its own clock, and the node frees itself once all of it
## has faded. Light is drawn additively on top, so overlapping glows burn towards white; smoke, shards,
## crystals and thorns are drawn normally underneath it.

enum { GLOW, SPARK, DOT, SHARD, SMOKE, FLAKE, CRYSTAL, BUBBLE, CROSS, STAR, RUNE, CHEVRON, THORN, DROP, SHIELD }
const SOLID := [SHARD, SMOKE, CRYSTAL, THORN, DROP]  # (a drop of water or blood is matter, not light: drawn normally, 2026-12-03)


class Item:
	var kind := "p"  # p (particle), ring, beam, slash, sigil, dome, flash, mover
	var delay := 0.0
	var age := 0.0
	var life := 1.0
	var add := true
	var col := Color.WHITE
	var col1 := Color(1, 1, 1, 0)
	var ramp: Gradient  # colour over life (overrides col/col1)
	var hold := 0.0  # fraction of life spent at full colour before fading to col1
	# particles
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var grav := Vector2.ZERO
	var drag := 0.0
	var size0 := 8.0
	var size1 := 0.0
	var grow := 0.0  # > 0: size springs up to size1 over this fraction of life, then holds
	var aspect := 1.0
	var shape := 0
	var tex: Texture2D  # (a textured piece, see sprite(): drawn instead of its shape)
	var face_vel := false  # (a textured piece turned along its flight, its texture's long side up)
	var rot := 0.0
	var spin := 0.0
	var stretch := 0.0
	var wobble := 0.0
	var phase := 0.0
	# rings, circles, domes
	var r0 := 0.0
	var r1 := 0.0
	var w0 := 0.0
	var w1 := 0.0
	var squash := 1.0
	var sides := 0
	# beams, slashes, movers
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var bend := Vector2.ZERO
	var jag := 0.0
	var wave := 0.0
	var head := 0.0
	var on_die: Callable  # (a particle: called with (Vfx, its last position) when it ends: a drop's little splat)
	var accel := false
	var swoop := false  # (a mover: shoots out fast, slows at the bend of its curve, speeds up again into the target)
	var dir := Vector2.RIGHT
	var on_step: Callable
	var on_arrive: Callable
	var arrived := false

	func t() -> float:
		return clampf(age / life, 0.0, 1.0)

	func color() -> Color:
		var tt := t()
		if ramp:
			return ramp.sample(tt) * Color(1, 1, 1, col.a)
		if tt <= hold:
			return col
		return col.lerp(col1, (tt - hold) / maxf(0.001, 1.0 - hold))


static var _glow_tex: Texture2D
static var _texs := {}
static var _drop_fan := PackedInt32Array([0, 1, 2, 0, 2, 3, 0, 3, 4, 0, 4, 5, 0, 5, 6, 0, 6, 7, 0, 7, 8, 0, 8, 9, 0, 9, 10, 0, 10, 11, 0, 11, 12, 0, 12, 13, 0, 13, 14, 0, 14, 15])


## Performance (2026-11-30): every effect texture is read in the background when the game starts (Main calls this),
## so the first effect that uses one doesn't freeze the frame reading it from disk.
static func preload_all() -> void:
	var dir := DirAccess.open("res://assets/Global/Fx/Kenney")
	if dir == null:
		return
	for f in dir.get_files():
		var nm := f.trim_suffix(".import").trim_suffix(".remap")
		if nm.ends_with(".png"):
			ResourceLoader.load_threaded_request("res://assets/Global/Fx/Kenney/" + nm, "Texture2D")


## A texture from assets/Global/Fx (Kenney's Particle Pack, CC0: white on clear, so any colour tints it), or null.
static func fx_tex(tex_name: String) -> Texture2D:
	if not _texs.has(tex_name):
		var path := "res://assets/Global/Fx/Kenney/%s.png" % tex_name
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_LOADED or st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_texs[tex_name] = ResourceLoader.load_threaded_get(path) as Texture2D  # (read in the background already: preload_all)
		else:
			_texs[tex_name] = load(path) if ResourceLoader.exists(path) else null
	return _texs[tex_name]


## One textured piece (flame, smoke, a twirl...): `names` is one texture name or several to pick from at random.
## It swells from sz*0.6 to sz with an ease-out unless changed, turns slowly, and fades out.
func sprite(names, pos: Vector2, vel: Vector2, col: Color, life: float, sz: float, additive := true, delay := 0.0) -> Item:
	var nm: String = names if names is String else String((names as Array).pick_random())
	var it := part(pos, vel, col, life, sz * 0.6, GLOW, delay)
	it.tex = fx_tex(nm)
	it.size1 = sz
	it.grow = 1.0
	it.add = additive
	it.spin = randf_range(-0.8, 0.8)
	return it
static var _glyphs: Array = []

var shaker: Callable  # shakes the screen: shaker.call(amount)
var stopper: Callable  # hit-stop: stopper.call(seconds) freezes the game for a moment on a heavy impact
var _items: Array = []
var _add_layer := Control.new()
var _mix_layer := Control.new()


static func make(parent: Node, z := 45) -> Vfx:
	var v := Vfx.new()
	v.z_index = z
	parent.add_child(v)
	return v


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for l in [_mix_layer, _add_layer]:
		l.mouse_filter = MOUSE_FILTER_IGNORE
		l.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		add_child(l)
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_add_layer.material = m
	_mix_layer.draw.connect(_draw_layer.bind(_mix_layer, false))
	_add_layer.draw.connect(_draw_layer.bind(_add_layer, true))


const FLASH_MAX := 0.6
static var _edge_tex: Texture2D


## The vignette of a screen flash: clear in the middle, coming in only along the edges, full in the corners.
static func edge_tex() -> Texture2D:
	if _edge_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.56, 0.72, 0.86, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.7), Color(1, 1, 1, 1)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 256
		t.height = 256
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.207, 0.5)  # (offset 1 = the corners)
		_edge_tex = t
	return _edge_tex


## A soft round light: bright in the middle, falling off smoothly to nothing.
static func glow_tex() -> Texture2D:
	if _glow_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.12, 0.3, 0.55, 0.8, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.42), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.03), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 128
		t.height = 128
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		_glow_tex = t
	return _glow_tex


## Little made-up runes for magic circles and chant magic: each one a few strokes in a unit square.
static func glyphs() -> Array:
	if _glyphs.is_empty():
		var V := func(x: float, y: float) -> Vector2: return Vector2(x, y)
		_glyphs = [
			[[V.call(0, -1), V.call(0, 1)], [V.call(-0.6, -0.3), V.call(0.6, 0.3)]],
			[[V.call(-0.7, 1), V.call(0, -1), V.call(0.7, 1)], [V.call(-0.4, 0.3), V.call(0.4, 0.3)]],
			[[V.call(-0.6, -1), V.call(0.6, -1), V.call(-0.6, 1), V.call(0.6, 1)]],
			[[V.call(0, -1), V.call(0, 1)], [V.call(0, -0.3), V.call(-0.7, -0.9)], [V.call(0, -0.3), V.call(0.7, -0.9)]],
			[[V.call(-0.7, -0.7), V.call(0.7, -0.7), V.call(0.7, 0.7), V.call(-0.7, 0.7)], [V.call(0, -1), V.call(0, 1)]],
			[[V.call(-0.7, -1), V.call(0.7, 0), V.call(-0.7, 1)]],
			[[V.call(0, -1), V.call(0.8, 0), V.call(0, 1), V.call(-0.8, 0), V.call(0, -1)]],
			[[V.call(-0.7, 1), V.call(-0.7, -1), V.call(0.7, 1), V.call(0.7, -1)]],
		]
	return _glyphs


# ------------------------------------------------------------------ building an effect

func _add(it: Item, delay: float) -> Item:
	it.delay = delay
	_items.append(it)
	return it


## One particle. Its layer follows its shape (smoke, shards, crystals and thorns are solid; the rest is light).
func part(pos: Vector2, vel: Vector2, col: Color, life: float, sz: float, shape := GLOW, delay := 0.0) -> Item:
	var it := Item.new()
	it.pos = pos
	it.vel = vel
	it.col = col
	it.col1 = Color(col, 0.0)
	it.life = life
	it.size0 = sz
	it.size1 = sz * 0.3
	it.shape = shape
	it.add = not (shape in SOLID)
	it.rot = randf() * TAU
	it.phase = randf() * 100.0
	return _add(it, delay)


## A spray of particles from one point: `arc` wide around the direction `aim`.
func burst(at: Vector2, n: int, col: Color, speed: Vector2, life: Vector2, sz: Vector2, shape := SPARK, delay := 0.0, arc := TAU, aim := 0.0) -> Array:
	var out := []
	for i in n:
		var ang := aim + randf_range(-arc / 2.0, arc / 2.0)
		var it := part(at, Vector2.from_angle(ang) * randf_range(speed.x, speed.y), col, randf_range(life.x, life.y), randf_range(sz.x, sz.y), shape, delay)
		if shape == SPARK:
			it.stretch = 0.5
			it.drag = 4.0
		out.append(it)
	return out


## A splash of liquid (water, blood) where something hit (2026-12-03, after how premium 2D games do it): never even and round.
## A crown of thick drops thrown up and on the way the blow was going (`dir`), a spray of drops of every size (a few big, many
## small, each its own speed, each a moment later than the last), a fine mist, a squashed ripple; drops that come down splash
## again, small (`splats`). `power` scales it all.
func splash(at: Vector2, dir: Vector2, col: Color, power := 1.0, delay := 0.0, splats := true) -> void:
	dir = dir.normalized() if dir.length() > 0.01 else Vector2.UP
	var up := (Vector2.UP * 0.7 + dir * 0.55).normalized()
	var k := sqrt(power)
	var land := func(vv: Vfx, p: Vector2) -> void:
		vv._splat(p, col, 0.45)
	for i in int(round(6.0 * power)):  # (the crown: thick drops thrown high)
		var a := up.rotated(randf_range(-0.75, 0.75))
		var it := part(at + Vector2(randf_range(-10, 10), randf_range(-6, 6)), a * randf_range(380.0, 780.0) * k, col.lerp(Color.WHITE, randf() * 0.2),
			randf_range(0.55, 0.95), randf_range(6.0, 10.0) * k, DROP, delay + randf() * 0.05)
		it.grav = Vector2(0, 1600)
		it.drag = 0.5
		it.size1 = it.size0 * 0.55
		it.col1 = Color(col, 0.7)
		if splats:
			it.on_die = land
	for i in int(round(18.0 * power)):  # (the spray: sizes from a few big ones to many small, the small ones faster)
		var sz := lerpf(2.2, 8.5, pow(randf(), 2.6)) * k
		var a := dir.rotated(randf_range(-1.2, 1.2)).lerp(Vector2.UP, randf() * 0.55).normalized()
		var it := part(at + Vector2(randf_range(-14, 14), randf_range(-10, 10)), a * randf_range(260.0, 820.0) * (1.25 - sz / (12.0 * k)) * k, col,
			randf_range(0.35, 0.8), sz, DROP, delay + randf() * 0.09)
		it.grav = Vector2(0, 1400)
		it.drag = 1.2
		it.size1 = sz * 0.4
		it.col1 = Color(col, 0.0)
		if splats and sz > 5.0:
			it.on_die = land
	for i in int(round(22.0 * power)):  # (the mist: a fine, fast spray that thins out at once)
		var it := part(at, dir.rotated(randf_range(-1.4, 1.4)) * randf_range(350.0, 1100.0) * k, Color(col.lightened(0.35), 0.55),
			randf_range(0.18, 0.4), randf_range(1.2, 2.6), DOT, delay + randf() * 0.04)
		it.drag = 3.5
		it.grav = Vector2(0, 500)
	ring(at + Vector2(0, 8), 6.0, 95.0 * k, Color(col.lightened(0.45), 0.55), 0.38, 4.0, delay, 0.32)


## A drop that came down: a small flattened splat and two or three tiny droplets bouncing off it.
func _splat(at: Vector2, col: Color, power: float) -> void:
	ring(at, 2.0, 10.0 + 16.0 * power, Color(col.lightened(0.3), 0.6), 0.25, 2.5, 0.0, 0.3)
	for i in randi_range(2, 3):
		var b := part(at, Vector2(randf_range(-160, 160), -randf_range(120, 260)), col, randf_range(0.25, 0.4), randf_range(1.6, 3.0), DROP)
		b.grav = Vector2(0, 1400)


## A still bloom of light that swells a little and fades.
func glow(at: Vector2, sz: float, col: Color, life: float, delay := 0.0) -> Item:
	var it := part(at, Vector2.ZERO, col, life, sz * 0.7, GLOW, delay)
	it.size1 = sz
	return it


## An anamorphic lens flare: a long thin streak of light across a bright point, with a shorter upright one.
func flare(at: Vector2, length: float, col: Color, life: float, delay := 0.0) -> void:
	var h := part(at, Vector2.ZERO, col, life, length * 0.6, GLOW, delay)
	h.size1 = length
	h.aspect = 0.05
	var core := part(at, Vector2.ZERO, Color(1, 1, 1, col.a), life * 0.8, length * 0.35, GLOW, delay)
	core.size1 = length * 0.6
	core.aspect = 0.03
	var v := part(at, Vector2.ZERO, Color(col, col.a * 0.6), life * 0.7, length * 0.2, GLOW, delay)
	v.size1 = length * 0.3
	v.aspect = 4.0
	v.size0 = length * 0.05
	v.size1 = length * 0.08


## A shockwave ring that races out (or closes in, if r1 < r0) and thins as it goes.
func ring(at: Vector2, r0: float, r1: float, col: Color, life: float, width := 8.0, delay := 0.0, squash := 1.0) -> Item:
	var it := Item.new()
	it.kind = "ring"
	it.pos = at
	it.r0 = r0
	it.r1 = r1
	it.w0 = width
	it.w1 = width * 0.15
	it.col = col
	it.life = life
	it.squash = squash
	return _add(it, delay)


## A beam of light from a to b that shoots out, holds and fades. `jag` makes it crackle like lightning,
## `wave` makes it writhe like a tendril.
func beam(a: Vector2, b: Vector2, col: Color, life: float, width := 8.0, jag := 0.0, delay := 0.0) -> Item:
	var it := Item.new()
	it.kind = "beam"
	it.a = a
	it.b = b
	it.col = col
	it.life = life
	it.w0 = width
	it.jag = jag
	return _add(it, delay)


## A blade-cut: a curved sliver of light drawn from a to b in an instant, then thinning away.
func slash(a: Vector2, b: Vector2, col: Color, life: float, width := 24.0, delay := 0.0) -> Item:
	var it := Item.new()
	it.kind = "slash"
	it.a = a
	it.b = b
	it.col = col
	it.life = life
	it.w0 = width
	return _add(it, delay)


## A magic circle: rings, a star and runes that draw themselves in, turn, and fade.
func sigil(at: Vector2, r: float, col: Color, life: float, sides := 6, delay := 0.0, squash := 1.0, spin := 0.8) -> Item:
	var it := Item.new()
	it.kind = "sigil"
	it.pos = at
	it.r0 = r
	it.col = col
	it.life = life
	it.sides = sides
	it.squash = squash
	it.spin = spin
	return _add(it, delay)


## A shield of hexagons that grows out from the middle, shimmers, and fades.
func dome(at: Vector2, r: float, squash: float, col: Color, life: float, delay := 0.0) -> Item:
	var it := Item.new()
	it.kind = "dome"
	it.pos = at
	it.r0 = r
	it.squash = squash
	it.col = col
	it.life = life
	return _add(it, delay)


## The edges of the screen flash a colour (additive light, or a normal tint such as a sudden darkness); the middle stays clear.
func flash(col: Color, life: float, delay := 0.0, additive := true) -> Item:
	var it := Item.new()
	it.kind = "flash"
	it.col = col
	it.life = life
	it.add = additive
	return _add(it, delay)


## A projectile flying a to b over `dur`, arcing `rise` px up. on_step(vfx, item, dt) runs every frame
## (shed its trail there); on_arrive(vfx, at) runs when it lands.
func move(a: Vector2, b: Vector2, dur: float, rise: float, col: Color, head: float, delay: float, on_step := Callable(), on_arrive := Callable()) -> Item:
	var it := Item.new()
	it.kind = "mover"
	it.a = a
	it.b = b
	it.pos = a
	it.bend = Vector2(0, -rise)
	it.life = dur
	it.col = col
	it.head = head
	it.on_step = on_step
	it.on_arrive = on_arrive
	return _add(it, delay)


## Something that stays in one place for `dur`, running on_step every frame (a fountain, a swirl).
func emit(at: Vector2, dur: float, delay: float, on_step: Callable, on_done := Callable()) -> Item:
	return move(at, at, dur, 0.0, Color.WHITE, 0.0, delay, on_step, on_done)


## Shake the screen, now or a little later.
func shake(amount: float, delay := 0.0) -> void:
	if not shaker.is_valid():
		return
	if delay <= 0.0:
		shaker.call(amount)
	else:
		emit(Vector2.ZERO, delay, 0.0, Callable(), func(_v: Vfx, _at: Vector2) -> void: shaker.call(amount))


## Hit-stop: everything freezes for a split second on impact, which is what makes a hit feel heavy.
## 0.04–0.06 s for a normal hit, up to ~0.12 s for a kill blow. Call it in the frame of the impact.
func hitstop(sec: float) -> void:
	if stopper.is_valid():
		stopper.call(sec)


# ------------------------------------------------------------------ running it

func _process(d: float) -> void:
	var list := _items
	_items = []
	var live := []
	for it: Item in list:
		if it.delay > 0.0:
			it.delay -= d
			live.append(it)
			continue
		it.age += d
		if it.kind == "p":
			it.vel = it.vel * exp(-it.drag * d) + it.grav * d
			it.pos += it.vel * d
			if it.wobble != 0.0:
				it.pos.x += cos(it.age * 7.0 + it.phase) * it.wobble * d
			it.rot += it.spin * d
		elif it.kind == "mover":
			var tt := it.t()
			var e := tt * tt if it.accel else tt * tt * (3.0 - 2.0 * tt)
			if it.swoop:  # (speed 1.8x at both ends, 0.2x in the middle)
				e = tt + 0.8 * sin(TAU * tt) / TAU
			var ctrl := (it.a + it.b) / 2.0 + it.bend
			var p := it.a.lerp(ctrl, e).lerp(ctrl.lerp(it.b, e), e)
			if p.distance_squared_to(it.pos) > 0.01:
				it.dir = (p - it.pos).normalized()
			it.pos = p
			if it.on_step.is_valid() and not it.arrived:
				it.on_step.call(self, it, d)
			if tt >= 1.0 and not it.arrived:
				it.arrived = true
				if it.on_arrive.is_valid():
					it.on_arrive.call(self, it.b)
		if it.age < it.life or (it.kind == "mover" and not it.arrived):
			live.append(it)
		elif it.kind == "p" and it.on_die.is_valid():
			it.on_die.call(self, it.pos)
	_items = live + _items  # anything spawned this frame goes on top
	if _items.is_empty():
		queue_free()
		return
	_add_layer.queue_redraw()
	_mix_layer.queue_redraw()


# ------------------------------------------------------------------ drawing it

func _draw_layer(L: Control, additive: bool) -> void:
	for it: Item in _items:
		if it.delay > 0.0 or it.add != additive:
			continue
		match it.kind:
			"p":
				_draw_particle(L, it)
			"ring":
				_draw_ring(L, it)
			"beam":
				_draw_beam(L, it)
			"slash":
				_draw_slash(L, it)
			"sigil":
				_draw_sigil(L, it)
			"dome":
				_draw_dome(L, it)
			"flash":
				var c := it.col
				c.a = minf(c.a * 1.4, FLASH_MAX) * pow(1.0 - it.t(), 2.0)
				L.draw_texture_rect(edge_tex(), Rect2(Vector2(-60, -60), size + Vector2(120, 120)), false, c)
			"mover":
				if it.head > 0.0 and not it.arrived:
					_soft(L, it.pos, it.head * 3.4, Color(it.col.r * 1.15, it.col.g * 1.15, it.col.b * 1.15, 0.36))
					_soft(L, it.pos, it.head * 1.75, Color(it.col.r * 1.32, it.col.g * 1.32, it.col.b * 1.32, 0.90))
					_soft(L, it.pos, it.head * 0.85, Color(1.55, 1.52, 1.46, 0.96))


func _soft(L: Control, p: Vector2, r: float, c: Color, aspect := 1.0) -> void:
	L.draw_texture_rect(glow_tex(), Rect2(p.x - r, p.y - r * aspect, r * 2.0, r * 2.0 * aspect), false, c)


static var _strip_tex: Texture2D


## A stripe that is bright along its middle and clear at both sides: what ribbons are painted with.
static func strip_tex() -> Texture2D:
	if _strip_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.2, 0.36, 0.5, 0.64, 0.8, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.55), Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.1), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 8
		t.height = 64
		t.fill_to = Vector2(0, 1)
		_strip_tex = t
	return _strip_tex


## A band of light along `pts`, `widths` wide at each of them, with no hard edge anywhere.
func _ribbon(L: Control, pts: PackedVector2Array, widths: PackedFloat32Array, c: Color) -> void:
	var tex := strip_tex()
	var cols := PackedColorArray([c, c, c, c])
	var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var side := PackedVector2Array()
	for i in pts.size():
		side.append((pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized().orthogonal() * widths[i] * 0.5)
	for i in pts.size() - 1:
		L.draw_primitive(PackedVector2Array([pts[i] + side[i], pts[i + 1] + side[i + 1], pts[i + 1] - side[i + 1], pts[i] - side[i]]), cols, uvs, tex)


func _even(n: int, w: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	out.fill(w)
	return out


func _draw_particle(L: Control, it: Item) -> void:
	var tt := it.t()
	var s: float
	if it.grow > 0.0:
		var g := minf(1.0, tt / it.grow)
		s = it.size1 * (1.0 - pow(1.0 - g, 3.0))
	else:
		s = lerpf(it.size0, it.size1, tt)
	if s <= 0.05:
		return
	var c := it.color()
	if c.a <= 0.003:
		return
	var p := it.pos
	if it.tex != null:
		var ang := (it.vel.angle() - PI / 2.0) if it.face_vel and it.vel.length_squared() > 1.0 else it.rot
		if it.face_vel:  # (stretched along its flight)
			L.draw_set_transform(p, ang, Vector2(1.0, it.aspect))
		else:  # (squashed on the screen, e.g. lying flat on the stage floor, and turning within that)
			L.draw_set_transform_matrix(Transform2D(0.0, Vector2(1.0, it.aspect), 0.0, p) * Transform2D(ang, Vector2.ZERO))
		L.draw_texture_rect(it.tex, Rect2(-s, -s, s * 2.0, s * 2.0), false, c)
		L.draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	match it.shape:
		GLOW, SMOKE:
			_soft(L, p, s, c, it.aspect)
		DOT:
			var dr: float = maxf(2.4, s * 2.15)
			var dc := Color(c.r * 1.32, c.g * 1.32, c.b * 1.32, c.a) if it.add else c
			L.draw_texture_rect(glow_tex(), Rect2(p.x - dr, p.y - dr, dr * 2.0, dr * 2.0), false, dc)
		SPARK:
			var ln := s * (1.0 + it.stretch * it.vel.length() / 60.0)
			L.draw_set_transform(p, it.vel.angle(), Vector2.ONE)
			L.draw_texture_rect(glow_tex(), Rect2(-ln, -s * 0.65, ln * 2.0, s * 1.3), false, Color(c.r * 1.28, c.g * 1.28, c.b * 1.28, c.a))
			L.draw_texture_rect(glow_tex(), Rect2(-ln * 0.55, -s * 0.28, ln * 1.1, s * 0.56), false, Color(1.55, 1.52, 1.46, c.a))
			L.draw_set_transform_matrix(Transform2D.IDENTITY)
		SHARD:
			var a := it.rot
			var pts := PackedVector2Array([p + Vector2.from_angle(a) * s, p + Vector2.from_angle(a + 2.3) * s * 0.55, p + Vector2.from_angle(a + 3.9) * s * 0.8])
			L.draw_colored_polygon(pts, c)
			pts.append(pts[0])
			L.draw_polyline(pts, Color(c.darkened(0.55), c.a), 1.5, true)
		FLAKE:
			_soft(L, p, s * 1.3, Color(c, c.a * 0.35))
			for k in 6:
				var d := Vector2.from_angle(it.rot + k * TAU / 6.0)
				L.draw_line(p, p + d * s, c, 1.6, true)
				var m := p + d * s * 0.55
				L.draw_line(m, m + d.rotated(0.7) * s * 0.3, c, 1.2, true)
				L.draw_line(m, m + d.rotated(-0.7) * s * 0.3, c, 1.2, true)
		CRYSTAL:
			var d := Vector2.from_angle(it.rot)
			var n := d.orthogonal()
			var back := p - d * s * 0.12
			var tip := p + d * s
			var mid := p + d * s * 0.38
			var pts := PackedVector2Array([back, mid + n * s * 0.13, tip, mid - n * s * 0.13])
			L.draw_colored_polygon(pts, c)
			L.draw_colored_polygon(PackedVector2Array([back, mid + n * s * 0.13, tip]), Color(c.lightened(0.45), c.a))
			pts.append(pts[0])
			L.draw_polyline(pts, Color(0.95, 1, 1, c.a), 1.5, true)
		BUBBLE:
			L.draw_arc(p, s, 0, TAU, 20, c, 1.6, true)
			L.draw_circle(p + Vector2(-s, -s) * 0.35, s * 0.2, Color(1, 1, 1, c.a))
		CROSS:
			_soft(L, p, s * 1.8, Color(c, c.a * 0.45))
			L.draw_rect(Rect2(p - Vector2(s * 0.2, s * 0.65), Vector2(s * 0.4, s * 1.3)), c)
			L.draw_rect(Rect2(p - Vector2(s * 0.65, s * 0.2), Vector2(s * 1.3, s * 0.4)), c)
		SHIELD:  # a little heater shield drawn in code: a body, a lighter inner face and a dark edge
			_soft(L, p, s * 1.5, Color(c, c.a * 0.15))
			var body := PackedVector2Array([p + Vector2(-0.72, -0.8) * s, p + Vector2(0.72, -0.8) * s, p + Vector2(0.72, 0.02) * s,
				p + Vector2(0.5, 0.52) * s, p + Vector2(0.0, 0.98) * s, p + Vector2(-0.5, 0.52) * s, p + Vector2(-0.72, 0.02) * s])
			L.draw_colored_polygon(body, c)
			var face := PackedVector2Array()
			for q in body:
				face.append(p + (q - p) * 0.68 + Vector2(0, -0.04) * s)
			L.draw_colored_polygon(face, Color(c.lightened(0.12), c.a))
			var edge := body.duplicate()
			edge.append(body[0])
			L.draw_polyline(edge, Color(c.darkened(0.5), c.a), maxf(1.5, s * 0.14), true)
		STAR:
			_soft(L, p, s * 1.6, Color(c, c.a * 0.5))
			var pts := PackedVector2Array()
			for k in 8:
				pts.append(p + Vector2.from_angle(it.rot + k * TAU / 8.0) * (s if k % 2 == 0 else s * 0.22))
			L.draw_colored_polygon(pts, c)
		RUNE:
			_soft(L, p, s * 1.8, Color(c, c.a * 0.35))
			var g: Array = glyphs()[int(it.phase) % glyphs().size()]
			for stroke in g:
				var pts := PackedVector2Array()
				for q: Vector2 in stroke:
					pts.append(p + q.rotated(it.rot) * s)
				L.draw_polyline(pts, c, 2.0, true)
		CHEVRON:
			var pts := PackedVector2Array([p + Vector2(-s, s * 0.45).rotated(it.rot), p + Vector2(0, -s * 0.45).rotated(it.rot), p + Vector2(s, s * 0.45).rotated(it.rot)])
			_soft(L, p, s * 1.4, Color(c, c.a * 0.4))
			L.draw_polyline(pts, c, maxf(2.0, s * 0.28), true)
		THORN:
			var d := Vector2.from_angle(it.rot)
			var n := d.orthogonal() * s * 0.2
			var pts := PackedVector2Array([p + n, p + d * s, p - n])
			L.draw_colored_polygon(pts, c)
			L.draw_line(p, p + d * s, Color(c.lightened(0.5), c.a), 1.5, true)
		DROP:  # (2026-12-03: a drop of liquid, not a light: an egg whose back stretches out along its flight the faster it goes, each
			# drop its own shape (it.phase), a darker rim, its colour inside and a bright glint; a slow one is nearly round)
			var sp := it.vel.length()
			var d := it.vel / sp if sp > 1.0 else Vector2.DOWN
			var n := d.orthogonal()
			var own := fposmod(it.phase, 1.0)
			var st := 1.0 + clampf(sp / 420.0, 0.0, 2.2) * (0.6 + 0.8 * own)
			var wide := 0.82 + 0.3 * fposmod(it.phase * 3.7, 1.0)
			var tip := lerpf(1.0, 0.45, clampf((st - 1.0) / 2.2, 0.0, 1.0))
			var pts := PackedVector2Array()
			var inner := PackedVector2Array()
			for k in 16:
				var a := TAU * k / 16.0
				var ca := cos(a)
				var along := ca * (s if ca > 0.0 else s * st)
				var across := sin(a) * s * wide * (1.0 if ca > 0.0 else lerpf(1.0, tip, -ca))
				var q := d * along + n * across
				pts.append(p + q)
				inner.append(p + q * lerpf(0.72, 0.9, clampf((s - 10.0) / 60.0, 0.0, 1.0)) + d * s * 0.08)  # (a big drop: a thinner rim)
			# (a ready-made triangle fan: draw_colored_polygon cuts the shape up anew every frame, too slow for a hundred drops)
			RenderingServer.canvas_item_add_triangle_array(L.get_canvas_item(), _drop_fan, pts, PackedColorArray([Color(c.darkened(0.4), c.a)]))
			RenderingServer.canvas_item_add_triangle_array(L.get_canvas_item(), _drop_fan, inner, PackedColorArray([c]))
			_soft(L, p + d * s * 0.3 - n * s * 0.32 * (1.0 if own > 0.5 else -1.0), maxf(2.0, s * 0.5), Color(1, 1, 1, 0.9 * c.a))


func _draw_ring(L: Control, it: Item) -> void:
	var tt := it.t()
	var e := 1.0 - pow(1.0 - tt, 3.0)
	var r := lerpf(it.r0, it.r1, e)
	var w := lerpf(it.w0, it.w1, tt)
	var al := it.col.a * (1.0 - tt)
	if r <= 0.5 or al <= 0.003:
		return
	var hdr_c := Color(it.col.r * 1.28, it.col.g * 1.28, it.col.b * 1.28, 1.0)
	L.draw_set_transform_matrix(Transform2D(0.0, Vector2(1.0, it.squash), 0.0, it.pos) * Transform2D(it.age * 0.45 + it.phase, Vector2.ZERO))
	# Textured organic energy shockwave ring + razor HDR core arc (replaces flat concentric rings)
	var tex_r: float = r * 1.62
	L.draw_texture_rect(VfxNoise.pro_tex("vfx_ring_white"), Rect2(-tex_r, -tex_r, tex_r * 2.0, tex_r * 2.0), false, Color(hdr_c.r, hdr_c.g, hdr_c.b, al * 0.72))
	var pts := PackedVector2Array()
	for i in 49:
		pts.append(Vector2.from_angle(TAU * i / 48.0) * r)
	_ribbon(L, pts, _even(49, maxf(5.0, w * 3.0)), Color(hdr_c.r, hdr_c.g, hdr_c.b, al * 0.6))
	_ribbon(L, pts, _even(49, maxf(2.4, w * 0.8)), Color(1.48, 1.45, 1.40, al * 0.75))
	L.draw_set_transform_matrix(Transform2D.IDENTITY)


func _beam_points(it: Item, reach: float) -> PackedVector2Array:
	var d := it.b - it.a
	var ln := d.length()
	var n := d.orthogonal().normalized()
	var steps := maxi(2, int(ln / 22.0))
	var pts := PackedVector2Array()
	for i in steps + 1:
		var u := float(i) / steps
		if u > reach:
			pts.append(it.a + d * reach)
			break
		var off := 0.0
		if i > 0 and i < steps:
			off = randf_range(-it.jag, it.jag) + sin(u * PI * 3.0 - it.age * 14.0) * it.wave * sin(u * PI)
		pts.append(it.a + d * u + n * off)
	return pts


func _draw_beam(L: Control, it: Item) -> void:
	var tt := it.t()
	var reach := minf(1.0, tt / 0.22)
	var al := it.col.a * (1.0 if tt < 0.6 else 1.0 - (tt - 0.6) / 0.4)
	var pts := _beam_points(it, reach)
	if pts.size() < 2:
		return
	var w := it.w0 * (1.0 + 0.15 * sin(it.age * 40.0))
	var hdr_b := Color(it.col.r * 1.5, it.col.g * 1.5, it.col.b * 1.5, 1.0)
	for i in pts.size() - 1:  # the halo: overlapping soft lights along it
		var steps := maxi(1, int(pts[i].distance_to(pts[i + 1]) / 12.0))
		for j in steps:
			_soft(L, pts[i].lerp(pts[i + 1], float(j) / steps), w * 3.2, Color(it.col.r, it.col.g, it.col.b, al * 0.08))
	_ribbon(L, pts, _even(pts.size(), w * 1.9), Color(hdr_b.r, hdr_b.g, hdr_b.b, al * 0.85))
	_ribbon(L, pts, _even(pts.size(), maxf(2.0, w * 0.75)), Color(1.8, 1.75, 1.7, al))
	_soft(L, pts[pts.size() - 1], w * 3.8, Color(hdr_b.r, hdr_b.g, hdr_b.b, al * 0.85))
	_soft(L, pts[pts.size() - 1], w * 1.5, Color(1.55, 1.52, 1.48, al * 0.92))


func _draw_slash(L: Control, it: Item) -> void:
	var tt := it.t()
	var reach := minf(1.0, tt / 0.12)
	var thin := 1.0 if tt < 0.25 else 1.0 - (tt - 0.25) / 0.75
	var d := it.b - it.a
	var n := d.orthogonal().normalized()
	var steps := 16
	var pts := PackedVector2Array()
	var shape := PackedFloat32Array()
	for i in steps + 1:
		var u := float(i) / steps * reach
		pts.append(it.a + d * u + n * sin(u * PI) * d.length() * 0.12)
		shape.append(pow(maxf(0.0, sin(float(i) / steps * PI)), 0.8))
	var hdr := Color(it.col.r * 1.5, it.col.g * 1.5, it.col.b * 1.5, 0.9 * thin)
	for layer in 3:
		var wl: float = it.w0 * thin * [5.0, 2.0, 0.7][layer]
		var widths := PackedFloat32Array()
		for q in shape:
			widths.append(maxf(0.4, q * wl))
		_ribbon(L, pts, widths, [Color(it.col.r, it.col.g, it.col.b, 0.28 * thin), hdr, Color(1.8, 1.7, 1.6, thin)][layer])
	_soft(L, pts[steps / 2], it.w0 * 3.5 * thin, Color(it.col.r, it.col.g, it.col.b, 0.3 * thin))


func _draw_sigil(L: Control, it: Item) -> void:
	var tt := it.t()
	var drawn := 1.0 - pow(1.0 - minf(1.0, tt / 0.3), 3.0)
	var al := it.col.a * (1.0 if tt < 0.7 else 1.0 - (tt - 0.7) / 0.3)
	var r := it.r0 * (1.0 + 0.2 * (1.0 - drawn))
	var ang := it.age * it.spin
	var c := Color(it.col, al)
	L.draw_set_transform(it.pos, 0.0, Vector2(1.0, it.squash))
	_soft(L, Vector2.ZERO, r * 1.1, Color(it.col, al * 0.28))
	L.draw_arc(Vector2.ZERO, r, ang, ang + TAU * drawn, 90, Color(it.col, al * 0.25), 10.0, true)
	L.draw_arc(Vector2.ZERO, r, ang, ang + TAU * drawn, 90, c, 3.0, true)
	L.draw_arc(Vector2.ZERO, r * 0.8, -ang, -ang - TAU * drawn, 80, c, 1.6, true)
	L.draw_arc(Vector2.ZERO, r * 0.3, ang * 2.0, ang * 2.0 + TAU * drawn, 40, c, 1.6, true)
	# the star: every second corner joined, turning the other way
	var n := maxi(3, it.sides)
	var step := 2 if n >= 5 else 1
	for k in n:
		var p1 := Vector2.from_angle(-ang * 0.6 + k * TAU / n) * r * 0.8
		var p2 := Vector2.from_angle(-ang * 0.6 + (k + step) * TAU / n) * r * 0.8
		L.draw_line(p1, p1.lerp(p2, drawn), Color(it.col.lightened(0.3), al * 0.9), 2.0, true)
	# runes around the band between the rings
	var g := glyphs()
	var count := n * 2
	for k in count:
		if float(k) / count > drawn:
			break
		var a2 := ang + k * TAU / count + PI / count
		var center := Vector2.from_angle(a2) * r * 0.9
		for stroke in g[k % g.size()]:
			var pts := PackedVector2Array()
			for q: Vector2 in stroke:
				pts.append(center + q.rotated(a2 + PI / 2.0) * r * 0.055)
			L.draw_polyline(pts, c, 1.5, true)
	L.draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_dome(L: Control, it: Item) -> void:
	var tt := it.t()
	var reveal := 1.0 - pow(1.0 - minf(1.0, tt / 0.35), 3.0)
	var al := it.col.a * (1.0 if tt < 0.6 else 1.0 - (tt - 0.6) / 0.4)
	var r := it.r0
	var sq := it.squash
	L.draw_set_transform(it.pos, 0.0, Vector2(1.0, sq))
	_soft(L, Vector2.ZERO, r * 1.05, Color(it.col, al * 0.22 * reveal))
	var h := r / 5.5  # hex size
	var rows := int(r / (h * 1.5)) + 1
	for q in range(-rows * 2, rows * 2 + 1):
		for rr in range(-rows, rows + 1):
			var c := Vector2(h * sqrt(3.0) * (q + rr / 2.0), h * 1.5 * rr)
			var dist := c.length() / r
			if dist > 0.97 or dist > reveal * 1.05:
				continue
			var shimmer := maxf(0.0, sin(it.age * 9.0 - dist * 7.0)) * 0.35
			var a := al * (0.14 + 0.75 * pow(dist, 3.0) + shimmer)
			var pts := PackedVector2Array()
			for k in 7:
				pts.append(c + Vector2.from_angle(PI / 6.0 + k * TAU / 6.0) * h * 0.92)
			L.draw_polyline(pts, Color(it.col.lightened(0.3), a), 1.6, true)
	L.draw_arc(Vector2.ZERO, r * reveal, 0, TAU, 96, Color(it.col, al * 0.3), 16.0, true)
	L.draw_arc(Vector2.ZERO, r * reveal, 0, TAU, 96, Color(it.col.lightened(0.4), al), 3.0, true)
	L.draw_set_transform_matrix(Transform2D.IDENTITY)
