class_name CardFx
extends RefCounted
## Every marble card's own effect (the user, 2026-11-27): what it DOES picks its family (how it moves and feels), its
## NAME picks its motif (what it is made of). Attacks wind up, fly at the enemy shaking and hit hard; debuffs sink
## onto the enemy; self-buffs are calm and radiate from you; Powers are slow and grand; chant tricks weave round the
## card. Built from the Vfx toolkit, like SpellFx. Casting the same card again straight away (a Repeatable stack)
## plays a short version, so fights never drag.
##   play() returns the seconds until the effect lands (the fight waits that long before applying it).

## id -> [family, motif, flags]. flags: "big" (a heavier hit), "self" (it hurts you too), "line" (flies straight).
const CARDS := {
	"flicker": ["bolt", "flame", ""], "drop": ["healstream", "water", ""], "sharp_wind": ["hex", "wind", ""],
	"spark": ["bolt", "ember", ""], "steam_gun": ["bolt", "steam", "line"], "firelance": ["bolt", "flame", "line"],
	"smoke_screen": ["hex", "smoke", ""], "splash": ["aura", "water", ""], "wave": ["aura", "water", ""],
	"heat_wave": ["sweep", "ember", ""], "sea_sickness": ["sweep", "bubble", ""], "paper_cut": ["shuriken", "paper", ""],
	"tail_wind": ["accent", "wind", ""], "laser_beam": ["laser", "laser", "big self"], "steam_engine": ["weave", "gear", ""],
	"fire_storm": ["storm", "flame", ""], "geyser": ["geyser", "water", "big"], "hot_spring": ["healstream", "steam", ""],
	"elemental_core": ["elemcore", "prism", ""], "pressure_cooker": ["bolt", "steam", "big"], "chosen_one": ["smite", "light", "big"],
	"updraft": ["accent", "wind", ""], "alcohol": ["alcohol", "flame", ""], "cyclone": ["iceshards", "ice", ""],
	"heat_armor": ["aura", "ember", ""], "water_gun": ["cannon", "water", "line"], "ocean": ["aura", "water", "big"],
	"rain": ["shower", "water", ""], "set_fire_to_the_rain": ["firerain", "ember", ""], "mist": ["sweep", "steam", ""],
	"hail": ["fall", "ice", ""], "forest_fire": ["forest", "flame", ""], "circle_of_life": ["storm", "blood", "big"],
	"backdraft": ["implode", "flame", "big"], "heed_my_call": ["p_heed", "rune", ""], "stream": ["bolt", "water", "line"],
	"cold_feet": ["flashbang", "ice", ""], "snuffing_the_candle": ["bolt", "smoke", ""], "refreshing_wind": ["weave", "wind", ""],
	"thousand_cuts": ["slash", "wind", ""], "burn_them_all": ["sweep", "flame", "big"], "primitive_engine": ["weave", "gear", ""],
	"all_out": ["p_allout", "ember", ""], "stick_and_carrot": ["bolt", "shield", "big"], "adams_awakening": ["awakening", "flame", ""],
	"flame_of_vengeance": ["p_vengeance", "thorn", ""], "desperate_drop": ["cleansing", "ember", "big"],
	"fervor_of_the_first_apostle": ["p_halo", "light", ""], "implosion": ["orbs", "prism", "big"],
	"gaze_of_the_princess": ["flashbang", "star", ""], "carrot_and_stick": ["aura", "shield", ""], "ludwigs_passion": ["p_music", "note", "orange"],
	"thunderstorm": ["p_storm", "lightning", ""], "stoke_the_fire": ["storm", "flame", ""], "curse_of_the_night": ["p_night", "shadow", ""],
	"aoles_last_wish": ["p_wish", "star", ""], "adams_finger": ["radiate", "flame", ""], "glass_half_full": ["bolt", "glass", "self"],
	"air": ["redwind", "wind", ""], "adams_fist": ["fist", "flame", "big"], "sadistic_nature": ["hex", "blood", ""],
	"warm_up": ["bolt", "ember", ""], "elizes_hesitation": ["flashbang", "star", ""], "full_glass": ["fullglass", "blood", ""],
	"nilas_quickstep": ["dodge", "wind", ""], "energize": ["weave", "lightning", ""], "freeze": ["flashbang", "ice", "big"],
	"aoles_magic": ["weave", "star", ""], "rain_of_pain": ["needles", "blade", ""], "pyrophiliac": ["aura", "flame", ""],
	"sun_burn": ["smite", "sun", ""], "might_of_the_first_apostle": ["bolt", "light", "big"], "hot_blood": ["p_hotblood", "blood", ""],
	"glass_cannon": ["glasscannon", "glass", "big"], "ludwigs_inspiration": ["weave", "note", "orange"], "alchemy": ["weave", "prism", ""],
	"toxic_wind": ["sweep", "poison", ""], "over_exertion": ["weave", "gear", ""], "a_daughters_secret": ["flashbang", "shadow", "self"],
	"random_things_go": ["weave_you", "note", "orange"], "borrowed_warmth": ["drain", "flame", ""], "endless_well": ["p_well", "water", ""],
	"iron_maiden": ["aura", "thorn", ""], "embracing_the_pain": ["hemomancy", "shield", ""], "nilas_blades": ["slash", "blade", "bleed"],
	"knivels_innocence": ["aura", "shield", ""], "flagellum_of_the_first_apostle": ["p_whip", "thorn", ""],
	"a_brothers_cluelessness": ["aura", "shield", ""], "heat_center": ["heatcenter", "flame", ""], "moth_to_flame": ["hex", "moth", ""],
	"still_lake": ["weave", "water", ""], "aoles_grace": ["weave", "star", ""], "focus_fire": ["slash", "ember", ""],
	"bite": ["slash", "jaws", ""], "gone_like_the_wind": ["dodge", "wind", ""], "adams_resolve": ["p_resolve", "flame", ""],
	"whim_of_the_pianist": ["fall", "note", ""], "insight_of_the_pianist": ["weave", "note", ""], "a_brothers_cleverness": ["dodge", "wind", ""],
}

## motif -> [shape, colour, its light colour]. What a card is made of.
const MOTIFS := {
	"ember": [Vfx.SPARK, Color(1.0, 0.55, 0.15), Color(1.0, 0.8, 0.4)],
	"flame": [Vfx.GLOW, Color(1.0, 0.45, 0.1), Color(1.0, 0.75, 0.3)],
	"steam": [Vfx.SMOKE, Color(0.92, 0.93, 0.97, 0.75), Color(0.85, 0.95, 1.0)],
	"smoke": [Vfx.SMOKE, Color(0.28, 0.26, 0.3, 0.8), Color(1.0, 0.6, 0.3)],
	"water": [Vfx.DROP, Color(0.3, 0.65, 1.0), Color(0.6, 0.9, 1.0)],
	"bubble": [Vfx.BUBBLE, Color(0.55, 0.95, 0.85), Color(0.75, 1.0, 0.9)],
	"wind": [Vfx.CHEVRON, Color(0.8, 1.0, 0.92), Color(0.85, 1.0, 0.95)],
	"paper": [Vfx.SHARD, Color(0.97, 0.94, 0.85), Color(1.0, 1.0, 0.95)],
	"glass": [Vfx.CRYSTAL, Color(0.75, 0.95, 1.0), Color(0.9, 1.0, 1.0)],
	"blade": [Vfx.SHARD, Color(0.82, 0.86, 0.95), Color(0.9, 0.95, 1.0)],
	"ice": [Vfx.CRYSTAL, Color(0.6, 0.88, 1.0), Color(0.8, 0.95, 1.0)],
	"star": [Vfx.STAR, Color(1.0, 0.82, 0.4), Color(1.0, 0.92, 0.65)],
	"light": [Vfx.STAR, Color(1.0, 0.88, 0.5), Color(1.0, 0.97, 0.8)],
	"sun": [Vfx.GLOW, Color(1.0, 0.7, 0.25), Color(1.0, 0.9, 0.55)],
	"laser": [Vfx.SPARK, Color(0.3, 0.9, 1.0), Color(0.8, 1.0, 1.0)],  # (electric, not fire: the user 2026-11-28)
	"rune": [Vfx.RUNE, Color(0.85, 0.6, 1.0), Color(0.9, 0.8, 1.0)],
	"note": [Vfx.RUNE, Color(0.95, 0.75, 1.0), Color(1.0, 0.9, 1.0)],
	"thorn": [Vfx.THORN, Color(0.5, 0.78, 0.28), Color(0.65, 0.95, 0.4)],
	"leaf": [Vfx.DROP, Color(0.5, 0.85, 0.3), Color(1.0, 0.65, 0.2)],
	"jaws": [Vfx.DROP, Color(0.9, 0.12, 0.16), Color(1.0, 0.85, 0.85)],
	"blood": [Vfx.DROP, Color(0.9, 0.12, 0.16), Color(1.0, 0.35, 0.35)],
	"shadow": [Vfx.SMOKE, Color(0.25, 0.1, 0.35, 0.85), Color(0.7, 0.4, 1.0)],
	"poison": [Vfx.BUBBLE, Color(0.5, 0.95, 0.25), Color(0.7, 1.0, 0.4)],
	"moth": [Vfx.FLAKE, Color(0.95, 0.9, 0.75), Color(1.0, 0.8, 0.45)],
	"lightning": [Vfx.SPARK, Color(1.0, 0.95, 0.55), Color(1.0, 1.0, 0.8)],
	"gear": [Vfx.CROSS, Color(0.85, 0.65, 0.35), Color(1.0, 0.85, 0.55)],
	"shield": [Vfx.SHIELD, Color(0.4, 0.7, 1.0), Color(0.65, 0.85, 1.0)],
	"prism": [Vfx.STAR, Color(1.0, 0.6, 0.3), Color(0.9, 0.95, 1.0)],
}
const PRISM := [Color(1.0, 0.5, 0.2), Color(0.3, 0.65, 1.0), Color(0.6, 1.0, 0.8)]

static var _last := {}  # id -> when it last played (ms): a quick repeat plays the short version


static var _plus: Texture2D


## HEALING and SHIELD (the user, 2026-11-28): something hits your HP bar (an orb of green / blue light drops onto it),
## then small icons evaporate up from it, every size, the biggest about 1 cm (38 px): green neon plus signs for a heal,
## little blue shields for Shield; with a soft haze, a ring on the floor and a few sparkles. Every heal / Shield plays it.
static var _shield_icon: Texture2D


static func heal_mist(layer: Control, at: Vector2, n: int, delay := 0.0) -> void:
	if _plus == null:
		_plus = load("res://assets/Global/Fx/neon_plus.png")
	_mist(layer, at, n, delay, _plus, Color(0.35, 1.0, 0.5))


## THUNDERSTORM (the user, 2026-11-28): a dark cloud over the enemies for the rest of the fight; each time it strikes, a
## bolt drops straight down from it onto the enemy. The bolt: midpoint displacement (each pass splits every segment and
## pushes the middle sideways, half as far each pass), a few forks off it, drawn three times (wide faint glow, blue
## body, thin white core) with additive light, strobing and re-forming 2-3 times in its quarter second.
static func cloud_point(foes_at: Array) -> Vector2:
	if foes_at.is_empty():
		return Vector2(960, 200)
	var sx := 0.0
	for q in foes_at:
		sx += Vector2(q).x
	return Vector2(sx / foes_at.size(), 200.0)


static var _add: CanvasItemMaterial


static func _add_mat() -> CanvasItemMaterial:
	if _add == null:
		_add = CanvasItemMaterial.new()
		_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _add


static func storm_cloud(parent: Control, at: Vector2, width: float) -> Control:
	var cl := Control.new()
	cl.name = "StormCloud"
	cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.position = at
	cl.z_index = 40
	parent.add_child(cl)
	var names := ["smoke_01", "smoke_02", "smoke_04", "smoke_05", "smoke_06", "smoke_07", "smoke_08"]
	for i in 64:
		var pf := TextureRect.new()
		pf.texture = Vfx.fx_tex(names.pick_random())
		pf.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var s := randf_range(170, 270)
		pf.size = Vector2(s, s * 0.75)
		pf.pivot_offset = pf.size / 2.0
		var u := randf_range(-0.5, 0.5)
		var p := Vector2(u * width * 0.9, randf_range(-22, 18) - 30.0 * (1.0 - 4.0 * u * u))  # (a heap: higher in the middle)
		pf.position = p - pf.size / 2.0
		pf.rotation = randf() * TAU
		var shade := randf_range(0.09, 0.2)
		pf.modulate = Color(shade, shade, shade + 0.05, 0.0)
		cl.add_child(pf)
		var tw := pf.create_tween()
		tw.tween_property(pf, "modulate:a", randf_range(0.85, 0.97), 0.6).set_delay(i * 0.008)
		var drift := pf.create_tween().set_loops()  # (it churns slowly, all fight)
		var d := Vector2(randf_range(-16, 16), randf_range(-6, 6))
		var dur := randf_range(2.5, 4.5)
		drift.tween_property(pf, "position", pf.position + d, dur).set_trans(Tween.TRANS_SINE)
		drift.parallel().tween_property(pf, "rotation", pf.rotation + randf_range(-0.2, 0.2), dur).set_trans(Tween.TRANS_SINE)
		drift.tween_property(pf, "position", pf.position, dur).set_trans(Tween.TRANS_SINE)
		drift.parallel().tween_property(pf, "rotation", pf.rotation, dur).set_trans(Tween.TRANS_SINE)
	var lit := TextureRect.new()  # (light flickering inside it)
	lit.name = "Lit"
	lit.texture = Vfx.glow_tex()
	lit.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lit.size = Vector2(width * 0.6, 200)
	lit.position = -lit.size / 2.0
	lit.modulate = Color(0.7, 0.78, 1.0, 0.0)
	lit.material = _add_mat()
	cl.add_child(lit)
	var idle := lit.create_tween().set_loops()  # (now and then a faint flicker, so it feels alive)
	idle.tween_interval(randf_range(2.5, 4.0))
	idle.tween_property(lit, "modulate:a", 0.3, 0.05)
	idle.tween_property(lit, "modulate:a", 0.05, 0.08)
	idle.tween_property(lit, "modulate:a", 0.22, 0.05)
	idle.tween_property(lit, "modulate:a", 0.0, 0.2)
	return cl


static func _bolt_line(a: Vector2, b: Vector2, gens: int) -> PackedVector2Array:
	var pts: Array = [a, b]
	var off := a.distance_to(b) * 0.14
	for g in gens:
		var nx: Array = [pts[0]]
		for i in pts.size() - 1:
			var p0: Vector2 = pts[i]
			var p1: Vector2 = pts[i + 1]
			nx.append((p0 + p1) / 2.0 + (p1 - p0).orthogonal().normalized() * randf_range(-off, off))
			nx.append(p1)
		pts = nx
		off *= 0.5
	return PackedVector2Array(pts)


static func _bolt(a: Vector2, b: Vector2) -> Array:
	var trunk := _bolt_line(a, b, 6)
	var out := [trunk]
	for i in range(6, trunk.size() - 10):
		if randf() < 0.06 and out.size() < 5:
			var p := trunk[i]
			var d := (b - a).normalized().rotated(randf_range(0.35, 0.85) * (1.0 if randf() < 0.5 else -1.0))
			out.append(_bolt_line(p, p + d * (b - p).length() * randf_range(0.25, 0.5), 4))
	return out


static func zap(layer: Control, top: Vector2, to: Vector2, cloud: Control = null, shake := Callable()) -> void:
	var bl := Control.new()
	bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bl.size = layer.size  # (drawn plainly, not added as light: on the bright sky an added glow washes out to nothing)
	bl.z_index = 45
	layer.add_child(bl)
	var st := {"lines": _bolt(top, to), "a": 1.0}
	bl.draw.connect(func() -> void:
		var a: float = st.a
		var lines: Array = st.lines
		for k in lines.size():
			var pl: PackedVector2Array = lines[k]
			var w := 1.0 if k == 0 else 0.45
			bl.draw_polyline(pl, Color(0.35, 0.3, 0.95, 0.22 * a), 36.0 * w, true)
			bl.draw_polyline(pl, Color(0.45, 0.55, 1.0, 0.55 * a), 16.0 * w, true)
			bl.draw_polyline(pl, Color(0.75, 0.88, 1.0, 0.95 * a), 7.0 * w, true)
			bl.draw_polyline(pl, Color(1, 1, 1, a), 3.0 * w, true))
	var tw := bl.create_tween()
	for kf in [[1.0, 0.05, false], [0.15, 0.04, false], [1.0, 0.05, true], [0.3, 0.05, false], [0.8, 0.06, true], [0.4, 0.05, false], [0.0, 0.01, false]]:
		tw.tween_callback(func() -> void:
			if kf[2]:
				st.lines = _bolt(top, to)
			st.a = kf[0]
			bl.queue_redraw())
		tw.tween_interval(kf[1])
	tw.tween_callback(bl.queue_free)
	var fx := Vfx.make(layer, 46)
	if shake.is_valid():
		fx.shaker = shake
	fx.flash(Color(0.85, 0.9, 1.0, 0.35), 0.18)
	fx.glow(to, 200.0, Color(0.7, 0.8, 1.0, 0.6), 0.25)
	fx.glow(top, 260.0, Color(0.7, 0.8, 1.0, 0.7), 0.25)
	fx.ring(to, 10.0, 180.0, Color(0.85, 0.92, 1.0), 0.3, 6.0)
	fx.burst(to, 22, Color(0.85, 0.95, 1.0), Vector2(250, 700), Vector2(0.15, 0.35), Vector2(2, 5), Vfx.SPARK)
	fx.shake(10.0)
	if is_instance_valid(cloud):  # (the cloud lights up from inside)
		var lit: Control = cloud.get_node_or_null("Lit")
		if lit != null:
			var lt := lit.create_tween()
			lt.tween_property(lit, "modulate:a", 0.9, 0.03)
			lt.tween_property(lit, "modulate:a", 0.2, 0.06)
			lt.tween_property(lit, "modulate:a", 0.75, 0.04)
			lt.tween_property(lit, "modulate:a", 0.0, 0.3)


static func shield_mist(layer: Control, at: Vector2, n: int, delay := 0.0) -> void:
	if _shield_icon == null:
		_shield_icon = load("res://assets/Global/Fx/neon_shield.png")
	_mist(layer, at, n, delay, _shield_icon, Color(0.4, 0.7, 1.0))


static func _mist(layer: Control, at: Vector2, n: int, delay: float, icon: Texture2D, colr: Color) -> void:
	var v := Vfx.make(layer, 82)
	var drop := 0.18
	var mv := v.move(at + Vector2(0, -170), at, drop, 0.0, colr, 0.0, delay,  # (it hits the bar)
		func(vv: Vfx, it: Vfx.Item, _d: float) -> void:
			var o := vv.part(it.pos, Vector2.ZERO, Color(colr.lerp(Color.WHITE, 0.5), 1.0), 0.05, 12.0)
			o.size1 = o.size0
			var g := vv.part(it.pos, Vector2.ZERO, Color(colr, 0.5), 0.18, 26.0)
			g.size1 = 3.0)
	mv.accel = true
	var t := delay + drop
	v.glow(at, 130.0, Color(colr.lerp(Color.WHITE, 0.5), 0.8), 0.2, t)
	var ring := v.sprite("circle_02", at, Vector2.ZERO, Color(colr, 0.6), 0.7, 200, true, t)
	ring.aspect = 0.3
	ring.size0 = 30.0
	ring.spin = 0.0
	v.glow(at + Vector2(0, -30), 220.0, Color(colr, 0.25), 1.0, t)
	var count := clampi(12 + n * 3, 14, 34)
	for i in count:
		var sz := randf_range(5.0, 12.0) if i % 4 else randf_range(13.0, 19.0)  # (every size; the biggest about 1 cm)
		var p := v.part(at + Vector2(randf_range(-120, 120), randf_range(-12, 20)), Vector2(randf_range(-12, 12), -randf_range(45, 120)), Color(1, 1, 1, 1),
			randf_range(0.9, 1.6), sz, Vfx.GLOW, t + randf() * 0.6)
		p.tex = icon
		p.rot = 0.0  # (upright, every one: the user 2026-11-28)
		p.size0 = sz * 0.5
		p.size1 = sz
		p.grow = 0.25  # (it fades in growing, rises, and evaporates)
		p.hold = 0.35
		p.wobble = randf_range(10, 30)
		p.drag = 0.4
	for i in 6:  # (the haze)
		var m := v.sprite(["smoke_04", "smoke_05", "smoke_06"], at + Vector2(randf_range(-100, 100), randf_range(-10, 20)), Vector2(randf_range(-10, 10), -randf_range(30, 60)),
			Color(colr, 0.2), randf_range(1.0, 1.5), randf_range(60, 100), true, t + randf() * 0.4)
		m.size0 = 30.0
	for i in 12:
		var s := v.part(at + Vector2(randf_range(-110, 110), randf_range(-10, 20)), Vector2(randf_range(-8, 8), -randf_range(60, 140)), colr.lerp(Color.WHITE, 0.6), randf_range(0.6, 1.1), randf_range(1.5, 3.0), Vfx.DOT, t + randf() * 0.7)
		s.drag = 0.6


static func has(id: String) -> bool:
	return CARDS.has(id.trim_suffix(":charge"))


static func family(id: String) -> String:
	return String(CARDS.get(id, ["", "", ""])[0])


## The colour of the light card `id`'s effect gives off (its motif's kit), for what lands around it.
static func light_of(id: String) -> Color:
	var def: Array = CARDS.get(id.trim_suffix(":charge"), ["bolt", "ember", ""])
	if String(def[2]).contains("orange"):
		return Color(1.0, 0.6, 0.2)
	return KITS[KIT_OF.get(String(def[1]), "fire")].light


## What each motif is made of, as textures (Kenney's Particle Pack, CC0; see Vfx.fx_tex): its body (what flies and
## blooms), whether that body is light (additive) or matter, its impact bloom, what it leaves behind, and its colours.
##   tint: the body's colour ("fire" bodies use the fire ramp instead); light: its glow; after: the aftermath kind.
const KITS := {
	"fire": {"body": ["flame_01", "flame_02", "flame_03", "flame_04"], "add": true, "bloom": ["fire_01", "fire_02"], "after": "embers", "tint": Color(1, 0.55, 0.15), "light": Color(1.0, 0.55, 0.15), "fire": true},
	"steam": {"body": ["smoke_04", "smoke_05", "smoke_06"], "add": false, "bloom": ["smoke_07", "smoke_08"], "after": "steam", "tint": Color(0.95, 0.96, 1.0, 0.8), "light": Color(0.85, 0.95, 1.0)},
	"smoke": {"body": ["smoke_01", "smoke_02", "smoke_04"], "add": false, "bloom": ["smoke_07", "smoke_08"], "after": "soot", "tint": Color(0.25, 0.22, 0.24, 0.85), "light": Color(1.0, 0.6, 0.3)},
	"water": {"body": ["circle_05", "light_03"], "add": true, "bloom": ["muzzle_02", "muzzle_03"], "after": "drips", "tint": Color(0.35, 0.7, 1.0), "light": Color(0.55, 0.85, 1.0)},
	"bubble": {"body": ["circle_05"], "add": true, "bloom": ["smoke_09", "smoke_10"], "after": "bubbles", "tint": Color(0.5, 0.95, 0.8), "light": Color(0.7, 1.0, 0.9)},
	"poison": {"body": ["circle_05", "smoke_06"], "add": true, "bloom": ["smoke_09", "smoke_10"], "after": "bubbles", "tint": Color(0.5, 0.95, 0.25), "light": Color(0.7, 1.0, 0.4)},
	"wind": {"body": ["twirl_01", "twirl_02", "twirl_03"], "add": true, "bloom": ["twirl_03", "slash_03"], "after": "streaks", "tint": Color(0.82, 1.0, 0.93, 0.85), "light": Color(0.85, 1.0, 0.95)},
	"paper": {"body": ["light_03"], "add": true, "bloom": ["scratch_01", "slash_02"], "after": "paper", "tint": Color(1.0, 0.98, 0.9), "light": Color(1.0, 1.0, 0.95)},
	"glass": {"body": ["star_04", "light_03"], "add": true, "bloom": ["star_09", "flare_01"], "after": "shards", "tint": Color(0.8, 0.97, 1.0), "light": Color(0.85, 1.0, 1.0)},
	"ice": {"body": ["star_04", "light_03"], "add": true, "bloom": ["star_09", "magic_03"], "after": "shards", "tint": Color(0.65, 0.9, 1.0), "light": Color(0.75, 0.95, 1.0)},
	"light": {"body": ["star_06", "light_03"], "add": true, "bloom": ["star_09", "light_01"], "after": "glints", "tint": Color(1.0, 0.9, 0.55), "light": Color(1.0, 0.95, 0.7)},
	"rune": {"body": ["magic_05", "light_03"], "add": true, "bloom": ["magic_03", "light_01"], "after": "runes", "tint": Color(0.85, 0.6, 1.0), "light": Color(0.85, 0.65, 1.0)},
	"leaf": {"body": ["twirl_02", "light_03"], "add": true, "bloom": ["dirt_02", "twirl_03"], "after": "leaves", "tint": Color(0.55, 0.9, 0.35), "light": Color(0.7, 1.0, 0.45)},
	"thorn": {"body": ["scratch_01", "light_03"], "add": true, "bloom": ["dirt_01", "scorch_03"], "after": "leaves", "tint": Color(0.55, 0.85, 0.3), "light": Color(0.65, 0.95, 0.4)},
	"blood": {"body": ["circle_05"], "add": false, "bloom": ["dirt_01", "dirt_03"], "after": "drips", "tint": Color(0.75, 0.05, 0.1), "light": Color(1.0, 0.3, 0.3)},
	"shadow": {"body": ["smoke_02", "smoke_05"], "add": false, "bloom": ["smoke_09", "smoke_10"], "after": "soot", "tint": Color(0.22, 0.08, 0.3, 0.85), "light": Color(0.7, 0.4, 1.0)},
	"moth": {"body": ["light_03"], "add": true, "bloom": ["light_01", "star_07"], "after": "glints", "tint": Color(1.0, 0.85, 0.55), "light": Color(1.0, 0.8, 0.45)},
	"lightning": {"body": ["spark_01", "spark_02", "spark_03", "spark_04"], "add": true, "bloom": ["spark_02", "star_09"], "after": "arcs", "tint": Color(1.0, 0.95, 0.6), "light": Color(1.0, 1.0, 0.75)},
	"gear": {"body": ["magic_02", "light_03"], "add": true, "bloom": ["magic_04", "star_07"], "after": "glints", "tint": Color(1.0, 0.75, 0.4), "light": Color(1.0, 0.85, 0.55)},
	"shield": {"body": ["circle_02", "light_03"], "add": true, "bloom": ["circle_03", "light_01"], "after": "glints", "tint": Color(0.45, 0.75, 1.0), "light": Color(0.6, 0.85, 1.0)},
	"laser": {"body": ["spark_01", "spark_02", "spark_04"], "add": true, "bloom": ["spark_02", "star_09"], "after": "arcs", "tint": Color(0.35, 0.95, 1.0), "light": Color(0.5, 0.95, 1.0)},
}
## motif -> its kit (several motifs share one material).
const KIT_OF := {"ember": "fire", "flame": "fire", "sun": "fire", "laser": "laser", "steam": "steam", "smoke": "smoke",
	"water": "water", "bubble": "bubble", "poison": "poison", "wind": "wind", "paper": "paper", "glass": "glass", "blade": "glass",
	"ice": "ice", "star": "light", "light": "light", "prism": "light", "rune": "rune", "note": "rune", "leaf": "leaf",
	"thorn": "thorn", "blood": "blood", "jaws": "blood", "shadow": "shadow", "moth": "moth", "lightning": "lightning",
	"gear": "gear", "shield": "shield"}


## Plays card `id`'s effect from `from` (the card) to `dests` ({body, row, feet?} per enemy hit, or your panel), with
## `player` your middle and `chant` the chant row's. `n` is its number (damage, Shield...): bigger hits hit harder.
## `back` (optional): a layer drawn BEHIND the enemies, for glows and smoke that give depth.
static func play(layer: Control, id: String, from: Vector2, dests: Array, player: Vector2, chant: Vector2, n: int,
		shake: Callable, stop := Callable(), back: Control = null, row: Array = [], all_foes: Array = [], info: Dictionary = {}) -> float:
	var charge_only := id.ends_with(":charge")  # (Geyser / Elize's Hesitation only charging: a quiet gathering, not the blast)
	id = id.trim_suffix(":charge")
	var def: Array = CARDS.get(id, ["bolt", "ember", ""])
	var now := Time.get_ticks_msec()
	var quick := now - int(_last.get(id, -100000)) < 1400
	_last[id] = now
	var v := Vfx.make(layer)
	v.shaker = shake
	v.stopper = stop
	var fx := _Fx.new()
	fx.v = v
	fx.m = String(def[1])
	fx.kit = KITS[KIT_OF.get(fx.m, "fire")]
	fx.quick = quick
	fx.big = String(def[2]).contains("big")
	fx.line = String(def[2]).contains("line")
	fx.k = (1.3 if fx.big else 1.0) * (1.0 + 0.05 * clampi(n - 3, 0, 8)) * (0.75 if quick else 1.0)
	fx.back_layer = back
	fx.bleed = String(def[2]).contains("bleed")
	if String(def[2]).contains("orange"):  # (Ludwig's cards: orange, the user 2026-11-28)
		fx.kit = fx.kit.duplicate()
		fx.kit.light = Color(1.0, 0.6, 0.2)
		fx.kit.tint = Color(1.0, 0.55, 0.15)
	var foes: Array = []
	for d in dests:
		var body: Vector2 = d.body
		foes.append({"at": body, "feet": d.get("feet", body + Vector2(0, 110))})
	var you := player + Vector2(0, -20)
	var t := 0.0
	var fam := String(def[0])
	if charge_only:
		fam = "charging"
	match fam:
		"bolt": t = fx.fire_bolt(from, dests) if id == "spark" else fx.bolt(from, foes)
		"slash": t = fx.slashes(from, foes, 4 if fx.m == "wind" else 2)
		"shuriken": t = fx.shuriken(from, foes)
		"fall": t = fx.fall(from, foes)
		"smite": t = fx.smite(from, foes)
		"rise": t = fx.rise(from, foes)
		"beam": t = fx.beam(from, foes)
		"storm": t = fx.storm(from, foes)
		"implode": t = fx.implode(from, foes)
		"drain": t = fx.drain(from, foes, you)
		"sweep": t = fx.sweep(from, foes)
		"hex": t = fx.hex(from, foes)
		"aura": t = fx.water_aura(from, player) if id == "splash" else fx.aura(from, you)
		"shower": t = fx.shower(from, you)
		"flashbang": t = fx.flashbang(from, foes)
		"cannon": t = fx.water_cannon(from, foes)
		"fist": t = fx.fire_fist(from, foes)
		"charging": t = fx.charging(from)
		"hemomancy": t = fx.hemomancy(from, player)
		"heatcenter": t = fx.heat_center(from, foes, all_foes)
		"iceshards": t = fx.ice_shards(from, foes, int(info.get("hits", 1)))
		"orbs": t = fx.orbs_implode(from, foes, info.get("bag", []))
		"glasscannon": t = fx.glass_cannon(from, foes, info.get("chant", []))
		"elemcore": t = fx.elem_core(from, foes, info.get("hp", player))
		"p_hotblood": t = fx.p_hotblood(from, you)
		"laser": t = fx.laser(from, foes)
		"needles": t = fx.needles(from, foes)
		"firerain": t = fx.fire_rain(from, you)
		"weave_you": t = fx.weave(from, player)
		"embrace": t = fx.embrace(from, player)
		"fullglass": t = fx.full_glass(from, player, foes)
		"forest": t = fx.forest_fire(from, foes, all_foes)
		"cleansing": t = fx.cleansing(from, player, foes)
		"geyser": t = fx.geyser_blast(from, foes, all_foes)
		"healstream": t = fx.heal_stream(from, player)
		"p_heed": t = fx.p_heed(from, you)
		"p_allout": t = fx.p_allout(from, you)
		"p_vengeance": t = fx.p_vengeance(from, you)
		"p_halo": t = fx.p_halo(from, you)
		"p_music": t = fx.p_music(from, you)
		"p_storm": t = fx.p_storm(from, you, all_foes)
		"p_night": t = fx.p_night(from, row)
		"p_wish": t = fx.p_wish(from, you)
		"p_heart": t = fx.p_heart(from, you)
		"p_dice": t = fx.p_dice(from, you)
		"p_well": t = fx.p_well(from, you)
		"p_whip": t = fx.p_whip(from, you)
		"p_stonefist": t = fx.p_stonefist(from, you)
		"p_resolve": t = fx.p_resolve(from, you)
		"alcohol": t = fx.alcohol(from, you)
		"awakening": t = fx.awakening(from, player)
		"redwind": t = fx.red_wind(from, row)
		"dodge": t = fx.dodge_gust(from, player)
		"radiate": t = fx.power_rise(from, player) if id == "heed_my_call" else fx.radiate(from, you)
		"weave": t = fx.weave(from, chant)
		"accent": t = fx.accent(from)
	if String(def[2]).contains("self"):
		fx.backlash(from, you, t)
	return t


## The pieces, with what every card shares (its motif and its kit, how big, a quick repeat).
class _Fx:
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

	func bk() -> Vfx:
		if vb == null or not is_instance_valid(vb):
			vb = Vfx.make(back_layer, 0) if back_layer != null else v
			vb.shaker = v.shaker
		return vb

	func shape() -> int:
		return int(MOTIFS[m][0])

	func col() -> Color:
		return PRISM[randi() % 3] if m == "prism" else MOTIFS[m][1]

	func lit() -> Color:
		return kit.light if not kit.is_empty() else MOTIFS[m][2]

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
			tint = PRISM[randi() % 3]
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

	## Every attack's projectile curves round before it hits (the user, 2026-11-27): it swings out upward, on the
	## side AWAY from where it is heading (the longer way round), then comes in on the target. The control point
	## of its curve, from the middle of the straight line.
	static func swing(from: Vector2, to: Vector2) -> Vector2:
		var d := to - from
		var side := d.orthogonal().normalized()
		if side.y > 0.0:  # (always out over the top, never down into the floor)
			side = -side
		return side * d.length() * randf_range(0.7, 0.85)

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
