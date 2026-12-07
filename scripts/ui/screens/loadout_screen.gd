class_name LoadoutScreen
extends Control
## Before each encounter: see who you face (moves shown once they're in your Codex) and pick your active spells.

signal confirmed
signal codex_pressed
signal closed  # (the spellbook alone: Close)

## Puppet Stage: laid over the stage (no backdrop). `book_only`: just the active row and the spellbook, with a Close button, no enemies.
var on_stage := false
var book_only := false

var run: RunState
var enemy_ids: Array = []
var _active_row: HFlowContainer
var _book: HFlowContainer
var _active_zone: PanelContainer  # the active row, framed in gold: these spells come to the fight
var _book_zone: PanelContainer  # the spellbook, framed darker: the rest of your spells
var _count: Label
var _go: Button
## Any card can be dragged: up into the active row to bring it, down into the spellbook to leave it. Dropped on
## another spell, the two switch places. A quick click (no drag) still adds or removes it.
const DRAG_START := 10.0
var _press := {}  # {id, at, card}: the card pressed (a drag starts once the pointer moves far enough)
var _float: SpellCard  # the card in your hand while dragging
var _grab := Vector2.ZERO  # where on the card the pointer took hold
var _hover_target := {}  # {active: bool, id: String} where it would land now (empty: nowhere)


func setup(p_run: RunState, ids: Array) -> void:
	run = p_run
	enemy_ids = ids


## Puppet Stage: the boards of this screen are the painted ones of the Chant UI PDF (the char panel's cream frame, the red debuff board, the bottle board).
func _painted() -> bool:
	return on_stage and UiSkin.is_puppet() and UiSkin.tex("bottle_board") != null and UiSkin.tex("debuff_board") != null and UiSkin.tex("hud_frame") != null


## A painted 9-slice style (`m`: left, top, right, bottom margins of the picture; `c`: the room kept free inside).
func _board_box(tex_name: String, m: Array, c: Array) -> StyleBoxTexture:
	return UiSkin.box(tex_name, m, c)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if book_only:
		theme = UiTheme.get_theme()
		_build_book()
		return
	if on_stage:
		mouse_filter = Control.MOUSE_FILTER_IGNORE  # (the Menu button of the stage, in the top left corner, stays clickable under this screen)
	theme = UiTheme.get_theme()
	if not on_stage:
		var bd := Backdrop.new()
		bd.act = run.act
		bd.tree_glow = false
		add_child(bd)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.25 if on_stage else 0.45)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var root := VBoxContainer.new()
	root.position = Vector2(40, 100 if not _painted() else 30)  # (below the top bar, which used to hide the title; the painted stage has none: it all stands higher)
	root.size = Vector2(1840, 884 if not _painted() else 938)
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	var kind := run.current_kind()
	root.add_child(UiTheme.label("Your cards" if book_only else {"fight": "An encounter", "elite": "An elite blocks the path", "boss": "The boss of this act"}.get(kind, "Encounter"), 28, Color.WHITE))
	# enemies
	var er := HBoxContainer.new()
	er.add_theme_constant_override("separation", 16)
	if not book_only:
		root.add_child(er)
	# up to 5 enemies: the panels share the width (440 each when there's room)
	var pw := minf(440.0, (1840.0 - 16.0 * (enemy_ids.size() - 1)) / maxf(1.0, enemy_ids.size()))
	for i in enemy_ids.size():
		er.add_child(_enemy_panel(enemy_ids[i], i, pw))
	# the active row, in its own gold-framed zone
	_active_zone = _zone(Color(1.0, 0.8, 0.35), 0.18)
	root.add_child(_active_zone)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 6)
	_active_zone.add_child(av)
	var ah := HBoxContainer.new()
	av.add_child(ah)
	var on_cream := _painted()  # (the active board is cream: dark words)
	ah.add_child(UiTheme.heading("Active cards", 24, Color(0.5, 0.15, 0.1) if on_cream else UiTheme.ACCENT))
	_count = UiTheme.label("", 20, Color(0.3, 0.2, 0.15) if on_cream else UiTheme.MUTED)
	ah.add_child(_count)
	ah.add_child(UiTheme.label("     these come with you into the fight", 17, Color(0.3, 0.2, 0.15) if on_cream else UiTheme.MUTED))
	# many slots wrap onto a second row instead of running off the screen
	_active_row = HFlowContainer.new()
	_active_row.add_theme_constant_override("h_separation", 10)
	_active_row.add_theme_constant_override("v_separation", 10)
	_active_row.custom_minimum_size = Vector2(1800, SpellCard.H)
	av.add_child(_active_row)
	# between the two: how to move spells
	var hint := UiTheme.label("▲ drag a card up to bring it   ·   drag it down to leave it ▼   ·   drop it on another card to switch them   ·   or just click it", 17, Color(0.95, 0.88, 0.7))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(hint)
	# the spellbook, in its own darker zone
	_book_zone = _zone(Color(0.6, 0.7, 0.6), 0.32)
	_book_zone.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_book_zone)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 6)
	_book_zone.add_child(bv)
	var bh2 := HBoxContainer.new()
	bv.add_child(bh2)
	bh2.add_child(UiTheme.heading("Backpack (%d/%d)" % [run.backpack().size(), RunState.MAX_BACKPACK], 22, Color(1.0, 0.92, 0.8) if _painted() else Color(0.85, 0.92, 0.8)))
	bh2.add_child(UiTheme.label("     the cards you carry but don't fight with. Powers work once cast, for the rest of the fight.", 16, Color(0.95, 0.82, 0.72) if _painted() else UiTheme.MUTED))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1800, SpellCard.H + 6)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bv.add_child(scroll)
	_book = HFlowContainer.new()
	_book.custom_minimum_size = Vector2(1780, 0)
	_book.add_theme_constant_override("h_separation", 10)
	_book.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_book)
	# the buttons are pinned to the bottom-right, whatever happens above them
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 20)
	bh.alignment = BoxContainer.ALIGNMENT_END
	bh.position = Vector2(1300, 996)
	bh.size = Vector2(580, 60)  # (the Menu button of the stage stands to the left of Begin the fight: see FightScreen.MENU_TOP_AT)
	if on_stage:
		bh.mouse_filter = Control.MOUSE_FILTER_IGNORE  # (this row stands over the Menu button of the stage: only its own buttons take clicks)
	add_child(bh)
	if not on_stage:  # (on the stage the Codex button is in the bar at the top)
		bh.add_child(UiTheme.button("Codex", func(): codex_pressed.emit()))
	_go = UiTheme.button("Close" if book_only else "Begin the fight", func(): (closed if book_only else confirmed).emit(), 24)
	_go.custom_minimum_size = Vector2(300, 56)
	bh.add_child(_go)
	if not _painted():  # (on the painted stage the Menu button is in the corner and the Codex / Wiki / Seedlings line are not shown here)
		var hud := HudBar.new()
		hud.setup(run)
		hud.codex_pressed.connect(func(): codex_pressed.emit())
		add_child(hud)
	_refresh()


## The backpack (the user 2026-12-03): a small board in the middle of the screen, over everything (Main puts it on its top layer):
## while it is open nothing else takes a click or a key; Close or Esc shuts it. Two rows of card places, the active ones (they come to the
## fight) and the backpack, the empty places drawn as dotted outlines; the cards are drawn at BOOK_ZOOM.
const BOOK_ZOOM := 0.75
const BOOK_GAP := 12.0


func _book_card_size() -> Vector2:
	return Vector2(SpellCard.W, SpellCard.H) * BOOK_ZOOM


func _build_book() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP  # (nothing under it takes a click while it is open)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	var cs := _book_card_size()
	var row_w := cs.x * 5.0 + BOOK_GAP * 4.0
	var panel := PanelContainer.new()
	var board_sb := UiSkin.box("backpack_board", [56, 56, 56, 56], [46, 44, 46, 44])
	if board_sb != null:
		panel.add_theme_stylebox_override("panel", board_sb)
	else:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.13, 0.08, 0.05, 0.97)
		sb.border_color = Color(0.78, 0.6, 0.32)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(14)
		sb.set_content_margin_all(22)
		sb.shadow_color = Color(0, 0, 0, 0.5)
		sb.shadow_size = 18
		panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	var top := HBoxContainer.new()
	top.add_child(UiTheme.heading("Backpack", 28, Color(1.0, 0.88, 0.6)))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	_go = UiTheme.button("Close", func(): closed.emit(), 20)
	_go.custom_minimum_size = Vector2(150, 44)
	top.add_child(_go)
	v.add_child(top)
	var ah := HBoxContainer.new()
	ah.add_child(UiTheme.heading("Active cards", 20, Color(1.0, 0.8, 0.45)))
	_count = UiTheme.label("", 18, Color(0.9, 0.82, 0.7))
	ah.add_child(_count)
	ah.add_child(UiTheme.label("   they come with you into the fight", 15, Color(0.8, 0.72, 0.6)))
	v.add_child(ah)
	_active_zone = PanelContainer.new()
	_active_zone.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	v.add_child(_active_zone)
	_active_row = HFlowContainer.new()
	_active_row.add_theme_constant_override("h_separation", int(BOOK_GAP))
	_active_row.add_theme_constant_override("v_separation", int(BOOK_GAP))
	_active_row.custom_minimum_size = Vector2(row_w, cs.y)
	_active_zone.add_child(_active_row)
	var hint := UiTheme.label("click a card to move it  ·  drag it onto another card to switch them  ·  Esc to close", 15, Color(0.85, 0.78, 0.66))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)
	var bh := HBoxContainer.new()
	bh.add_child(UiTheme.heading("Backpack", 20, Color(0.75, 0.9, 0.7)))
	_book_count = UiTheme.label("", 18, Color(0.9, 0.82, 0.7))
	bh.add_child(_book_count)
	bh.add_child(UiTheme.label("   cards you carry but don't fight with", 15, Color(0.8, 0.72, 0.6)))
	v.add_child(bh)
	_book_zone = PanelContainer.new()
	_book_zone.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	v.add_child(_book_zone)
	_book = HFlowContainer.new()
	_book.add_theme_constant_override("h_separation", int(BOOK_GAP))
	_book.add_theme_constant_override("v_separation", int(BOOK_GAP))
	_book.custom_minimum_size = Vector2(row_w, cs.y)
	_book_zone.add_child(_book)
	_book_panel = panel
	_refresh()


var _book_count: Label
var _book_panel: PanelContainer


## The board as small as what it holds (a card row is measured tall before it has been laid out), in the middle of the screen.
func _fit_book() -> void:
	if not is_instance_valid(_book_panel):
		return
	await get_tree().process_frame
	if not is_instance_valid(_book_panel):
		return
	_book_panel.reset_size()
	_book_panel.size = _book_panel.get_combined_minimum_size()
	_book_panel.position = ((Vector2(1920, 1080) - _book_panel.size) / 2.0).round()


## An empty place for a card: a dotted outline with a faint fill.
class _Slot extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var slot_tex := UiSkin.tex("card_slot_portrait")
		if slot_tex != null:
			draw_texture_rect(slot_tex, Rect2(Vector2(2, 2), size - Vector2(4, 4)), false, Color(1, 1, 1, 0.84))
			return
		var r := Rect2(Vector2(3, 3), size - Vector2(6, 6))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.04)
		sb.set_corner_radius_all(10)
		draw_style_box(sb, r)
		var col := Color(1.0, 0.88, 0.62, 0.55)
		var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for i in 4:
			draw_dashed_line(pts[i], pts[(i + 1) % 4], col, 2.0, 9.0)


## Esc (or the backpack's own key presses) close it; no other key reaches the screen under it.
func _unhandled_key_input(ev: InputEvent) -> void:
	if not book_only:
		return
	if ev.is_pressed() and (ev as InputEventKey).keycode == KEY_ESCAPE:
		closed.emit()
	get_viewport().set_input_as_handled()


## Where the active cards lie on the board now: [{id, rect (global)}] (the Begin button hands them to the fight screen, where they fly to their places).
func active_rects() -> Array:
	var out: Array = []
	for c in _active_row.get_children():
		if c is SpellCard and not c.is_queued_for_deletion():
			out.append({"id": String(c.get_meta("spell_id", "")), "rect": c.get_global_rect()})
	return out


func _enemy_panel(id: String, index: int, width := 440.0) -> Control:
	var d := EnemyDefs.get_def(id)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.panel_box(0.9, 10))  # (the wooden frame, as before)
	p.custom_minimum_size = Vector2(width, 220)
	var h := HBoxContainer.new()
	p.add_child(h)
	# exactly the Essence it will start the fight with (extra Essence on deeper floors included)
	var hp_now: Array = run.encounter_hp(index) if index < run.encounter.size() and run.encounter[index] == id else Array(d.hp.split(""))
	var e := EnemyState.new()
	e.setup(d, hp_now.slice(d.hp.length()))
	e.dmg_bonus = EnemyDefs.attack_bonus(run.act)
	var cr := Creature.new()
	cr.setup(e)
	cr.custom_minimum_size = Vector2(135, 150)
	h.add_child(cr)
	var v := VBoxContainer.new()
	var text_w := width - 155.0
	v.custom_minimum_size = Vector2(text_w, 0)
	h.add_child(v)
	v.add_child(UiTheme.label(d.name, 22, Color.WHITE))
	# HP stays hidden (?) until you have defeated this enemy once
	var known := SaveManager.in_codex(id)
	var hp := UiTheme.label("❤ %s HP" % (str(MarblesFight.hp_of(id, run.act)) if known else "?"), 20, Color(1.0, 0.6, 0.55))  # (the new fight: HP as a number, 2026-11-21)
	v.add_child(hp)
	# a light-hearted description; the moves are in the portrait's hover tooltip
	var bio := UiTheme.label(EnemyDefs.BIOS.get(id, d.get("flavor", "")), 17, Color(0.88, 0.9, 0.82))
	bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bio.custom_minimum_size = Vector2(text_w, 0)
	v.add_child(bio)
	var hint := UiTheme.label("Hover the portrait to see its moves.", 14, UiTheme.MUTED)
	v.add_child(hint)
	return p


## A framed zone for a group of cards: a tinted panel with a coloured edge (it glows while a card hovers over it).
func _zone(edge: Color, fill_alpha: float) -> PanelContainer:
	var p := PanelContainer.new()
	if _painted():
		p.set_meta("edge", edge)
		if edge.r > 0.9:  # (the active row: the char panel's cream frame)
			p.add_theme_stylebox_override("panel", _board_box("hud_frame", [int(PuppetTopHud.FRAME_MARGINS.x), 30, int(PuppetTopHud.FRAME_MARGINS.y), 30], [36, 20, 30, 20]))
		else:  # (the spellbook: the red debuff board)
			var dm := PuppetTopHud.DEBUFF_MARGIN
			p.add_theme_stylebox_override("panel", _board_box("debuff_board", [dm, dm, dm, dm], [dm + 6, dm - 2, dm + 6, dm - 2]))
		return p
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.02, fill_alpha + 0.3)
	sb.border_color = Color(edge, 0.55)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(12)
	p.add_theme_stylebox_override("panel", sb)
	p.set_meta("edge", edge)
	return p


func _refresh() -> void:
	for c in _active_row.get_children():
		c.queue_free()
	for c in _book.get_children():
		c.queue_free()
	if book_only:
		for id in run.loadout:
			_active_row.add_child(_card(id, true))
		for i in run.active_slots() - run.loadout.size():
			var slot := _Slot.new()
			slot.custom_minimum_size = _book_card_size()
			_active_row.add_child(slot)
		var back := run.backpack()
		for id in back:
			_book.add_child(_card(id, false))
		for i in RunState.MAX_BACKPACK - back.size():
			var slot2 := _Slot.new()
			slot2.custom_minimum_size = _book_card_size()
			_book.add_child(slot2)
		_count.text = "   %d / %d" % [run.loadout.size(), run.active_slots()]
		_book_count.text = "   %d / %d" % [back.size(), RunState.MAX_BACKPACK]
		_fit_book()
		return
	for id in run.loadout:
		_active_row.add_child(_card(id, true))
	for i in run.active_slots() - run.loadout.size():
		var empty := Panel.new()
		empty.custom_minimum_size = Vector2(SpellCard.W, SpellCard.H)
		if _painted():
			var m: Array = PuppetTopHud.BOARD_MARGINS
			empty.add_theme_stylebox_override("panel", _board_box("bottle_board", m, [0, 0, 0, 0]))
			empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_active_row.add_child(empty)
			continue
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0.2)
		sb.border_color = Color(1.0, 0.85, 0.5, 0.35)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		empty.add_theme_stylebox_override("panel", sb)
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_active_row.add_child(empty)
	for id in run.spellbook:
		if not (id in run.loadout):
			_book.add_child(_card(id, false))
	_count.text = "   %d / %d" % [run.loadout.size(), run.active_slots()]
	_go.disabled = run.loadout.is_empty() and not book_only


## A card in either zone: press it to drag it; let go without moving and it's a click (in or out of the row).
func _card(id: String, active: bool) -> SpellCard:
	var card := SpellCard.make(run.spell(id))
	if book_only:
		card.zoom = BOOK_ZOOM
	card.selected = active
	card.set_meta("spell_id", id)
	card.mouse_default_cursor_shape = Control.CURSOR_DRAG
	card.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and not is_instance_valid(_float):
			_press = {"id": id, "at": ev.global_position, "card": card})
	return card


func _input(ev: InputEvent) -> void:
	if _press.is_empty():
		return
	if ev is InputEventMouseMotion:
		if is_instance_valid(_float):
			_move_drag(ev.global_position)
		elif ev.global_position.distance_to(_press.at) > DRAG_START:
			_begin_drag(ev.global_position)
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
		var p := _press
		_press = {}
		if is_instance_valid(_float):
			_drop()
		else:
			_toggle(p.id)
		get_viewport().set_input_as_handled()


## Pick the pressed card up: a copy of it follows the pointer (the card itself stays behind, faded).
func _begin_drag(pointer: Vector2) -> void:
	var src: SpellCard = _press.card
	if not is_instance_valid(src):
		return
	if is_instance_valid(src._zoom):
		src._zoom.queue_free()
		src._zoom = null
	_grab = pointer - src.global_position
	src.modulate.a = 0.3
	_float = SpellCard.make(run.spell(_press.id))
	_float.is_zoom_copy = true  # just a picture of the card: it never takes the mouse
	_float.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float.selected = _press.id in run.loadout
	if book_only:
		_float.zoom = BOOK_ZOOM
	_float.z_index = 50
	_float.pivot_offset = Vector2(SpellCard.W, SpellCard.H) / 2.0
	add_child(_float)
	Audio.play("elem_pickup")
	_move_drag(pointer)


func _move_drag(pointer: Vector2) -> void:
	if not is_instance_valid(_float):
		return
	var before := _float.position
	_float.position = pointer - _grab - global_position
	_float.scale = Vector2.ONE * 1.08
	_float.rotation = clampf((_float.position.x - before.x) * 0.01, -0.25, 0.25)
	var t := _target_at(pointer)
	if t != _hover_target:
		_hover_target = t
		_show_target()


## Where a card let go here would land: {active: bool, id: the spell it's on ("" = empty space)}; {} = nowhere.
func _target_at(at: Vector2) -> Dictionary:
	for zone in [[_active_zone, _active_row, true], [_book_zone, _book, false]]:
		if not (zone[0] as Control).get_global_rect().has_point(at):
			continue
		for c in (zone[1] as Control).get_children():
			if c is SpellCard and c.get_global_rect().has_point(at) and c.get_meta("spell_id", "") != _press.get("id", ""):
				return {"active": zone[2], "id": c.get_meta("spell_id")}
		return {"active": zone[2], "id": ""}
	return {}


## Light up the zone (and the card) under the card in your hand.
func _show_target() -> void:
	for zone in [_active_zone, _book_zone]:
		var lit: bool = not _hover_target.is_empty() and _hover_target.active == (zone == _active_zone)
		if _painted():  # (a painted board: it brightens while a card hovers over it)
			zone.self_modulate = Color(1.18, 1.14, 1.0) if lit else Color.WHITE
			continue
		var sb: StyleBoxFlat = zone.get_theme_stylebox("panel")
		var edge: Color = zone.get_meta("edge")
		sb.border_color = Color(edge, 1.0 if lit else 0.55)
		sb.set_border_width_all(5 if lit else 3)
		sb.shadow_color = Color(edge, 0.45 if lit else 0.0)
		sb.shadow_size = 14 if lit else 0
	for row in [_active_row, _book]:
		for c in row.get_children():
			if c is SpellCard and c != _press.get("card"):
				c.modulate = Color(1.25, 1.2, 1.0) if c.get_meta("spell_id", "") == _hover_target.get("id", "#") else Color.WHITE


func _drop() -> void:
	var id: String = _float.spell.id if _float.spell.has("id") else ""
	var t := _hover_target
	_float.queue_free()
	_float = null
	_hover_target = {}
	_show_target()
	if t.is_empty():
		Audio.play("elem_remove", -6.0)  # let go away from both: it goes back
	elif run.drop_spell(id, t.active, t.id):
		Audio.play("loadout_swap")
	elif run.refusal != "":
		Events.toast.emit(run.refusal, UiTheme.DANGER)  # (a curse: Binding, or the Void)
	else:
		Events.toast.emit("Your active row is full. Drop it on a spell to switch them, or take one out first.", UiTheme.DANGER)
	_refresh.call_deferred()


func _toggle(id: String) -> void:
	if run.toggle_active(id):
		Audio.play("loadout_swap")
	elif run.refusal != "":
		Events.toast.emit(run.refusal, UiTheme.DANGER)  # (a curse: Binding, or the Void)
	else:
		Events.toast.emit("Your active row is full. Remove a spell first.", UiTheme.DANGER)
	_refresh.call_deferred()
