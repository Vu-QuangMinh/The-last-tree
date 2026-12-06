extends RefCounted
## (see run_test_shot.gd)
var out := ""


func _shot(t: SceneTree, name: String) -> void:
	await t.process_frame
	t.root.get_texture().get_image().save_png("%s/rt_%s.png" % [out, name])


func run(t: SceneTree) -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if not args.is_empty() else "user://rt"
	DirAccess.make_dir_recursive_absolute(out)
	var save = t.root.get_node("SaveManager")
	save.use_test_file("user://rt_shot_save.json")
	var m = load("res://scripts/main.gd").new()
	t.root.add_child(m)
	await t.create_timer(0.5).timeout
	m._test_flow.open_test_mode()
	await t.create_timer(0.5).timeout
	(m.current as TestModeScreen)._show_tab(3)
	await t.create_timer(0.3).timeout
	await _shot(t, "1_tab")
	(m.current as TestModeScreen).run_test_requested.emit()
	await t.create_timer(1.0).timeout
	m._overlay.chosen.emit(0)
	await t.create_timer(6.0).timeout
	await _shot(t, "2_map")
	var tg := RunSkip.targets(m.run)
	var far: Vector2i = tg[0]
	for v in tg:
		if v.x > far.x and String(m.run.map[v.x][v.y].type) != "boss":
			far = v
	print("targets ", tg.size(), " jump to ", far, " ", m.run.map[far.x][far.y].type)
	var ms: MapScreen = null
	for n in t.root.find_children("*", "MapScreen", true, false):
		ms = n
	ms.jump_chosen.emit(far.x, far.y)
	await t.create_timer(7.0).timeout
	await _shot(t, "3_fight")
	print("row ", m.run.row, " coins ", m.run.amber, " cards ", m.run.spellbook.size(), " marbles ", m.run.marble_bag.size(), " arts ", m.run.artifacts, " current ", m.current.get_class(), " ", m.current.get_script().get_global_name())
	t.quit()
