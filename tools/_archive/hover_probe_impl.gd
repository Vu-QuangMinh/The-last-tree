extends RefCounted


func _move(t: SceneTree, canvas_at: Vector2) -> void:
	var at := t.root.get_final_transform() * canvas_at
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	t.root.push_input(mv)
	await t.process_frame


func _hover(t: SceneTree, fs: FightScreen, at: Vector2, out: String, nm: String) -> void:
	for k in 30:  # (the box waits HOVER_DELAY before it shows; the pointer handed straight in: a window off screen keeps no mouse)
		await _move(t, at)
		fs._h_input._update_hover_info(0.05, at)
		await t.process_frame
	var p = fs._h_input._hover_panel
	var txt := ""
	if is_instance_valid(p):
		txt = (p.get_child(0) as RichTextLabel).get_parsed_text() if p.get_child(0) is RichTextLabel else str(p.get_child(0))
	print(nm, ": box ", is_instance_valid(p), " | ", txt.replace("\n", " / "))
	t.root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, nm], 0.85)


func run(t: SceneTree) -> void:
	var root: Window = t.root
	var out: String = OS.get_cmdline_user_args()[0]
	var save = root.get_node("SaveManager")
	save.use_test_file("user://hover_probe.json")
	save.data.settings["theme"] = "puppet"
	var m: Main = load("res://scripts/main.gd").new()
	root.add_child(m)
	await t.create_timer(0.5).timeout
	m.start_run()
	await t.create_timer(0.5).timeout
	m._start_fight(["ashling"])
	await t.create_timer(8.0).timeout
	var fs := m.current as FightScreen
	var v: EnemyView = fs._views.values()[0]
	fs.set_process(false)  # (its own hover check reads the real pointer every frame: here the pointer is handed in)
	await _hover(t, fs, v.puppet_global_rect().get_center(), out, "a_body_nostatus")
	var chip := v.intent_chip()
	if chip != null:
		await _hover(t, fs, chip.get_global_rect().get_center(), out, "b_intent")
	v.enemy.set_meta("status_list", [["power", 1], ["burn", 2]])
	await _hover(t, fs, Vector2(10, 10), out, "x_off")
	await _hover(t, fs, v.puppet_global_rect().get_center(), out, "c_body_status")
	await _hover(t, fs, v._hp_row.get_global_rect().get_center(), out, "d_hp_status")
