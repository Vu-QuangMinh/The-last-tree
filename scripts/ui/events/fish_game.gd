class_name FishGame
extends Control
## Fisher's Fish (an Act 2 event; the user 2026-12-06: an orb gun, not a chant): fish swim right to left across the top
## half of the stage, their Essence on their bodies. You have a gun at the bottom of the stage, fed by a glass tube that
## runs in from off the left edge: the orbs in the tube come pseudo-randomly from a shuffled bag (_roll_el), and the gun's round
## window shows the one loaded. First the rules, on a board, with the gun there to try; a left click starts the 3-2-1.
## Aim with the crosshair (the mouse) and click (or Space): the orb flies straight to the
## crosshair, over anything in the way, and lands exactly there (the user 2026-12-06: not blocked as in Zuma). On a fish,
## the right colour (the fish's FRONT orb, the one by its head) pops that orb; a fish with none left is caught. The wrong
## colour bounces off and startles the fish: it swims faster for a moment. Right click throws the loaded orb away (no
## swapping). 3 s countdown, then GAME_TIME seconds; `finished` with how many of each you caught and their points. Fish
## that reach the left edge get away.

signal finished(big: int, medium: int, small: int, points: int)  # (points: what the fish caught are worth, KINDS.points)

const GAME_TIME := 60.0
const COUNTDOWN := 3.0
const SPAWN_EVERY := 5.2  # seconds between fish at the start (a little random) ... (the user 2026-12-06: half as many as 2.6)
const SPAWN_RAMP := 4.0  # ... and by the end, this many times as many fish (rising fast early on: see _process)
const RUN_ODDS := 0.45  # a fish's next orb is the same colour as the one before this often (else any of the 3)
const SHARE_RAMP := 0.75  # the sizes reach their caps (KINDS.share) at this much of the minute (45 s), then hold
const HIT_MARGIN := 40.0  # px round a fish's picture that still counts as a hit
const SHOT_SPEED := 1700.0  # px/s, an orb out of the gun
const FEED_TIME := 0.22  # s for the tube to push the next orb into the gun (no shooting until it is in)
const FAST_TIME := 1.3  # s a fish startled by a wrong colour swims faster ...
const FAST_MULT := 2.2  # ... at most this many times as fast (easing back)
## The gun, the tube and their orbs are big, easy to see (the user 2026-12-06: half as big again).
const GUN := Vector2(960, 928)  # the pivot of the barrel, the middle of the gun's round housing
const HOUSING := 88.0
const BARREL := 192.0
const TUBE := [Vector2(-130, 1000), Vector2(760, 1000), Vector2(838, 978), Vector2(GUN.x - HOUSING + 10, GUN.y + 16)]  # (in from off the left edge, into the housing)
const TUBE_W := 92.0  # the glass, wide enough for TUBE_ORB
const TUBE_ORB := 68.0
const TUBE_SPACING := 78.0
const SHOT_ORB := 72.0
const LOADED_ORB := 84.0
const TUBE_SHOWN := 14  # orbs queued in the tube (off-screen ones too)
const SPEED := 1.1  # every fish swims this much faster than its "cross" time says
## The size classes, by how many Essence orbs the fish carries (the user 2026-12-06): most fish are small, 1 orb, worth
## 1 point; medium ones 2 orbs, worth 3; big ones 3 orbs, worth 5 ("+N" when caught; fish_reward pays for the points). The picture really is that size (w =
## the width of the picture, at most "max_h" tall), and the bigger, the slower ("cross": seconds to cross the stage).
## "share": how often that size comes, at the start and at its cap (big 20%, medium 33%: the user 2026-12-06); it rises
## in a straight line from the start to the cap at SHARE_RAMP of the minute, then stays there: the bigger fish come later.
const KINDS := {
	"small": {"orbs": [1, 1], "points": 1, "cross": 12.0, "w": 225.0, "max_h": 158.0, "col": Color(0.9, 0.6, 0.3), "share": [0.9, 0.47]},
	"medium": {"orbs": [2, 2], "points": 3, "cross": 16.0, "w": 375.0, "max_h": 158.0, "col": Color(0.4, 0.58, 0.85), "share": [0.1, 0.33]},
	"big": {"orbs": [3, 3], "points": 5, "cross": 24.0, "w": 570.0, "max_h": 202.0, "col": Color(0.3, 0.38, 0.55), "share": [0.0, 0.2]},
}
## The pictures (Events/event_fish_*.png) of each size class.
const ART := {
	"small": ["event_fish_clownfish", "event_fish_pufferfish", "event_fish_angelfish"],
	"medium": ["event_fish_swordfish", "event_fish_barracuda"],
	"big": ["event_fish_whale", "event_fish_shark"],
}
## Fish centres: the top half of the stage, under the clock and the tally. A lane can hold several fish, but a fish
## only comes in where it will never run into the one ahead of it (a fast one behind a slow one would catch it up).
const LANES := [250.0, 360.0, 470.0, 580.0]
const ORB := 46.0

var act := 1
var on_stage := false
var _t := -COUNTDOWN
var _spawn_in := 0.5
var _fish: Array = []  # {kind, lane, x, els: Array, icons: HBoxContainer, node: Control, dead_t}
var _pops: Array = []
var _score := {"big": 0, "medium": 0, "small": 0}
var _points := 0
var _rng := RandomNumberGenerator.new()
var _over := false
var _last_tick := 99
var _clock: Label
var _tally: Label
var _big: Label
var _big_art: Control  # (the same words written in the wooden alphabet)
var _big_shown := ""
var _queue: Array = []  # the tube's orbs, the next one first
var _tube_icons: Array = []  # their ElementIcons, in step with _queue
var _loaded := ""  # the orb in the gun ("" while the tube is pushing the next one in)
var _loaded_icon: ElementIcon
var _feed := 0.0  # 1 -> 0 while the tube moves up one place
var _recoil := 0.0
var _aim := -PI / 2.0
var _shots: Array = []  # {pos, vel, el, icon}
var _bursts: Array = []  # {at, col, age, good}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.get_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rng.randomize()
	if on_stage and get_parent() != null and get_parent().has_method("get_stage") and get_parent().get_stage() != null:
		get_parent().get_stage().set_underwater(true)  # (the sea: its own back wall, reefs, kelp and algae; the event's tally puts the stage back)
	if not on_stage:
		var bd := Backdrop.new()
		bd.act = act
		bd.show_behind_parent = true
		bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bd)
	var cross := _Cross.new()
	cross.game = self
	cross.z_index = 60
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cross.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cross)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN  # (the crosshair is the pointer while the game is on: given back at the end)
	var bubbles := _Bubbles.new()  # (rising from the sea floor: the merchant's bubble pictures, as when he is drunk)
	bubbles.z_index = 49
	bubbles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubbles.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bubbles)
	_clock = _label("1:00", 56, Color.WHITE, Vector2(0, 40), Vector2(1920, 70))
	_tally = _label("", 26, Color(1, 0.9, 0.6), Vector2(0, 112), Vector2(1920, 40))
	for l in [_clock, _tally]:
		l.add_theme_constant_override("outline_size", 10)
		l.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02))
	_big = _label("3", 160, Color(1, 0.92, 0.6), Vector2(0, 300), Vector2(1920, 200))
	_big.add_theme_constant_override("outline_size", 14)
	_big.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02))
	for k in TUBE_SHOWN:
		_queue.append(_roll_el())
	_loaded = _roll_el()
	_show_tube()
	_show_loaded()
	_show_rules()
	Audio.play("ui_click", -4.0, 0.8)

func _label(text: String, px: int, col: Color, at: Vector2, sz: Vector2) -> Label:
	var l := UiTheme.label(text, px, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = at
	l.size = sz
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


## The big words in the middle (3, 2, 1, Go, Time Up): in the wooden alphabet when the theme has it (it pops in, big to small), else the plain label with `plain` (default: `text`).
func _show_big(text: String, plain := "", cap := 200.0) -> void:
	_big_shown = text
	if is_instance_valid(_big_art):
		_big_art.queue_free()
	_big_art = null
	var art: Control = UiSkin.letters(text, cap) if text != "" else null
	_big.visible = art == null
	_big.text = (plain if plain != "" else text)
	_big.add_theme_font_size_override("font_size", 110 if cap < 200.0 else 160)
	if art == null:
		return
	art.position = Vector2((1920.0 - art.size.x) / 2.0, 300.0)
	art.pivot_offset = art.size / 2.0
	art.scale = Vector2(1.4, 1.4)
	art.z_index = 50  # (over the reef props of the sea)
	add_child(art)
	_big_art = art
	create_tween().tween_property(art, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## How to play, on a cream board, with the gun already there to try the aim: the game (its 3-2-1) starts at a left click.
var _waiting := true
var _rules: Control


func _show_rules() -> void:
	var panel := PanelContainer.new()
	var board := UiTheme.dialogue_board([56, 40, 56, 40])
	if board != null:
		panel.add_theme_stylebox_override("panel", board)
	panel.custom_minimum_size = Vector2(1000, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = 55
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(col)
	var ink := UiTheme.BOARD_INK if board != null else Color(0.95, 0.9, 0.8)
	var head := UiTheme.label("How to fish", 40, UiTheme.BOARD_NAME if board != null else Color(1, 0.85, 0.5))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(head)
	for line in ["Aim with the crosshair and left click to shoot the orb in your gun: it lands right on the crosshair. Don't like the orb? Right click to throw it away.",
			"Hit a fish's front orb with the same colour to pop it, and pop them all to catch the fish. The wrong colour only scares it, and it swims faster. The bigger the fish, the more it is worth."]:
		var probe := UiTheme.label("", 28, ink)  # (the board's font)
		var l := RichTextLabel.new()  # (sized to all its lines: a wrapped Label here showed only two)
		l.fit_content = true
		l.scroll_active = false
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.custom_minimum_size = Vector2(880, 0)
		l.add_theme_font_override("normal_font", probe.get_theme_font("font"))
		l.add_theme_font_size_override("normal_font_size", 28)
		l.add_theme_color_override("default_color", ink)
		l.text = line
		probe.free()
		col.add_child(l)
	var go := UiTheme.label("Press left click when you are ready.", 32, UiTheme.BOARD_NAME if board != null else Color(1, 0.85, 0.5))
	go.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(go)
	add_child(panel)
	_rules = panel
	_place_rules.call_deferred()  # (once the wrapped lines know their height)


func _place_rules() -> void:
	if not is_instance_valid(_rules):
		return
	_rules.reset_size()
	_rules.position = Vector2((1920.0 - _rules.size.x) / 2.0, 170.0)


func _start() -> void:
	_waiting = false
	if is_instance_valid(_rules):
		var tw := create_tween()
		tw.tween_property(_rules, "modulate:a", 0.0, 0.2)
		tw.tween_callback(_rules.queue_free)
	Audio.play("ui_click", -4.0, 1.0)


func _playing() -> bool:
	return _t >= 0.0 and _t < GAME_TIME and not _over


## The colour of the orb joining the tube: pseudo-random, from a shuffled bag (the user 2026-12-06): each bag holds
## two of every colour, plus one more of the colour the fish on the stage need most (their front orbs, the Zuma way),
## so a colour never stays away long, and long runs of one colour are rare. A new bag when it is empty.
var _bag: Array = []


func _roll_el() -> String:
	if _bag.is_empty():
		_bag = ["F", "F", "W", "W", "A", "A"]
		var need := {"F": 0, "W": 0, "A": 0}
		for f in _fish:
			if f.dead_t < 0.0 and not f.els.is_empty():
				need[f.els[0]] += 1
		var most: String = need.keys().reduce(func(a, b): return a if int(need[a]) >= int(need[b]) else b)
		if int(need[most]) > 0:
			_bag.append(most)
		for i in range(_bag.size() - 1, 0, -1):  # (shuffled with the game's own rng)
			var j := _rng.randi_range(0, i)
			var tmp: String = _bag[i]
			_bag[i] = _bag[j]
			_bag[j] = tmp
	return String(_bag.pop_back())


## A point of the tube, this far back from its end (the gun).
func _tube_at(back: float) -> Vector2:
	var left := back
	for i in range(TUBE.size() - 1, 0, -1):
		var a: Vector2 = TUBE[i]
		var b: Vector2 = TUBE[i - 1]
		var seg := a.distance_to(b)
		if left <= seg:
			return a.lerp(b, left / seg)
		left -= seg
	var first: Vector2 = TUBE[0]
	return first + Vector2(-left, 0.0)


## The tube's orbs, as ElementIcons (made again from _queue).
func _show_tube() -> void:
	for ic in _tube_icons:
		(ic as Node).queue_free()
	_tube_icons.clear()
	for el in _queue:
		var ic := ElementIcon.make(String(el), TUBE_ORB)
		ic.size = Vector2(TUBE_ORB, TUBE_ORB)
		add_child(ic)
		_tube_icons.append(ic)
	_place_tube()


func _place_tube() -> void:
	for k in _tube_icons.size():
		var ic: ElementIcon = _tube_icons[k]
		ic.position = _tube_at((k + 1 + _feed) * TUBE_SPACING) - ic.size / 2.0


## The orb in the gun's window (none while the tube pushes the next one in).
func _show_loaded() -> void:
	if is_instance_valid(_loaded_icon):
		_loaded_icon.queue_free()
	_loaded_icon = null
	if _loaded == "":
		return
	_loaded_icon = ElementIcon.make(_loaded, LOADED_ORB)
	_loaded_icon.size = Vector2(LOADED_ORB, LOADED_ORB)
	_loaded_icon.position = GUN - _loaded_icon.size / 2.0
	_loaded_icon.pivot_offset = _loaded_icon.size / 2.0
	_loaded_icon.scale = Vector2(0.4, 0.4)
	add_child(_loaded_icon)
	create_tween().tween_property(_loaded_icon, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Shoot the loaded orb where the barrel points; the tube pushes the next one in.
## Shoot the loaded orb (or, `throw`, throw it away: it drops out of the gun and the tube feeds the next).
func _fire(throw := false) -> void:
	if not _playing() or _loaded == "":
		return
	if throw:
		var junk := ElementIcon.make(_loaded, LOADED_ORB)
		junk.size = Vector2(LOADED_ORB, LOADED_ORB)
		junk.pivot_offset = junk.size / 2.0
		junk.position = GUN - junk.size / 2.0
		junk.z_index = 5
		add_child(junk)
		var tw := create_tween().set_parallel()
		tw.tween_property(junk, "position", junk.position + Vector2(_rng.randf_range(-90.0, 90.0), 160.0), 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(junk, "scale", Vector2(0.5, 0.5), 0.45)
		tw.tween_property(junk, "modulate:a", 0.0, 0.45)
		tw.chain().tween_callback(junk.queue_free)
		Audio.play("ui_click", -6.0, 0.4)
		_loaded = ""
		_show_loaded()
		_feed = 1.0
		_feed_next()
		return
	var dir := Vector2.from_angle(_aim)
	var aim_at := aim_point()
	var ic := ElementIcon.make(_loaded, SHOT_ORB)
	ic.size = Vector2(SHOT_ORB, SHOT_ORB)
	ic.z_index = 5
	add_child(ic)
	var at := GUN + dir * (BARREL + 6.0)
	ic.position = at - ic.size / 2.0
	_shots.append({"pos": at, "from": at, "to": aim_at, "t": 0.0, "time": maxf(0.05, at.distance_to(aim_at) / SHOT_SPEED), "el": _loaded, "icon": ic})
	_loaded = ""
	_show_loaded()
	_recoil = 1.0
	_feed = 1.0
	Audio.play("ui_click", -3.0, 0.55)
	_feed_next()


## The first orb of the tube goes into the gun (when the tube has moved up: _step_gun); a new one joins the far end.
func _feed_next() -> void:
	# the first orb of the tube goes into the gun (when the tube has moved up: _process); a new one joins the far end
	(_tube_icons.pop_front() as Node).queue_free()
	var next: String = _queue.pop_front()
	_queue.append(_roll_el())
	var ic2 := ElementIcon.make(String(_queue[-1]), TUBE_ORB)
	ic2.size = Vector2(TUBE_ORB, TUBE_ORB)
	add_child(ic2)
	_tube_icons.append(ic2)
	_place_tube()
	_pending = next


var _pending := ""  # the orb on its way from the tube into the gun
var test_aim := Vector2.INF  # (tools: aim here, not at the mouse)


## Where you aim: the mouse (kept above the gun).
func aim_point() -> Vector2:
	var at := get_local_mouse_position() if test_aim == Vector2.INF else test_aim
	return Vector2(clampf(at.x, 0.0, 1920.0), clampf(at.y, 0.0, GUN.y - HOUSING - 20.0))


## The first fish this orb is touching (by its body), or {}.
func _fish_at(pos: Vector2) -> Dictionary:
	for f in _fish:
		if f.dead_t >= 0.0:
			continue
		var half := Vector2(float(f.w) * 0.5 + HIT_MARGIN, _fish_h(f) * 0.5 + HIT_MARGIN)  # (the whole picture and a bit round it: easy to hit, the user 2026-12-06)
		var d: Vector2 = pos - Vector2(f.x, LANES[f.lane])
		if (d.x * d.x) / (half.x * half.x) + (d.y * d.y) / (half.y * half.y) <= 1.0:
			return f
	return {}


func _fish_h(f: Dictionary) -> float:
	var pic: Texture2D = UiSkin.tex(String(f.get("art", "")))
	if pic != null:
		return float(f.w) * pic.get_height() / float(pic.get_width())
	return float(f.w) * 0.35


## An orb hits a fish: the right colour pops its front orb (the last one catches it); the wrong one startles it.
func _hit(f: Dictionary, el: String, at: Vector2) -> void:
	if String(f.els[0]) == el:
		f.els = f.els.slice(1)
		f.hit_t = 0.25
		_bursts.append({"at": at, "col": Elements.COLORS.get(el, Color.WHITE), "age": 0.0, "good": true})
		if f.els.is_empty():
			f.dead_t = 0.0
			_score[f.kind] += 1
			_points += int(KINDS[f.kind].points)
			_pops.append({"at": Vector2(f.x, LANES[f.lane] - 40.0), "text": "+%d" % int(KINDS[f.kind].points), "age": 0.0})
			Audio.play("fish_spear_" + String(f.kind), -2.0)
		else:
			Audio.play("sfx_damage_hit", -4.0, 1.1)
		_show_els(f)
	else:
		f.fast = FAST_TIME
		_bursts.append({"at": at, "col": Color(0.75, 0.75, 0.75), "age": 0.0, "good": false})
		Audio.play("ui_click", -2.0, 0.45)


func _spawn() -> void:
	var r := _rng.randf()
	var kind := "big"
	for k in KINDS:
		r -= lerpf(float(KINDS[k].share[0]), float(KINDS[k].share[1]), clampf(_t / (GAME_TIME * SHARE_RAMP), 0.0, 1.0))
		if r < 0.0:
			kind = k
			break
	var lanes := []
	var art_name := ""
	var w := 0.0
	var tries: Array = [kind]  # (that size first; no room for it: any other size that fits somewhere?)
	tries.append_array(KINDS.keys().filter(func(o): return o != kind))
	for cand: String in tries:
		var roll := _roll(cand)
		var room := range(LANES.size()).filter(func(l): return _fits(cand, float(roll.w), l))
		if not room.is_empty():
			kind = cand
			art_name = String(roll.art)
			w = float(roll.w)
			lanes = room
			break
	if lanes.is_empty():
		_spawn_in = 0.5  # (nowhere to put a fish: try again in a moment)
		return
	var lane: int = lanes[_rng.randi() % lanes.size()]
	var orbs: Array = KINDS[kind].orbs
	var els := []
	for i in _rng.randi_range(int(orbs[0]), int(orbs[1])):  # (in runs of one colour, as a Zuma chain: the next orb often matches the last)
		els.append(els[-1] if not els.is_empty() and _rng.randf() < RUN_ODDS else ["F", "W", "A"][_rng.randi() % 3])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var f := {"kind": kind, "lane": lane, "art": art_name, "w": w, "x": 1920.0 + w / 2.0, "els": els, "icons": row, "dead_t": -1.0, "fast": 0.0, "hit_t": 0.0}
	_fish.append(f)
	_show_els(f)


## A fish of this size class: which picture it is and how wide, the class's width unless the picture would be taller than the class allows.
func _roll(kind: String) -> Dictionary:
	var k: Dictionary = KINDS[kind]
	var names: Array = ART[kind]
	var art: String = names[_rng.randi() % names.size()]
	var pic: Texture2D = UiSkin.tex(art)
	var w: float = k.w
	if pic != null:
		w = minf(w, float(k.max_h) * pic.get_width() / float(pic.get_height()))
	return {"art": art, "w": w}


## Can a fish of this size (and width) come in on this lane now without ever touching one already in it? It must start behind
## the last one, and if it swims faster, still be behind it when that one leaves the stage.
func _fits(kind: String, w: float, lane: int) -> bool:
	var k: Dictionary = KINDS[kind]
	var v: float = (1920.0 + w) / float(k.cross) * SPEED
	var tail := 1920.0  # where the new fish's nose starts (off the right edge; its body is still hidden)
	const GAP := 40.0
	for f in _fish:
		if f.lane != lane:
			continue
		var o: Dictionary = KINDS[f.kind]
		var ow: float = f.w
		var ov: float = (1920.0 + ow) / float(o.cross) * SPEED
		var o_back: float = f.x + ow * 0.62  # (the back of its tail)
		if tail < o_back + GAP:
			return false  # (not past it yet)
		if v > ov:
			var t_out: float = (o_back + ow) / ov  # (when it has swum off the left edge)
			if tail - v * t_out < o_back - ov * t_out + GAP:
				return false  # (faster: it would catch it up)
	return true


func _show_els(f: Dictionary) -> void:
	var row: HBoxContainer = f.icons
	for c in row.get_children():
		c.queue_free()
	for i in f.els.size():
		var ic := ElementIcon.make(f.els[i], 64.0 if i == 0 else 50.0)  # (the front orb, the one to hit, a little bigger)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ic)


func _process(d: float) -> void:
	queue_redraw()
	if _over:
		return
	if _waiting:  # (the rules are up: the gun aims, nothing else moves)
		_step_gun(d)
		return
	_t += d
	if _t < 0.0:
		var n := ceili(-_t)
		if n != _last_tick:
			_last_tick = n
			_show_big(str(n))
			Audio.play("fish_count", -2.0, 1.0)
	elif _t < GAME_TIME:
		if _t < 0.6:
			if _big_shown != "Go":
				_show_big("Go", "Go!")
				Audio.play("fish_go", 0.0)
		elif _big_shown != "":
			_show_big("")
		_spawn_in -= d
		var alive := _fish.filter(func(f): return f.dead_t < 0.0)
		if alive.is_empty():  # (nothing swims on the screen: the next fish comes out at once)
			_spawn_in = 0.0
		if _spawn_in <= 0.0:
			_spawn_in = SPAWN_EVERY / lerpf(1.0, SPAWN_RAMP, pow(clampf(_t / GAME_TIME, 0.0, 1.0), 0.8)) * _rng.randf_range(0.7, 1.3)  # (more and more fish: the last 10 s twice as many as a straight 1x-to-3x rise)
			_spawn()
		var left := ceili(GAME_TIME - _t)
		_clock.text = "%d:%02d" % [left / 60, left % 60]
		var hurry := left <= 5
		_clock.add_theme_color_override("font_color", Color(1, 0.2, 0.15) if hurry else Color.WHITE)
		_clock.modulate.a = (0.35 + 0.65 * absf(sin(_t * 6.0))) if hurry else 1.0
		if hurry and left != _last_tick:
			_last_tick = left
			Audio.play("fish_timer_tick", 0.0)
	else:
		_end()
		return
	_step_gun(d)
	for f in _fish:
		var k: Dictionary = KINDS[f.kind]
		var startle: float = 1.0 + (FAST_MULT - 1.0) * clampf(float(f.fast) / FAST_TIME, 0.0, 1.0)
		f.fast = maxf(0.0, float(f.fast) - d)
		f.hit_t = maxf(0.0, float(f.hit_t) - d)
		f.x -= (1920.0 + float(f.w)) / float(k.cross) * SPEED * startle * d
		if f.dead_t >= 0.0:
			f.dead_t += d
		var row: HBoxContainer = f.icons
		row.position = Vector2(f.x - row.size.x / 2.0, LANES[f.lane] - 25.0)
		row.modulate.a = 1.0 if f.dead_t < 0.0 else 0.0
	var gone := _fish.filter(func(f): return f.x < -float(f.w) or f.dead_t > 0.5)
	for f in gone:
		(f.icons as Node).queue_free()
	_fish = _fish.filter(func(f): return not (f in gone))
	for p in _pops:
		p.age += d
	_pops = _pops.filter(func(p): return p.age < 0.9)
	_tally.text = "Big %d   ·   Medium %d   ·   Small %d" % [_score.big, _score.medium, _score.small] if _t >= 0.0 else ""
	queue_redraw()


## The gun: it turns to the mouse (upwards only), its recoil eases off, the tube moves up, the shots fly.
func _step_gun(d: float) -> void:
	var to := aim_point() - GUN
	if to.length() > 4.0:
		_aim = clampf(to.angle() if to.angle() < 0.0 else (-PI + 0.18 if to.x < 0.0 else -0.18), -PI + 0.18, -0.18)
	_recoil = maxf(0.0, _recoil - d * 6.0)
	if _feed > 0.0:
		_feed = maxf(0.0, _feed - d / FEED_TIME)
		_place_tube()
		if _feed == 0.0 and _pending != "":
			_loaded = _pending
			_pending = ""
			_show_loaded()
			Audio.play("ui_click", -10.0, 1.6)
	for sh in _shots:  # (straight to the crosshair, over whatever is in the way; what is there when it lands is hit)
		sh.t += d
		var u: float = minf(1.0, sh.t / sh.time)
		sh.pos = (sh.from as Vector2).lerp(sh.to, u)
		var ic: ElementIcon = sh.icon
		ic.position = sh.pos - ic.size / 2.0
		ic.scale = Vector2.ONE * lerpf(1.0, 0.8, u)
		ic.pivot_offset = ic.size / 2.0
		if u >= 1.0:
			var f := _fish_at(sh.to)
			if not f.is_empty():
				_hit(f, String(sh.el), sh.to)
			else:  # (a miss: a splash in the water)
				_bursts.append({"at": sh.to, "col": Color(0.75, 0.9, 1.0), "age": 0.0, "good": false})
			sh.done = true
	var gone := _shots.filter(func(sh): return sh.get("done", false))
	for sh in gone:
		(sh.icon as Node).queue_free()
	_shots = _shots.filter(func(sh): return not (sh in gone))
	for b in _bursts:
		b.age += d
	_bursts = _bursts.filter(func(b): return b.age < 0.45)


func _gui_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.pressed):
		return
	if ev.button_index == MOUSE_BUTTON_LEFT:
		if _waiting:
			_start()
		else:
			_fire()
		accept_event()
	elif ev.button_index == MOUSE_BUTTON_RIGHT:
		_fire(true)
		accept_event()


func _unhandled_key_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_SPACE:
		if _waiting:
			_start()
		else:
			_fire()
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _end() -> void:
	_over = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_clock.text = "0:00"
	_clock.modulate.a = 1.0
	for f in _fish:
		(f.icons as Node).queue_free()
	_fish.clear()
	for sh in _shots:
		(sh.icon as Node).queue_free()
	_shots.clear()
	_show_big("Time Up", "Time's up!", 130.0)
	Audio.play("ui_click", 0.0, 0.6)
	queue_redraw()
	await get_tree().create_timer(1.4).timeout
	finished.emit(_score.big, _score.medium, _score.small, _points)


# ------------------------------------------------------------------ drawing (placeholders until there is art)

func _draw() -> void:
	if not on_stage:
		draw_rect(Rect2(0, 0, 1920, 1080), Color(0, 0, 0, 0.3))
	for f in _fish:
		_draw_fish(f)
	for b in _bursts:  # (a popped orb: a ring of its colour and sparks; a wrong one: a grey puff)
		var u: float = b.age / 0.45
		var bc: Color = b.col
		draw_arc(b.at, lerpf(14.0, 70.0 if b.good else 40.0, u), 0.0, TAU, 32, Color(bc, 1.0 - u), 6.0 * (1.0 - u) + 1.0)
		if b.good:
			for k in 8:
				var dir := Vector2.from_angle(TAU * k / 8.0 + 0.3)
				draw_circle(b.at + dir * lerpf(10.0, 90.0, u), 6.0 * (1.0 - u), Color(bc.lightened(0.3), 1.0 - u))
	_draw_tube()
	_draw_gun()
	var font := get_theme_default_font()
	for p in _pops:
		var a: float = 1.0 - p.age / 0.9
		draw_string(font, p.at + Vector2(-30, -50.0 * p.age), p.text, HORIZONTAL_ALIGNMENT_CENTER, 60, 40, Color(1, 0.9, 0.35, a))


func _draw_fish(f: Dictionary) -> void:
	var k: Dictionary = KINDS[f.kind]
	var c := Vector2(f.x, LANES[f.lane])
	var pic: Texture2D = UiSkin.tex(String(f.get("art", "")))
	if pic != null:  # (the carved fish, a little wriggle as it swims)
		var pw: float = f.w
		var ph := pw * pic.get_height() / float(pic.get_width())
		var pfade := 1.0 if f.dead_t < 0.0 else maxf(0.0, 1.0 - f.dead_t / 0.5)
		var flinch: float = float(f.get("hit_t", 0.0)) / 0.25  # (a hit: it jerks back and squashes, like an enemy taking a blow)
		draw_set_transform(c + Vector2(18.0 * flinch * sin(flinch * 18.0), 0.0), sin(Time.get_ticks_msec() / 220.0 + f.x * 0.01) * 0.04 + 0.12 * flinch, Vector2(1.0 - 0.08 * flinch, 1.0 + 0.06 * flinch))
		draw_texture_rect(pic, Rect2(Vector2(-pw / 2.0, -ph / 2.0), Vector2(pw, ph)), false, Color(1, 1, 1, pfade).lerp(Color(1.6, 1.6, 1.6, pfade), flinch))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var w: float = f.w
	var h: float = w * 0.35
	var fade := 1.0 if f.dead_t < 0.0 else maxf(0.0, 1.0 - f.dead_t / 0.5)
	var col := Color(k.col, fade)
	var wig := sin(Time.get_ticks_msec() / 150.0 + f.x * 0.01) * h * 0.12
	# tail (on the right: they swim left), body, eye
	draw_colored_polygon(PackedVector2Array([c + Vector2(w * 0.42, 0), c + Vector2(w * 0.62, -h * 0.55 + wig), c + Vector2(w * 0.62, h * 0.55 + wig)]), col.darkened(0.15))
	var body := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		body.append(c + Vector2(cos(a) * w * 0.46, sin(a) * h * 0.5))
	draw_colored_polygon(body, col)
	draw_circle(c + Vector2(-w * 0.3, -h * 0.15), h * 0.09, Color(1, 1, 1, fade))
	draw_circle(c + Vector2(-w * 0.31, -h * 0.15), h * 0.045, Color(0, 0, 0, fade))


## The glass tube the orbs come down: in from off the left edge, along the bottom, into the gun.
func _draw_tube() -> void:
	var pts := PackedVector2Array(TUBE)
	draw_polyline(pts, Color(0.12, 0.1, 0.08, 0.85), TUBE_W + 10.0, true)
	draw_polyline(pts, Color(0.55, 0.75, 0.85, 0.28), TUBE_W, true)
	draw_polyline(PackedVector2Array(TUBE.map(func(v): return v + Vector2(0, -TUBE_W * 0.32))), Color(1, 1, 1, 0.3), 6.0, true)
	for x in range(40, 860, 160):  # (brass clamps along it)
		var at := _tube_at(float(TUBE[-1].x - x) + 60.0)
		var clamp_r := Rect2(at + Vector2(-10, -TUBE_W / 2.0 - 8.0), Vector2(20, TUBE_W + 16.0))
		draw_rect(clamp_r, Color(0.62, 0.46, 0.2))
		draw_rect(clamp_r, Color(0.3, 0.2, 0.08), false, 3.0)


## The gun: a brass barrel that turns to the mouse (kicking back when it shoots) on a round wooden housing; the
## housing's window shows the loaded orb (its ElementIcon, a child, drawn on top).
func _draw_gun() -> void:
	var dir := Vector2.from_angle(_aim)
	var nrm := dir.orthogonal()
	var back := GUN - dir * (22.0 * _recoil)
	var tip := back + dir * BARREL
	var brass := Color(0.74, 0.56, 0.24)
	var dark := Color(0.3, 0.2, 0.08)
	var hw := 36.0
	var body := PackedVector2Array([back + nrm * hw, tip + nrm * (hw - 5.0), tip - nrm * (hw - 5.0), back - nrm * hw])
	draw_colored_polygon(body, brass)
	draw_polyline(PackedVector2Array([body[0], body[1], body[2], body[3]]), dark, 3.0, true)
	draw_line(back + nrm * (hw - 9.0) + dir * 30.0, tip + nrm * (hw - 12.0) - dir * 14.0, Color(1, 0.9, 0.6, 0.55), 6.0, true)  # (a shine)
	for t: float in [0.55, 0.8]:  # (bands)
		var at := back + dir * (BARREL * t)
		draw_line(at + nrm * (hw - 2.0), at - nrm * (hw - 2.0), dark, 7.0)
	var mz := tip
	draw_line(mz + nrm * (hw + 3.0), mz - nrm * (hw + 3.0), brass.darkened(0.2), 20.0)  # (the muzzle ring)
	draw_line(mz + nrm * (hw + 3.0), mz - nrm * (hw + 3.0), dark, 2.0)
	# the housing, the tube's collar, the window
	draw_circle(GUN + Vector2(0, 6), HOUSING + 6.0, Color(0, 0, 0, 0.35))
	draw_circle(GUN, HOUSING, Color(0.36, 0.2, 0.1))
	draw_arc(GUN, HOUSING - 3.0, 0.0, TAU, 48, brass, 10.0, true)
	for k in 8:  # (rivets)
		draw_circle(GUN + Vector2.from_angle(TAU * k / 8.0 + 0.2) * (HOUSING - 3.0), 5.0, brass.lightened(0.3))
	draw_circle(GUN, LOADED_ORB * 0.6, Color(0.05, 0.08, 0.1))
	draw_arc(GUN, LOADED_ORB * 0.6, 0.0, TAU, 40, dark, 5.0, true)
	draw_arc(GUN, LOADED_ORB * 0.5, PI * 1.1, PI * 1.45, 10, Color(1, 1, 1, 0.35), 4.0, true)  # (glass glint)


## The crosshair: where the orb will land. Its ring takes the loaded orb's colour (grey while the tube feeds the next).
class _Cross extends Control:
	var game: FishGame

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if game == null or game._over:
			return
		var at := game.aim_point()
		var col: Color = Elements.COLORS.get(game._loaded, Color(0.8, 0.8, 0.8)) if game._loaded != "" else Color(0.7, 0.7, 0.7)
		var ink := Color(0.08, 0.05, 0.03, 0.9)
		for pass_i in 2:  # (a dark outline under the coloured lines)
			var w := 9.0 if pass_i == 0 else 4.0
			var c := ink if pass_i == 0 else col.lightened(0.25)
			draw_arc(at, 30.0, 0.0, TAU, 40, c, w, true)
			for k in 4:
				var dir := Vector2.from_angle(PI / 2.0 * k)
				draw_line(at + dir * 18.0, at + dir * 46.0, c, w, true)
		draw_circle(at, 5.0, ink)
		draw_circle(at, 3.0, col.lightened(0.4))


## Bubbles float up through the water: one every so often from a random spot of the sea floor, each on a wobbling path of its own, a little bigger as it rises, fading out
## near the top. The pictures are the drunk merchant's (ShopScreen's bubble (1..4).png).
class _Bubbles extends Control:
	const FILES := ["bubble (1).png", "bubble (2).png", "bubble (3).png", "bubble (4).png"]
	const DIR := "res://assets/Puppet/UI/Characters/Merchant/"
	const EVERY := Vector2(0.12, 0.4)
	const SIZE := Vector2(12.0, 44.0)
	const LIFE := Vector2(3.5, 6.5)
	const RISE := Vector2(60.0, 140.0)
	var _tex: Array[Texture2D] = []
	var _list: Array = []
	var _next := 0.0

	func _ready() -> void:
		for f in FILES:
			if ResourceLoader.exists(DIR + f):
				_tex.append(load(DIR + f))
		for k in 14:  # (the sea is already bubbling when it comes in)
			_spawn(randf_range(0.0, 3.0))

	func _process(d: float) -> void:
		if _tex.is_empty():
			return
		_next -= d
		if _next <= 0.0:
			_next = randf_range(EVERY.x, EVERY.y)
			_spawn(0.0)
		for b in _list:
			b.t += d
		_list = _list.filter(func(b): return b.t < b.life)
		queue_redraw()

	func _spawn(age: float) -> void:
		if _tex.is_empty():
			return
		_list.append({
			"tex": _tex[randi() % _tex.size()],
			"from": Vector2(randf_range(40.0, 1880.0), randf_range(620.0, 860.0)),
			"size": randf_range(SIZE.x, SIZE.y),
			"vx": randf_range(-14.0, 14.0),
			"vy": -randf_range(RISE.x, RISE.y),
			"wob": randf_range(4.0, 14.0),
			"freq": randf_range(1.2, 3.0),
			"ph": randf() * TAU,
			"life": randf_range(LIFE.x, LIFE.y),
			"t": age,
		})

	func _draw() -> void:
		for b in _list:
			var u: float = b.t / b.life
			var pos: Vector2 = b.from + Vector2(b.vx * b.t + sin(b.t * b.freq + b.ph) * b.wob, b.vy * b.t)
			var alpha := minf(1.0, b.t / 0.4) * pow(1.0 - u, 0.8) * 0.85
			var sz: float = b.size * (0.85 + 0.3 * u)
			draw_texture_rect(b.tex, Rect2(pos - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, Color(1, 1, 1, alpha))
