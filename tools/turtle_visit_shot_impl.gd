extends RefCounted
## (see turtle_visit_shot.gd)


func run(t: SceneTree) -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else "user://tv"
	DirAccess.make_dir_recursive_absolute(out)
	t.root.get_node("SaveManager").use_test_file("user://tv_shot_save.json")
	var m = load("res://scripts/main.gd").new()
	t.root.add_child(m)
	await t.create_timer(0.5).timeout
	m.start_run()
	await t.create_timer(0.5).timeout
	m._overlay.chosen.emit(0)
	await t.create_timer(4.0).timeout
	m.run.event_outcome(MapEvents.get_event("flying_turtle").options[0])
	print("flag ", m.run.marble_start)
	var col := -1
	for c in m.run.choices():
		if String(m.run.map[0][c].type) == "fight":
			col = c
	var ms: MapScreen = null
	for n in t.root.find_children("*", "MapScreen", true, false):
		ms = n
	ms.node_chosen.emit(col)  # (as a click on the map: it is pulled up, the drapes open, then the room)
	var start := Time.get_ticks_msec()
	var k := 0
	var released := false
	while Time.get_ticks_msec() - start < 26000:
		await t.process_frame
		var fs = m.current
		if not released and fs is FightScreen and fs.hold_hud and fs._arrival_ready:
			fs.release_hud()
			released = true
			print("released at ", Time.get_ticks_msec() - start)
		if Time.get_ticks_msec() - start > 1500 * (k + 1):
			k += 1
			t.root.get_texture().get_image().save_png("%s/tv_%02d.png" % [out, k])
			for n in t.root.find_children("*", "Button", true, false):
				if (n as Button).text == "Phew!" and n.is_visible_in_tree():
					print("phew at ", k)
					(n as Button).pressed.emit()
	for en in m.current.fight.enemies:
		print(en.name, " hp ", en.get_meta("hp", -1), "/", en.get_meta("max_hp", -1))
	t.quit()
