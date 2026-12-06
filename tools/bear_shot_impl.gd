extends RefCounted
## (see bear_shot.gd)


func _press(t: SceneTree, label: String) -> void:
	for n in t.root.find_children("*", "Button", true, false):
		if (n as Button).text == label and n.is_visible_in_tree():
			(n as Button).pressed.emit()
			return
	print("no button ", label)


func run(t: SceneTree) -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else "user://bear"
	var how: String = args[1] if args.size() > 1 else "stop"
	DirAccess.make_dir_recursive_absolute(out)
	t.root.get_node("SaveManager").use_test_file("user://bear_shot_save.json")
	var m = load("res://scripts/main.gd").new()
	t.root.add_child(m)
	await t.create_timer(0.5).timeout
	m.start_run()
	await t.create_timer(0.5).timeout
	m._overlay.chosen.emit(0)
	await t.create_timer(4.0).timeout
	m._events._show_event(MapEvents.get_event("rolling_bear"))
	await t.create_timer(3.0).timeout
	_press(t, "Watch them roll")
	for k in 6:
		await t.create_timer(0.35).timeout
		t.root.get_texture().get_image().save_png("%s/%s_roll_%d.png" % [out, how, k])
	_press(t, "Try to stop them" if how == "stop" else "Get out of the way")
	for k in 14:
		await t.create_timer(0.7).timeout
		t.root.get_texture().get_image().save_png("%s/%s_%02d.png" % [out, how, k])
	t.quit()
