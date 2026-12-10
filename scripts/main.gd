class_name Main
extends Node
## Screen flow: menu → starting relic → map → (loadout → fight → rewards | rest | treasure) → … → end.

## (The tutorial and the wiki were removed on 2026-11-21: they taught the old chant; they will be redone.)

var screen_layer := CanvasLayer.new()
var overlay_layer := CanvasLayer.new()
var _events := EventFlow.new(self)  # (moved out of main.gd, see scripts/event_flow.gd)
var _test_flow := TestFlow.new(self)  # (moved out of main.gd, see scripts/test_flow.gd)
var _tickets := TicketFlow.new(self)  # the tickets: using one, the scene that offers one (scripts/ticket_flow.gd)
var _rewards := RewardFlow.new(self)  # post-fight rewards, marble/card pickers, run end (scripts/reward_flow.gd)
var _pin := TooltipPin.new(self)  # right-click tooltip pinning (scripts/tooltip_pin.gd)
var current: Control
var run: RunState
var _test_mode := false  # Dev Mode "Room Test": a throwaway run, nothing is saved or recorded
var _jump_test := false  # Test mode's Run test: a real run, not saved, where any fight ahead on the map can be jumped to (RunSkip)
var _back_layer := CanvasLayer.new()  # the "Back to room map" button of a test room
var _rope_active := false  # Room Test, F5: the rope mode is up (see RopeEditor)
func _ready() -> void:
	Vfx.preload_all()  # (the effects' textures are read in the background now, not in the middle of the first spell)
	VfxNoise.prewarm.call_deferred(self)  # (pre-compile core VFX shaders at startup to avoid first-cast stutter)
	VfxAtmos.prewarm.call_deferred(self)
	_setup_hdr_bloom()
	BossTalk.store = SaveManager  # (the core never looks the save up itself)
	RunState.default_store = SaveManager
	MatadorLore.store = SaveManager
	# the game starts in the saved display mode (full screen unless Settings / F11 chose a window), fitted to the
	# screen it opens on (WindowFit); a test or tool run keeps its own small window
	var args := OS.get_cmdline_args()
	if not ("-s" in args or "--script" in args or "--headless" in args or DisplayServer.get_name() == "headless"):
		WindowFit.apply()
		_keep_window_fitted()
		Engine.max_fps = maxi(60, roundi(DisplayServer.screen_get_refresh_rate()))  # (a flat 60 on a 165 Hz screen judders)
		CombatLog.enable()
	overlay_layer.layer = 5
	UiSkin.apply_clear_color()
	add_child(screen_layer)
	add_child(overlay_layer)
	# your Amber, top-right on every screen while a run is going on
	var al := CanvasLayer.new()
	al.layer = 8
	var amber := AmberCounter.new()
	amber.get_run = func(): return run
	amber.position = Vector2(1920 - 24 - 140, 112)
	al.add_child(amber)
	var tbar := TicketBar.new()  # (your tickets, top left, over every screen of a run)
	tbar.get_run = func(): return run if run != null and not run.over and is_instance_valid(current) and not (current is MenuScreen) else null
	tbar.get_where = _tickets.where
	tbar.on_use = _tickets.use
	tbar.get_spot = func(): return (current as FightScreen).ticket_spot() if current is FightScreen and is_instance_valid(current) else Rect2()
	al.add_child(tbar)
	add_child(al)
	var cur := CanvasLayer.new()  # the Puppet Stage's wooden arrow pointer, over everything
	cur.layer = 128
	cur.process_mode = Node.PROCESS_MODE_ALWAYS  # (the pointer keeps following the mouse while the game is paused: F7)
	var wood_cursor := WoodCursor.new()
	wood_cursor.get_screen = func(): return current
	cur.add_child(wood_cursor)
	add_child(cur)
	add_child(FpsCounter.new())  # (Settings > Show FPS: top right, over every screen)
	var tl := CanvasLayer.new()
	tl.layer = 10
	var toasts := Toasts.new()
	tl.add_child(toasts)
	add_child(tl)
	_back_layer.layer = 9
	_back_layer.visible = false
	var back := UiTheme.button("Back", func(): show_map(), 18)  # (to the room map, or to test mode's Events tab)
	back.theme = UiTheme.get_theme()  # (this layer is outside every screen)
	back.custom_minimum_size = Vector2(240, 44)
	back.position = Vector2(24, 120)
	_back_layer.add_child(back)
	add_child(_back_layer)
	# New theme: every scroll area gets the painted, never-stretched thumb
	get_tree().node_added.connect(_on_node_added)
	show_menu()


func _keep_window_fitted() -> void:
	var until := Time.get_ticks_msec() + 15000  # (the first 15 s: see WindowFit.reassert)
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		WindowFit.reassert()


func _setup_hdr_bloom() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = true
	env.glow_normalized = false
	env.glow_intensity = 0.42
	env.glow_strength = 0.86
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.08
	env.glow_hdr_scale = 2.0
	env.glow_hdr_luminance_cap = 8.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(0, 0.25)
	env.set_glow_level(1, 0.75)
	env.set_glow_level(2, 1.0)
	env.set_glow_level(3, 0.65)
	env.set_glow_level(4, 0.25)
	env.set_glow_level(5, 0.0)
	env.set_glow_level(6, 0.0)
	var we := WorldEnvironment.new()
	we.name = "HdrBloomEnv"
	we.environment = env
	add_child(we)


func _on_node_added(n: Node) -> void:
	if n is ScrollContainer:
		ScrollThumb.attach.call_deferred(n)


func _exit_tree() -> void:
	var tree := get_tree()
	if tree != null and tree.node_added.is_connected(_on_node_added):
		tree.node_added.disconnect(_on_node_added)
	CombatLog.close()


## The room whose painted background the screens use (Backdrop.room): set when a room is entered, cleared on the map / menu.
var _room_bg := ""
const EVENT_BG := {"well": "event_whispering_well", "lost_sprite": "event_lost_sprite",
	"mushroom_ring": "event_mushroom_ring", "hollow_stump": "event_hollow_stump", "bard": "event_travelling_bard",
	"cursed_shrine": "event_cursed_shrine", 
	
	"lost_camp": "event_abandoned_camp"}
const BOSS_BG := ["", "boss_woodcutter", "boss_blightmother", "boss_last_winter"]  # by act


func _swap(c: Control) -> void:
	Backdrop.room = _room_bg
	Audio.stop_all_voices()  # (whoever was speaking stops with the screen)
	if is_instance_valid(current):
		current.queue_free()
	current = c
	_rope_active = _rope_active and c is FightScreen and c.rope_mode
	screen_layer.add_child(c)
	_back_layer.visible = _test_mode and not (c is MapScreen)


func show_menu() -> void:
	_test_mode = false
	_jump_test = false
	_room_bg = ""
	Audio.play_music("menu")
	var m := MenuScreen.new()
	m.play.connect(_new_run)
	m.continue_run.connect(continue_run)
	m.codex.connect(open_codex)
	m.test_mode.connect(_test_flow.open_test_mode)
	m.settings.connect(open_settings)
	m.room_test.connect(_test_flow.start_room_test)
	m.sfx_test.connect(open_sfx_test)
	m.vfx_test.connect(open_vfx_test)
	_swap(m)


func open_settings() -> void:
	Audio.play("ui_open_panel")
	var s := SettingsScreen.new()
	var dev_before: bool = SaveManager.setting("dev_mode", false)
	s.closed.connect(func():
		s.queue_free()
		if current is MenuScreen and SaveManager.setting("dev_mode", false) != dev_before:
			show_menu())  # (the Dev buttons appear or go)
	overlay_layer.add_child(s)


## Right-click pins whatever tooltip is under the mouse; any click closes it again.
func _input(ev: InputEvent) -> void:
	if ev.is_action_pressed("dev_object_inspector") and UiSkin.dev_keys():
		ObjectInspector.toggle(self)
		get_viewport().set_input_as_handled()
		return
	if ev.is_action_pressed("dev_rope_mode") and UiSkin.dev_keys():
		_test_flow._toggle_rope_mode()
		get_viewport().set_input_as_handled()
		return
	if _pin.handle_input(ev):
		get_viewport().set_input_as_handled()


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and (ev as InputEventKey).keycode == KEY_ESCAPE and _esc_menu():
		get_viewport().set_input_as_handled()
		return
	if ev.is_action_pressed("ui_fullscreen"):
		WindowFit.toggle()  # (saved, and the window is fitted to its screen)
		get_viewport().set_input_as_handled()
	if ev.is_action_pressed("dev_text_inspector") and UiSkin.dev_keys():
		TextInspector.toggle(self)  # (the game stops; click any text to see and change its font, size, gap and colour)
		get_viewport().set_input_as_handled()


var _pause_layer: CanvasLayer


## Esc on a screen of the run that has no menu of its own (the shop, the campfire, an event, the rewards...: the fight and
## the map open theirs first): the pause menu, over everything (the user 2026-11-30). Esc again, or Resume, closes it.
## Returns whether it did something.
func _esc_menu() -> bool:
	if is_instance_valid(_pause_layer):
		_pause_layer.queue_free()
		_pause_layer = null
		return true
	if run == null or not is_instance_valid(current) or current is MenuScreen:
		return false
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 40
	add_child(_pause_layer)
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.theme = UiTheme.get_theme()
	_pause_layer.add_child(host)
	var saved := "Your run is saved at the map: Continue on the main menu brings you back there (this room starts over)."
	var pm := PauseMenu.open(host, "Return to the Main Menu? " + saved, "Quit Behind the Curtain? " + saved)
	pm.resumed.connect(func() -> void:
		if is_instance_valid(_pause_layer):
			_pause_layer.queue_free()
		_pause_layer = null)
	pm.main_menu.connect(func() -> void:
		if is_instance_valid(_pause_layer):
			_pause_layer.queue_free()
		_pause_layer = null
		run = null
		show_menu())
	Audio.play("ui_open_panel")
	return true


func open_codex() -> void:
	Audio.play("ui_open_panel")
	var c := CodexScreen.new()
	c.closed.connect(c.queue_free)
	overlay_layer.add_child(c)


## Puppet Stage: the run stays on the stage between fights. While the stage is up with its HUD sunk (after a fight, or in a map-mode screen) the
## rewards, the map board, the encounter and the spellbook are laid over it instead of replacing it.
var _overlay: Control
var _book_overlay: Control


var _test_stage_shop := false  # Test mode's Events > The Merchant: the shop is shown over the stage, as on the real map (the cart rolls in)


func _stage_flow() -> bool:
	return UiSkin.is_puppet() and (not _test_mode or _test_stage_shop)


func _on_stage() -> bool:
	return _stage_flow() and is_instance_valid(current) and current is FightScreen and (current.map_mode or current._hud_hidden())


func _set_overlay(c: Control) -> void:
	if is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = c
	c.tree_exiting.connect(func():
		if _overlay == c:
			_overlay = null)
	c.z_index = PuppetStage.CEILING_Z + 2  # (over the ceiling's valance)
	current.add_child(c)


## A screen of the run: on the stage if it is up, else a plain swap.
func _put(c: Control) -> void:
	if _on_stage():
		if current.get("_peek"):
			current.peek_hud(false)  # (an event: no HUD at all, only the stage and the event's box)
		if "on_stage" in c:
			c.on_stage = true
		_set_overlay(c)
	else:
		_swap(c)


func _open_spellbook() -> void:
	if not (is_instance_valid(current) and current is FightScreen):
		return
	if is_instance_valid(_book_overlay):
		if _book_overlay.is_queued_for_deletion() or not _book_overlay.is_inside_tree():
			_book_overlay = null  # (a stale one: open a fresh backpack)
		else:
			return
	var l := LoadoutScreen.new()
	l.setup(run, [])
	l.on_stage = true
	l.book_only = true
	# (the user 2026-12-03: the backpack is a small board over everything, on the top layer: a screen the stage puts up meanwhile (an event that
	# was still loading) can't cover it any more and leave it stuck open; while it is open nothing else takes a click or a key)
	l.closed.connect(func():
		l.queue_free()
		if _book_overlay == l:
			_book_overlay = null)
	l.codex_pressed.connect(open_codex)
	overlay_layer.add_child(l)
	_book_overlay = l


func _message(title: String, body: String, buttons: Array, col := Color.WHITE, extra: Control = null) -> MessageScreen:
	var s := MessageScreen.new()
	s.extra = extra
	s.title = title
	s.body = body
	s.buttons = buttons
	s.title_color = col
	s.act = run.act if run else 1
	_put(s)
	return s


# ------------------------------------------------------------------ run flow

## SFX Test (Dev Mode): the samples of each sound, one is chosen as the official one.
func open_sfx_test() -> void:
	run = null
	_room_bg = ""
	Audio.play_music("menu")
	var t := SfxTestScreen.new()
	t.back.connect(show_menu)
	_swap(t)


## VFX Test (Dev Mode): preview procedural and shader VFX.
func open_vfx_test() -> void:
	run = null
	_room_bg = ""
	Audio.play_music("menu")
	var t := VfxTestScreen.new()
	t.back.connect(show_menu)
	_swap(t)


## Test mode's Events tab: a throwaway run goes straight into that event; afterwards, back to the test screen.
var _test_back_to_tabs := false


## New run: the saved one (there's only ever one) is replaced, so ask first if there is one.
func _new_run() -> void:
	if not SaveManager.has_run():
		start_run()
		return
	var body := "You have a run in progress. Starting a new one replaces it: the saved run will be lost."
	if _stage_flow() and is_instance_valid(current) and current is MenuScreen:
		# Puppet Stage: the pop-up is laid over the menu's own stage (no screen of its own)
		var m := MessageScreen.new()
		m.title = "Start a new run?"
		m.body = body
		m.buttons = ["Start a new run", "Back"]
		m.title_color = UiTheme.DANGER
		m.on_stage = true
		m.small_buttons = true
		m.z_index = PuppetStage.CEILING_Z + 2
		current.add_child(m)
		m.pressed.connect(func(i):
			if i == 0:
				SaveManager.clear_run()
				start_run()  # (the menu is swapped out there)
			else:
				m.queue_free())
		return
	var s := _message("Start a new run?", body, ["Start a new run", "Back"], UiTheme.DANGER)
	s.pressed.connect(func(i):
		if i == 0:
			SaveManager.clear_run()
			start_run()
		else:
			show_menu())


## Save the run where it stands (the map, or the start of a fight) so it can be continued later.
func _checkpoint(resume: String, ids: Array = []) -> void:
	if _test_mode or _jump_test or run == null or run.over:
		return
	SaveManager.save_run({"resume": resume, "ids": ids.duplicate(), "run": run.to_save()})


## Continue: the saved run, back where you left it (on the map, or at the start of the fight you were in).
func continue_run() -> void:
	var d := SaveManager.load_run()
	if d.is_empty():
		show_menu()
		return
	run = RunState.from_save(d.run, GameData.db)
	run.artifact_gained.connect(_on_artifact_found)
	if d.resume == "fight" and not d.ids.is_empty():
		_show_loadout(d.ids)
	else:
		show_map()


func start_run() -> void:
	_room_bg = ""
	run = RunState.new()
	run.artifact_gained.connect(_on_artifact_found)
	run.setup(GameData.db, SaveManager.unlocked_spells(), SaveManager.unlocked_artifacts())
	run.first_run = int(SaveManager.data.stats.get("runs", 0)) == 0 and not SaveManager.setting("armadillo_met", false)
	var offer := Artifacts.keepsakes(run.rng, 3)
	if _stage_flow():
		# Puppet Stage: the drapes are drawn over the stage, the three keepsakes are laid on it, then the map is let down
		var fs := _new_fight_screen(run.make_fight([]))
		fs.map_mode = true
		_swap(fs)
		await get_tree().process_frame  # (the stage was just built: the keepsakes hang on it, the drapes stay open)
		if current != fs or run == null:  # (left for the menu meanwhile)
			return
	var ch := _choice("Choose a keepsake", "It stays with you for the whole run.", [], offer, false, false, true)
	ch.chosen.connect(func(i):
		_pick_artifact(offer[i].id)
		show_map())


## The curses that have just landed (RunState.pending_curses), one after the other: each with its sigil flying onto its card.
var _cursing := false


func _play_curses() -> void:
	if _cursing or run == null:
		return
	_cursing = true
	while run != null and not run.pending_curses.is_empty():
		var c: Dictionary = run.pending_curses.pop_front()
		var sc := CurseScene.new()
		sc.kind = String(c.kind)
		sc.spell = run.spell(String(c.spell))
		if c.kind == "separation":
			sc.fused = c.get("fused", {})
			sc.parts = c.get("parts", []).map(func(id): return run.spell(String(id)))
		overlay_layer.add_child(sc)
		await sc.done
		if c.get("blocked", false):  # (the Halo: the curse's scene played, then the halo stops it)
			await WinBanner.play(overlay_layer, "Your Halo protects you from this curse!", Color(1.0, 0.9, 0.5))
	_cursing = false
	if _carve_next > 0:  # (the Carver: its carvings come after the curses)
		var n := _carve_next
		_carve_next = 0
		await _tickets.carve(n)


## Shorten upgrades still waiting for their orb (a card found again, a ticket, the campfire): one screen each.
func ask_shorten() -> void:
	for id in run.shorten_pending():
		var guard := 3
		while id in run.shorten_pending() and guard > 0:
			guard -= 1
			await ShortenOverlay.ask(overlay_layer, run, String(id))


func show_map() -> void:
	if run != null and not run.shorten_pending().is_empty():
		await ask_shorten()
	_play_curses.call_deferred()  # (a curse from an event lands as you come back to the map)
	if _test_mode and _test_back_to_tabs:
		_test_back_to_tabs = false  # (an event from test mode's Events tab: back to it)
		_test_stage_shop = false
		_test_mode = false
		_test_flow.open_test_mode()
		return
	if _test_mode:
		_test_flow.show_room_test()
		return
	_room_bg = ""
	if is_instance_valid(current) and current is FightScreen:
		current.peek_hud(false)  # (the event is over: the HUD sinks again)
	_checkpoint("map")
	Audio.play_music("map")
	if _stage_flow():
		_show_stage_map()
		return
	var m := MapScreen.new()
	m.setup(run)
	m.jump = _jump_test
	m.jump_chosen.connect(_jump_to)
	m.node_chosen.connect(_on_node)
	m.codex_pressed.connect(open_codex)
	m.menu_requested.connect(func(): run = null; show_menu())
	_swap(m)


## Puppet Stage: the map is a wooden board that rises over the stage (over the one of the fight that was just won, or over a fresh stage).
func _show_stage_map() -> void:
	if not _on_stage():
		var fs := _new_fight_screen(run.make_fight([]))
		fs.map_mode = true
		_swap(fs)
	var m := MapScreen.new()
	m.on_stage = true
	m.setup(run)
	m.jump = _jump_test
	var st: PuppetStage = current.get_stage() if is_instance_valid(current) and current is FightScreen else null
	var draw_drapes: bool = st != null and st.curtains.has_art() and not st.curtains.is_shut()  # (a new run: they were drawn for the keepsakes already)
	if draw_drapes:  # the red drapes are drawn together over the stage, and the map is let down in front of them
		m.drop_delay = 2.6  # (as long as the drapes take to close, and the two frames they wait)
	m.jump_chosen.connect(func(f: int, col: int):
		await m.lower()
		if st != null and is_instance_valid(st) and st.curtains.has_art():
			await st.curtains.open()
		_jump_to(f, col))
	m.node_chosen.connect(func(col: int):
		await m.lower()  # (the map is pulled all the way up first, then the drapes are pulled apart)
		if st != null and is_instance_valid(st) and st.curtains.has_art():
			await st.curtains.open()
		_on_node(col))
	m.codex_pressed.connect(open_codex)
	m.menu_requested.connect(func(): run = null; show_menu())
	_set_overlay(m)
	if draw_drapes:  # (the map was just built, which takes a frame or two: the drapes start once that is over, or their move would jump)
		await get_tree().process_frame
		await get_tree().process_frame
		if is_instance_valid(st):
			st.curtains.close()


func _new_fight_screen(f: Fight) -> FightScreen:
	var fs := FightScreen.new()
	fs.setup(run, f)
	fs.run_saved = true
	fs.stage_flow = _stage_flow()
	fs.menu_requested.connect(func(): run = null; show_menu())
	fs.spellbook_pressed.connect(_open_spellbook)
	return fs


# ------------------------------------------------------------------ Dev Mode: Room Test

## Test mode's Run test: a fight further ahead was clicked. The fights on the way are won for you, with their rewards
## (RunSkip), then you step into it.
func _jump_to(f: int, col: int) -> void:
	var said := RunSkip.walk_to(run, f, col)
	for line in said:
		print("[Run test] ", line)
	var fights := said.filter(func(l): return String(l).contains(" won: ")).size()
	Events.toast.emit("Run test: %d fight%s won on the way. You have %d coins, %d cards, %d marbles, %d artifacts." % [
		fights, "" if fights == 1 else "s", run.amber, run.spellbook.size(), run.marble_bag.size(), run.artifacts.size()], Color(0.7, 1, 0.8))
	_on_node(col)


func _on_node(col: int) -> void:
	var node := run.move_to(col)
	var kind: String = node.type
	if kind == "event":
		kind = run.resolve_unknown()
		if kind != "event":
			Events.toast.emit("The ? room holds… %s!" % MapScreen.LOOK[kind][1], Color(0.8, 0.7, 1))
	_enter_room(kind)


func _enter_room(kind: String) -> void:
	_room_bg = {"shop": "merchant_shop", "rest": "campfire_night", "treasure": "treasure_room"}.get(kind, "")
	match kind:
		"event":
			Audio.play("map_event_trigger")
			var ev := MapEvents.get_event(run.current_node().event)
			_room_bg = EVENT_BG.get(ev.get("id", ""), "")
			_events._show_event(ev)
		"shop":
			var q := _merchant_quest()
			if run.merchant_talked != run.room_key():
				MerchantQuests.visit(q)  # (a new visit: after his third favour he sits drunk on his chair from now on)
				_save_quest()
			_show_shop(run.shop_stock(MerchantQuests.DISCOUNT if MerchantQuests.is_drunk(q) else 0.0))
		"rest":
			_show_rest()
		"treasure":
			var offer := run.treasure_offer()
			if offer.is_empty():
				_room_bg = "empty_hollow"
				var s := _message("An empty hollow", "Nothing left to find here.", ["Continue"])
				s.pressed.connect(func(_i): show_map())
				return
			var ch := _choice("Treasure", "Take one artifact. The red one is cursed: stronger, but it costs you.", [], offer, true)
			ch.chosen.connect(func(i):
				if i >= 0:
					_pick_artifact(offer[i].id)
				show_map())
		_:
			_show_loadout(run.encounter_ids())


## A "?" event: its story and choices (options you can't afford are greyed out).
## The music slot of a fight: by the act and by what it is (a boss, a mini boss or an ordinary fight).
func _fight_music(ids: Array) -> String:
	var kind := "fight"
	var room := run.current_kind() if run != null else ""
	if room == "boss" or ids.any(func(id): return EnemyDefs.E[id].get("boss", false)):
		kind = "boss"
	elif room == "elite" or ids.any(func(id): return EnemyDefs.E[id].get("elite", false)):
		kind = "elite"
	return Audio.fight_slot(kind, run.act if run != null else 1)


var _test_quest := {"done": 0, "open": false}  # (Test mode: the merchant's quests on a scratch copy, never the real save)


## The merchant's quest state: the saved one, or Test mode's scratch copy.
func _merchant_quest() -> Dictionary:
	return _test_quest if _test_mode else SaveManager.merchant()


func _save_quest() -> void:
	if not _test_mode:
		SaveManager.save_game()


func _show_shop(stock: Array, first := true) -> void:
	var sh := ShopScreen.new()
	sh.setup(run, stock)
	sh.edit_allowed = _test_mode  # (Test mode: F6 = the shelf layout editor)
	sh.intro = first  # (Puppet Stage: the cart rolls in and the goods are laid out only on arrival, not when coming back from the wax seal)
	sh.start_zoomed = not first  # (back from a bag, the wax seal or making room: still zoomed in on the cart, the user 2026-11-28)
	sh.quest = _merchant_quest()
	sh.quest_changed.connect(_save_quest)
	sh.leave.connect(show_map)
	sh.upgrade_requested.connect(func():
		sh.set_process_input(false)  # (a screen opens over the shop: its own click handling must not eat the clicks meant for it, 2026-11-28)
		var ids := run.upgradable()
		var cards := ids.map(func(id): return run.spell(id))
		var ch := _choice("A wax seal", "Choose a spell. Then choose which Essence of its pattern to seal: it won't be needed any more.", cards, [], false)
		ch.chosen.connect(func(k):
			if k < 0:
				_show_shop(stock, false)
				return
			var seal := SealScreen.new()
			seal.setup(run, ids[k])
			seal.done.connect(func(): _show_shop(stock, false))
			_swap(seal)))
	sh.need_room.connect(func(id: String):
		sh.set_process_input(false)
		_make_room(id, func(): _show_shop(stock, false), false))
	sh.bag_opened.connect(func(kind: String):  # (a bag: choose 1 of 3, then back to his cart)
		sh.set_process_input(false)  # (the marbles / cards lie over his goods: the shop must not take those clicks as buys, the user 2026-11-28)
		if kind == "marble_bag":
			_marble_choice("A bag of marbles", "Choose one for your bag.", run.marble_offer(3), func(): _show_shop(stock, false))
			return
		var offer := run.spell_offer(3, "shop")
		var ch := _choice("A bag of cards", "Choose one card. One you already have is upgraded instead.", offer, [], true)
		ch.chosen.connect(func(k):
			if k < 0:
				_show_shop(stock, false)
			else:
				_learn(String(offer[k].id), func(): _show_shop(stock, false))))
	_put(sh)


func _show_loadout(ids: Array) -> void:
	_room_bg = "screen_loadout"
	if _stage_flow() and not _on_stage():  # (Continue from the menu lands here with no stage up: put the stage up first, as if you had come from the map)
		var base := _new_fight_screen(run.make_fight([]))
		base.map_mode = true
		_swap(base)
	_checkpoint("fight", ids)
	# (the user 2026-11-30: no board before a fight any more; your cards are arranged in the backpack, on the map, in the shop and in
	# events. Test mode keeps the board in boss and elite rooms, for its pick of any boss / mini boss.)
	var picker := _test_mode and run.current_kind() in ["boss", "elite"]
	if _on_stage() and current.get_stage() != null:
		if not picker:
			_stage_encounter(ids, null)
			return
		var sl := LoadoutScreen.new()
		sl.setup(run, ids)
		sl.codex_pressed.connect(open_codex)
		_add_encounter_picker(sl, ids)
		_stage_encounter(ids, sl)
		return
	if not picker:
		_start_fight(ids)
		return
	var l := LoadoutScreen.new()
	l.setup(run, ids)
	l.codex_pressed.connect(open_codex)
	l.confirmed.connect(func(): _start_fight(ids))
	_add_encounter_picker(l, ids)
	_put(l)


## Test mode, a boss or elite room: a dropdown on the preparation screen to face any boss / mini boss instead (every
## act's, this act's first). Picking one rebuilds the screen with it.
func _add_encounter_picker(l: LoadoutScreen, ids: Array) -> void:
	var kind := run.current_kind()
	var acts: Array = [run.act] + [1, 2, 3].filter(func(a): return a != run.act)
	var picks := []  # [label, ids]
	for a in acts:
		var pool: Array = EnemyDefs.BOSSES.get(a, []) if kind == "boss" else EnemyDefs.elites(a)
		for id in pool:
			picks.append(["Act %d · %s" % [a, EnemyDefs.name_of(id)], EnemyDefs.ids_of(id)])
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiTheme.panel_box(0.92, 10))
	box.position = Vector2(720, 80)  # (top centre: clear of the encounter panel and the Leaves in the corner)
	box.z_index = 50
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	row.add_child(UiTheme.label("Test: face", 18, Color(1, 0.85, 0.5)))
	var opt := OptionButton.new()
	opt.custom_minimum_size = Vector2(320, 40)
	for i in picks.size():
		opt.add_item(picks[i][0], i)
		if picks[i][1] == ids:
			opt.select(i)
	opt.item_selected.connect(func(i: int):
		var chosen: Array = picks[i][1]
		run.set_encounter(chosen)
		_show_loadout(chosen))
	row.add_child(opt)
	l.add_child(box)


## Puppet Stage: the fight is built as soon as the encounter board comes up. The old set of props is cleared away and the new one brought in, and the
## enemies walk on, behind the board while you choose your spells; "Begin the fight" only sends the chosen cards to their places and lifts the HUD.
func _stage_encounter(ids: Array, l: LoadoutScreen) -> void:  # (l null: no board, the fight just begins)
	var fight_kind := run.current_kind()
	_room_bg = "elite_arena" if fight_kind == "elite" else (BOSS_BG[clampi(run.act, 1, 3)] if fight_kind == "boss" else "")
	_last_ids = ids.duplicate()
	var f := run.make_fight(ids)
	var fs := _new_fight_screen(f)
	fs.finished.connect(func(_won): _after_fight(f))
	var stage: PuppetStage = current.get_stage()
	fs.stage_in = stage
	fs.arrive = true
	fs.hold_hud = l != null
	stage.clear_props()
	_swap(fs)
	if l == null:
		Audio.play_music(_fight_music(ids))
		return
	l.on_stage = true
	l.confirmed.connect(func(): _begin_stage_fight(fs, f, ids, l))
	_set_overlay(l)


func _begin_stage_fight(fs: FightScreen, _f: Fight, ids: Array, l: LoadoutScreen) -> void:
	if l.has_meta("begun"):
		return
	l.set_meta("begun", true)
	# The board goes at once, whatever the stage is doing: the chosen cards stay where they lay, the props and the enemies keep coming in, and when
	# they are in place the HUD comes up and the cards fly to their places (FightScreen.begin_with_spells waits for that itself).
	_checkpoint("fight", ids)  # (with the spells you just chose)
	var from := l.active_rects()
	var spells: Array = run.loadout.map(func(id): return run.spell(id))
	var book: Array = run.spellbook.map(func(id): return run.spell(id))
	if _f is MarbleBridge:  # (the new rules under the same screen: its cards are the bridge's)
		(_f as MarbleBridge).reload_cards()
		spells = _f.loadout
		book = _f.spellbook
	Audio.play_music(_fight_music(ids))
	l.queue_free()
	_overlay = null
	fs.begin_with_spells(spells, book, from)


var _last_ids: Array = []  # the current fight's enemies (the Seed of Life starts it over)


func _start_fight(ids: Array) -> void:
	var fight_kind := run.current_kind()
	_room_bg = "elite_arena" if fight_kind == "elite" else (BOSS_BG[clampi(run.act, 1, 3)] if fight_kind == "boss" else "")
	_last_ids = ids.duplicate()
	if "anxious_armadillo" in ids:
		SaveManager.set_setting("armadillo_met", true)  # (he's met once, ever)
		run.first_run = false
	_checkpoint("fight", ids)  # (with the spells you just chose)
	var f := run.make_fight(ids)
	var fs := _new_fight_screen(f)
	fs.finished.connect(func(_won): _after_fight(f))
	if _stage_flow() and is_instance_valid(current) and current is FightScreen and current.get_stage() != null:
		fs.stage_in = current.get_stage()  # (the same theatre: its scenery slides away, the new room's slides in)
		fs.arrive = true
	Audio.play_music(_fight_music(ids))
	_swap(fs)


var _picked := false  # the artifact being gained was just chosen on a choice screen: no pop-up for it

## An artifact chosen from a choice screen (keepsake, treasure, elite, boss): the player already saw its card, so it
## goes straight on without the "You found an artifact!" pop-up (a curse still says what it did, in a toast).
var _carve_next := 0  # the Carver was picked up: this many marbles to carve, after its pop-up and any curse


func _pick_artifact(id: String) -> void:
	_picked = true
	run.gain_artifact(id)
	_picked = false


## An artifact was picked up: its card (frame and picture) pops up in the middle of the screen for a moment (click to dismiss).
func _on_artifact_found(id: String) -> void:
	if id == "carver":
		_carve_next += 3
	if _picked:
		Audio.play("artifact_get")
		_play_curses.call_deferred()  # (a cursed artifact: its curse lands on one of your spells)
		return
	var ov := Control.new()
	ov.size = Vector2(1920, 1080)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.size = Vector2(1920, 1080)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(dim)
	var box := VBoxContainer.new()
	box.size = Vector2(1920, 1080)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(box)
	var title := UiTheme.heading("You found an artifact!", 40, Color(1, 0.9, 0.55))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	var card := ArtifactCard.make(Artifacts.view(id, false))
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(card)
	if run != null and run.curse_note != "":
		var curse := UiTheme.label("CURSE: " + run.curse_note, 22, UiTheme.DANGER)
		curse.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		curse.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		curse.custom_minimum_size = Vector2(900, 0)
		curse.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(curse)
	var hint := UiTheme.label("Click to continue", 18, UiTheme.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)
	overlay_layer.add_child(ov)
	Audio.play("artifact_get")
	ov.modulate.a = 0.0
	card.pivot_offset = Vector2(ArtifactCard.W / 2.0, 120.0)
	card.scale = Vector2(0.7, 0.7)
	var pop := ov.create_tween().set_parallel(true)
	pop.tween_property(ov, "modulate:a", 1.0, 0.18)
	pop.tween_property(card, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var close := func():
		if not is_instance_valid(ov) or ov.has_meta("closing"):
			return
		ov.set_meta("closing", true)
		var tw := ov.create_tween()
		tw.tween_property(ov, "modulate:a", 0.0, 0.2)
		tw.tween_callback(ov.queue_free)
		tw.tween_callback(_play_curses)  # (then the curse it carried lands on one of your spells)
	ov.gui_input.connect(func(ev: InputEvent): if ev is InputEventMouseButton and ev.pressed: close.call())
	card.clicked.connect(close)
	get_tree().create_timer(4.0).timeout.connect(close)


## Your HP bar (the one from fights) with the numbers beside it.
func _hp_box() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var heart := UiSkin.icon("icon_heart", 30)
	if heart != null:
		heart.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(heart)
	var bar := HpBar.new()
	bar.custom_minimum_size = Vector2(460, 26)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.set_values(run.player.hp, run.player.max_hp, 0.0)
	h.add_child(bar)
	h.add_child(UiTheme.label("%d / %d" % [run.player.hp, run.player.max_hp], 24, Color.WHITE))
	return h


## Campfire: rest to heal, or upgrade one card by a level (no fusing any more: the user 2026-12-05).
func _show_rest() -> void:
	_room_bg = "campfire_night"
	var heal := int(run.player.max_hp * RunState.REST_HEAL)
	var can_up := not run.upgradable_cards().is_empty()
	if UiSkin.tex("campfire_bg") != null:  # New theme: the painted campfire, where you click what you want to do
		var cs := CampfireScreen.new()
		cs.setup(run)
		cs.enabled = {"upgrade": can_up, "rest": true}
		cs.hints = {  # (what the signboard's second board says: short, it is a small board)
			"rest": "Rest: heal %d HP
(you have %d / %d)" % [heal, run.player.hp, run.player.max_hp],
			"upgrade": "Upgrade one card
by one level" if can_up else "Your cards are all
at their last level",
		}
		cs.extra = _hp_box()
		cs.chosen.connect(func(which: String): _campfire_choice({"rest": 0, "upgrade": 1}[which]))
		_swap(cs)
		return
	var s := _message("A campfire", "Rest (heal %d HP, you have %d / %d), or upgrade one of your cards by a level." % [heal, run.player.hp, run.player.max_hp], ["Rest  (+%d HP)" % heal, "Upgrade a card"], Color(1, 0.75, 0.45), _hp_box())
	s.disabled = [false, not can_up]
	s.pressed.connect(_campfire_choice)


## What you chose at the campfire: 0 rest, 1 upgrade a card (choose none: back to the campfire).
func _campfire_choice(i: int) -> void:
	if i == 0:
		run.rest()
		Audio.play("rest_heal")
		show_map()
		return
	var ids := run.upgradable_cards()
	var got := await PickOverlay.ask(overlay_layer, "Upgrade a card", "It goes up one level.", ids.map(func(sid): return PickOverlay.spell_view(run.spell(String(sid)), 0.75)))
	if got.is_empty():
		_show_rest()
		return
	var id := String(ids[int(got[0])])
	run.upgrade_card(id)
	if id in MarbleCards.SHORTEN:
		await ask_shorten()  # (its upgrade: pick the orb to crack away)
	else:
		Audio.play("elem_pickup")
		Events.toast.emit("%s goes up a level" % run.spell(id).get("name", ""), Color(1, 0.9, 0.55))
	show_map()


func _after_fight(f: Fight) -> void:
	_rewards.after_fight(f)


func _learn(id: String, then: Callable) -> void:
	_rewards.learn(id, then)


func _make_room(id: String, then: Callable, take: bool) -> void:
	_rewards.make_room(id, then, take)


func _marble_choice(title: String, words: String, ms: Array, go: Callable) -> void:
	_rewards.marble_choice(title, words, ms, go)


func _run_steps(steps: Array, i: int) -> void:
	_rewards.run_steps(steps, i)


func _choice(title: String, sub: String, spells: Array, arts: Array, can_skip: bool, pulse := false, hang := false) -> ChoiceScreen:
	return _rewards.choice(title, sub, spells, arts, can_skip, pulse, hang)


func _end_run() -> void:
	_rewards.end_run()


# ------------------------------------------------------------------ forwarders (the Test mode code lives in test_flow.gd; tools/ call these names)
func open_test_mode() -> void:
	_test_flow.open_test_mode()


func _test_event(id: String) -> void:
	_test_flow._test_event(id)


func _test_fight(ids: Array, spells: Array, tweak := Callable(), artifacts := [], bottles := [], tickets := []) -> void:
	_test_flow._test_fight(ids, spells, tweak, artifacts, bottles, tickets)


func start_room_test() -> void:
	_test_flow.start_room_test()


func _enter_test_room(room: Dictionary) -> void:
	_test_flow._enter_test_room(room)
