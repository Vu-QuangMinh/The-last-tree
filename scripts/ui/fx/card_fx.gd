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
	var motif := String(def[1])
	var kit: Dictionary = KITS[KIT_OF.get(motif, "fire")]
	var big := String(def[2]).contains("big")
	var line := String(def[2]).contains("line")
	var k := (1.3 if big else 1.0) * (1.0 + 0.05 * clampi(n - 3, 0, 8)) * (0.75 if quick else 1.0)
	var bleed := String(def[2]).contains("bleed")
	if String(def[2]).contains("orange"):
		kit = kit.duplicate()
		kit.light = Color(1.0, 0.6, 0.2)
		kit.tint = Color(1.0, 0.55, 0.15)
	var foes: Array = []
	for d in dests:
		var body: Vector2 = d.body
		foes.append({"at": body, "feet": d.get("feet", body + Vector2(0, 110))})
	var you := player + Vector2(0, -20)
	var fam := String(def[0])
	if charge_only:
		fam = "charging"
	var t := 0.0
	var ctx: CardFxPrimitives
	if fam in ["p_heed", "p_allout", "p_vengeance", "p_halo", "p_music", "p_storm", "p_night", "p_wish", "p_heart", "p_dice", "p_well", "p_whip", "p_stonefist", "p_resolve", "p_hotblood", "awakening"] or (fam == "radiate" and id == "heed_my_call"):
		var fx := CardFxPowers.new()
		fx.setup_ctx(v, motif, kit, quick, big, line, k, back, bleed)
		ctx = fx
		match fam:
			"p_hotblood": t = fx.p_hotblood(from, you)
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
			"awakening": t = fx.awakening(from, player)
			"radiate": t = fx.power_rise(from, player)
	elif fam in ["flashbang", "cannon", "fist", "charging", "hemomancy", "heatcenter", "iceshards", "orbs", "glasscannon", "elemcore", "laser", "needles", "firerain", "embrace", "fullglass", "forest", "cleansing", "geyser", "alcohol", "redwind", "dodge"] or (fam == "bolt" and id == "spark") or (fam == "aura" and id == "splash"):
		var fx := CardFxSpecials.new()
		fx.setup_ctx(v, motif, kit, quick, big, line, k, back, bleed)
		ctx = fx
		match fam:
			"bolt": t = fx.fire_bolt(from, dests)
			"aura": t = fx.water_aura(from, player)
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
			"laser": t = fx.laser(from, foes)
			"needles": t = fx.needles(from, foes)
			"firerain": t = fx.fire_rain(from, you)
			"embrace": t = fx.embrace(from, player)
			"fullglass": t = fx.full_glass(from, player, foes)
			"forest": t = fx.forest_fire(from, foes, all_foes)
			"cleansing": t = fx.cleansing(from, player, foes)
			"geyser": t = fx.geyser_blast(from, foes, all_foes)
			"alcohol": t = fx.alcohol(from, you)
			"redwind": t = fx.red_wind(from, row)
			"dodge": t = fx.dodge_gust(from, player)
	else:
		var fx := CardFxFamilies.new()
		fx.setup_ctx(v, motif, kit, quick, big, line, k, back, bleed)
		ctx = fx
		match fam:
			"bolt": t = fx.bolt(from, foes)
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
			"aura": t = fx.aura(from, you)
			"shower": t = fx.shower(from, you)
			"weave_you": t = fx.weave(from, player)
			"healstream": t = fx.heal_stream(from, player)
			"radiate": t = fx.radiate(from, you)
			"weave": t = fx.weave(from, chant)
			"accent": t = fx.accent(from)
	if String(def[2]).contains("self") and ctx != null:
		ctx.backlash(from, you, t)
	return t
