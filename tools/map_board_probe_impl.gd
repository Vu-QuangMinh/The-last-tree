extends RefCounted
## See tools/map_board_probe.gd.


func run(t: SceneTree) -> void:
	var root: Window = t.root
	var dir: String = OS.get_cmdline_user_args()[0]
	var save = root.get_node("SaveManager")
	save.use_test_file("user://map_board_probe.json")
	save.data.settings["theme"] = "puppet"
	var m = load("res://scripts/main.gd").new()
	root.add_child(m)
	await t.create_timer(0.5).timeout
	m.start_run()
	await t.create_timer(0.5).timeout
	m.show_map()
	await t.create_timer(2.0).timeout
	for pressed in [true, false]:  # (pick the first keepsake: the map comes down after it)
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = Vector2(540, 300)
		click.global_position = click.position
		Input.parse_input_event(click)
		await t.create_timer(0.1).timeout
	var guard := 0
	while not (is_instance_valid(m._overlay) and m._overlay is MapScreen and m._overlay._world != null) and guard < 600:
		await t.process_frame
		guard += 1
	var drawn := [0, 0]  # (how many times the charcoal was drawn, and its total time in usec)
	var map: MapScreen = m._overlay
	if map._ink != null:
		map._ink.draw.connect(func() -> void: drawn[0] += 1, CONNECT_DEFERRED)
	var t0 := Time.get_ticks_usec()
	var last := t0
	var worst := 0
	var frames := 0
	var next := 0.0
	var times := []
	while Time.get_ticks_usec() - t0 < 5000000:
		await t.process_frame
		var now := Time.get_ticks_usec()
		var dt := now - last
		last = now
		frames += 1
		worst = maxi(worst, dt)
		times.append(dt / 1000)
		var el := (now - t0) / 1000000.0
		if el >= next:
			root.get_texture().get_image().save_jpg("%s/p_%04.1f.jpg" % [dir, el], 0.85)
			next += 0.5
	print("PROBE ink draws=", drawn[0])
	print("PROBE frames=", frames, " avg_ms=", 5000.0 / frames, " worst_ms=", worst / 1000.0)
	print("PROBE times ", times.slice(0, 60))
