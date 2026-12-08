class_name DecArt
extends RefCounted
## The December HUD themes ("dec_1" .. "dec_8"): painted assets in assets/Puppet/UI/Dec<1..8>/,
## mapped under standard HUD / SlotMachine / HP names when UiSkin.is_dec() is active.

const FILE_MAP := {
	"slot_body": "dec_slot_body",
	"slot_funnel_top": "dec_slot_funnel",
	"slot_reel": "dec_slot_reel",
	"slot_lamp_on": "dec_slot_lamp_on",
	"slot_lamp_off": "dec_slot_lamp_off",
	"slot_lever_ball": "dec_slot_lever_ball",
	"slot_lever_stick": "dec_slot_lever_stick",
	"slot_lever_hub": "dec_slot_lever_hub",
	"nu_hp_lower": "dec_hp_lower",
	"nu_hp_upper": "dec_hp_upper",
	"nu_hp_cap": "dec_hp_cap",
}

static var _cache := {}
static var _cache_idx := -1
static var _empty_tex: Texture2D


static func clear() -> void:
	_cache.clear()
	_cache_idx = -1


static func _dir() -> String:
	return "res://assets/Puppet/UI/Dec%d/" % UiSkin.dec_index()


static func _transparent_1px() -> Texture2D:
	if _empty_tex == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.set_pixel(0, 0, Color(0, 0, 0, 0))
		_empty_tex = ImageTexture.create_from_image(img)
	return _empty_tex


## The Dec theme picture of `name`, or null (so UiSkin falls through to Puppet's shared art).
static func tex(name: String) -> Texture2D:
	var idx := UiSkin.dec_index()
	if idx <= 0:
		return null
	if _cache_idx != idx:
		_cache.clear()
		_cache_idx = idx
	if _cache.has(name):
		return _cache[name]
	var t: Texture2D = null
	if name == "chant_slot_empty" or name == "nu_hp_gloss":
		t = _transparent_1px()
	elif FILE_MAP.has(name):
		t = _load_png(str(FILE_MAP[name]))
	elif name.begins_with("dec_"):
		t = _load_png(name)
	elif name.begins_with("button_"):
		var bits := name.split("_")  # button_<kind>_<state>
		if bits.size() == 3 and bits[1] in ["chant", "clear", "pass", "release"]:
			t = _button(bits[1], bits[2])
	_cache[name] = t
	return t


static func _load_png(stem: String) -> Texture2D:
	var p := _dir() + stem + ".png"
	if ResourceLoader.exists(p):
		return load(p) as Texture2D
	return null


## Painted buttons of the December HUD: normal returns the original texture; hover/pressed/disabled modulate a cached copy.
static func _button(kind: String, state: String) -> Texture2D:
	var stem := "dec_btn_pass"
	match kind:
		"chant":
			stem = "dec_btn_chant"
		"release":
			stem = "dec_btn_chant_blank"
		"clear":
			stem = "dec_btn_clear"
		"pass":
			stem = "dec_btn_pass"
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
			img.adjust_bcs(0.56, 0.95, 0.35)
	return ImageTexture.create_from_image(img)
