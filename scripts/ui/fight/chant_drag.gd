class_name ChantDrag
extends Control
## The chant while you place elements in it (Infuse, Rearrange). The elements you may move come alive: they
## shine and wiggle. Grab one and drag it; the others slide softly aside, with a little wobble, to open a gap
## where it will land. Keyboard: Tab picks another element, Left / Right move the gap, Enter drops.
## External mode (building a chant): the element was grabbed elsewhere (from your bag, or from the chant) and
## follows the mouse anywhere on screen; the fight screen asks external_result() when the button is let go.

## from = its index in `els`, to = where it lands (its index once the others close up). (-1, -1) = skipped.
signal dropped(from: int, to: int)
## Free drop (Rearrange on the enemies): the held one was let go away from this row, at `at` (screen coordinates).
## The fight screen drops it onto another row there, or calls float_back().
signal dropped_out(from: int, at: Vector2)
## Free drop: the held one is being carried, at `at` (screen coordinates), so other rows can open a gap under it.
signal carried(at: Vector2)

var els: Array = []  # element letters, in order
var live: Array = []  # per element: can it be grabbed
var slots := 8  # empty rings drawn after the elements, so the chant keeps its size
var px := 58.0
var sep := 6.0
## (to: int) -> bool. A drop the game doesn't allow (tutorial) floats back instead.
var allowed: Callable = func(_to: int) -> bool: return true
## Rearrange: dropping an element back where it was isn't a move, so the player can try again.
var same_spot_is_no_move := false

var _icons: Array = []
var _x: Array = []  # current x of each icon's slot
var _v: Array = []  # its speed, for the soft springy slide
var _held := -1
var _grab_dx := 0.0
var _mouse := Vector2.ZERO
var _gap := -1
var _keyboard := false
var _key_i := 0
var _t := 0.0
var external := false
## Rearrange on the enemies: the held one goes wherever the mouse goes, and may be let go over another enemy's row.
var free_drop := false
var _guest := -1  # free drop: a gap opened for an Essence carried in from another row (-1: none)
var _pointer := Vector2.ZERO  # the mouse, in screen coordinates (fed by the fight screen as it moves)


func begin_external(held: int, pointer: Vector2) -> void:
	external = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keyboard = false
	_held = held
	_grab_dx = px / 2.0
	_pointer = pointer
	_update_external()


func set_pointer(p: Vector2) -> void:
	_pointer = p


## Where the element in the hand is on screen (its centre), for flying it somewhere on release.
func held_center() -> Vector2:
	if _held < 0 or _held >= _icons.size():
		return _pointer
	return global_position + Vector2(_x[_held] + px / 2.0, px / 2.0)


## The zone over the row where letting go lands it in the row (a little wider and taller than the row itself).
func _zone() -> Rect2:
	return Rect2(Vector2(-px * 0.6, -px * 0.7), Vector2(size.x + px * 1.2, px * 1.75))


## Free drop: an Essence from another row is carried over `at` (screen coordinates): open a gap for it here, or
## close up when it is away. Returns where it would land (-1: not over this row).
func set_guest(at: Vector2) -> int:
	var m := at - global_position
	var g := -1
	if _held < 0 and _zone().has_point(m):
		g = clampi(roundi((m.x - px / 2.0) / (px + sep)), 0, els.size())
	if g != _guest and g >= 0:
		Audio.play("ui_tab_target", -8.0)
	_guest = g
	return g


## Free drop: it was let go nowhere useful: it floats back to its spot.
func float_back() -> void:
	_held = -1
	_gap = -1


## inside: dropped over the chant (to = where it lands). Outside: let go away from the chant.
func external_result() -> Dictionary:
	return {"inside": _gap >= 0, "to": _gap}


func _update_external() -> void:
	_mouse = _pointer - global_position
	# (not much taller than the row: the Bag lies right under the chant, and letting go over it must send the Essence home)
	# (a ball let go just under the rings, over the strip's lower edge or the Bag, goes home: the zone ends a hair under the row)
	if _zone().has_point(_mouse):
		_gap = _gap_at(_mouse.x - _grab_dx)
	else:
		_gap = -1  # away from the chant: the others close up


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var n := maxi(slots, els.size())
	custom_minimum_size = Vector2(n * (px + sep) - sep, px + 16)
	for i in els.size():
		var ic := ElementIcon.make(els[i], px)
		ic.size = Vector2(px, px)
		ic.pivot_offset = Vector2(px, px) / 2.0
		add_child(ic)
		_icons.append(ic)
		_x.append(_slot_x(i))
		_v.append(0.0)
	_key_i = live.find(true)
	_place_icons(0.0)


func _slot_x(i: int) -> float:
	return i * (px + sep)


## Where every icon should be right now: the held one follows the mouse, the rest close up around the gap.
func _targets() -> Array:
	var out := []
	out.resize(els.size())
	var k := 0
	var open := _gap if _held >= 0 else _guest
	for i in els.size():
		if i == _held:
			continue
		if k == open:
			k += 1
		out[i] = _slot_x(k)
		k += 1
	if _held >= 0:
		out[_held] = _slot_x(_gap) if _keyboard else clampf(_mouse.x - _grab_dx, -px * 0.3, _slot_x(els.size() - 1) + px * 0.3)
	return out


func _process(d: float) -> void:
	_t += d
	if external and _held >= 0:
		_update_external()
	_place_icons(d)
	queue_redraw()


func _place_icons(d: float) -> void:
	var target := _targets()
	for i in _icons.size():
		var ic: ElementIcon = _icons[i]
		if i == _held and not _keyboard:
			_x[i] = target[i]
			_v[i] = 0.0
		elif d > 0.0:
			# a soft spring: it glides to its spot, overshoots a touch and settles
			var a: float = 170.0 * (target[i] - _x[i]) - 15.0 * _v[i]
			_v[i] += a * d
			_x[i] += _v[i] * d
		var lift := -10.0 if i == _held else 0.0
		ic.position = Vector2(_x[i], 8.0 + lift)
		if external and i == _held:
			ic.position = _mouse - Vector2(px, px) / 2.0  # in your hand, wherever the mouse goes
			ic.modulate.a = 1.0 if _gap >= 0 else 0.65  # fainter away from the chant: letting go there takes it back
		elif free_drop and i == _held and not _keyboard:
			ic.position = _mouse - Vector2(_grab_dx, px / 2.0 - lift)  # (it can be carried off the row, onto another enemy)
		var wig := 0.0
		var sc := 1.0
		if i == _held:
			sc = 1.18
			wig = sin(_t * 14.0) * 0.08
		elif live[i]:
			# alive: a gentle wiggle and a breathing size
			wig = sin(_t * 7.0 + i * 1.7) * 0.13
			sc = 1.0 + 0.05 * sin(_t * 5.0 + i)
		# the others lean a little in the direction they slide
		wig += clampf(_v[i] * 0.0012, -0.25, 0.25)
		ic.rotation = wig
		ic.scale = Vector2(sc, sc)
		ic.z_index = (50 if external or free_drop else 1) if i == _held else 0  # the one in your hand passes over everything
		ic.highlight = live[i] and (i == _held or (_held < 0 and i == _key_i and _keyboard))


func _draw() -> void:
	# empty rings for the unused chant slots
	var slot_tex: Texture2D = UiSkin.tex("chant_slot_empty") if UiSkin.is_puppet() else null  # (Puppet: the carved wooden socket, not a drawn ring)
	for s in range(0 if slot_tex != null else els.size(), maxi(slots, els.size())):  # (Puppet: every socket stays, the ones holding an Essence too: they did not vanish when you lifted one)
		if slot_tex != null:
			draw_texture_rect(slot_tex, Rect2(Vector2(_slot_x(s), 8.0), Vector2(px, px)), false)
		else:
			draw_arc(Vector2(_slot_x(s) + px / 2.0, 8.0 + px / 2.0), px / 2.0 - 2.0, 0, TAU, 32, Color(0.4, 0.5, 0.4, 0.8), 2.0)
	# Refined luminous arcane halo behind each movable element (soft glow + orbiting HDR arcs, no banded circles)
	var gtex: Texture2D = Vfx.glow_tex()
	for i in els.size():
		if not live[i] or slot_tex != null:
			continue
		var c: Vector2 = _icons[i].position + Vector2(px, px) / 2.0
		var pulse := 0.5 + 0.5 * sin(_t * 4.2 + i)
		var strength := (1.45 if i == _held else 1.0) * (1.5 if UiSkin.is_puppet() else 1.0)
		var aura_r: float = px * (0.92 + 0.08 * pulse) * (1.12 if i == _held else 1.0)
		draw_texture_rect(gtex, Rect2(c - Vector2(aura_r, aura_r), Vector2(aura_r, aura_r) * 2.0), false, Color(1.25, 0.96, 0.42, minf(0.85, 0.42 * strength)))
		var ring_r: float = px * 0.56
		var spin: float = _t * 2.6 + float(i) * 1.9
		for side in 2:
			var head_a: float = spin + float(side) * PI
			draw_arc(c, ring_r, head_a - 1.1, head_a, 14, Color(1.35, 1.08, 0.52, 0.55 + 0.25 * pulse), 2.0, true)
			var sp: Vector2 = c + Vector2.from_angle(head_a) * ring_r
			var s_sz: float = (8.0 + 3.0 * pulse) * (1.2 if i == _held else 1.0)
			draw_set_transform(sp, head_a + PI * 0.5, Vector2.ONE)
			draw_texture_rect(gtex, Rect2(-s_sz * 1.4, -s_sz * 0.5, s_sz * 2.8, s_sz), false, Color(1.45, 1.25, 0.72, 0.92))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _index_at(p: Vector2) -> int:
	for i in els.size():
		if live[i] and Rect2(Vector2(_x[i], 8.0), Vector2(px, px)).grow(4.0).has_point(p):
			return i
	return -1


func _gap_at(x: float) -> int:
	return clampi(roundi(x / (px + sep)), 0, els.size() - 1)


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed and _held < 0:
			var i := _index_at(ev.position)
			if i >= 0:
				_keyboard = false
				_held = i
				_grab_dx = ev.position.x - _x[i]
				_mouse = ev.position
				_gap = i
				if not UiSkin.is_puppet():
					Audio.play("elem_pickup")
				accept_event()
		elif not ev.pressed and _held >= 0 and not _keyboard:
			if free_drop and _gap < 0:
				dropped_out.emit(_held, global_position + ev.position)  # (let go off its row: the screen looks for another row there)
			else:
				_drop()
			accept_event()
	elif ev is InputEventMouseMotion and _held >= 0 and not _keyboard:
		_mouse = ev.position
		var g := _gap_at(_mouse.x - _grab_dx)
		if free_drop:
			if not _zone().has_point(_mouse):
				g = -1  # (carried off its row: the others close up)
			carried.emit(global_position + _mouse)
		if g != _gap:
			_gap = g
			Audio.play("ui_tab_target", -8.0)
		accept_event()
	elif ev is InputEventMouseMotion:
		mouse_default_cursor_shape = Control.CURSOR_DRAG if _index_at(ev.position) >= 0 else Control.CURSOR_ARROW


func _drop() -> void:
	var from := _held
	var to := _gap
	if same_spot_is_no_move and to == from:
		_held = -1
		return
	if not allowed.call(to):
		_held = -1  # it floats back to where it was
		return
	# settle the order visually: the dropped element takes the gap
	var el: String = els[from]
	var ic = _icons[from]
	var x: float = _x[from]
	var lv: bool = live[from]
	for arr in [els, _icons, _x, _v, live]:
		arr.remove_at(from)
	els.insert(to, el)
	_icons.insert(to, ic)
	_x.insert(to, x)
	_v.insert(to, 0.0)
	live.insert(to, lv)
	_held = -1
	_gap = -1
	Audio.play("wooden_ball_hole" if UiSkin.is_puppet() else "elem_remove", 0.0)
	dropped.emit(from, to)


# ------------------------------------------------------------------ keyboard

## Tab: pick up another element you may move.
func key_cycle(dir := 1) -> void:
	if _held >= 0 and _keyboard:
		_held = -1
	var n := els.size()
	for k in n:
		_key_i = (_key_i + dir + n) % n
		if live[_key_i]:
			break
	_keyboard = true
	_held = _key_i
	_gap = _key_i


## Left / Right: slide the held element's landing spot.
func key_move(dir: int) -> void:
	if _held < 0:
		_keyboard = true
		_held = maxi(_key_i, 0)
		_gap = _held
	_gap = clampi(_gap + dir, 0, els.size() - 1)


## Enter: drop it where the gap is.
func key_drop() -> void:
	if _held < 0:
		key_move(0)
		return
	_drop()
