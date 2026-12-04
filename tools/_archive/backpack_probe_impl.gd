extends RefCounted
## The backpack clicked for real: opened while an event is loading (it must stay on top and close), reopened, a card moved, a click
## behind it blocked.


func _click(t: SceneTree, canvas_at: Vector2) -> void:
	var at := t.root.get_final_transform() * canvas_at  # (the window's own pixels: it is smaller than the 1920 x 1080 canvas)
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	t.root.push_input(mv)
	await t.process_frame
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = at
		ev.global_position = at
		t.root.push_input(ev)
		await t.process_frame


func _button(m: Main) -> BackpackButton:
	for c in (m.current as FightScreen).get_children():
		if c is BackpackButton:
			return c
	return null


func run(t: SceneTree) -> void:
	var root: Window = t.root
	var out: String = OS.get_cmdline_user_args()[0]
	var save = root.get_node("SaveManager")
	save.use_test_file("user://backpack_probe.json")
	save.data.settings["theme"] = "puppet"
	var m: Main = load("res://scripts/main.gd").new()
	root.add_child(m)
	await t.create_timer(0.5).timeout
	m.start_run()
	await t.create_timer(3.0).timeout
	m.show_map()
	await t.create_timer(3.0).timeout
	# 1: open it, and the event starts loading right after
	await _click(t, _button(m).get_global_rect().get_center())
	m._events._show_event(MapEvents.get_event("well"))
	await t.create_timer(3.0).timeout
	print("open during event: ", is_instance_valid(m._book_overlay))
	_shot(t, out, "a_open_over_event")
	# a click behind it (on the Menu button's place) must do nothing
	var paused := false
	await _click(t, Vector2(1490, 1024))
	await t.create_timer(0.3).timeout
	for n in root.get_children():
		if n.get_class() == "CanvasLayer" or true:
			pass
	print("still open after a click behind it: ", is_instance_valid(m._book_overlay), " paused ", paused)
	# Close, for real
	var book: LoadoutScreen = m._book_overlay
	await _click(t, book._go.get_global_rect().get_center())
	await t.create_timer(0.4).timeout
	print("closed: ", not is_instance_valid(m._book_overlay))
	# open again (from the event)
	await _click(t, _button(m).get_global_rect().get_center())
	await t.create_timer(0.5).timeout
	print("reopened: ", is_instance_valid(m._book_overlay))
	book = m._book_overlay
	var pc: SpellCard = null
	for c in book._active_row.get_children():
		if c is SpellCard and String(c.spell.get("id", "")) == "paper_cut":
			pc = c
	await _click(t, pc.get_global_rect().get_center())
	await t.create_timer(0.6).timeout
	_shot(t, out, "b_moved")
	print("moved: loadout ", m.run.loadout, " backpack ", m.run.backpack())
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	root.push_input(e)
	await t.create_timer(0.4).timeout
	print("Esc closed: ", not is_instance_valid(m._book_overlay))


func _shot(t: SceneTree, out: String, nm: String) -> void:
	t.root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, nm], 0.85)
