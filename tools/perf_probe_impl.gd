extends RefCounted
## See tools/perf_probe.gd.


func _sample(t: SceneTree, label: String, secs: float) -> void:
	var n := 0
	var proc := 0.0
	var worst := 0.0
	var draws := 0.0
	var t0 := Time.get_ticks_usec()
	var last := t0
	var frame_sum := 0.0
	while Time.get_ticks_usec() - t0 < int(secs * 1000000.0):
		await t.process_frame
		var now := Time.get_ticks_usec()
		var dt := (now - last) / 1000.0
		last = now
		n += 1
		frame_sum += dt
		worst = maxf(worst, dt)
		if dt > 50.0:
			print("PERF   long frame %.0fms in %s at %.2fs" % [dt, label, (now - t0) / 1000000.0])
		proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	print("PERF %-14s frame_avg=%.1fms worst=%.1fms process=%.2fms draws=%d nodes=%d objects=%d" % [label, frame_sum / n, worst, proc / n, int(draws / n),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_COUNT))])


func _busy(root: Node) -> void:
	var procs := {}
	var stack := [root]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		if nd.is_processing() and nd.get_script() != null:
			var k := String(nd.get_script().resource_path.get_file())
			procs[k] = int(procs.get(k, 0)) + 1
		for c in nd.get_children():
			stack.append(c)
	var keys := procs.keys()
	keys.sort_custom(func(a, b): return procs[a] > procs[b])
	print("PERF processing: ", ", ".join(keys.slice(0, 25).map(func(k): return "%s x%d" % [k, procs[k]])))


func run(t: SceneTree) -> void:
	var root: Window = t.root
	var far := 0  # (past the right edge of every monitor: the user's screens stay untouched)
	for sc in DisplayServer.get_screen_count():
		far = maxi(far, DisplayServer.screen_get_position(sc).x + DisplayServer.screen_get_size(sc).x)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_position(Vector2i(far + 200, 0))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)  # (the real cost of a frame, not the screen's 60 Hz)
	Engine.max_fps = 0
	var save = root.get_node("SaveManager")
	save.use_test_file("user://perf_probe.json")
	save.data.settings["theme"] = "puppet"
	var m = load("res://scripts/main.gd").new()
	root.add_child(m)
	await t.create_timer(0.5).timeout
	m.start_run()
	await t.create_timer(0.5).timeout
	m._start_fight(["ashling", "iceling", "zephling"])
	await t.create_timer(6.0).timeout
	var fs = m.current
	await _sample(t, "fight idle", 3.0)
	_busy(root)
	var br = fs.fight
	var shows: Array = load("res://scripts/marbles/marble_bridge.gd").cast_shows("fire_storm", br.loadout[0], {"op": "strike", "to": "foe", "n": 3}, [br.alive()[1]], true, [], {"hits": 1, "bag": []})
	(func() -> void:
		await fs._anim(shows[0])
		fs._anim(shows[1])).call()
	await _sample(t, "card cast", 2.0)
	fs._anim({"type": "attack", "enemy": br.alive()[0], "n": 4, "blocked": false})
	await _sample(t, "enemy attack", 2.0)
	fs._anim({"type": "attack", "enemy": br.alive()[0], "n": 4, "blocked": false})
	await _sample(t, "same attack 2", 2.0)
	fs._anim({"type": "attack", "enemy": br.alive()[0], "n": 9, "blocked": false})
	await _sample(t, "attack n=9", 2.0)
	m.show_map()
	await t.create_timer(4.0).timeout
	await _sample(t, "map/keepsake", 3.0)
	_busy(root)
