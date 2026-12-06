extends RefCounted
## (see stump_shot.gd)
var out := ""


func _shot(t: SceneTree, name: String) -> void:
	await t.process_frame
	t.root.get_texture().get_image().save_png("%s/stump_%s.png" % [out, name])


func run(t: SceneTree) -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if not args.is_empty() else "user://stump"
	DirAccess.make_dir_recursive_absolute(out)
	var save = t.root.get_node("SaveManager")
	save.use_test_file("user://stump_shot_save.json")
	var m = load("res://scripts/main.gd").new()
	t.root.add_child(m)
	await t.create_timer(0.5).timeout
	m.start_run()
	await t.create_timer(0.5).timeout
	m._overlay.chosen.emit(0)
	await t.create_timer(4.0).timeout
	var ev := MapEvents.get_event("hollow_stump")
	m._events._show_event(ev)
	await t.create_timer(6.0).timeout
	await _shot(t, "1_open")
	var k := -1
	for i in ev.options.size():
		if String(ev.options[i].label) == "Throw in a marble":
			k = i
	m._overlay.picked.emit(k)
	await t.create_timer(1.2).timeout
	await _shot(t, "2_marbles")
	var mv: MarbleView = null
	for c in m._overlay.get_children():
		if c is MarbleView and c.mouse_filter != Control.MOUSE_FILTER_IGNORE and mv == null:
			mv = c
	mv.pressed.emit()
	var start := Time.get_ticks_msec() / 1000.0
	var at := [0.45, 0.62, 1.5, 2.3, 3.2, 4.5, 9.0]
	for i in at.size():
		while Time.get_ticks_msec() / 1000.0 - start < at[i]:
			await t.process_frame
		await _shot(t, "3_%d" % i)
	print("bag: ", m.run.marble_bag)
	t.quit()
