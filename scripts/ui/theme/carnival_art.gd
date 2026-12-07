class_name CarnivalArt
extends RefCounted
## The carnival console's pictures (theme "carnival"): hand-painted assets in assets/Puppet/UI/Carnival/, mapped under the names
## of the New UI's own pictures so the HUD, the slot machine and the HP tube work without changing layout code (UiSkin.tex asks
## here first). Slot reel / lever / lamps / straight tube defer to assets/Puppet/UI/SlotMachine/.

const DIR := "res://assets/Puppet/UI/Carnival/"
const FILE_MAP := {
	"slot_body": "carnival_slot_body",
	"slot_funnel_top": "carnival_slot_funnel",
	"slot_tube_clamp": "carnival_slot_clamp",
	"chant_slot_empty": "carnival_chant_cup",
	"nu_hp_lower": "carnival_hp_lower",
	"nu_hp_upper": "carnival_hp_upper",
	"nu_hp_gloss": "carnival_hp_gloss",
	"nu_hp_cap": "carnival_hp_cap",
}

static var _cache := {}
static var _stripes: Texture2D


static func clear() -> void:
	_cache.clear()


## The carnival picture of that name, or null (so UiSkin falls through to Puppet's shared art, e.g. UI/SlotMachine).
static func tex(name: String) -> Texture2D:
	if _cache.has(name):
		return _cache[name]
	var t: Texture2D = null
	if FILE_MAP.has(name):
		t = _load_png(str(FILE_MAP[name]))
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


static func _load_png(stem: String) -> Texture2D:
	var p := DIR + stem + ".png"
	if ResourceLoader.exists(p):
		return load(p) as Texture2D
	return null


## The wooden / gold plates of the Chant strip: normal returns the painted texture; hover/pressed/disabled modulate a cached copy.
static func _button(kind: String, state: String) -> Texture2D:
	var stem := "carnival_btn_chant" if (kind == "chant" or kind == "release") else "carnival_btn_wood"
	var base := _load_png(stem)
	if base == null:
		return null
	if state == "normal":
		return base
	var img := base.get_image()
	if img == null:
		return base
	img = img.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	match state:
		"hover":
			img.adjust_bcs(1.14, 1.04, 1.05)
		"pressed":
			img.adjust_bcs(0.78, 1.06, 0.96)
		"disabled":
			img.adjust_bcs(0.58, 0.95, 0.35)
	return ImageTexture.create_from_image(img)
