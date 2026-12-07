class_name CarnivalArt
extends RefCounted
## The carnival console's pictures (theme "carnival", 2026-11-30): drawn in code, under the names of the New UI's own pictures, so the HUD, the
## slot machine and the HP tube work exactly as before and only their look changes (UiSkin.tex asks here first). Only the artifacts and the
## Essence keep their painted art. Each picture is drawn once, at the size the old one was (its pixel size if the old picture is there), and kept.

const GOLD := Color(0.92, 0.74, 0.35)
const GOLD_HI := Color(1.0, 0.92, 0.66)
const GOLD_LO := Color(0.42, 0.28, 0.09)
const WOOD_HI := Color(0.36, 0.22, 0.12)
const WOOD_LO := Color(0.15, 0.08, 0.04)
const LACQUER_HI := Color(0.62, 0.1, 0.12)
const LACQUER_LO := Color(0.3, 0.03, 0.06)
const CREAM := Color(1.0, 0.98, 0.93)
const NAMES := ["slot_body", "slot_funnel_top", "slot_reel", "slot_lever_ball", "slot_lever_stick", "slot_lever_hub", "slot_lamp_on",
	"slot_lamp_off", "slot_tube_straight", "slot_tube_clamp", "chant_slot_empty", "nu_hp_lower", "nu_hp_upper", "nu_hp_gloss", "nu_hp_cap"]

static var _cache := {}
static var _stripes: Texture2D


static func clear() -> void:
	_cache.clear()


## The carnival picture of that name, or null (the old picture is used).
static func tex(name: String) -> Texture2D:
	if _cache.has(name):
		return _cache[name]
	var t: Texture2D = null
	if name in NAMES:
		t = _make(name)
	elif name.begins_with("button_"):
		var bits := name.split("_")  # button_<kind>_<state>
		if bits.size() == 3 and bits[1] in ["chant", "clear", "pass", "release"]:
			t = _button(bits[1], bits[2])
	_cache[name] = t
	return t


## White diagonal stripes on clear (repeats): laid over the HP liquid they make it a candy stick.
static func stripes() -> Texture2D:
	if _stripes == null:
		var n := 32
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var u := fposmod(float(x + y), float(n)) / n  # (45 degrees, one white and one clear band each 16 px)
				var a := clampf((absf(u - 0.5) - 0.22) * 14.0, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_stripes = ImageTexture.create_from_image(img)
	return _stripes


static func _size_of(name: String, fallback: Vector2i) -> Vector2i:
	for root in UiSkin.roots():
		for folder in UiSkin.FOLDERS:
			var p: String = root + folder + "/" + name + ".png"
			if ResourceLoader.exists(p):
				var old := load(p) as Texture2D
				if old != null:
					return Vector2i(old.get_width(), old.get_height())
	return fallback


static func _make(name: String) -> Texture2D:
	var img: Image
	match name:
		"slot_body":
			var s := _size_of(name, Vector2i(340, 250))
			img = _blank(s)
			var k := s.x / 170.0  # (the picture is the machine's 170 x 125 px, k px each)
			_rrect(img, Rect2(0, 0, s.x, s.y), 18.0 * k, LACQUER_HI, LACQUER_LO, 4.0 * k, GOLD)
			_rrect(img, Rect2(6 * k, 6 * k, s.x - 12 * k, 22 * k), 10.0 * k, Color(0.24, 0.02, 0.05), Color(0.16, 0.0, 0.03), 1.5 * k, GOLD_LO)  # (the marquee band: its studs are the lamps)
			_rrect(img, Rect2(16 * k, 31 * k, 140 * k, 66 * k), 6.0 * k, Color(0.07, 0.04, 0.03), Color(0.03, 0.02, 0.01), 3.0 * k, GOLD)  # (the window over the reels)
			_rrect(img, Rect2(20 * k, 104 * k, 130 * k, 14 * k), 6.0 * k, Color(0.2, 0.12, 0.06), Color(0.12, 0.07, 0.03), 1.5 * k, GOLD_LO)  # (the coin tray)
		"slot_funnel_top":
			var s := _size_of(name, Vector2i(215, 69))
			img = _blank(s)
			for y in range(int(s.y * 0.55), s.y):  # (only a short brass collar: a tall funnel would stand up over the stage's edge)
				var u := float(y) / s.y
				var inset := u * s.x * 0.22
				for x in range(int(inset), int(s.x - inset)):
					var v := absf(x - s.x / 2.0) / (s.x / 2.0 - inset + 0.001)
					img.set_pixel(x, y, GOLD_HI.lerp(GOLD_LO, clampf(v * 0.9 + u * 0.3, 0.0, 1.0)))
		"slot_reel":
			var s := _size_of(name, Vector2i(97, 113))
			img = _blank(s)
			for y in s.y:
				var u := absf(float(y) / s.y - 0.5) * 2.0
				var c := CREAM.lerp(Color(0.66, 0.6, 0.5), u * u)
				for x in s.x:
					img.set_pixel(x, y, c)
		"slot_lamp_on":
			img = _bulb(_size_of(name, Vector2i(26, 26)), Color(1.0, 0.86, 0.48), 1.0)
		"slot_lamp_off":
			img = _bulb(_size_of(name, Vector2i(26, 26)), Color(0.72, 0.55, 0.28), 0.45)
		"slot_lever_ball":
			img = _bulb(_size_of(name, Vector2i(28, 26)), Color(0.86, 0.1, 0.12), 1.0)
		"slot_lever_stick":
			var s := _size_of(name, Vector2i(12, 102))
			img = _blank(s)
			for x in s.x:
				var u := absf(float(x) / s.x - 0.38) * 2.0
				var c := Color(0.97, 0.97, 1.0).lerp(Color(0.45, 0.46, 0.52), clampf(u, 0.0, 1.0))
				for y in s.y:
					img.set_pixel(x, y, c)
		"slot_lever_hub":
			var s := _size_of(name, Vector2i(28, 38))
			img = _blank(s)
			_rrect(img, Rect2(0, 0, s.x, s.y), s.x * 0.4, GOLD_HI, GOLD_LO, 2.0, Color(0.3, 0.2, 0.06))
		"slot_tube_straight":
			var s := _size_of(name, Vector2i(400, 108))
			img = _blank(s)
			for y in s.y:
				var u := absf(float(y) / s.y - 0.42) * 2.0
				var c := GOLD_HI.lerp(GOLD_LO, clampf(u, 0.0, 1.0))
				c.a = 0.85
				for x in s.x:
					img.set_pixel(x, y, c)
		"slot_tube_clamp":
			var s := _size_of(name, Vector2i(40, 116))
			img = _blank(s)
			_rrect(img, Rect2(0, 0, s.x, s.y), 6.0, GOLD_HI, GOLD_LO, 2.0, Color(0.3, 0.2, 0.06))
		"chant_slot_empty":
			var s := Vector2i(104, 104)
			img = _blank(s)
			var c := Vector2(s) / 2.0
			for y in s.y:
				for x in s.x:
					var d := Vector2(x + 0.5, y + 0.5).distance_to(c) / (s.x / 2.0)
					if d > 1.0:
						continue
					var col: Color
					if d > 0.86:  # (the brass rim, lit from the top left)
						var lit := clampf(0.5 - (x - c.x + y - c.y) / s.x, 0.0, 1.0)
						col = GOLD_LO.lerp(GOLD_HI, lit)
					elif d > 0.78:
						col = Color(0.25, 0.15, 0.06)
					else:  # (the dark cup, deeper in the middle)
						col = Color(0.12, 0.07, 0.04).lerp(Color(0.03, 0.02, 0.01), 1.0 - d)
					col.a = clampf((1.0 - d) * s.x / 2.0, 0.0, 1.0)
					img.set_pixel(x, y, col)
		"nu_hp_lower":
			var s := Vector2i(int(NewUiLayout.HP_BAR.size.x), int(NewUiLayout.HP_BAR.size.y))
			img = _blank(s)
			var f: Rect2 = NewUiLayout.HP_FILL
			_rrect(img, f.grow(1.0), f.size.y / 2.0, Color(0.12, 0.05, 0.05, 0.92), Color(0.05, 0.02, 0.02, 0.92), 0.0, Color.BLACK)
		"nu_hp_upper":
			var s := Vector2i(int(NewUiLayout.HP_BAR.size.x), int(NewUiLayout.HP_BAR.size.y))
			img = _blank(s)
			var f: Rect2 = NewUiLayout.HP_FILL
			_outline(img, f.grow(2.0), f.size.y / 2.0 + 2.0, 3.0, GOLD, GOLD_LO)
			var tip := Vector2(f.end.x + 9.0, f.get_center().y)  # (the brass diamond on the tube's right end)
			for y in s.y:
				for x in s.x:
					var dd := absf(x + 0.5 - tip.x) + absf(y + 0.5 - tip.y)
					if dd < 9.0:
						img.set_pixel(x, y, GOLD_HI.lerp(GOLD_LO, clampf((x - tip.x + 9.0) / 18.0, 0.0, 1.0)))
		"nu_hp_gloss":
			var s := Vector2i(int(NewUiLayout.HP_BAR.size.x), int(NewUiLayout.HP_BAR.size.y))
			img = _blank(s)
			var f: Rect2 = NewUiLayout.HP_FILL
			for y in range(int(f.position.y + 3.0), int(f.position.y + f.size.y * 0.38)):
				var a := 0.55 * (1.0 - (y - f.position.y - 3.0) / (f.size.y * 0.38))
				for x in range(int(f.position.x + 10.0), int(f.end.x - 12.0)):
					img.set_pixel(x, y, Color(1, 1, 1, a))
		"nu_hp_cap":
			var r: Rect2 = NewUiLayout.HP_CAP
			var s := Vector2i(int(r.size.x), int(r.size.y))
			img = _blank(s)
			var c := Vector2(s) / 2.0
			var rad := s.x / 2.0
			for y in s.y:
				for x in s.x:
					var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
					if d > rad:
						continue
					var col := Color(0.22, 0.04, 0.06)
					if d > rad - 4.0:
						col = GOLD_HI.lerp(GOLD_LO, clampf(0.5 + (y - c.y) / s.y, 0.0, 1.0))
					elif _in_heart(Vector2(x + 0.5, y + 0.5), c + Vector2(0, -rad * 0.08), rad * 0.62):
						col = Color(0.85, 0.12, 0.16).lerp(Color(1.0, 0.5, 0.48), clampf(0.6 - (y - c.y + rad * 0.5) / rad, 0.0, 1.0))
					col.a = clampf(rad - d, 0.0, 1.0)
					img.set_pixel(x, y, col)
	if img == null:
		return null
	return ImageTexture.create_from_image(img)


## The wooden plates of the Chant strip: Chant (and Release) a big gold plate with a red rim, Clear and Pass dark wood with a brass edge.
static func _button(kind: String, state: String) -> Texture2D:
	var big := kind == "chant" or kind == "release"
	var s := Vector2i(184, 104) if big else Vector2i(106, 60)
	var img := _blank(s)
	var k := {"hover": 1.15, "pressed": 0.78, "disabled": 0.55}.get(state, 1.0) as float
	var rad := 13.0 if big else 9.0  # (no bigger than the 9-slice corners: UiTheme.puppet_button_styles)
	if big:
		_rrect(img, Rect2(0, 0, s.x, s.y), rad, Color(0.5, 0.06, 0.08), Color(0.32, 0.03, 0.05), 0.0, Color.BLACK)
		_rrect(img, Rect2(6, 6, s.x - 12, s.y - 12), rad - 5.0, _k(Color(1.0, 0.91, 0.62), k), _k(Color(0.7, 0.48, 0.16), k), 2.0, _k(GOLD_HI, k))
	else:
		_rrect(img, Rect2(0, 0, s.x, s.y), rad, _k(Color(0.38, 0.24, 0.13), k), _k(Color(0.19, 0.11, 0.05), k), 3.0, _k(GOLD, k))
	if state == "disabled":
		img.adjust_bcs(1.0, 0.35, 1.0)
	return ImageTexture.create_from_image(img)


static func _k(c: Color, k: float) -> Color:
	return Color(minf(c.r * k, 1.0), minf(c.g * k, 1.0), minf(c.b * k, 1.0), c.a)


static func _blank(s: Vector2i) -> Image:
	return Image.create(maxi(1, s.x), maxi(1, s.y), false, Image.FORMAT_RGBA8)


## A rounded box filled top to bottom from `top` to `bottom`, with a `border` px edge of `edge` (soft outside).
static func _rrect(img: Image, r: Rect2, rad: float, top: Color, bottom: Color, border: float, edge: Color) -> void:
	var x0 := maxi(0, int(r.position.x))
	var y0 := maxi(0, int(r.position.y))
	var x1 := mini(img.get_width(), int(ceilf(r.end.x)))
	var y1 := mini(img.get_height(), int(ceilf(r.end.y)))
	rad = minf(rad, minf(r.size.x, r.size.y) / 2.0)
	for y in range(y0, y1):
		var u := (y + 0.5 - r.position.y) / maxf(r.size.y, 1.0)
		var fill := top.lerp(bottom, u)
		for x in range(x0, x1):
			var d := _rr_dist(Vector2(x + 0.5, y + 0.5), r, rad)  # (< 0 inside)
			if d > 0.5:
				continue
			var col := edge if border > 0.0 and d > -border else fill
			var a := clampf(0.5 - d, 0.0, 1.0) * col.a
			var under := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, 1.0).lerp(under, 1.0 - a) if under.a > 0.0 else Color(col.r, col.g, col.b, a))


## Only the edge of a rounded box: `w` px, `hi` at the top fading to `lo` at the bottom.
static func _outline(img: Image, r: Rect2, rad: float, w: float, hi: Color, lo: Color) -> void:
	for y in img.get_height():
		var col := hi.lerp(lo, clampf((y - r.position.y) / maxf(r.size.y, 1.0), 0.0, 1.0))
		for x in img.get_width():
			var d := _rr_dist(Vector2(x + 0.5, y + 0.5), r, rad)
			if d > 0.5 or d < -w - 0.5:
				continue
			var a := clampf(0.5 - d, 0.0, 1.0) * clampf(w + 0.5 + d, 0.0, 1.0)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))


static func _rr_dist(p: Vector2, r: Rect2, rad: float) -> float:
	var c := r.get_center()
	var q := (p - c).abs() - (r.size / 2.0 - Vector2(rad, rad))
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - rad


## A glass bulb: white-hot in the middle, its colour round it, soft edge.
static func _bulb(s: Vector2i, col: Color, glow: float) -> Image:
	var img := _blank(s)
	var c := Vector2(s) / 2.0
	var rad := minf(s.x, s.y) / 2.0
	for y in s.y:
		for x in s.x:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c + Vector2(-rad * 0.2, -rad * 0.2)) / rad
			var e := Vector2(x + 0.5, y + 0.5).distance_to(c)
			if e > rad:
				continue
			var cc := Color(1, 1, 0.95).lerp(col, clampf(d * 1.4, 0.0, 1.0)) * Color(glow, glow, glow, 1.0)
			cc.a = clampf(rad - e, 0.0, 1.0)
			img.set_pixel(x, y, cc)
	return img


static func _in_heart(p: Vector2, c: Vector2, size: float) -> bool:
	var q := (p - c) / size
	q.y = -q.y + 0.25
	var v := q.x * q.x + q.y * q.y - 0.35
	return v * v * v - q.x * q.x * q.y * q.y * q.y < 0.0
