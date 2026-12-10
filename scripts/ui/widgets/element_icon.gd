class_name ElementIcon
extends Control
## One element: a white disc with a coloured rim and the element's picture (flame, drop, swirl), or a tri-colour orb for "?" (any / hidden).

var el := "F"
var armored := false
var ghost := false:  # will be removed by the current chant (preview)
	set(v):
		ghost = v
		_sync_process()
var temp := false  # conjured: fades at end of turn
var frozen := false
var freeze_n := 0  # how many turns it stays frozen: written at its top right
var wall := false  # part of a hedge wall (Bramble Matron): a ring of thorny bramble around it
var burning := false:  # will burn away (Burn takes the leftmost): flames rise off it, like Flame Lash's fire
	set(v):
		burning = v
		_sync_flames()
		_sync_process()
var poisoned := false:  # will be eaten by Poison (it takes the rightmost): green venom bubbling on it
	set(v):
		poisoned = v
		_sync_process()
var sealed := false  # upgraded away: a purple wax seal covers it (this Essence isn't needed any more)
var cracked := 0.0:  # 0..1: fractures spreading across it, white light blazing out (Annihilate)
	set(v):
		cracked = v
		_sync_process()
var _cracks: Array = []  # fracture lines, in orb units (centre 0,0, radius 1): each a PackedVector2Array
var _sparks: Array = []  # light spewing out of the cracks: [pos, vel, life] in pixels from the centre
var highlight := false:
	set(v):
		highlight = v
		_sync_process()
var carve := ""  # a carved marble's symbol (the new fight: "sword", "heart"...): drawn on the ball wherever it is
var plain := false  # Studio spell card top sockets: draw the plain glass marble without inner sigil
var dim := false
var hover_lift := 0.0  # px the icon floats up while the mouse is on it
var _lift_tween: Tween
const HIT_GROW := 0.0  # OFF. 0.05 = a clickable area 10% bigger than the icon
var hit_grow := 0.0  # HIT_GROW on the Essence you click in the Bag and the chant
const SNAP := true  # the pointer jumps onto the nearest Essence when it comes close (WoodCursor draws it there)
const SNAP_PX := 14.0  # how far outside an Essence it still catches (CLEAR / CHANT stand further off than this)
var snap := false:
	set(v):
		snap = v and SNAP
		if snap:
			add_to_group("snap_orb")


func _has_point(p: Vector2) -> bool:
	if snap and is_inside_tree():
		return _snap_pick(get_global_transform() * p) == self
	return Rect2(Vector2.ZERO, size).grow(size.x * hit_grow).has_point(p)


## Does the pointer at `at` catch this Essence?
func snap_reaches(at: Vector2) -> bool:
	return at.distance_to(get_global_transform() * (size / 2.0)) <= size.x / 2.0 + SNAP_PX


## The nearest Essence within reach of `at`: only ever one, so a click can't land on its neighbour.
func _snap_pick(at: Vector2) -> ElementIcon:
	var best: ElementIcon = null
	var best_d := INF
	for o: ElementIcon in get_tree().get_nodes_in_group("snap_orb"):
		if o.snap and o.is_visible_in_tree() and o.modulate.a > 0.5 and not o.is_queued_for_deletion() and o.snap_reaches(at):
			var d := at.distance_to(o.get_global_transform() * (o.size / 2.0))
			if d < best_d:
				best = o
				best_d = d
	return best


## New theme: the bead art for each element (anything else, "?" included, is the wildcard bead)
const ART := {"F": "essence_fire", "W": "essence_water", "A": "essence_wind"}
## the halo colour of a lit orb
const GLOW := {"F": Color(1.0, 0.28, 0.22), "W": Color(0.25, 0.6, 1.0), "A": Color(0.3, 0.9, 0.68)}  # (the glass marbles: ruby red, sea blue, jade green leaning blue)


## The glass marble picture of a carved marble ("essence_fire_sword"), or "" when there is none (then the plain ball and the stamped disc are drawn).
static func carved_art(p_el: String, p_carve: String) -> String:
	if p_carve == "" or p_carve == "star" or p_carve == "gone" or not ART.has(p_el):
		return ""
	var n := "%s_%s" % [ART[p_el], p_carve]
	return n if UiSkin.tex(n) != null else ""


static func make(p_el: String, px := 40.0) -> ElementIcon:
	var i := ElementIcon.new()
	i.el = p_el
	if p_el.contains("|"):  # ("F|sword": a carved marble, for the places that only pass a letter: the reels, the tray)
		i.el = p_el.get_slice("|", 0)
		i.carve = p_el.get_slice("|", 1)
	i.custom_minimum_size = Vector2(px, px)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # (the painted Essence are 128 px and drawn at 50-65: mipmaps keep them smooth, not rough)
	_sync_process()


func _sync_process() -> void:
	set_process(burning or poisoned or ghost or highlight or cracked > 0.0 or not _sparks.is_empty())


func refresh() -> void:
	queue_redraw()


var _flames: BurnFlames


func _sync_flames() -> void:
	if burning and _flames == null:
		_flames = BurnFlames.new()
		add_child(_flames)
	elif not burning and _flames != null:
		_flames.queue_free()
		_flames = null


## The fire of a burning orb: the same glowing flames as the Flame Lash's fireball leaves on its target (SpellFx.fire_ramp, the Vfx glow, drawn additively), but
## rising for as long as the orb burns: tongues of fire climb off its top, drift a little, shrink and go to smoke-red.
class BurnFlames extends Control:
	var _p: Array = []  # [pos from the orb's centre, vel, age, life, size, wobble phase]
	var _acc := 0.0
	var _mat: CanvasItemMaterial

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mat = CanvasItemMaterial.new()
		_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = _mat
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _process(d: float) -> void:
		var par := get_parent() as Control
		if par == null:
			return
		var r := minf(par.size.x, par.size.y) * 0.5
		var k := r / 20.0  # (everything is made for an orb of 40 px)
		_acc += d * 34.0
		while _acc >= 1.0:
			_acc -= 1.0
			var a := randf_range(-PI * 0.85, -PI * 0.15)  # (off the upper half of the ball)
			_p.append([Vector2.from_angle(a) * r * randf_range(0.2, 0.85), Vector2(randf_range(-14.0, 14.0), -randf_range(80.0, 160.0)) * k, 0.0, randf_range(0.5, 0.85), randf_range(14.0, 26.0) * k, randf() * TAU])
		for q in _p:
			q[2] += d
			q[0] += q[1] * d + Vector2(sin(q[2] * 9.0 + q[5]) * 18.0 * k * d, 0.0)
		_p = _p.filter(func(q): return q[2] < q[3])
		queue_redraw()

	func _draw() -> void:
		var par := get_parent() as Control
		if par == null:
			return
		var c := par.size / 2.0
		var r := minf(par.size.x, par.size.y) * 0.5
		draw_texture_rect(Vfx.glow_tex(), Rect2(c - Vector2(r, r) * 1.5, Vector2(r, r) * 3.0), false, Color(1.0, 0.45, 0.1, 0.35))  # (a warm halo)
		var ramp := SpellFx.fire_ramp()
		for q in _p:
			var u: float = q[2] / q[3]
			var sz: float = lerpf(q[4], q[4] * 0.15, u)
			draw_texture_rect(Vfx.glow_tex(), Rect2(c + q[0] - Vector2(sz, sz), Vector2(sz, sz) * 2.0), false, ramp.sample(u))


## The mouse is over this element (or has left): it floats up 3 px and drops back.
func set_hover(on: bool) -> void:
	if is_instance_valid(_lift_tween):
		_lift_tween.kill()
	_lift_tween = create_tween()
	_lift_tween.tween_method(func(v: float):
		hover_lift = v
		queue_redraw(), hover_lift, 3.0 if on else 0.0, 0.08)


func _process(d: float) -> void:
	var active := false
	if burning or poisoned or ghost or highlight:
		queue_redraw()  # the flames flicker, the venom bubbles, a doomed Essence blinks
		active = true
	if cracked > 0.0 or not _sparks.is_empty():
		_spew(d)
		queue_redraw()
		active = true
	if not active:
		set_process(false)


## Its own random fracture pattern: a few jagged lines wandering out from near the middle, some branching.
func _make_cracks() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = get_instance_id()
	for i in g.randi_range(4, 6):
		var p := Vector2(g.randf_range(-0.2, 0.2), g.randf_range(-0.2, 0.2))
		var ang := g.randf() * TAU
		var path := PackedVector2Array([p])
		for s in 14:
			# wander, but keep heading outwards so it reaches the rim
			var outward := p.angle() if p.length() > 0.05 else ang
			ang = lerp_angle(ang, outward, 0.35) + g.randf_range(-0.8, 0.8)
			p += Vector2.from_angle(ang) * g.randf_range(0.12, 0.24)
			path.append(p)
			if p.length() > 1.0:
				break
		_cracks.append(path)
		if path.size() > 2 and g.randf() < 0.75:
			var q: Vector2 = path[g.randi_range(1, path.size() - 2)]
			var ba := ang + g.randf_range(0.7, 1.7) * (1.0 if g.randf() < 0.5 else -1.0)
			var branch := PackedVector2Array([q])
			for s in g.randi_range(2, 4):
				ba += g.randf_range(-0.7, 0.7)
				q += Vector2.from_angle(ba) * g.randf_range(0.08, 0.2)
				branch.append(q)
			_cracks.append(branch)


## The part of a fracture that has opened so far (they grow outward as `cracked` rises).
func _open_part(path: PackedVector2Array, r: float, c: Vector2) -> PackedVector2Array:
	var want := cracked * (path.size() - 1)
	var out := PackedVector2Array()
	for i in path.size():
		if i <= want:
			out.append(c + path[i] * r)
		else:
			out.append(c + path[i - 1].lerp(path[i], want - (i - 1)) * r)
			break
	return out


## Sparks of light spray out of the cracks, more and faster as it's about to break.
func _spew(d: float) -> void:
	var r := minf(size.x, size.y) / 2.0 - 2.0
	if cracked > 0.05 and not _cracks.is_empty():
		var n := int(cracked * cracked * 90.0 * d) + (1 if randf() < cracked * 60.0 * d else 0)
		for k in n:
			var path: PackedVector2Array = _cracks[randi() % _cracks.size()]
			var at: Vector2 = path[mini(path.size() - 1, randi() % path.size())] * r
			var dir := at.normalized() if at.length() > 0.01 else Vector2.from_angle(randf() * TAU)
			dir = dir.rotated(randf_range(-0.6, 0.6))
			_sparks.append([at, dir * randf_range(60.0, 220.0) * (0.5 + cracked), 1.0])
	for s in _sparks:
		s[0] += s[1] * d
		s[1] *= 0.93
		s[2] -= d * 2.2
	_sparks = _sparks.filter(func(s): return s[2] > 0.0)


## A blob of purple sealing wax pressed over the orb: a wobbly rim where the wax spread, a pressed ring and a
## tree sigil stamped in the middle, with a glossy highlight. It hides the element underneath.
func _draw_seal(c: Vector2, r: float) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = hash(el) + 7
	var rim := PackedVector2Array()
	var n := 22
	for k in n:
		var a := k * TAU / n
		rim.append(c + Vector2.from_angle(a) * r * (1.08 + g.randf_range(-0.06, 0.1)))
	draw_colored_polygon(rim, Color(0.3, 0.08, 0.36))
	var body := PackedVector2Array()
	for p in rim:
		body.append(c + (p - c) * 0.9)
	draw_colored_polygon(body, Color(0.55, 0.2, 0.62))
	draw_circle(c, r * 0.7, Color(0.46, 0.14, 0.52))
	draw_arc(c, r * 0.7, 0, TAU, 28, Color(0.72, 0.42, 0.8), maxf(1.0, r * 0.07))
	# the stamped sigil: a little tree (the last tree)
	var ink := Color(0.3, 0.06, 0.34)
	var w := maxf(1.2, r * 0.09)
	draw_line(c + Vector2(0, r * 0.42), c + Vector2(0, -r * 0.3), ink, w)
	for k in 3:
		var y := -r * 0.3 + k * r * 0.22
		var span := r * (0.18 + k * 0.1)
		draw_line(c + Vector2(0, y - r * 0.08), c + Vector2(-span, y + r * 0.1), ink, w)
		draw_line(c + Vector2(0, y - r * 0.08), c + Vector2(span, y + r * 0.1), ink, w)
	# gloss
	draw_circle(c + Vector2(-r * 0.38, -r * 0.42), r * 0.16, Color(1, 0.85, 1, 0.35))


func _draw() -> void:
	draw_set_transform(Vector2(0, -hover_lift), 0.0, Vector2.ONE)
	var r := minf(size.x, size.y) / 2.0 - 2.0
	var c := size / 2.0
	if sealed:
		if not (UiSkin.draw_fit(self, "wax_seal_on_card", c, r * 2.25) or UiSkin.draw_fit(self, "wax_seal", c, r * 2.3)):  # New theme: the painted wax seal
			_draw_seal(c, r)
		return
	var a := 1.0
	if ghost:
		# it fades in and out (all of them together) instead of being crossed out, so you still see what it is
		a = 0.2 + 0.65 * (0.5 + 0.5 * cos(Time.get_ticks_msec() / 1000.0 * TAU / 1.2))
	elif dim:
		a = 0.45
	var now_s := Time.get_ticks_msec() / 1000.0
	var pulse := 0.5 + 0.5 * sin(now_s * 5.0)
	if wall:  # (the ring of bramble goes UNDER the Essence: drawn first, the orb covers its inner rim)
		var ring := _wall_ring()
		if ring != null:  # (the painted ring: scaled so its opening is a little smaller than the orb)
			var k := r * 0.81 / _wall_hole_px
			draw_texture_rect(ring, Rect2(c - ring.get_size() * k * 0.5, ring.get_size() * k), false)
		else:  # no picture: a ring of bramble drawn in code, dark green, with thorns sticking out
			draw_arc(c, r + 1.5, 0, TAU, 32, Color(0.2, 0.32, 0.12), maxf(2.5, r * 0.22), true)
			for k in 8:
				var ta := k * TAU / 8.0 + 0.3
				var tb := c + Vector2.from_angle(ta) * (r + 1.0)
				var tt := c + Vector2.from_angle(ta) * (r + r * 0.42)
				var ts := Vector2.from_angle(ta + PI / 2.0) * r * 0.12
				draw_colored_polygon(PackedVector2Array([tb - ts, tt, tb + ts]), Color(0.36, 0.25, 0.12))
	if highlight:
		# Lit (the chant is building this orb): smooth feathered HDR aura instead of banded circles
		var gc: Color = GLOW.get(el, Color(1.0, 0.92, 0.65))
		var gtex: Texture2D = Vfx.glow_tex()
		var outer_r: float = r * (1.88 + 0.16 * pulse)
		var inner_r: float = r * (1.32 + 0.08 * pulse)
		draw_texture_rect(gtex, Rect2(c - Vector2(outer_r, outer_r), Vector2(outer_r, outer_r) * 2.0), false, Color(gc.r * 1.15, gc.g * 1.15, gc.b * 1.15, 0.42 + 0.16 * pulse))
		draw_texture_rect(gtex, Rect2(c - Vector2(inner_r, inner_r), Vector2(inner_r, inner_r) * 2.0), false, Color(gc.r * 1.35 + 0.18, gc.g * 1.35 + 0.18, gc.b * 1.35 + 0.18, 0.55 + 0.20 * pulse))
	if el == "stone":
		_draw_stone(c, r)
		return
	var glass := carved_art(el, carve)
	if el == "hidden" and UiSkin.draw_fit(self, "essence_unknown", c, r * 2.0 + 2.0, Color(1, 1, 1, a)):
		pass  # (Puppet: the grey wooden ball with the brass question mark)
	elif el == "hidden":
		# Blind: you can't see what it is. A grey mystery disc (not the rainbow Any bead, which a painted Essence uses)
		draw_circle(c, r, Color(0.42, 0.44, 0.5, a), true, -1.0, true)
		draw_arc(c, r - 1.0, 0.0, TAU, 40, Color(0.22, 0.23, 0.28, a), maxf(1.5, r * 0.1), true)
		var hf := get_theme_default_font()
		var hs := int(r * 1.35)
		draw_string(hf, c + Vector2(-hs * 0.28, hs * 0.36), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, hs, Color(0.85, 0.87, 0.92, a))
	elif UiSkin.is_puppet() and glass == "" and StudioCardData.orb_plain_tex("?" if carve == "star" else el) != null:
		var pt: Texture2D = StudioCardData.orb_plain_tex("?" if carve == "star" else el)
		if plain:
			var pr: float = minf(size.x, size.y) * 0.5
			draw_texture_rect(pt, Rect2(c - Vector2(pr, pr) + Vector2(0.0, maxf(0.8, pr * 0.06)), Vector2(pr * 2.0, pr * 2.0)), false, Color(0.0, 0.0, 0.0, 0.55 * a))
			draw_texture_rect(pt, Rect2(c - Vector2(pr, pr), Vector2(pr * 2.0, pr * 2.0)), false, Color(1, 1, 1, a))
		else:
			var rr: float = r + 1.0
			draw_texture_rect(pt, Rect2(c - Vector2(rr, rr), Vector2(rr * 2.0, rr * 2.0)), false, Color(1, 1, 1, a))
	elif UiSkin.draw_fit(self, glass if glass != "" else String(ART.get(el, "essence_any")), c, r * 2.0 + 2.0, Color(1, 1, 1, a)):
		pass  # the New theme's art
	elif CardPip.ICON.has(el):
		CardPip.draw_pip(self, c, r, el, a)
	else:
		# any element / hidden: a white disc with the three colours blended inside
		draw_circle(c, r, Color(1, 1, 1, a), true, -1.0, true)
		_tri_blend(c, r * 0.9, a)
		draw_arc(c, r - 1.0, 0.0, TAU, 40, Color(0.3, 0.32, 0.4, a), maxf(1.5, r * 0.1), true)
		var f := get_theme_default_font()
		var fs := int(r * 1.35)
		draw_string_outline(f, c + Vector2(-fs * 0.28, fs * 0.36), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(r * 0.18)), Color(0, 0, 0, 0.55 * a))
		draw_string(f, c + Vector2(-fs * 0.28, fs * 0.36), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.95 * a))
	if highlight and el != "hidden":
		# Refined animated arcane ring: subtle inner shimmer + twin tapered orbiting light arcs + HDR glint tips
		var gc2: Color = GLOW.get(el, Color(1.0, 0.92, 0.65))
		var gtex2: Texture2D = Vfx.glow_tex()
		var core_r: float = r * 0.92
		draw_texture_rect(gtex2, Rect2(c - Vector2(core_r, core_r), Vector2(core_r, core_r) * 2.0), false, Color(gc2.r + 0.3, gc2.g + 0.3, gc2.b + 0.3, 0.18 + 0.12 * pulse))
		var ring_r: float = r + 1.2
		var base_w: float = maxf(1.2, r * 0.065)
		draw_arc(c, ring_r, 0.0, TAU, 44, Color(gc2.r * 1.1, gc2.g * 1.1, gc2.b * 1.1, 0.28 + 0.14 * pulse), base_w * 2.2, true)
		var spin: float = now_s * 2.2 + float(get_instance_id() % 17) * 0.37
		var hdr_rim := Color(gc2.r * 1.35 + 0.35, gc2.g * 1.35 + 0.35, gc2.b * 1.35 + 0.35, 1.0)
		for side in 2:
			var head_a: float = spin + float(side) * PI
			var arc_steps: int = 8
			for s in arc_steps:
				var f0: float = float(s) / float(arc_steps)
				var f1: float = float(s + 1) / float(arc_steps)
				var a0: float = head_a - f0 * 1.45
				var a1: float = head_a - f1 * 1.45
				var seg_fade: float = pow(1.0 - f0, 1.8) * (0.75 + 0.25 * pulse)
				draw_arc(c, ring_r, a1, a0, 4, Color(hdr_rim.r, hdr_rim.g, hdr_rim.b, seg_fade * 0.92), base_w * lerpf(1.45, 0.45, f0), true)
			var tip_p: Vector2 = c + Vector2.from_angle(head_a) * ring_r
			var tip_sz: float = maxf(5.5, r * 0.34) * (0.9 + 0.18 * pulse)
			draw_set_transform(tip_p, head_a + PI * 0.5, Vector2.ONE)
			draw_texture_rect(gtex2, Rect2(-tip_sz * 1.35, -tip_sz * 0.48, tip_sz * 2.7, tip_sz * 0.96), false, Color(hdr_rim.r, hdr_rim.g, hdr_rim.b, 0.85))
			draw_texture_rect(gtex2, Rect2(-tip_sz * 0.55, -tip_sz * 0.55, tip_sz * 1.1, tip_sz * 1.1), false, Color(1.45, 1.42, 1.35, 0.95))
			draw_set_transform(Vector2(0.0, -hover_lift), 0.0, Vector2.ONE)
	if armored:
		draw_arc(c, r + 1.0, 0, TAU, 32, Color(0.85, 0.85, 0.9, a), 4.0)
		_mini_shield(c + Vector2(r * 0.62, -r * 0.62), r * 0.38, a)
	if temp:
		for i in 12:
			var t0 := i * TAU / 12.0
			draw_arc(c, r + 1.5, t0, t0 + TAU / 24.0, 4, Color(1, 1, 1, 0.9), 2.0)
	if frozen:
		var ice := UiSkin.tex("essence_frozen_overlay")  # New theme: the painted ice ball over the bead
		if ice != null:
			draw_texture_rect(ice, Rect2(c - Vector2(r, r) * 1.04, Vector2(r, r) * 2.08), false)
		else:
			draw_circle(c, r, Color(0.7, 0.9, 1.0, 0.55))
			for k in 3:
				var d := Vector2.from_angle(k * PI / 3.0) * r * 0.7
				draw_line(c - d, c + d, Color(1, 1, 1, 0.95), 2.0)
		if freeze_n > 0:
			var font := ThemeDB.fallback_font
			var px := maxi(14, int(r * 0.95))
			var at := c + Vector2(r * 0.45, -r * 0.42)
			draw_string_outline(font, at, str(freeze_n), HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0.03, 0.1, 0.25))
			draw_string(font, at, str(freeze_n), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0.72, 0.93, 1.0))
	if burning:
		# Soft HDR ember rim (flames rise from BurnFlames)
		var b_flick: float = 0.78 + 0.22 * sin(now_s * 14.0)
		draw_arc(c, r + 1.5, 0, TAU, 36, Color(1.35, 0.45, 0.08, 0.38 * b_flick), 5.5, true)
		draw_arc(c, r + 1.5, 0, TAU, 36, Color(1.45, 0.72, 0.22, 0.88 * b_flick), 2.0, true)
	if poisoned:
		# Soft toxic aura rim with rising translucent venom droplets
		var gtex_p: Texture2D = Vfx.glow_tex()
		draw_arc(c, r + 1.5, 0, TAU, 36, Color(0.45, 1.15, 0.2, 0.32), 5.5, true)
		draw_arc(c, r + 1.5, 0, TAU, 36, Color(0.55, 1.25, 0.25, 0.82), 2.0, true)
		draw_texture_rect(gtex_p, Rect2(c - Vector2(r, r) * 1.15, Vector2(r, r) * 2.3), false, Color(0.35, 0.95, 0.15, 0.24 + 0.08 * sin(now_s * 5.0)))
		for k in 3:
			var ph := fmod(now_s * 0.9 + k * 0.33, 1.0)
			var x := (k - 1) * r * 0.55
			var dr: float = r * 0.20 * (1.0 - ph * 0.45)
			var dp := c + Vector2(x, r * (0.6 + ph * 0.9))
			draw_texture_rect(gtex_p, Rect2(dp - Vector2(dr, dr), Vector2(dr, dr) * 2.0), false, Color(0.55, 1.25, 0.25, (1.0 - ph) * 0.95))
		for k in 2:
			var ph := fmod(now_s * 1.3 + k * 0.5, 1.0)
			draw_arc(c + Vector2((k - 0.5) * r * 0.8, -r * (0.2 + ph * 0.6)), r * 0.14 * (0.5 + ph), 0, TAU, 14, Color(0.75, 1.25, 0.48, 1.0 - ph), 1.4, true)
	if cracked > 0.0:
		if _cracks.is_empty():
			_make_cracks()
		var t := Time.get_ticks_msec() / 1000.0
		var flick := 0.8 + 0.2 * sin(t * 37.0)
		# the whole orb swells with light as it's about to break
		draw_circle(c, r * (1.0 + 0.5 * cracked), Color(1.0, 0.95, 0.7, 0.25 * cracked * flick))
		draw_circle(c, r * 0.95, Color(1.0, 0.98, 0.88, 0.6 * cracked * cracked * flick))
		for path in _cracks:
			var pts := _open_part(path, r, c)
			if pts.size() < 2:
				continue
			# glow around the fracture, its dark edge, then the white-hot light inside
			draw_polyline(pts, Color(1.0, 0.92, 0.6, 0.35 * flick), maxf(8.0, r * 0.55))
			draw_polyline(pts, Color(1.0, 0.97, 0.8, 0.55 * flick), maxf(5.0, r * 0.3))
			draw_polyline(pts, Color(0.1, 0.05, 0.02, 0.8), maxf(2.5, r * 0.14))
			draw_polyline(pts, Color(1.0, 1.0, 0.95, 1.0), maxf(2.0, r * (0.07 + 0.06 * cracked)))
			# where a fracture reaches the rim, a beam of light bursts out
			var end: Vector2 = pts[pts.size() - 1]
			var out := end - c
			if out.length() > r * 0.8:
				var dir := out.normalized()
				var side := dir.orthogonal() * r * 0.2
				var reach := r * (0.6 + 1.6 * cracked) * flick
				draw_colored_polygon(PackedVector2Array([end - side, end + dir * reach, end + side]), Color(1.0, 0.95, 0.7, 0.4 + 0.4 * cracked))
				draw_colored_polygon(PackedVector2Array([end - side * 0.4, end + dir * reach * 0.8, end + side * 0.4]), Color(1, 1, 0.95, 0.9))
		for s in _sparks:
			draw_circle(c + s[0], (2.0 + 3.0 * s[2]) * maxf(1.0, r / 40.0), Color(1.0, 0.97, 0.8, s[2]))
	if carve == "gone":  # (a used-up Ghost marble: faded, the turn it was used)
		modulate.a = 0.3
	elif carve != "" and carve != "star" and glass == "":
		_draw_carve(c, r)



static var _wall_ring_tex: Texture2D
static var _wall_hole_px := 1.0  # the radius (texture px) of the ring picture's empty middle


## The painted ring of bramble round a hedge wall's Essence (UI/Essence/wall_ring.png), or null. Its opening is measured once: from the middle outwards until the first solid pixel.
static func _wall_ring() -> Texture2D:
	if _wall_ring_tex == null:
		_wall_ring_tex = UiSkin.tex("wall_ring")
		if _wall_ring_tex != null:
			var im := _wall_ring_tex.get_image()
			if im.is_compressed():
				im.decompress()
			var c := Vector2(im.get_width(), im.get_height()) * 0.5
			var total := 0.0
			for k in 24:
				var dir := Vector2.from_angle(k * TAU / 24.0)
				var d := 2.0
				while d < c.x and im.get_pixelv(Vector2i(c + dir * d)).a < 0.4:
					d += 1.0
				total += d
			_wall_hole_px = maxf(4.0, total / 24.0)
	return _wall_ring_tex


## A carving on the ball: its symbol, dark-outlined, in the middle (MarbleView.SYM).
func _draw_carve(c: Vector2, r: float) -> void:
	var glyph := String(MarbleView.SYM.get(carve, ""))
	if glyph == "" or el == "hidden":
		return
	# a stamped disc: dark wood with a gold rim, the symbol on it, so it reads on any colour of ball
	var dr := r * 0.62
	draw_circle(c + Vector2(0, 1.5), dr, Color(0, 0, 0, 0.35), true, -1.0, true)
	draw_circle(c, dr, Color(0.16, 0.09, 0.05, 0.95), true, -1.0, true)
	draw_arc(c, dr, 0.0, TAU, 32, Color(0.95, 0.78, 0.35), maxf(1.5, r * 0.1), true)
	var font: Font = ThemeDB.fallback_font
	var fs := maxi(8, int(dr * 1.25))
	var at := c + Vector2(-dr, dr * 0.45)
	draw_string(font, at, glyph, HORIZONTAL_ALIGNMENT_CENTER, dr * 2.0, fs, Color(1.0, 0.95, 0.82))


## Burden: a dull grey stone sitting in a chant slot: lumpy, speckled, with a crack and a soft highlight.
func _draw_stone(c: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for k in 14:
		var ang := k * TAU / 14.0
		pts.append(c + Vector2.from_angle(ang) * r * (0.86 + 0.08 * sin(ang * 3.0 + 1.3)))
	draw_colored_polygon(pts, Color(0.42, 0.4, 0.38))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.22, 0.21, 0.2), maxf(1.5, r * 0.07), true)
	draw_circle(c + Vector2(-r * 0.25, -r * 0.3), r * 0.32, Color(0.6, 0.58, 0.55, 0.55))
	for p in [Vector2(0.3, 0.2), Vector2(-0.35, 0.35), Vector2(0.1, -0.45), Vector2(0.45, -0.15), Vector2(-0.1, 0.55)]:
		draw_circle(c + p * r, r * 0.06, Color(0.28, 0.27, 0.26))
	draw_polyline(PackedVector2Array([c + Vector2(r * 0.15, -r * 0.7), c + Vector2(r * 0.02, -r * 0.2), c + Vector2(r * 0.22, r * 0.1)]), Color(0.2, 0.19, 0.18), maxf(1.5, r * 0.06), true)


## Three curved wedges, Fire / Water / Air, blending into each other around the orb.
func _tri_blend(c: Vector2, r: float, a: float) -> void:
	var cols := [Elements.COLORS["F"], Elements.COLORS["W"], Elements.COLORS["A"]]
	var rr := r * 0.86
	var steps := 48
	for i in steps:
		var t0 := i / float(steps)
		var t1 := (i + 1) / float(steps)
		# blend between neighbouring colours so the edges melt together
		var seg := t0 * 3.0
		var k := int(seg) % 3
		var col: Color = cols[k].lerp(cols[(k + 1) % 3], smoothstep(0.55, 1.0, seg - floorf(seg)))
		var a0 := t0 * TAU - PI / 2.0 + 0.35
		var a1 := t1 * TAU - PI / 2.0 + 0.35
		var pts := PackedVector2Array([c, c + Vector2.from_angle(a0) * rr, c + Vector2.from_angle(a1) * rr])
		draw_colored_polygon(pts, Color(col.darkened(0.05), a))
	draw_circle(c, rr * 0.45, Color(1, 1, 1, 0.12 * a))


func _mini_shield(p: Vector2, s: float, a: float) -> void:
	var pts := PackedVector2Array([p + Vector2(-s, -s * 0.8), p + Vector2(s, -s * 0.8), p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(-s, 0)])
	draw_colored_polygon(pts, Color(0.8, 0.82, 0.9, a))
	pts.append(pts[0])
	draw_polyline(pts, Color(0.2, 0.2, 0.25, a), 1.5)
