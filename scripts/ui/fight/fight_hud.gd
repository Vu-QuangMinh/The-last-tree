class_name FightHud
extends RefCounted
## Building and fitting the HUD of every theme (moved out of fight_screen.gd, docs/plan_dot3_kien_truc.md L15): the code is unchanged except that FightScreen's own members are reached through `scr.`.

var scr: FightScreen


func _init(p_owner: FightScreen) -> void:
	scr = p_owner


var _test_btns: Array = []


var _book_btn: Button


var _lasting_label: Label  # "Lasting N" above the HP bar
var _dec_cast_kind := ""
var _dec_end_kind := ""




func _set_hud_shift(v: float) -> void:
	var d := v - scr._hud_shift
	scr._hud_shift = v
	for n in scr._hud_nodes():
		n.position.y += d
	if scr._menu_btn != null:
		scr._menu_btn.position = _menu_rest().position
	_sync_menu_low()
	scr._sync_amber_counter()
	if _book_btn != null:
		var k := clampf(v / FightScreen.HUD_DOWN, 0.0, 1.0)
		_book_btn.visible = k > 0.02 and not scr.hold_hud
		_book_btn.modulate.a = clampf((k - 0.4) / 0.6, 0.0, 1.0)  # (it appears as the cards sink into it)
		_book_btn.mouse_filter = Control.MOUSE_FILTER_STOP if k > 0.95 else Control.MOUSE_FILTER_IGNORE


## Where the Menu button stands during a fight.
func _menu_rest() -> Rect2:
	return NewUiLayout.MENU_BTN


func _sync_menu_low() -> void:
	if scr._menu_low != null:
		scr._menu_low.visible = scr._hud_shift > 1.0 and not scr._peek


func _hud_hidden() -> bool:
	return scr.map_mode or scr._hud_shift > 1.0


func _start_down() -> void:
	scr.busy = true
	_set_hud_shift(FightScreen.HUD_DOWN)
	if scr._peek_pending and scr._top_layer != null:
		scr._peek_pending = false
		scr._peek = true
		_sync_menu_low()
		scr._sync_amber_counter()
		scr._top_layer.position.y -= FightScreen.HUD_DOWN
	if scr.arrive:
		_arrive()


## The Act / Floor / Turn line, written on the HUD's tab ("Act 1 · Floor 5\nTurn 2" -> "Act1 - Floor 5 - Turn 2", as the page writes it; Dec 9 arc keeps 2 centred lines on its blackboard).
func _set_info(text: String) -> void:
	if UiSkin.is_dec9_arc():
		scr._info.text = text.replace("\r", "")
	else:
		scr._info.text = text.replace("\r", "").replace("\n", " - ").replace(" · ", " - ").replace("Act ", "Act")
	scr._info.visible = true


## The HUD sinks, the Spellbook button comes up in the place of the HP bar.
func _hud_down(secs := 0.9) -> void:
	scr.busy = true
	_set_info("Act %d · Floor %d" % [scr.run.act, scr.run.floor_no()])
	if _book_btn == null:
		_build_spellbook_button()
	var tw := scr.create_tween()
	tw.tween_method(_set_hud_shift, scr._hud_shift, FightScreen.HUD_DOWN, secs).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tw.finished


var _hud_tw: Tween


## The HUD comes up from below the screen. `free_input`: the fight can be played once it is up (false when it is raised early, while the stage is still being set).
func _hud_up(secs := 0.8, free_input := true) -> void:
	if _hud_tw != null and _hud_tw.is_valid():
		_hud_tw.kill()
	_hud_tw = scr.create_tween()
	var tw := _hud_tw
	tw.tween_method(_set_hud_shift, scr._hud_shift, 0.0, secs).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished
	scr._machine_ready = true
	if free_input:
		scr.busy = false
		_refresh_all()  # (Pass / Chant were drawn greyed while busy: draw them again now)
		_fit_enemy_lift()


var _prepare_on := false


var _prepare_players: Array = []


func _play_prepare(p_name: String) -> void:
	var p := Audio.play_held(p_name, FightScreen.PREPARE_DB.get(p_name, 0.0), randf_range(0.97, 1.03))
	if p != null:
		_prepare_players.append(p)


## While the stage is made ready: the long sound once, then, for as long as that goes on, short ones picked at random, sometimes two overlapping.
func _prepare_sounds() -> void:
	_prepare_on = true
	_play_prepare("sfx_scene_prepare")
	var main_len := 6.0
	var s := Audio.get_sfx_length("sfx_scene_prepare")
	if s > 0.0:
		main_len = s
	await FightWait.seconds(scr, main_len)
	var last := 0
	while _prepare_on and scr.is_inside_tree():
		var k := randi_range(1, 4)
		if k == last:
			k = k % 4 + 1
		last = k
		_play_prepare("sfx_scene_prepare_short_%d" % k)
		if randf() < 0.4:  # (a second one overlapping the first)
			await FightWait.seconds(scr, randf_range(0.4, 1.1))
			if _prepare_on:
				_play_prepare("sfx_scene_prepare_short_%d" % (k % 4 + 1))
		await FightWait.seconds(scr, randf_range(1.2, 2.4))


## Walking on: the old props are cleared away first (that began at the encounter board; if the fight was begun early, it is waited for), then the
## new room's props and enemies come in from the right, and the HUD comes back up as the last of them settle.
func _arrive() -> void:
	_set_enemy_drop(FightScreen.ENEMY_UP)  # (they wait above the screen on their ropes while the old props are cleared; no first frame in their place)
	if scr.rope_mode:
		for e in scr._views:  # (the name would lie over the puppet and hide the spot to click)
			if is_instance_valid(scr._views[e]):
				scr._views[e].hide_name()
		await FightWait.seconds(scr, 0.15)
		_let_enemies_down()
		return
	_prepare_sounds()  # (the stage is being made ready: old props away, new ones and the enemies in)
	if scr._stage.is_clearing():
		await scr._stage.cleared
	var tw := scr._stage.bring_props()
	await FightWait.seconds(scr, PuppetStage.DROP_AT)  # (the pop-ups alone for a moment: then the drops and the HUD, together)
	_set_enemy_drop(-(_enemy_rest_y() + maxf(scr._enemy_row.size.y, 480.0) + 30.0))  # (the user 2026-12-03: they start just above the top of the screen, not far up in the flies: they show at once)
	_let_enemies_down(PuppetStage.DROP_FALL)  # (the user 2026-12-03: the props popping up, the props and the enemies let down, and the HUD coming up all begin together)
	var hud_early := not scr.hold_hud and not scr._talk_pending
	if hud_early:
		_hud_up(0.8, false)  # (no clicks yet: they are freed once the enemies hang still, below)
	await FightWait.seconds(scr, 1.6)
	_prepare_on = false
	for p in _prepare_players:
		Audio.stop_held(p, 0.4)
	_prepare_players.clear()
	if scr.hold_hud:  # (the encounter board is still up: the HUD waits for "Begin the fight")
		scr._arrival_ready = true
		scr.arrival_ready.emit()
		if scr.hold_hud:
			await scr.hud_released
	while _dropping and scr.is_inside_tree():  # (the HUD comes up once the enemies hang in their places)
		await FightWait.frame(scr)
	if scr._talk_pending:
		scr._talk_pending = false
		await _hud_up()
		if tw.is_running():
			await tw.finished
		await FightWait.seconds(scr, 0.6)  # (the cards have landed)
		await scr._h_talk._talk()
		scr._h_anim._reveal_intents()  # (then the enemies come up with what they'll do)
		return
	if hud_early:
		scr.busy = false
		_fit_enemy_lift()
	else:
		_hud_up()
	if tw.is_running():
		await tw.finished
	scr._h_talk._pianist_start()
	await FightWait.seconds(scr, 0.3)
	scr._h_anim._reveal_intents()  # (the enemies come up with what they'll do, one by one)


var _dropping := false  # (the lift of the Essence rows leaves the row alone while it is let down)


func _set_enemy_drop(off: float) -> void:
	scr._enemy_drop = off
	if scr._enemy_row != null and scr._stage != null:
		scr._enemy_row.position.y = scr._stage.floor_center_y() - FightScreen.ENEMY_FEET_DY - FightScreen.ENEMY_LIFT - scr._extra_lift + off


## The enemies are let down on their ropes: straight down onto their places (the ropes' tops stay put, the rivets drag them), a short fall, then a
## few bobs on the stretched ropes. (The props walk on from the side; the puppets do not.)
## Where the enemy row stands when they are in their places (screen y of its top).
func _enemy_rest_y() -> float:
	return scr._stage.floor_center_y() - FightScreen.ENEMY_FEET_DY - FightScreen.ENEMY_LIFT - scr._extra_lift


func _let_enemies_down(fall_secs := -1.0) -> void:
	_dropping = true
	var from := scr._enemy_drop
	var fall := FightScreen.ENEMY_LET_DOWN if fall_secs <= 0.0 else fall_secs * FightScreen.ENEMY_SPEED  # (in seconds at normal speed)
	var tw := scr.create_tween()
	tw.tween_method(func(t: float):
		var off := 0.0
		# (t is in seconds at normal speed)
		if t < fall:
			var u := t / fall
			off = from * (1.0 - (PuppetStage.FALL_PUSH * u + (1.0 - PuppetStage.FALL_PUSH) * u * u))  # gravity, with a push at the start: it shows at once
		else:
			var s := t - fall
			off = 20.0 * exp(-4.5 * s) * sin(TAU * 1.8 * s)  # the rope stretches: a dip below the place, a bob back
		_set_enemy_drop(off), 0.0, fall + FightScreen.ENEMY_SPRING, (fall + FightScreen.ENEMY_SPRING) / FightScreen.ENEMY_SPEED)
	await tw.finished
	_set_enemy_drop(0.0)
	_dropping = false


## The Spellbook button (no art for it yet: a wooden plate with a book drawn on it) stands where the HP bar is while the HUD is down.
func _build_spellbook_button() -> void:
	if true:  # (no Spellbook button any more: the spells are arranged on the encounter board)
		return
	var r := PuppetLayout.HP_BAR
	_book_btn = Button.new()
	_book_btn.text = "Spellbook"
	_book_btn.focus_mode = Control.FOCUS_NONE
	_book_btn.position = Vector2(r.position.x, r.position.y - 6.0)
	_book_btn.size = Vector2(290, 64)
	_book_btn.custom_minimum_size = _book_btn.size
	UiTheme.use_heading_font(_book_btn)
	UiTheme.style_puppet_button(_book_btn, "chant", 22, false)
	_book_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_book_btn.text = "   Spellbook"  # (room for the book on the left)
	_book_btn.tooltip_text = "Your spells: the active row and the rest of the book."
	var book := FightScreen.SpellbookIcon.new()
	book.size = Vector2(46, 40)
	book.position = Vector2(16, 12)
	book.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book_btn.add_child(book)
	_book_btn.pressed.connect(func(): scr.spellbook_pressed.emit())
	_book_btn.z_index = 3
	_book_btn.visible = false
	scr.add_child(_book_btn)


## The Chant and Bag panels of the Default and New themes.
func _build_strips_classic() -> void:
	# chant area: the slots, and the Chant / Release button right beside them
	var cp := PanelContainer.new()
	cp.add_theme_stylebox_override("panel", UiTheme.panel_box(0.9, 14))
	scr._chant_panel = cp
	cp.position = Vector2(540, 742)
	cp.custom_minimum_size = Vector2(1100, 118)
	var chh := HBoxContainer.new()
	chh.add_theme_constant_override("separation", 14)
	cp.add_child(chh)
	var cv := VBoxContainer.new()
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chh.add_child(cv)
	var ch := HBoxContainer.new()
	cv.add_child(ch)
	var cl := UiTheme.heading("Chant", 18, UiTheme.ACCENT)
	cl.custom_minimum_size = Vector2(70, 0)
	ch.add_child(cl)
	scr._chant_row = HBoxContainer.new()
	scr._chant_row.add_theme_constant_override("separation", 6)
	ch.add_child(scr._chant_row)
	scr._chant_note = UiTheme.label("", 14, UiTheme.MUTED)
	cv.add_child(scr._chant_note)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 6)
	chh.add_child(bv)
	scr._cast_btn = UiTheme.button(UiTheme.hk("Chant", "Enter"), scr._h_input._on_primary, 22)
	UiTheme.use_heading_font(scr._cast_btn)
	scr._cast_btn.custom_minimum_size = Vector2(250, 60)
	var chant_art := UiTheme.chant_button_styles()
	for st in chant_art:
		scr._cast_btn.add_theme_stylebox_override(st, chant_art[st])
	bv.add_child(scr._cast_btn)
	var small := HBoxContainer.new()
	small.add_theme_constant_override("separation", 6)
	bv.add_child(small)
	scr._clear_btn = UiTheme.button(UiTheme.hk("Clear", "⌫"), scr._h_input._clear_chant, 15)
	UiTheme.use_heading_font(scr._clear_btn)
	scr._clear_btn.custom_minimum_size = Vector2(122, 34)
	small.add_child(scr._clear_btn)
	scr._end_btn = UiTheme.button(UiTheme.hk("Pass", "E"), scr._h_input._on_end_turn, 15)
	UiTheme.use_heading_font(scr._end_btn)
	scr._end_btn.custom_minimum_size = Vector2(122, 34)
	scr._end_btn.tooltip_text = "End your turn without chanting (you keep your Essence)."
	small.add_child(scr._end_btn)
	scr.add_child(cp)
	# stock
	var sp := PanelContainer.new()
	scr._bag_panel = sp
	sp.add_theme_stylebox_override("panel", UiTheme.panel_box(0.8, 12))
	sp.position = Vector2(540, 872)
	sp.custom_minimum_size = Vector2(1100, 110)
	var sv := VBoxContainer.new()
	sp.add_child(sv)
	sv.add_child(UiTheme.label("Your bag of Essence  (click or drag, or press F / W / A)" if UiTheme.show_hotkeys() else "Your bag of Essence  (click or drag)", 15, UiTheme.MUTED))
	# a plain Control, not a flow container: the icons are placed (and tweened) by hand in _refresh_stock, and a
	# container would keep re-flowing them in creation order (gaps, icons jumping or vanishing mid-glide)
	scr._stock_row = Control.new()
	scr._stock_row.mouse_filter = Control.MOUSE_FILTER_PASS
	scr._stock_row.custom_minimum_size = Vector2(FightScreen.BAG_W, FightScreen.BAG_PX)
	sv.add_child(scr._stock_row)
	scr.add_child(sp)


var _lift_turn := -1  # (the turn the lift was last allowed to shrink in)


func _place_enemies() -> void:
	if scr._stage != null and scr._enemy_row != null:
		scr._enemy_row.position.y = scr._stage.floor_center_y() - FightScreen.ENEMY_FEET_DY - FightScreen.ENEMY_LIFT - scr._extra_lift


## Puppet Stage: the Essence rows hang under the enemies' feet; when one needs two lines (or more) the whole row of enemies stands higher, so
## the lowest line ends just above the spell cards.
## The screen y of the feet of the lowest standing enemy (0 when none).
func _feet_y() -> float:
	var y := 0.0
	for e in scr._views:
		var v: EnemyView = scr._views[e]
		if is_instance_valid(v) and is_instance_valid(v.creature) and not e.is_dead() and not v.creature.has_rig():
			y = maxf(y, v.creature.global_position.y + v.creature.size.y)
	return y


var _lift_locked: Fight  # the fight whose enemy row has found its height: from then on it doesn't move


func _fit_enemy_lift() -> void:
	if scr._stage == null or scr._enemy_row == null or scr._spell_row == null or scr._spell_row.get_child_count() == 0:
		return
	if _lift_locked == scr.fight:
		return  # (their places are fixed for the fight: a Burn or a second line of Essence doesn't push them up)
	var bottom := 0.0
	for e in scr._views:
		var v: EnemyView = scr._views[e]
		if is_instance_valid(v) and not e.is_dead() and not v.creature.has_rig():  # (a Handyman hand's text stands where its rig puts it)
			bottom = maxf(bottom, v.below_feet_bottom())
	if bottom <= 0.0:
		return
	if Engine.get_process_frames() > _lights_from + 30 and scr.fight != null and not _dropping and scr._enemy_drop == 0.0:
		_lift_locked = scr.fight  # (this is its height now; this last fit still applies. The user 2026-12-01: once they have landed they never
		# glide up or down again, a hit changing the rows under their feet included; it looked like they shrank back from the blow)
	# (they never stand higher than the far edge of the floor, 20 px in: a puppet pushed up by its own rows of Essence would leave the floor)
	var top_room := 130.0
	var feet := _feet_y()
	if feet > 0.0:
		top_room = clampf(feet + scr._extra_lift - (scr._stage.floor_range().x + 20.0), 0.0, 130.0)
	var need := clampf(bottom + scr._extra_lift - (scr._spell_row.global_position.y - 6.0), 0.0, top_room)
	# Within one turn the lift only ever grows: clicking an orb changes the preview (a skull wraps an Essence row onto a second line and takes
	# it off again), and the whole row of enemies used to jump up and down with every click.
	var turn: int = scr.fight.turn if scr.fight != null else 0
	if turn == _lift_turn:
		need = maxf(need, scr._extra_lift)
	else:
		_lift_turn = turn
	need = minf(need, top_room)  # (the floor's far edge is a hard limit: a lift kept from earlier in the turn must obey it too)
	if absf(need - scr._extra_lift) > 0.5:
		scr._extra_lift = need
		if scr._enemy_row != null and scr._stage != null and not _dropping and scr._enemy_drop == 0.0:  # (glide there instead of jumping; while they are let down the drop follows the new place itself)
			var y := scr._stage.floor_center_y() - FightScreen.ENEMY_FEET_DY - FightScreen.ENEMY_LIFT - scr._extra_lift
			if scr._lift_tween != null and scr._lift_tween.is_valid():
				scr._lift_tween.kill()
			scr._lift_tween = scr.create_tween()
			scr._lift_tween.tween_property(scr._enemy_row, "position:y", y, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)




## New UI: the HUD of page 2 of the Chant UI PDF. Everything stands on the screen itself (in _top_layer, which sinks with the HUD between fights); `_player_panel` is
## only a marker the effects that land on you fly to.
func _rebuild_character_panel() -> void:
	var L = NewUiLayout
	var old := scr._player_panel
	scr._player_panel = Control.new()
	scr._player_panel.position = L.HP_BAR.position
	scr._player_panel.size = L.HP_BAR.size
	scr._player_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scr.add_child(scr._player_panel)
	if old != null:
		old.queue_free()
	scr._nu_back = L.Back.new()
	scr._nu_back.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # (big pictures drawn small stay smooth)
	scr._nu_back.size = Vector2(1920.0, 1080.0)  # (it draws on the whole screen: a Control of size 0 that is redrawn while its parent shakes drops out of the picture for a frame or two)
	scr.add_child(scr._nu_back)
	scr._hp_bar = L.Bar.new()
	scr._hp_bar.position = L.HP_BAR.position
	scr._hp_bar.size = L.HP_BAR.size
	scr._hp_bar.custom_minimum_size = L.HP_BAR.size
	scr._hp_bar.z_index = 1
	scr.add_child(scr._hp_bar)
	var hp_font := UiTheme.cut("boldoblique")
	if hp_font == null:
		hp_font = UiTheme.cut("bold")
	scr._hp_label = UiTheme.label("", L.HP_PX, Color.WHITE)
	if hp_font != null:
		scr._hp_label.add_theme_font_override("font", hp_font)
	scr._hp_label.size = Vector2(110.0, L.HP_BAR.size.y)
	scr._hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	scr._hp_label.z_index = 2
	scr.add_child(scr._hp_label)
	scr._shield_box = HBoxContainer.new()
	scr._shield_box.z_index = 2
	scr._shield_box.custom_minimum_size = Vector2(60.0, L.HP_BAR.size.y)
	scr._shield_box.alignment = BoxContainer.ALIGNMENT_END
	scr._shield_box.visible = false
	scr._shield_label = UiTheme.label("", L.HP_PX, Color.WHITE)
	if hp_font != null:
		scr._shield_label.add_theme_font_override("font", hp_font)
	scr._shield_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scr._shield_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	scr._shield_box.add_child(scr._shield_label)
	scr.add_child(scr._shield_box)
	_lasting_label = UiTheme.label("", 14, Color(0.698, 0.847, 0.953))  # (under the bar, at its right end: "Lasting 4")
	if hp_font != null:
		_lasting_label.add_theme_font_override("font", hp_font)
	_lasting_label.z_index = 2
	scr.add_child(_lasting_label)
	scr._bottle_row = HBoxContainer.new()
	scr._bottle_row.add_theme_constant_override("separation", 0)
	scr._bottle_row.z_index = 2
	scr.add_child(scr._bottle_row)
	scr._top_layer = Control.new()
	scr._top_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scr.add_child(scr._top_layer)
	scr.move_child(scr._top_layer, scr._stage.get_index() + 1)
	for n in [scr._nu_back, scr._hp_bar, scr._hp_label, scr._shield_box, _lasting_label, scr._bottle_row, scr._arts, scr._player_panel]:
		n.reparent(scr._top_layer, false)
	if L.carnival and not L.dec:  # (the carnival console: the arch's lamps and the strings of coloured bulbs, over the console and under the cards)
		scr._top_layer.add_child(CarnivalHud.Lights.new())
		scr._top_layer.move_child(scr._top_layer.get_child(-1), scr._nu_back.get_index() + 1)
		_carnival_next_label()
	if UiSkin.is_dec9_arc():  # (Dec 9 arc: 6 coloured twinkling bulbs on a thin black wire along the red arc, behind _spell_row + glass lids over the 5 artifact squares)
		scr._top_layer.add_child(DecHud.ArcLights.new())
		scr._top_layer.move_child(scr._top_layer.get_child(-1), scr._nu_back.get_index() + 1)
		scr._top_layer.add_child(DecHud.ArtifactGlassLids.new())
	if UiSkin.is_dec9() and not UiSkin.is_dec9_arc():  # (Dec 9: top-right painted MENU marquee plaque also opens the pause menu)
		var top_menu := Button.new()
		top_menu.flat = true
		top_menu.focus_mode = Control.FOCUS_NONE
		top_menu.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			top_menu.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		top_menu.position = DecHud.D9_TOP_MENU.position
		top_menu.size = DecHud.D9_TOP_MENU.size
		top_menu.custom_minimum_size = DecHud.D9_TOP_MENU.size
		top_menu.z_index = 4
		top_menu.pressed.connect(scr._h_input._open_pause_menu)
		top_menu.mouse_entered.connect(func() -> void: _nu_menu_state(1))
		top_menu.mouse_exited.connect(func() -> void: _nu_menu_state(0))
		top_menu.button_down.connect(func() -> void: _nu_menu_state(2))
		top_menu.button_up.connect(func() -> void: _nu_menu_state(1 if top_menu.is_hovered() else 0))
		scr._top_layer.add_child(top_menu)
	scr._info.reparent(scr._top_layer, false)  # (no hanging sign: the Act / Floor / Turn line is written on the second tab of the HUD, always shown)
	scr._info.position = L.ACT_TEXT.position
	scr._info.size = L.ACT_TEXT.size
	scr._info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if L.dec else HORIZONTAL_ALIGNMENT_LEFT
	scr._info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	scr._info.autowrap_mode = TextServer.AUTOWRAP_OFF
	var info_sz := 13 if UiSkin.is_dec9_arc() else (12 if UiSkin.is_dec9() else (13 if L.dec else (15 if L.carnival else 18)))
	scr._info.add_theme_font_size_override("font_size", info_sz)  # (the carnival console: beside the Menu, a narrow box)
	if scr._info.has_meta("hg_size"):
		scr._info.set_meta("hg_size", info_sz)
	scr._info.add_theme_color_override("font_color", Color(0.95, 0.94, 0.88) if UiSkin.is_dec9_arc() else Color.WHITE)
	if L.dec:
		scr._info.add_theme_constant_override("outline_size", 2 if UiSkin.is_dec9_arc() else 4)
		scr._info.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.05, 0.85) if UiSkin.is_dec9_arc() else Color(0.08, 0.04, 0.02, 0.95))
	var oblique := UiTheme.cut("bold") if UiSkin.is_dec9_arc() else UiTheme.cut("oblique")
	if oblique != null:
		scr._info.add_theme_font_override("font", oblique)
	scr._info.z_index = 4
	scr._info.visible = true
	scr._status_row = Control.new()  # (the debuff icons stand on the green circles of _nu_back, placed by _fit_debuff_board)
	scr._status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scr._status_row.position = L.DEBUFF_AT
	scr._status_row.size = Vector2(L.DEBUFF_COLS * L.DEBUFF_STEP, L.DEBUFF_PX)
	scr._status_row.z_index = 1
	scr._top_layer.add_child(scr._status_row)
	_fit_debuff_board(0)
	scr._pstatus = RichTextLabel.new()  # (not shown: statuses are icons)


## The artifact bar of the top frame (Puppet) or of the corner (the other themes).
func _make_arts() -> ArtifactBar:
	var bar := ArtifactBar.make(scr.fight.artifacts, scr.fight.artifact_plus)
	bar.position = Vector2(28, 52)
	bar.chip_px = NewUiLayout.ART_PX
	bar.row_width = 315.0 if UiSkin.is_dec9_arc() else (303.0 if UiSkin.is_dec9() else (NewUiLayout.ART_CELL.x * NewUiLayout.ART_COLS))
	bar.slot_step = NewUiLayout.ART_CELL.x
	bar.per_row = 0 if NewUiLayout.carnival else NewUiLayout.ART_COLS
	bar.row_gap = NewUiLayout.ART_CELL.y - NewUiLayout.ART_PX
	bar.z_index = 3
	return bar


## New UI: the Menu button is the word MENU on the first tab of the HUD: no plate of its own, the tab (drawn by NewUiLayout.Back) gets lighter under the mouse and darker when pressed.
func _style_nu_menu(b: Button) -> void:
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.text = "MENU"
	var bold := UiTheme.cut("bold")
	if bold != null:
		b.add_theme_font_override("font", bold)
	b.add_theme_font_size_override("font_size", 18)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color.WHITE)
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.z_index = 4
	if NewUiLayout.carnival:  # (the carnival console: the word stands on its own plate, MENU_BTN; the New UI keeps the 130 x 44 its word was placed with)
		b.custom_minimum_size = _menu_rest().size
		b.set_deferred("size", _menu_rest().size)
		if UiSkin.is_dec9_arc():
			# menu_btn.png already carries painted "MENU" artwork: strip button text and hg metadata so no text draws over it
			b.text = ""
			if b.has_meta("hg"):
				b.remove_meta("hg")
			if b.has_meta("hg_orig"):
				b.remove_meta("hg_orig")
			b.size = _menu_rest().size
			b.mouse_filter = Control.MOUSE_FILTER_STOP
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			b.add_theme_constant_override("outline_size", 0)
		elif NewUiLayout.dec:
			b.add_theme_font_size_override("font_size", 15)
			b.add_theme_constant_override("outline_size", 3)
			b.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.02, 0.95))
		if not UiSkin.is_dec9_arc() and b.has_meta("hg_orig"):  # (the font settings put back the colour the button had when it was made, the menu style's dark ink: white on this plate)
			var orig: Dictionary = b.get_meta("hg_orig")
			orig["color"] = Color(1.0, 0.93, 0.78)
	b.mouse_entered.connect(func() -> void: _nu_menu_state(1))
	b.mouse_exited.connect(func() -> void: _nu_menu_state(0))
	b.button_down.connect(func() -> void: _nu_menu_state(2))
	b.button_up.connect(func() -> void: _nu_menu_state(1 if b.is_hovered() else 0))


func _nu_menu_state(k: int) -> void:
	if scr._nu_back != null:
		scr._nu_back.menu_state = k
		scr._nu_back.queue_redraw()


## New UI: the artifacts and bottles stand in their slots, the HP numbers on the bar (red = HP, blue = Shield and Lasting after it).
func _fit_hud_frames() -> void:
	var L = NewUiLayout
	scr._arts.visible = true
	if UiSkin.is_dec9_arc():
		scr._arts.position = Vector2(DecHud.D9A_ART_SLOT_X0 + (DecHud.D9A_ART_SLOT_SIZE.x - L.ART_PX) / 2.0, DecHud.D9A_ART_SLOT_Y + (DecHud.D9A_ART_SLOT_SIZE.y - L.ART_PX) / 2.0)
	elif UiSkin.is_dec9():
		scr._arts.position = Vector2(DecHud.D9_ART_SLOT_X0 + (DecHud.D9_ART_SLOT_SIZE.x - L.ART_PX) / 2.0, DecHud.D9_ART_SLOT_Y + (DecHud.D9_ART_SLOT_SIZE.y - L.ART_PX) / 2.0)
	else:
		scr._arts.position = L.ART_AT + (L.ART_CELL - Vector2.ONE * L.ART_PX) / 2.0
	scr._bottle_row.visible = true
	scr._bottle_row.position = L.BOTTLE_AT + (L.BOTTLE_CELL - Vector2.ONE * L.BOTTLE_PX) / 2.0
	var bar := scr._hp_bar as NewUiLayout.Bar
	var parts := bar.parts()
	var fill: Rect2 = Rect2(L.HP_BAR.position + L.HP_FILL.position, L.HP_FILL.size)  # (the pill the liquid is in, on the screen)
	scr._hp_label.position = fill.position + Vector2(30.0, 0.0)  # (clear of the left clamp)
	scr._hp_label.size = Vector2(110.0, fill.size.y)
	scr._hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if L.carnival:  # (the carnival console: the HP number stands on the round medallion at the tube's left end, or inside the pill on Dec 9)
		if UiSkin.is_dec9():
			scr._hp_label.size = Vector2(96.0, fill.size.y)
			scr._hp_label.position = fill.position + Vector2(10.0, 0.0)
			scr._hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			scr._hp_label.add_theme_font_size_override("font_size", 15)
			scr._hp_label.add_theme_constant_override("outline_size", 5)
			scr._hp_label.add_theme_color_override("font_outline_color", Color(0.22, 0.03, 0.04, 0.98))
		else:
			var medal: Rect2 = Rect2(L.HP_BAR.position + L.HP_CAP.position, L.HP_CAP.size)
			scr._hp_label.size = Vector2(110.0, 24.0)
			scr._hp_label.position = medal.get_center() - scr._hp_label.size / 2.0 + (Vector2.ZERO if L.dec else Vector2(0.0, 4.0))
			scr._hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			scr._hp_label.add_theme_font_size_override("font_size", 15)
			scr._hp_label.add_theme_constant_override("outline_size", 5)
			scr._hp_label.add_theme_color_override("font_outline_color", Color(0.25, 0.02, 0.04))
	var end_x: float = fill.position.x + parts.x  # (the Shield lies over the end of the HP: its number stands at the end of the HP)
	scr._shield_box.custom_minimum_size = Vector2(60.0, fill.size.y)
	scr._shield_box.position = Vector2(maxf(end_x - 12.0 - 60.0, scr._hp_label.position.x + 80.0), fill.position.y)
	scr._shield_box.size = scr._shield_box.custom_minimum_size
	_lasting_label.size = Vector2(160.0, 20.0)
	_lasting_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lasting_label.position = Vector2(L.HP_BAR.end.x - _lasting_label.size.x, L.HP_BAR.position.y - 22.0)  # (above the tube, its right end level with the tube's)
	scr._player_panel.position = L.HP_BAR.position


## The debuff board holds exactly the icons you have: it grows right from its corner at the top left as they come, and is gone when there are none.
func _fit_debuff_board(n: int) -> void:
	scr._nu_back.debuffs = n
	scr._nu_back.queue_redraw()
	var rows := maxi(1, ceili(n / float(NewUiLayout.DEBUFF_COLS)))
	var k := 0
	for chip: Control in scr._status_row.get_children():
		if chip.is_queued_for_deletion():  # (the icons of the last refresh are still there until the end of the frame)
			continue
		chip.size = Vector2.ONE * NewUiLayout.DEBUFF_PX
		chip.position = NewUiLayout.debuff_slot(k, rows) - NewUiLayout.DEBUFF_AT
		k += 1


## Statuses as small icons: a coloured frame, the picture (or its emoji), the amount in the corner; hover for the words.
func _status_px() -> float:
	return NewUiLayout.DEBUFF_PX


func _refresh_statuses_compact() -> void:
	for c in scr._status_row.get_children():
		c.queue_free()
	var shown := 0
	for b in _status_badges():
		var id := String(b[2])
		var chip := TipPanel.new()
		chip.custom_minimum_size = Vector2(_status_px(), _status_px())
		chip.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(holder)
		var icon: Control = UiSkin.icon(_badge_art_name(b), _status_px())
		if icon != null:
			chip.hover_tex = icon.texture
			chip.hover_left = not UiSkin.is_dec9_arc()  # (its board appears to the left of the icon: the Chant strip stays in view; Dec 9 arc: to the right, clear of the slot machine)
		if id.begins_with("attune_"):
			icon = ElementIcon.make(id.substr(7), _status_px() - 4.0)
		if icon == null:  # (no picture: the emoji that leads its words)
			var em := UiTheme.label(String(b[0]).get_slice(" ", 0), maxi(14, roundi(_status_px() * 0.58)), Color.WHITE)
			em.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			em.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			em.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon = em
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var sock := UiSkin.tex("nu_debuff_socket") if id == "thorns" else null
		if sock != null:  # (Thorns: the little thorny branch is lost on its own: it sits in the green socket of the HUD, like a picture in its frame)
			var bg := TextureRect.new()
			bg.texture = sock
			bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			bg.stretch_mode = TextureRect.STRETCH_SCALE
			bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(bg)
			var inset := _status_px() * 0.13
			icon.custom_minimum_size = Vector2.ZERO  # (else its own minimum size pushes it out of the inset)
			icon.offset_left = inset
			icon.offset_right = -inset
			icon.offset_top = inset
			icon.offset_bottom = -inset
		holder.add_child(icon)
		var digits := ""
		for ch in String(b[0]):
			if ch >= "0" and ch <= "9":
				digits += ch
			elif digits != "":
				break
		if digits != "":
			var px := _status_px()
			var small := px < 36.0
			var n := UiTheme.label(digits, 14 if small else 20, Color.WHITE)
			n.add_theme_constant_override("outline_size", 4 if small else 6)
			n.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
			n.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if small:
				n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				n.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
				n.position = Vector2(0.0, 2.0)
				n.size = Vector2(px + 3.0, px + 2.0)
			else:
				n.position = Vector2(px - 8.0 - 12.0 * digits.length(), px - 30.0)
			holder.add_child(n)
		var tip: String = Keywords.K.get(id, [0, 0, ""])[2]
		chip.tooltip_text = b[3] if b.size() > 3 else (Keywords.tooltip(b[0], tip) if tip != "" else String(b[0]))
		var sid: String = {"evasion": "dodge"}.get(id, id)
		if scr.fight is MarbleBridge and StatusInfo.has(sid) and b.size() <= 3:  # (the new fight's rules, in its words)
			chip.tooltip_text = StatusInfo.tip(sid, int(digits) if digits != "" else 0)
		if chip.hover_tex != null:  # (the board shows the picture big: the little emoji in front of the title goes)
			var lead := String(b[0]).get_slice(" ", 0)
			var at := chip.tooltip_text.find(lead + " ")
			if lead != "" and at >= 0 and lead.unicode_at(0) > 255:
				chip.tooltip_text = chip.tooltip_text.erase(at, lead.length() + 1)
		if b.size() > 4:
			chip.set_meta("power_id", b[4])
		chip.mouse_filter = Control.MOUSE_FILTER_STOP
		scr._status_row.add_child(chip)
		shown += 1
	_fit_debuff_board(shown)


## Where the enemies' feet are, for the spotlights. A light stays where its enemy stood once the stage was laid out: an enemy
## that moves, lunges or leans steps out of it, the light doesn't follow.
var _light_home := {}  # EnemyState -> the spot its light shines on


var _lights_from := 0  # the frame the enemy row was last rebuilt (its lights are measured a few frames later)


func _enemy_feet() -> Array:
	var out: Array = []
	var settled := Engine.get_process_frames() > _lights_from + 10
	for e in scr._views:
		var v: EnemyView = scr._views[e]
		if _light_home.has(e) and not e.is_dead():
			out.append(_light_home[e])
			continue
		if is_instance_valid(v) and is_instance_valid(v.creature) and not e.is_dead() and not v.creature.has_rig():  # (a hand hangs on his shoulder: no light at its feet)
			var at := v.creature.global_position + Vector2(v.creature.size.x / 2.0, v.creature.size.y + v.creature.ground_drop)
			if settled:
				_light_home[e] = at
			out.append(at)  # (a flyer: its light on the floor below it)
	if scr._hm_stage != null and is_instance_valid(scr._hm_stage):
		var body_feet = scr._hm_stage.body_feet()  # (his body, while it is only a picture)
		if body_feet != null:
			out.append(body_feet)
	return out


## Puppet Stage: the spell cards sit just above the line of text over the Chant strip.
func _place_spell_row() -> void:
	if not _puppet_strips() or scr._spell_row == null or scr._chant_panel == null or scr._spell_row.get_child_count() == 0:
		return
	var h := 0.0
	for c in scr._spell_row.get_children():
		h = maxf(h, maxf(c.custom_minimum_size.y, c.get_combined_minimum_size().y))  # (a wordy card is taller than its nominal height: it must not reach down over the chant)
	var card_h := SpellCard.PH if NewUiLayout.carnival else SpellCard.H
	scr._spell_row.position.y = NewUiLayout.SPELL_BOTTOM - (card_h * float(scr._cards[0].base_scale) if not scr._cards.is_empty() else h) + scr._hud_shift  # (the cards' bottom edge is where the page has it; while the HUD is sunk below the screen the row sinks with it, and _set_hud_shift brings it up with the rest)


## Puppet Stage: the Bag's balls swap into their types (fire, water, wind) once a launch is over: first the new balls stack after the old
## ones, a moment later everybody slides to the right place, with a small lift and one wooden "swap".
func _resort_bag() -> void:
	if not _puppet_strips() or scr._resort_wait or (scr._keep_bag_order and not UiSkin.is_dec9_arc()):
		return
	scr._resort_wait = true
	await FightWait.seconds(scr, 0.35 if UiSkin.is_dec9_arc() else 0.45)
	scr._resort_wait = false
	if scr.fight == null or not scr.is_inside_tree() or scr._launching > 0 or scr._tube_prep:
		return  # (another launch has begun: it calls this again when it is over)
	scr._keep_bag_order = false
	scr._resort = true
	_refresh_stock()
	scr._resort = false


## Puppet Stage: the strips and the lottery-ball machine of "Chant UI for puppet.pdf" (cut by tools/export_puppet_chant.py, laid out by
## PuppetLayout). It shares everything else of the Cirus strips (the Essence roll along the Bag, the tube logic), so _circus_strips() is
## true for it too; only the building and the tube / machine functions look at _puppet_strips().


func _puppet_strips() -> bool:
	if not UiSkin.is_puppet() or UiSkin.tex("chant_frame") == null or UiSkin.tex("bag_frame") == null:
		return false
	return SlotMachine.available()


func _circus_strips() -> bool:
	return _puppet_strips()


func _build_strips_puppet() -> void:
	var cp := PanelContainer.new()
	cp.add_theme_stylebox_override("panel", StyleBoxEmpty.new())  # (the dark block of the page is the Chant strip)
	if NewUiLayout.dec:
		cp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cp.z_index = 2  # (Dec HUD: CLEAR/PASS sits beside the Bag tray; keep it clickable above _bag_panel)
	scr._chant_panel = cp
	cp.position = scr._h_machine._bag_at() + scr._h_machine._chant_at()
	cp.custom_minimum_size = PuppetLayout.FRAME_CHANT
	var cin := Control.new()
	cin.custom_minimum_size = PuppetLayout.FRAME_CHANT
	cin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cp.add_child(cin)
	# what the chant row says ("3 Essence", Toll, Hypnotized...): just above the strip
	scr._chant_note = UiTheme.label("", 15, Color.WHITE)
	scr._chant_note.position = Vector2(PuppetLayout.RING_X0, -26)
	scr._chant_note.z_index = 5  # (over the spell cards that now stand right on the strip)
	scr._chant_note.add_theme_constant_override("outline_size", 5)
	scr._chant_note.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.03))
	scr._chant_note.mouse_filter = Control.MOUSE_FILTER_STOP
	cin.add_child(scr._chant_note)
	scr._chant_row = Control.new() if UiSkin.is_dec9_arc() else HBoxContainer.new()
	if scr._chant_row is HBoxContainer:
		scr._chant_row.add_theme_constant_override("separation", 6)
	else:
		scr._chant_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring_px := NewUiLayout.RING_PX
	scr._chant_row.position = Vector2(PuppetLayout.RING_X0 + 26.0 - ring_px / 2.0, PuppetLayout.RING_CY - ring_px / 2.0)
	cin.add_child(scr._chant_row)
	scr._cast_btn = UiTheme.button("Chant", scr._h_input._on_primary, 15)
	UiTheme.use_heading_font(scr._cast_btn)
	scr._h_machine._place(scr._cast_btn, NewUiLayout.BTN_CHANT)
	UiTheme.style_puppet_button(scr._cast_btn, "chant", 18)
	scr._cast_btn.tooltip_text = "Chant (Enter) / Release (E)"
	cin.add_child(scr._cast_btn)
	# Clear (Undo takes its place after the chant) and Pass each sit in a fixed slot
	var clear_slot := Control.new()
	scr._h_machine._place(clear_slot, NewUiLayout.BTN_CLEAR)
	cin.add_child(clear_slot)
	scr._clear_btn = UiTheme.button("Clear", scr._h_input._clear_chant, 13)
	UiTheme.use_heading_font(scr._clear_btn)
	UiTheme.style_puppet_button(scr._clear_btn, "clear", 14)
	scr._clear_btn.tooltip_text = "Clear the chant (Backspace)."
	scr._clear_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clear_slot.add_child(scr._clear_btn)
	var pass_slot := Control.new()
	scr._h_machine._place(pass_slot, NewUiLayout.BTN_PASS)
	cin.add_child(pass_slot)
	var pass_cb: Callable = scr._h_input._on_end_turn
	if NewUiLayout.carnival:  # (one button: Clear while the chant row holds any Essence, Pass when it is empty)
		pass_cb = _clear_or_pass
	scr._end_btn = UiTheme.button("Pass", pass_cb, 13)
	UiTheme.use_heading_font(scr._end_btn)
	UiTheme.style_puppet_button(scr._end_btn, "pass", 14)
	scr._end_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scr._end_btn.tooltip_text = "End your turn without chanting (you keep your Essence). (E)"
	pass_slot.add_child(scr._end_btn)
	scr.add_child(cp)
	# the Bag strip, then the slot machine (Slot_machine.pdf, SlotMachine) on its right. Layers: the strip, the glass tube and the port's hole, every Essence
	# (in the strip, in the tube, hidden behind the funnels and the cabinet), then the funnels, the cabinet with its reels, lamps and lever, the tube's clamps
	# and the port's ring on top of them.
	var sp := PanelContainer.new()
	scr._bag_panel = sp
	sp.add_theme_stylebox_override("panel", StyleBoxEmpty.new())  # (the Bag tray is drawn in NewUiLayout.Back)
	if NewUiLayout.dec:
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sp.position = scr._h_machine._bag_at()
	sp.custom_minimum_size = PuppetLayout.FRAME_BAG
	var inner := Control.new()
	inner.custom_minimum_size = PuppetLayout.FRAME_BAG
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sp.add_child(inner)
	scr._machine = SlotMachine.new()
	# (the machine, bigger, at the right end of the Bag strip, with a straight tube: see NewUiLayout)
	scr._machine.xs = NewUiLayout.MACHINE_SCALE
	scr._machine.xp = NewUiLayout.MACHINE_POS
	scr._machine.straight = true
	scr._machine.spawn_c = Vector2(NewUiLayout.MOUTH_X, NewUiLayout.TUBE_ROW_Y)
	scr._machine.lever_shift = NewUiLayout.LEVER_SHIFT
	scr._machine.build()
	scr._machine.behind.show_behind_parent = true  # (the tube comes out from under the Bag strip)
	sp.add_child(scr._machine.behind)
	sp.move_child(scr._machine.behind, 0)
	inner.add_child(scr._machine.back)
	scr._stock_row = Control.new()
	scr._stock_row.mouse_filter = Control.MOUSE_FILTER_PASS
	scr._stock_row.custom_minimum_size = Vector2(560.0 if NewUiLayout.dec else 1100.0, PuppetLayout.FRAME_BAG.y)
	scr._stock_row.size = scr._stock_row.custom_minimum_size
	inner.add_child(scr._stock_row)
	inner.add_child(scr._machine.over)  # (the tube's clamp, over the Essence)
	inner.add_child(scr._machine.front)
	scr.add_child(sp)


func _fit_bottom() -> void:
	if _puppet_strips():  # (the Puppet HUD is placed exactly as the PDF has it: nothing slides)
		_place_spell_row()

		return
	# (the panels are first laid out at their design spots and slid down once their real heights are known: keep them
	# invisible until then, or the first frame shows them too high)
	var movers := [scr._spell_row, scr._chant_panel, scr._bag_panel, scr._player_panel, scr._log]
	for n in movers:
		if n != null:
			n.modulate.a = 0.0
	await FightWait.frame(scr)
	if not is_instance_valid(scr._bag_panel):
		return
	var dy := (scr.size.y if scr.size.y > 0.0 else 1080.0) - FightScreen.BOTTOM_MARGIN - (scr._bag_panel.position.y + scr._bag_panel.size.y)
	var puppet := _puppet_strips()
	if puppet:  # (the Puppet strips are low: the Keeper's panel is the tallest part of the block, it sets the limit)
		dy = minf(dy, (scr.size.y if scr.size.y > 0.0 else 1080.0) - FightScreen.BOTTOM_MARGIN - (scr._player_panel.position.y + scr._player_panel.size.y))
	for n in movers:
		if n != null:
			if not (puppet and n == scr._spell_row):
				n.position.y += dy
			n.modulate.a = 1.0
	if scr._stage != null and puppet:
		_place_spell_row()
  # the stage's front face reaches down to the top of the Chant strip
	scr._log.size.y = maxf(60.0, 1016.0 - scr._log.position.y)  # stop above the Menu button


func _build_spells() -> void:
	for c in scr._spell_row.get_children():  # (taken out at once: while the old holders still stand beside the new ones the row's minimum width doubles, the row grows and stays
		scr._spell_row.remove_child(c)  # wider, and its centred cards slide to the right: that was the bug after the second fight)
		c.queue_free()
	scr._spell_row.size.x = 1920.0
	scr._spell_row.position.x = 0.0
	scr._spell_row.alignment = BoxContainer.ALIGNMENT_CENTER
	scr._cards.clear()
	var n := scr.fight.shown_spells().size()
	var gap := FightScreen.SPELL_GAP
	var row_w := FightScreen.ROW_WIDTH
	if _puppet_strips():  # (Puppet: the row is centred, and its right end stops at the Chant strip's: the cards must not cover the lottery machine)
		row_w = minf(row_w, 2.0 * (scr._h_machine._bag_at().x + PuppetLayout.FRAME_CHANT.x - 960.0))
	# (the row is centred where the page has it, as wide as the screen allows around that point)
	row_w = 2.0 * minf(NewUiLayout.SPELL_CENTER_X - FightScreen.SPELL_MARGIN, 1920.0 - FightScreen.SPELL_MARGIN - NewUiLayout.SPELL_CENTER_X)
	scr._spell_row.position.x = NewUiLayout.SPELL_CENTER_X - 960.0
	# one size for every card, whatever their number: as big as SPELL_ROW_FITS cards side by side with a small gap between
	# them (fewer cards keep that size and gap, centred; only more than that shrink to fit)
	var fit := minf(1.0, (row_w - gap * (FightScreen.SPELL_ROW_FITS - 1)) / (FightScreen.SPELL_ROW_FITS * SpellCard.W))
	fit = minf(fit, (row_w - gap * maxf(0, n - 1)) / maxf(1.0, n * SpellCard.W))
	fit = minf(fit, 174.0 / SpellCard.H)  # (3:4 portrait Studio cards: stay clear of stage floor & enemy feet on New UI; hover magnifies to 1.55x)
	fit = floorf(SpellCard.W * fit) / SpellCard.W  # (a whole number of pixels wide: every gap comes out exactly the same)
	scr._spell_row.add_theme_constant_override("separation", roundi(gap))
	if NewUiLayout.carnival:
		_build_fan()
		return
	for s in scr.fight.shown_spells():
		var card := SpellCard.make(s)
		card.clicked.connect(scr._h_input._on_card_clicked)
		# each card sits in a holder of its shrunk size, so the row lays out correctly
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(SpellCard.W, SpellCard.H) * fit
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.size = Vector2(SpellCard.W, SpellCard.H)
		card.base_scale = fit
		card.scale = Vector2(fit, fit)
		holder.add_child(card)
		scr._spell_row.add_child(holder)
		scr._cards.append(card)
	_place_spell_row()



## The carnival console: portrait cards side by side in one flat row on the left half of the console (the user's sketch, 2026-12-01), at their full size
## when they fit. The hand has FAN_SLOTS places: the empty ones show as faint outlines.
const FAN_SLOTS := 5
const FAN_GAP := 8.0


func _build_fan() -> void:
	var spells := scr.fight.shown_spells()
	if UiSkin.is_dec9_arc():
		_build_dec9_arc_fan(spells)
		return
	var n := maxi(spells.size(), FAN_SLOTS)
	var fit := 1.0
	var sep := roundi(FAN_GAP)
	if UiSkin.is_dec9() and n <= FAN_SLOTS:
		var w_d9 := floorf(SpellCard.PW * minf(198.0 / SpellCard.PW, 320.0 / SpellCard.PH))
		fit = w_d9 / SpellCard.PW
		sep = roundi(DecHud.D9_CARD_SLOT_STEP - w_d9)
		NewUiLayout.SPELL_BOTTOM = DecHud.D9_CARD_SLOT_Y + (DecHud.D9_CARD_SLOT_SIZE.y + SpellCard.PH * fit) / 2.0
	elif NewUiLayout.dec and n <= FAN_SLOTS:
		var w_dec := floorf(SpellCard.PW * minf(162.71 / SpellCard.PW, 220.95 / SpellCard.PH))
		fit = w_dec / SpellCard.PW
		sep = roundi(182.50 - w_dec)
		NewUiLayout.SPELL_BOTTOM = 827.92 + (220.95 + SpellCard.PH * fit) / 2.0
	else:
		var room := (1240.0 if UiSkin.is_dec9() else (900.0 if NewUiLayout.dec else CarnivalHud.P_CARDS.size.x - 24.0)) - FAN_GAP * (n - 1)
		var w := floorf(SpellCard.PW * minf(1.32 if UiSkin.is_dec9() else 1.0, room / (n * SpellCard.PW)))
		fit = w / SpellCard.PW
		if UiSkin.is_dec9():
			NewUiLayout.SPELL_BOTTOM = DecHud.D9_CARD_SLOT_Y + (DecHud.D9_CARD_SLOT_SIZE.y + SpellCard.PH * fit) / 2.0
		elif NewUiLayout.dec:
			NewUiLayout.SPELL_BOTTOM = 1052.0
	scr._spell_row.add_theme_constant_override("separation", sep)
	for i in n:
		var holder := Control.new()  # (in the row: the row's container resets its children's rotation, so the turned one is the arm inside it)
		holder.custom_minimum_size = Vector2(SpellCard.PW, SpellCard.PH) * fit
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var arm := Control.new()
		arm.size = holder.custom_minimum_size
		arm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(arm)
		scr._spell_row.add_child(holder)
		if i >= spells.size():  # an empty place of the hand
			if NewUiLayout.dec:
				continue  # (Dec HUD: the 5 painted card slot frames are drawn on Back)
			var slot_tex := UiSkin.tex("card_slot_portrait")
			if slot_tex != null:
				var slot_img := TextureRect.new()
				slot_img.texture = slot_tex
				slot_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				slot_img.stretch_mode = TextureRect.STRETCH_SCALE
				slot_img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				slot_img.modulate = Color(1, 1, 1, 0.72)
				slot_img.size = arm.size
				slot_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
				arm.add_child(slot_img)
			else:
				var slot := Panel.new()
				var st := StyleBoxFlat.new()
				st.bg_color = Color(0, 0, 0, 0.18)
				st.border_color = Color(CarnivalHud.BRASS, 0.3)
				st.set_border_width_all(2)
				st.set_corner_radius_all(7)
				slot.add_theme_stylebox_override("panel", st)
				slot.size = arm.size
				slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
				arm.add_child(slot)
			continue
		var card := SpellCard.make(spells[i])
		card.portrait = true
		card.clicked.connect(scr._h_input._on_card_clicked)
		var pop := Control.new()  # (the card's own holder: FightAnim._cast_pop scales it about its middle)
		pop.size = holder.custom_minimum_size
		pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.size = Vector2(SpellCard.PW, SpellCard.PH)
		card.base_scale = fit
		card.scale = Vector2(fit, fit)
		pop.add_child(card)
		arm.add_child(pop)
		scr._cards.append(card)
	_place_spell_row()



## Theme "Dec 9 arc": cards fan out precisely along the curve of the red wooden arc backdrop (matching both Y profile and tangent angle).
func _build_dec9_arc_fan(spells: Array) -> void:
	var n := spells.size()
	if n <= 0:
		return
	var target_w := 190.0
	if n > 5:
		target_w = maxf(148.0, floorf((1060.0 - 8.0 * float(n - 1)) / float(n)))
	var fit := floorf(target_w) / SpellCard.PW
	var card_w := SpellCard.PW * fit
	var card_h := SpellCard.PH * fit
	# Horizontal span stays comfortably inside the red wooden arch (xn in ~0.16..0.84)
	var desired_step := minf(card_w + 16.0, 880.0 / maxf(1.0, float(n - 1))) if n > 1 else card_w
	var sep := roundi(desired_step - card_w)
	var actual_step := card_w + float(sep)
	scr._spell_row.add_theme_constant_override("separation", sep)
	# Center card top sits ~46px below the apex of red board.png (y = 696.9), keeping all 5 card titles legible while hugging the arc
	var arc_r := DecHud.D9A_ARC_BG
	var center_top_y := arc_r.position.y + 46.0
	NewUiLayout.SPELL_BOTTOM = center_top_y + card_h
	var cx := arc_r.position.x + arc_r.size.x * 0.5
	var mid := float(n - 1) * 0.5
	for i in n:
		var card_cx := cx + (float(i) - mid) * actual_step
		var xn := clampf((card_cx - arc_r.position.x) / arc_r.size.x, 0.06, 0.94)
		var rim_p := DecHud.ArcLights._arc_rim_point(xn, 0.0)
		var dy := (rim_p.y - arc_r.position.y) * 0.90
		# Compute exact tangent slope of the red board's arc at this card's x position
		var p_l := DecHud.ArcLights._arc_rim_point(clampf(xn - 0.015, 0.02, 0.98), 0.0)
		var p_r := DecHud.ArcLights._arc_rim_point(clampf(xn + 0.015, 0.02, 0.98), 0.0)
		var arc_rot := atan2(p_r.y - p_l.y, p_r.x - p_l.x) * 0.88
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(card_w, card_h)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.z_index = i
		var arm := DecHud.ArcFloat.new()
		arm.size = holder.custom_minimum_size
		arm.pivot_offset = Vector2(card_w * 0.5, card_h * 0.5)
		arm.base_pos = Vector2(0.0, dy)
		arm.base_rot = arc_rot
		arm.position = arm.base_pos
		arm.rotation = arm.base_rot
		arm.phase = float(i) * 1.18
		arm.speed = 1.55 + float(i % 3) * 0.19
		holder.add_child(arm)
		scr._spell_row.add_child(holder)
		var card := SpellCard.make(spells[i])
		card.portrait = true
		card.clicked.connect(scr._h_input._on_card_clicked)
		var pop := Control.new()
		pop.size = holder.custom_minimum_size
		pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.size = Vector2(SpellCard.PW, SpellCard.PH)
		card.base_scale = fit
		card.scale = Vector2(fit, fit)
		pop.add_child(card)
		arm.card = card
		arm.add_child(pop)
		scr._cards.append(card)
	_place_spell_row()

## The carnival console: "NEXT DRAW" written on the slot machine's coin tray, under the reels that show the Essence you get next turn.
func _carnival_next_label() -> void:
	var body := CarnivalHud.machine_body()
	var k := body.size.x / 170.0
	var lab := UiTheme.label("NEXT DRAW", roundi(11.0 * k), Color(1.0, 0.86, 0.5))
	var bold := UiTheme.cut("bold")
	if bold != null:
		lab.add_theme_font_override("font", bold)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lab.position = body.position + Vector2(20.0, 100.0) * k
	lab.size = Vector2(130.0, 18.0) * k
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lab.z_index = 30
	scr._top_layer.add_child(lab)


func _hand_going_down(e: EnemyState) -> bool:
	return e.has_passive("hand") and scr.fight != null and not scr.fight.hm.is_empty() and int(scr.fight.hm.phase) < 2 and scr.fight.enemies.has(e)


## A defeated enemy whose death has not been shown yet: the new fight (MarbleBridge) sends its "enemy_dies" moment after the blow,
## and the puppet stands until then, so that the killing blow can swing it and break it (FightAnim, the user 2026-12-01).
func _awaits_ko(e: EnemyState) -> bool:
	return scr.fight is MarbleBridge and e.is_dead() and not e.has_meta("ko_done") and not scr.fight.over


func _sync_views() -> void:
	var live := scr.fight.enemies.filter(func(e): return not e.is_dead() or _awaits_ko(e) or e.knocked or _hand_going_down(e) or e.has_passive("armadillo") or e.has_meta("yielded") or (e.has_passive("veil_falls") and e.phase == 1))  # (the Armadillo doesn't break: his ending plays; the Veiled Eyes do not break either: the veil falls and the same puppet unfolds)  # (a knocked-out hand stays in view)
	var hm := not scr.fight.hm.is_empty() and HandymanStage.available()  # (the Handyman fight with its art: hands on the body's shoulders)
	var same := live.size() == scr._views.size() and live.all(func(e): return scr._views.has(e))
	if same:
		return  # (the places are kept: see _row_order)
	for e in scr._views:  # (Puppet Stage: a puppet that was defeated breaks into pieces)
		var old: EnemyView = scr._views[e]
		if e.is_dead() and not _awaits_ko(e) and not e.knocked and not _hand_going_down(e) and is_instance_valid(old) and is_instance_valid(old.creature) and not old.creature.has_meta("shattered"):
			if old.creature.has_rig():
				scr._h_anim._shatter_arm(old.creature)
			else:
				PuppetShatter.spawn(scr, old.creature)
	var had := scr._views.keys()
	var drops := {}  # hand -> how far down on the floor its arm was (the view is rebuilt, the fall goes on from there)
	for e in scr._views:
		var ov: EnemyView = scr._views[e]
		if is_instance_valid(ov) and is_instance_valid(ov.creature) and ov.creature.has_rig():
			drops[e] = ov.creature._drop_t
	if hm:
		if scr._hm_stage == null or not is_instance_valid(scr._hm_stage):
			for c in scr._enemy_row.get_children():
				scr._enemy_row.remove_child(c)
				c.queue_free()
			scr._hm_stage = HandymanStage.new()
			scr._hm_stage.setup()
			scr._enemy_row.add_child(scr._hm_stage)
		for c in scr._hm_stage.get_children():
			if c is EnemyView:
				scr._hm_stage.remove_child(c)
				c.queue_free()
		scr._hm_stage._ghosts.clear()
	else:
		for c in scr._enemy_row.get_children():
			scr._enemy_row.remove_child(c)
			c.queue_free()
	var widths := {}  # (the width each one took: a dead one's slot stays this wide)
	for e in scr._views:
		if is_instance_valid(scr._views[e]):
			widths[e] = maxf((scr._views[e] as Control).custom_minimum_size.x, (scr._views[e] as Control).size.x)  # (as wide as it really stood)
	scr._slot_w.merge(widths, true)
	if _row_fight != scr.fight:
		_row_fight = scr.fight
		_row_order.clear()
		scr._slot_w.clear()
	for i in live.size():  # (a newcomer stands next to the one before it in the fight: a split, a summon)
		if not (live[i] in _row_order):
			var at := _row_order.find(live[i - 1]) + 1 if i > 0 else 0
			_row_order.insert(at, live[i])
	scr._views.clear()
	_light_home.clear()  # (a new row: the lights are measured again once it has settled)
	_lights_from = Engine.get_process_frames()
	var body_out := false
	# the Bramble Matron's fight (new rules): she and her two hedges stand together on a stage of their own (BrambleStage)
	var bram: BrambleStage = BrambleStage.new() if not hm and BrambleStage.wanted(scr.fight.enemies) else null
	var bram_ids := ["bramble_matron", "briar_hedge"]
	var matron_at := scr.fight.enemies.find(scr.fight.enemies.filter(func(x): return x.id == "bramble_matron")[0]) if bram != null else -1
	if bram != null:
		scr._enemy_row.add_child(bram)
	scr.bramble_stage = bram
	if not hm:
		for e in _row_order:
			if bram != null and e.id in bram_ids:
				continue
			if not (e in live):
				var gap_slot := Control.new()  # (an enemy that is gone: its place stays empty, nobody moves over)
				gap_slot.custom_minimum_size = Vector2(float(scr._slot_w.get(e, 300.0)), 1.0)
				gap_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
				gap_slot.set_meta("slot", true)
				gap_slot.set_meta("for", e)
				scr._enemy_row.add_child(gap_slot)
	for e in live:
		var v := EnemyView.new()
		v.setup(e, scr.fight)
		v.clicked.connect(scr._h_input._on_enemy_clicked)
		v.hp_clicked.connect(scr._h_input._on_hp_clicked)
		if bram != null and e.id in bram_ids:
			bram.add_view(v, "matron" if e.id == "bramble_matron" else ("left" if scr.fight.enemies.find(e) < matron_at else "right"))
		elif not hm:
			scr._enemy_row.add_child(v)
			if bram == null:
				scr._enemy_row.move_child(v, _row_order.find(e))
		elif e.id == "handyman":
			scr._hm_stage.add_body(v)
			body_out = true
		elif HandymanRig.ARMS.has(e.id):
			scr._hm_stage.add_hand(e, v, not (e in had), float(drops.get(e, -1.0)))
			v.creature.drop_hold = scr._rally_hold
		else:  # (Test mode can put any enemy beside the Handyman: only his own hands hang on his shoulders, the others stand in the row)
			scr._enemy_row.add_child(v)
		scr._views[e] = v
		if e == scr._spider_away:
			scr._h_anim._hold_spider_up(v)
	if hm:
		scr._hm_stage.set_real(body_out or scr.fight.enemies.any(func(e): return e.id == "handyman" and e.is_dead()))  # (he is down for good: his plain picture must not stand there again after he has shattered)
		scr._hm_stage.sync_ghosts(live.map(func(e): return e.id), int(scr.fight.hm.phase), scr.fight)
	else:
		if bram != null:  # (the row in its order, the stage where she stands)
			var k := 0
			var placed_stage := false
			for e in _row_order:
				var node: Node = null
				if e.id in bram_ids:
					if placed_stage:
						continue
					placed_stage = true
					node = bram
				elif scr._views.has(e):
					node = scr._views[e]
				else:
					for c in scr._enemy_row.get_children():
						if c.has_meta("slot") and c.get_meta("for", null) == e:
							node = c
				if node != null and node.get_parent() == scr._enemy_row:
					scr._enemy_row.move_child(node, mini(k, scr._enemy_row.get_child_count() - 1))
					k += 1
		_space_enemy_row()


var _gap_fight: Fight  # the fight whose gap between enemies is set: it stays for the fight (a death must not move anyone)


func _space_enemy_row() -> void:
	if _gap_fight == scr.fight and scr.fight != null:
		return
	var views := scr._enemy_row.get_children().filter(func(c): return c is EnemyView)
	var places := scr._enemy_row.get_children().filter(func(c): return c is EnemyView or c.has_meta("slot"))
	if places.size() < 2:
		return
	var total := 0.0
	for v in places:
		total += (v as Control).custom_minimum_size.x
	var gap := clampf((1840.0 - total) / float(places.size() - 1), 20.0, FightScreen.ENEMY_GAP_MAX)
	if views.all(func(v): return v.enemy.has_passive("avenger") or v.enemy.has_passive("retainer")):
		gap = FightScreen.SAMURAI_GAP  # (the Samurai and his Retainer stand side by side, their puppets may overlap a little)
	if views.size() == 2 and views[0].enemy.has_passive("big_shield") and views[1].enemy.has_passive("behind_shield"):
		gap = FightScreen.DUO_GAP  # (the Undying Duo: the Necromancer stands right behind his Shield Bearer, a little to the right)
	scr._enemy_row.add_theme_constant_override("separation", int(gap))
	_gap_fight = scr.fight


func _chant_string() -> String:
	var s := ""
	for i in scr.chant_idx:
		s += FightScreen._known_el(scr.fight.player.stock[i])
	return s


func _refresh_all() -> void:
	var p := scr.fight.player
	_set_info(("Act %d · Floor %d" % [scr.run.act, scr.run.floor_no()]) if scr.map_mode else ("Act %d · Floor %d
Turn %d" % [scr.run.act, scr.run.floor_no(), scr.fight.turn]))  # (two lines on the sign)
	scr._hp_bar.set_values(p.hp, p.max_hp, p.shield + p.lasting)
	if scr._machine != null:
		scr._machine.set_blind(p.blind_turns > 0)  # Blind: what comes out of the slot machine shows only "?"
	if scr._danger:
		scr._danger.target = DangerVignette.strength(p.hp, p.max_hp)
	scr._hp_label.text = "%d/%d" % [maxf(0, p.hp), p.max_hp]
	# Shield and Lasting together are the blue part of the bar, their number at its end; "Lasting N" stands above the bar
	var total: float = p.shield + p.lasting
	scr._shield_label.text = "%d" % total
	scr._shield_box.visible = total > 0.0
	_lasting_label.text = "Lasting %d" % p.lasting
	_lasting_label.visible = p.lasting > 0.0
	_refresh_statuses()
	_refresh_bottles()
	_fit_hud_frames()
	scr._arts.update_charges(p)
	if not _circus_strips():
		for c in scr._next_row.get_children():
			c.queue_free()
		for d in p.next_draw:
			var ic := ElementIcon.make(d.el, 44)
			ic.temp = d.temp
			scr._next_row.add_child(ic)
	_refresh_chant()
	_refresh_stock()
	scr._h_machine._sync_tube()  # (after the stock: at a new turn the stock takes the waiting balls out first)
	var chant := _chant_string()
	var pv := {}
	if scr.phase == "build" and chant != "":
		pv = scr.fight.preview(chant)
	elif scr.phase == "spells" and scr._step_pos < 0 and not scr._released:
		pv = scr.fight.preview(scr.fight.chant_string(), false)
	if scr.phase == "build" and not pv.has("invoke"):
		# nothing chanted yet: the Invoker still shows which of his spells he'd cast (the closest)
		var inv := {}
		for e in scr.fight.alive():
			if e.def.get("invokes", false):
				inv[e] = scr.fight.invoke_picks(e, "")
		pv["invoke"] = inv
	for e in scr._views:
		var v: EnemyView = scr._views[e]
		var idx := scr.fight.enemies.find(e)
		v.targetable = scr.aiming and idx in scr.aim_cands
		v.targeted = scr.aiming and scr.aim_cands.size() > 0 and idx == scr.aim_cands[scr.aim_i]
		v.refresh(pv)
	for card in scr._cards:
		var s: Dictionary = card.spell
		var dl := scr.fight.durability_left(s)
		card.durability_left = maxi(0, dl) if dl >= 0 or Fight.base_durability(s) > 0 else -1  # (the card shows what's left)
		card.durability_max = scr.fight.durability_max(s)  # (out of how much: "Durability 2/3")
		card.charge_count = scr.fight.card_charge(s)
		card.charge_at = scr.fight.card_charge_at(s)
		card.state = ""
		card.state_text = ""
		card.ignited = p.ignited.has(s.id)
		card.ignite_dmg = scr.fight.ignite_damage(s.id)
		var hammer_n: int = int(scr.fight.hammer_hits.get(s.id, 0))
		var dur_broken: bool = card.durability_max > 0 and card.durability_left == 0 and hammer_n <= 0
		card.cracks = 0 if dur_broken else (3 if scr.fight.broken.has(s.id) else hammer_n)
		if card.cracks == 0 and card.has_meta("split_node"):
			var old_split: Node = card.get_meta("split_node")
			if is_instance_valid(old_split):
				old_split.queue_free()
			card.remove_meta("split_node")
			if card.has_meta("split_level"):
				card.remove_meta("split_level")
		if UiSkin.is_puppet() and card.cracks > 0 and card.get_meta("split_level", 0) != card.cracks:
			scr._h_anim._split_card(card, card.cracks, false)
		if scr.phase == "spells" and scr.fight.used.has(s.id) and scr.fight.charges.get(s.id, 0) <= 0 and not p.used_powers.has(s.id):
			card.state = "spent"  # cast this turn: dimmed until the turn is over
		if scr.fight.broken.has(s.id):
			card.state = "broken"
			card.state_text = "BROKEN"
		elif p.used_powers.has(s.id):
			card.state = "used"
			card.state_text = "Gone for this fight" if not s.get("power", false) else "Power in effect"
		elif p.cooldowns.has(s.id) and p.cooldowns[s.id] > 0 and not scr.fight.charges.has(s.id):
			# (the turn after it's cast counts as 1; the turn it's cast in shows the full wait)
			var wait: int = p.cooldowns[s.id] - (1 if scr.fight.used.has(s.id) else 0)
			card.state = "cooldown"
			card.state_text = "COOLDOWN\n%d turn%s" % [maxi(1, wait), "" if maxi(1, wait) == 1 else "s"]
		elif p.silenced.has(s.id):
			card.state = "silenced"
			card.state_text = "SILENCED\n%d turn%s" % [p.silenced[s.id], "" if p.silenced[s.id] == 1 else "s"]
		elif p.locks.has(s.id):
			card.state = "locked"
			card.lock_pattern = p.locks[s.id]
		card.fires = pv.get("spells", {}).get(s.id, 0) if scr.phase == "build" else 0
		var had: int = card.charges
		card.charges = scr.fight.charges.get(s.id, 0) if scr.phase == "spells" else 0
		if card.charges >= 2 and had < 2:  # (woken more than once: it can be cast again: "Repeated", the user 2026-11-30)
			scr._h_anim.repeated_pop(card)
		if s.get("anti", false):
			# an anti-spell comes alive with the chant, unless the chant contains its pattern (that breaks it)
			var broken: bool = card.fires > 0 if scr.phase == "build" else scr.fight.anti_broken.has(s.id)
			card.fires = 0
			if broken and card.state == "":
				card.state = "broken"
				card.state_text = "BROKEN\nthis turn"
		card.aiming = scr.aiming and card == scr.aim_card
		card.refresh()
	scr._log.text = "\n".join(scr.fight.lines.slice(maxi(0, scr.fight.lines.size() - 5)))
	scr._h_anim._light_patterns()
	# one main button: Chant while you build, then Release once the chant is spoken
	scr._clear_btn.visible = scr.phase == "build"
	scr._end_btn.visible = scr.phase == "build" or scr.fight.no_release  # (the new rules: Pass ends the turn after the chant too)
	scr._end_btn.disabled = scr.busy
	scr._clear_btn.text = "Clear" if _puppet_strips() else UiTheme.hk("Clear", "⌫")  # (the Puppet buttons are small: no "(key)")
	scr._end_btn.text = "Pass" if _puppet_strips() else UiTheme.hk("Pass", "E")
	if scr.phase == "build":
		scr._cast_btn.text = "Chant" if _puppet_strips() else UiTheme.hk("Chant", "Enter")
		scr._cast_btn.disabled = scr.busy or scr.chant_idx.is_empty() or scr.fight.player.stun_turns > 0
	elif scr.fight.no_release:
		scr._cast_btn.text = "Chant" if _puppet_strips() else UiTheme.hk("Chant", "Enter")  # (no Release: it stays Chant, spoken already)
		scr._cast_btn.disabled = true
		scr._end_btn.disabled = scr.busy or scr.aiming or scr.move_view != null or scr.pick_view != null or scr.chant_mode != ""
	else:
		scr._cast_btn.text = "Release" if _puppet_strips() else UiTheme.hk("Release", "E")
		scr._cast_btn.disabled = scr.busy or scr.aiming or scr.move_view != null or scr.pick_view != null or scr.chant_mode != ""
	if NewUiLayout.carnival:  # (Clear and Pass are one button, left of the cups / below Chant in Dec)
		var clearing := scr.phase == "build" and not scr.chant_idx.is_empty()
		scr._clear_btn.visible = false
		scr._end_btn.text = "Clear" if clearing else "Pass"
		scr._end_btn.tooltip_text = "Clear the chant row (Backspace)." if clearing else "End your turn (you keep your Essence). (E)"
		if NewUiLayout.dec:
			var cast_kind := "chant" if (scr.phase == "build" or scr.fight.no_release) else "release"
			if _dec_cast_kind != cast_kind:
				_dec_cast_kind = cast_kind
				UiTheme.style_puppet_button(scr._cast_btn, cast_kind, 18)
			var end_kind := "clear" if clearing else "pass"
			if _dec_end_kind != end_kind:
				_dec_end_kind = end_kind
				UiTheme.style_puppet_button(scr._end_btn, end_kind, 17)
			if not clearing:
				scr._end_btn.text = "PASS"
	for b in _test_btns:
		b.disabled = scr.busy or scr._auto_busy or scr.phase != "build" or scr.aiming or scr.move_view != null or scr.pick_view != null or scr.chant_mode != "" or scr.fight.over
	var live_spells := scr.fight.charges.size() > 0 and scr.phase == "spells"
	if not scr.aiming and not scr.busy and scr.move_view == null and scr.pick_view == null and scr.chant_mode == "":
		if scr.phase == "build" and scr.fight.player.stun_turns > 0:
			scr._prompt.text = "You are Stunned: your turn is skipped."
		elif scr.phase == "build" and scr.fight.no_release:
			scr._prompt.text = "" if chant != "" else "Build a chant: the cards whose pattern it makes come alive."
		elif scr.phase == "build":
			scr._prompt.text = "" if chant != "" else "Build a chant: when it is Released, enemies lose the longest start of their Essence found in it. Matching spells come alive."
		elif live_spells:
			scr._prompt.text = "Your spells are alive: click them to cast, in any order."
		else:
			scr._prompt.text = "Nothing left to cast." if scr.auto_release else "Nothing left to cast: press Release!"
	# every spell is cast: the Release button pulses so you know what to press next
	scr._release_glow = scr.phase == "spells" and not live_spells and not scr._cast_btn.disabled and not scr._released and not scr.fight.over and not scr.fight.no_release


func _refresh_chant() -> void:
	var p := scr.fight.player
	var slots := p.chant_slots()
	if scr.chant_idx.size() > slots:
		scr.chant_idx.resize(slots)
	if is_instance_valid(scr._drag) or is_instance_valid(scr._bdrag):
		return
	for c in scr._chant_row.get_children():
		c.queue_free()
	var shown: Array = []  # element letters to draw
	var syms: Array = []  # their carvings ("" = none), in step
	if scr.phase == "build":
		for i in scr.chant_idx:
			shown.append(FightScreen._shown_el(p.stock[i]))
			syms.append(String(p.stock[i].get("sym", "")))
	else:
		shown = scr.fight.chant.duplicate()
		syms = scr.fight.chant_syms.duplicate()
	var n := maxi(_chant_rings(), shown.size())
	var lay := _chant_layout(shown.size())
	if scr._chant_row is HBoxContainer:
		scr._chant_row.add_theme_constant_override("separation", int(lay.y))
	else:
		var step_f := lay.x + lay.y
		scr._chant_row.custom_minimum_size = Vector2(maxf(lay.x, step_f * float(maxi(0, n - 1)) + lay.x), lay.x)
		scr._chant_row.size = scr._chant_row.custom_minimum_size
	for i in n + 1:
		if i == n:
			break
		var slot := Panel.new()
		var px := int(lay.x)
		slot.custom_minimum_size = Vector2(px, px)
		if not (scr._chant_row is HBoxContainer):
			slot.size = Vector2(lay.x, lay.x)
			slot.position = Vector2(float(i) * (lay.x + lay.y), 0.0)
		var lit: bool = i == scr._step_pos or (scr.chant_mode == "pick" and i == scr.chant_i)
		var slot_art := UiSkin.box("chant_slot_empty")
		if NewUiLayout.dec and lit:
			var glow := StyleBoxFlat.new()
			glow.bg_color = Color(1.0, 0.85, 0.35, 0.18)
			glow.border_color = Color(1.0, 0.88, 0.42, 0.95)
			glow.set_border_width_all(3)
			glow.set_corner_radius_all(px / 2)
			slot.add_theme_stylebox_override("panel", glow)
		elif slot_art != null:
			slot.add_theme_stylebox_override("panel", slot_art)
			slot.self_modulate = Color(1.7, 1.45, 0.7) if lit else Color.WHITE
		else:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0, 0, 0, 0.35)
			sb.border_color = Color(1, 0.9, 0.4) if lit else Color(0.4, 0.5, 0.4, 0.8)
			sb.set_border_width_all(4 if i == scr._step_pos else 2)
			sb.set_corner_radius_all(px / 2)
			slot.add_theme_stylebox_override("panel", sb)
		if i >= shown.size() and p.toll > 0 and i >= p.chant_slots():
			var stone := ElementIcon.make("stone", px)  # Burden: past the cap the slot is filled with a stone orb
			stone.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			stone.tooltip_text = "Burden: this slot is stone."
			slot.add_child(stone)
		if i < shown.size():
			var ic := ElementIcon.make(shown[i], px)
			ic.carve = String(syms[i]) if i < syms.size() else ""
			if scr.phase == "build":
				ic.temp = p.stock[scr.chant_idx[i]].temp
				if scr._flying.has(p.stock[scr.chant_idx[i]].uid):
					ic.modulate.a = 0.0  # it lands here in a moment
				var idx := i
				slot.gui_input.connect(func(ev): if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT: scr._h_input._press_element("chant", idx))
				slot.mouse_default_cursor_shape = Control.CURSOR_DRAG
				slot.mouse_entered.connect(func():
					ic.set_hover(true)
					Audio.play("ui_hover", -8.0))
				slot.mouse_exited.connect(func(): ic.set_hover(false))
			else:
				ic.highlight = i == scr._step_pos or (scr.chant_mode == "pick" and i == scr.chant_i)
				ic.dim = scr._step_pos >= 0 and i > scr._step_pos
				if scr.chant_mode == "pick":
					if scr._chant_blocked(i):
						ic.dim = true  # (already the colour the brush paints)
					var ci := i
					slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
					slot.gui_input.connect(func(ev): if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT: scr._h_anim._emit_chant_done(ci))
			ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			if scr.phase == "build" or scr.chant_mode == "pick":
				ic.mouse_filter = Control.MOUSE_FILTER_PASS  # (its bigger hit area hands the click to the slot)
				ic.mouse_default_cursor_shape = slot.mouse_default_cursor_shape
				ic.hit_grow = ElementIcon.HIT_GROW
				ic.snap = true
			slot.add_child(ic)
		scr._chant_row.add_child(slot)
	var note := "%d Essence" % scr.chant_idx.size()
	if _puppet_strips():
		note = ""  # (Puppet Stage: no plain count; only what needs saying: a Toll, the chant is spoken, Hypnotized)
	if p.toll > 0:
		note = "%d / %d Essence (Burden)" % [scr.chant_idx.size(), slots]
	if p.blind_turns > 0 and scr.phase == "build":
		note += ("" if note == "" else "   ·   ") + "BLIND: you can't see what comes out of the slot machine"
	scr._chant_note.text = note
	scr._chant_note.tooltip_text = note


## The bag holds the elements that are not in the chant. Each element keeps its own icon (found by its uid), so
## when the bag changes the icons glide to their new places instead of being rebuilt.
func _refresh_stock() -> void:
	var p := scr.fight.player
	var order := range(p.stock.size())
	order.sort_custom(func(a, b): return "FWA".find(FightScreen._shown_el(p.stock[a])) < "FWA".find(FightScreen._shown_el(p.stock[b])) or ("FWA".find(FightScreen._shown_el(p.stock[a])) == "FWA".find(FightScreen._shown_el(p.stock[b])) and a < b))
	var held_uid := -1  # an element being dragged out of the bag is in your hand, not in the bag
	if is_instance_valid(scr._bdrag) and scr._bdrag_src.get("kind", "") == "stock":
		held_uid = p.stock[scr._bdrag_src.i].uid
	var shown: Array = []
	var live := {}
	for i in order:
		if i in scr.chant_idx or p.stock[i].uid == held_uid or scr._cast_uids.has(p.stock[i].uid):
			continue
		shown.append(i)
		live[p.stock[i].uid] = true
	for uid in scr._bag_icons.keys():
		if not live.has(uid):
			scr._bag_icons[uid].queue_free()
			scr._bag_icons.erase(uid)
			scr._bag_target.erase(uid)
	var circus := _circus_strips()
	var per_row := maxi(1, int((FightScreen.BAG_W + FightScreen.BAG_GAP) / (FightScreen.BAG_PX + FightScreen.BAG_GAP)))
	var rows := maxi(1, ceili(float(shown.size()) / per_row))
	if not circus:
		scr._stock_row.custom_minimum_size.y = rows * (FightScreen.BAG_PX + FightScreen.BAG_GAP) - FightScreen.BAG_GAP
	var rolled: Array = []  # Cirus: the Essence that are new this time and roll out of the tube
	var arrange: Array = shown.map(func(i): return p.stock[i].uid)  # (left to right)
	if _puppet_strips():
		var newcomers := arrange.filter(func(u): return not scr._bag_icons.has(u) and not scr._bag_seen.has(u) and not scr._flying.has(u))
		if not newcomers.is_empty() or scr._launching > 0 or scr._tube_prep or scr._resort_wait or scr._keep_bag_order:
			# while balls are being fired the ones already there keep their places and the new ones stack after them (they swap into
			# their types only when the shooting is over: _resort_bag)
			var keep := scr._bag_order.filter(func(u): return arrange.has(u))
			arrange = keep + arrange.filter(func(u): return not keep.has(u))
		scr._bag_order = arrange
	var swapped := false
	var delay := scr._bag_delay
	scr._bag_delay = 0.0
	for k in shown.size():
		var s: Dictionary = p.stock[shown[k]]
		var uid: int = s.uid
		var target := scr._h_machine._bag_slot(arrange.find(uid) if _puppet_strips() else k, shown.size()) if circus else Vector2((k % per_row) * (FightScreen.BAG_PX + FightScreen.BAG_GAP), (k / per_row) * (FightScreen.BAG_PX + FightScreen.BAG_GAP))
		scr._bag_target[uid] = target
		var ic: ElementIcon = scr._bag_icons.get(uid)
		var fresh := ic == null
		if fresh:
			ic = ElementIcon.make(FightScreen._shown_el(s), FightScreen.BAG_PX)
			ic.size = Vector2(FightScreen.BAG_PX, FightScreen.BAG_PX)
			ic.pivot_offset = Vector2(FightScreen.BAG_PX, FightScreen.BAG_PX) / 2.0
			ic.mouse_filter = Control.MOUSE_FILTER_STOP
			ic.hit_grow = ElementIcon.HIT_GROW
			ic.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			ic.gui_input.connect(func(ev): if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT: scr._h_input._press_element("stock", _stock_index(uid)))
			ic.mouse_entered.connect(func():
				ic.set_hover(true)
				Audio.play("ui_hover", -8.0))
			ic.mouse_exited.connect(func(): ic.set_hover(false))
			ic.position = target
			ic.set_meta("uid", uid)
			scr._stock_row.add_child(ic)
			scr._bag_icons[uid] = ic
		ic.el = FightScreen._shown_el(s)
		ic.snap = scr.phase == "build"
		ic.carve = String(s.get("sym", ""))  # (a carved marble: its symbol stays on the ball)
		ic.temp = s.temp
		ic.frozen = s.frozen
		ic.freeze_n = int(s.get("freeze_n", 0))
		ic.self_modulate = Color.WHITE if scr.phase == "build" else Color(0.72, 0.7, 0.7)  # (locked while you cast: a shade darker, never see-through)
		if not ic.has_meta("rolling"):
			ic.modulate.a = 0.0 if scr._flying.has(uid) else 1.0
		var tip: String = "Disguised: the Mirror Fairy's illusion hides its colour (it is still your own marble)." if bool(s.get("veiled", false)) else String(Elements.NAMES[s.el])
		if s.temp:
			tip += " (conjured: fades at the end of this turn)"
		if s.frozen:
			tip += " (frozen for %d turn%s: can't be used)" % [maxi(1, int(s.get("freeze_n", 1))), "" if int(s.get("freeze_n", 1)) <= 1 else "s"]
		ic.tooltip_text = tip
		ic.queue_redraw()
		if fresh:
			var brand_new := not scr._bag_seen.has(uid)
			if not scr._flying.has(uid):
				if circus and brand_new and scr._direct_in > 0 and Time.get_ticks_msec() < scr._direct_until:
					scr._direct_in -= 1  # (a stolen Essence: it rests in its place, unseen until the one in the air has landed)
					ic.modulate.a = 1.0 if scr._direct_landed else 0.0
					if not scr._direct_landed:
						scr._direct_wait.append(ic)
				elif circus and brand_new:
					ic.modulate.a = 0.0
					ic.set_meta("rolling", true)  # (_tube_launch takes it from here)
					rolled.append([ic, target, uid])
				else:
					ic.scale = Vector2(0.3, 0.3)
					ic.create_tween().tween_property(ic, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			scr._bag_seen[uid] = true
			ic.set_meta("goal", target)
		elif ic.get_meta("goal", Vector2(-1, -1)) != target:
			ic.set_meta("goal", target)
			if ic.has_meta("rolling"):
				continue  # (it is on its way: _roll_ball puts it on its final spot)
			if ic.has_meta("slide"):
				var old: Tween = ic.get_meta("slide")
				if old != null and old.is_valid():
					old.kill()
			var tw := ic.create_tween()
			if delay > 0.0:
				tw.tween_interval(delay)
			if scr._resort and absf(ic.position.x - target.x) > 1.0:  # (swapping into its type: up, across, down)
				swapped = true
				tw.tween_property(ic, "position", Vector2(ic.position.x, target.y - 12.0), 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
				tw.tween_property(ic, "position", Vector2(target.x, target.y - 12.0), FightScreen.BAG_MOVE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
				tw.tween_property(ic, "position", target, 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			else:
				tw.tween_property(ic, "position", target, FightScreen.BAG_MOVE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			ic.set_meta("slide", tw)
	if swapped:
		scr._h_anim._ball_sound("swap", -3.0)
	if not rolled.is_empty():
		scr._h_machine._tube_launch(rolled)


## The carnival console's one button left of the cups: Clear while the chant row holds any Essence, else Pass.
func _clear_or_pass() -> void:
	if scr.phase == "build" and not scr.chant_idx.is_empty():
		scr._h_input._clear_chant()
	else:
		scr._h_input._on_end_turn()


func _stock_index(uid: int) -> int:
	var st: Array = scr.fight.player.stock
	for i in st.size():
		if st[i].uid == uid:
			return i
	return -1


func _bag_center(uid: int) -> Vector2:
	var ic: Control = scr._bag_icons.get(uid)
	if ic != null and is_instance_valid(ic):
		return ic.global_position + Vector2(FightScreen.BAG_PX, FightScreen.BAG_PX) / 2.0
	return scr._stock_row.global_position + Vector2(FightScreen.BAG_PX, FightScreen.BAG_PX) / 2.0


## Where an element's icon will rest in the bag once it has settled.
func _bag_target_center(uid: int) -> Vector2:
	return scr._stock_row.global_position + scr._bag_target.get(uid, Vector2.ZERO) + Vector2(FightScreen.BAG_PX, FightScreen.BAG_PX) / 2.0


## How many empty rings to show: 8 (classic), 10 (Puppet/Dec 1..8), or 6 (Dec 9), or fewer under a Toll (its cap).
func _chant_rings() -> int:
	var cap := scr.fight.player.passive("chant_max") if scr.fight.player.passive("chant_max") > 0 else PlayerState.UNLIMITED  # (Burden: the rings stay, the last ones turn to stone)
	var base := 6 if UiSkin.is_dec9() else (FightScreen.CHANT_RINGS_PUPPET if _puppet_strips() else FightScreen.CHANT_RINGS)
	return mini(base, cap)


## [orb size, gap between orbs] for a chant of `count` Essence. The gap goes negative (orbs overlap) when the
## chant is too long to fit.
func _chant_layout(count := -1) -> Vector2:
	if count < 0:
		count = scr.chant_idx.size() if scr.phase == "build" else scr.fight.chant.size()
	var n := maxi(_chant_rings(), count)
	var px := 58.0 if n <= 10 else 50.0
	if _puppet_strips():
		var step0 := NewUiLayout.RING_STEP
		var px0 := NewUiLayout.RING_PX
		var base_n := 6 if UiSkin.is_dec9() else 10
		px = px0 if n <= base_n else px0 - 6.0
		var pstep := minf(step0, (step0 * float(base_n - 1) + px0 - px) / maxf(1.0, n - 1))
		return Vector2(px, pstep - px)
	var step := minf(px + 6.0, ((FightScreen.CHANT_W_CIRCUS if _circus_strips() else FightScreen.CHANT_W) - px) / maxf(1.0, n - 1))
	return Vector2(px, step - px)


func _chant_px() -> float:
	return _chant_layout().x


func _chant_slot_center(k: int) -> Vector2:
	var l := _chant_layout()
	return scr._chant_row.global_position + Vector2(k * (l.x + l.y) + l.x / 2.0, l.x / 2.0)


func _chant_changed() -> void:
	_refresh_all()
	scr.tut.emit("chant_changed", _chant_string())


# ------------------------------------------------------------------ building the chant by drag and drop


## ---- Test mode: Auto-fill and Auto-ball ------------------------------------------------------------------------------------
## Top left corner of the screen, side by side, so the rest of the screen stays exactly as in a real fight.
func _build_test_buttons() -> void:
	var specs := [
		["Auto-fill", scr._h_input._auto_fill, "Test mode: builds the chant that wakes as many of your spells as the Essence in your bag can."],
		["Auto-ball", scr._h_input._auto_ball, "Test mode: shoots new Essence out of the machine until the bag holds 10."]]
	for k in specs.size():
		var b := UiTheme.button(specs[k][0], specs[k][1], 15)
		if _puppet_strips():
			UiTheme.use_heading_font(b)
			UiTheme.style_puppet_button(b, "clear", 15, false)
		b.tooltip_text = specs[k][2]
		b.custom_minimum_size = Vector2(112.0, 34.0)
		b.size = Vector2(112.0, 34.0)
		b.position = Vector2(8.0 + 120.0 * k, 8.0)
		b.z_index = 200  # (over the top HUD: this corner is the test buttons' only)
		scr.add_child(b)
		_test_btns.append(b)


## The name of the picture for a status badge (`b` is one entry of _status_badges), or "" when there is none.
func _badge_art_name(b: Array) -> String:
	var names: Array = []
	var id := String(b[2])
	if id == "" and b.size() > 4:  # a Power: by what it is made of
		var sp := scr.fight._find_spell(String(b[4]))
		var key: String = String(FightScreen.power_theme(sp).key)
		names = FightScreen.POWER_ART_NAMES.get(key, [])
	else:
		names = FightScreen.STATUS_ART_NAMES.get(id, [])
	for n in names:
		if UiSkin.tex(n) != null:
			return n
	return ""


func _status_badges() -> Array:
	var p := scr.fight.player
	var out := []
	if p.aegis > 0:
		out.append(["✨ Dodge %d" % p.aegis, Color(1.0, 0.8, 0.25), "evasion"])
	var th := p.thorns_turn + p.passive("thorns")
	if th > 0:
		out.append(["🌵 Thorns %d" % th, Color(0.5, 0.85, 0.25), "thorns"])
	if p.ethereal:
		out.append(["👻 Ethereal", Color(0.75, 0.7, 1.0), "ethereal"])
	if p.stun_turns > 0:
		out.append(["💫 Stunned", Color(1.0, 0.85, 0.3), "stun"])
	if p.burn > 0:
		out.append(["🔥 Burn %d" % p.burn, Color(1.0, 0.55, 0.2), "burn"])
	if p.blind_turns > 0:
		out.append(["🙈 Blind %d" % p.blind_turns, Color(0.7, 0.72, 0.78), "blind"])
	if p.vulnerable > 0:
		out.append(["🎯 Vulnerable %d" % p.vulnerable, Color(1.0, 0.45, 0.35), "vulnerable"])
	if p.expose > 0:
		out.append(["🎯 Expose %d" % p.expose, Color(0.85, 0.6, 1.0), "expose", Keywords.tooltip("Expose %d" % p.expose, "Each attack hit on you deals %d more. It stays until you Cleanse." % p.expose)])
	if p.weak > 0:
		out.append(["🥀 Weakened %d" % p.weak, Color(0.8, 0.6, 1.0), "weak"])
	if p.brittle_turns > 0:
		out.append(["🧊 Brittle %d" % p.brittle_turns, Color(0.55, 0.75, 0.95), "brittle"])
	if p.toll > 0:
		out.append(["🪨 Burden %d" % p.toll, Color(0.75, 0.72, 0.68), "lock"])
	if p.overload > 0:
		out.append(["⚡ Overload %d" % p.overload, Color(1.0, 0.45, 0.3), "overload"])
	if not p.silenced.is_empty():
		out.append(["🤐 Silenced", Color(0.8, 0.45, 1.0), "silence"])
	if int(p.get_meta("power", 0)) > 0:  # (the new fight: your Power, 2026-11-27)
		var mt := int(p.get_meta("power", 0))  # (your Power is called Might now: the user 2026-12-03)
		out.append(["💪 Might %d" % mt, Color(1.0, 0.6, 0.3), "might", Keywords.tooltip("Might %d" % mt, "+%d damage on every hit, and +%d Shield from your cards. It lasts the whole fight." % [mt, mt])])
	# every Power you've cast this fight: a badge for the rest of it (hover: what it does)
	for id in p.used_powers:
		var sp := scr.fight._find_spell(id)
		if id == "attunement" and p.passives.has("attune_el"):
			# its badge: the Essence you picked (hover: gain 1 of it each turn)
			var el: String = p.passives.attune_el
			out.append(["+%d each turn" % p.passive("attune"), Elements.COLORS[el], "attune_" + el,
				Keywords.tooltip(sp.name, "Gain %d %s each turn." % [p.passive("attune"), Elements.NAMES[el]], "[color=#9aa89a]Power: it lasts the whole fight.[/color]"), id])
		elif sp.get("power", false) and Fight.lasting_power(sp):  # (a one-off Power, like Open Grimoire: no badge)
			var pth := FightScreen.power_theme(sp)
			var badge: String = sp.get("badge_name", sp.name)  # (Cauterize shows as "Cauterizing")
			out.append(["%s %s" % [pth.icon, badge], pth.col, "", Keywords.tooltip(badge, SpellText.describe(sp), "[color=#9aa89a]Power: it lasts the whole fight.[/color]"), id])
	return out


func _refresh_statuses() -> void:
	_refresh_statuses_compact()


func _refresh_bottles() -> void:
	for c in scr._bottle_row.get_children():
		c.queue_free()
	var bs: Array = scr.fight.player.bottles
	# painted themes: only the bottles you carry (the frame behind them grows and shrinks with them); Default shows the empty slots too
	var n_shown: int = bs.size() if UiSkin.is_new() else maxi(scr.run.bottle_slots() if scr.run else Bottles.BASE_SLOTS, bs.size())
	var chip_px := 64.0 if n_shown <= 3 else (52.0 if n_shown == 4 else 44.0)  # (five bottles must not push the frame out of the panel, nor squeeze the HP text)
	scr._bottle_row.add_theme_constant_override("separation", 6 if n_shown <= 3 else 0)
	chip_px = NewUiLayout.BOTTLE_PX  # (the five bottle slots of NewUiLayout)
	scr._bottle_row.add_theme_constant_override("separation", int(NewUiLayout.BOTTLE_CELL.x - NewUiLayout.BOTTLE_PX))
	for i in n_shown:
		var chip := BottleChip.make(bs[i] if i < bs.size() else "", i, true, chip_px)
		chip.used.connect(scr._h_input._on_bottle)
		scr._bottle_row.add_child(chip)


var _row_order: Array = []  # every enemy of this fight in its place on the stage, the dead ones too (their places stay empty)


var _row_fight: Fight  # the fight _row_order belongs to


## Hot-swaps the fight HUD in-place when the player changes Theme in Settings (live mid-fight or on the stage map/event).
func rebuild_theme() -> void:
	if scr.fight == null:
		return
	var saved_shift := scr._hud_shift
	var was_peek := scr._peek
	var was_ready := scr._machine_ready
	scr._hud_shift = 0.0
	_dec_cast_kind = ""
	_dec_end_kind = ""
	NewUiLayout.use(UiSkin.is_console())
	# Keep existing stock marbles from re-launching through the machine when rebuilt into the new Bag tray
	for s in scr.fight.player.stock:
		scr._bag_seen[int(s.uid)] = true
	scr._bag_icons.clear()
	scr._bag_target.clear()
	scr._h_machine._pending.clear()
	for old_n in [scr._chant_panel, scr._bag_panel, scr._top_layer]:
		if old_n != null and is_instance_valid(old_n):
			if old_n.get_parent() != null:
				old_n.get_parent().remove_child(old_n)
			old_n.queue_free()
	scr._chant_panel = null
	scr._bag_panel = null
	scr._top_layer = null
	scr._nu_back = null
	scr._hp_bar = null
	scr._menu_btn = null
	scr._machine = null
	scr._stock_row = null
	if scr._player_panel != null and is_instance_valid(scr._player_panel):
		if scr._player_panel.get_parent() != null:
			scr._player_panel.get_parent().remove_child(scr._player_panel)
		scr._player_panel.queue_free()
	scr._player_panel = null
	scr.theme = UiTheme.get_theme()
	scr._info = UiTheme.label("", 22, Color.WHITE)
	scr._info.position = Vector2(30, 14)
	scr.add_child(scr._info)
	scr._arts = _make_arts()
	scr.add_child(scr._arts)
	if _puppet_strips():
		scr._spell_row.z_index = 1
		_build_strips_puppet()
	else:
		_build_strips_classic()
	if scr._chant_panel != null and scr._spell_row != null:
		scr.move_child(scr._chant_panel, scr._spell_row.get_index() + 1)
	if scr._bag_panel != null and scr._chant_panel != null:
		scr.move_child(scr._bag_panel, scr._chant_panel.get_index() + 1)
	if UiSkin.is_puppet():
		_rebuild_character_panel()
	var menu_btn := UiTheme.button("☰ Menu", scr._h_input._open_pause_menu, 18)
	menu_btn.custom_minimum_size = Vector2(130, 44)
	menu_btn.position = Vector2(1920 - 150, 1024)
	if UiSkin.is_puppet():
		menu_btn.text = "Menu"
		menu_btn.custom_minimum_size = _menu_rest().size
		menu_btn.size = _menu_rest().size
		menu_btn.position = _menu_rest().position
		menu_btn.z_index = PuppetStage.CEILING_Z + 1
		scr._menu_btn = menu_btn
	UiTheme.use_menu_style(menu_btn)
	UiTheme.use_heading_font(menu_btn)
	_style_nu_menu(menu_btn)
	if scr._top_layer != null:
		scr._top_layer.add_child(menu_btn)
	else:
		scr.add_child(menu_btn)
	if scr._log != null and is_instance_valid(scr._log):
		scr._log.visible = not UiSkin.is_puppet()
	_build_spells()
	scr._machine_ready = was_ready
	_refresh_all()
	_place_spell_row()

	if scr._machine != null and not scr.fight.player.next_draw.is_empty():
		var ranked: Array = []
		for i in scr.fight.player.next_draw.size():
			var d: Dictionary = scr.fight.player.next_draw[i]
			ranked.append([maxi(0, "FWA".find(String(d.el)) + 1), i, d])
		ranked.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
		var els: Array = []
		for r in ranked:
			if els.size() < 3:
				els.append(String(r[2].el) + ("|" + String(r[2].sym) if String(r[2].get("sym", "")) != "" else ""))
		scr._machine.set_faces(els, false)
	if saved_shift != 0.0:
		_set_hud_shift(saved_shift)
		if scr.map_mode and was_peek and scr._top_layer != null:
			scr._top_layer.position.y -= FightScreen.HUD_DOWN
	scr._sync_amber_counter()
	if scr._pause_overlay != null and is_instance_valid(scr._pause_overlay):
		scr.move_child(scr._pause_overlay, -1)


func _style_slam_label(l: Label, text: String, col: Color, outline: Color, font_px: int) -> void:
	l.text = text
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Impact", "Arial Black", "Segoe UI Black", "Arial"])
	f.font_weight = 900
	f.font_italic = true
	l.add_theme_font_override("font", UiTheme.with_fallbacks(f))
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", 22)
	l.add_theme_color_override("font_outline_color", outline)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_x", 8)
	l.add_theme_constant_override("shadow_offset_y", 10)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
