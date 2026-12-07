extends RefCounted
## (see event_enter_shot.gd)


func run(t: SceneTree) -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else "user://enter"
	var id: String = args[1] if args.size() > 1 else "cactus_maze"
	DirAccess.make_dir_recursive_absolute(out)
	t.root.get_node("SaveManager").use_test_file("user://enter_shot_save.json")
	var m = load("res://scripts/main.gd").new()
	t.root.add_child(m)
	await t.create_timer(0.5).timeout
	m.start_run()
	await t.create_timer(0.5).timeout
	m._overlay.chosen.emit(0)
	await t.create_timer(4.0).timeout
	m._events._show_event(MapEvents.get_event(id))
	await t.process_frame
	await t.process_frame
	var start := Time.get_ticks_msec()
	for s in [0.1, 0.3, 0.5, 1.0, 3.0, 6.0]:
		while Time.get_ticks_msec() - start < s * 1000.0:
			await t.process_frame
		t.root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, id, s])
		if OS.get_environment("SHOT_SCALES") != "" and m._overlay is EventStage:
			print(s, " scales: ", (m._overlay as EventStage)._props.map(func(r): return (r.node as Control).scale))
	if args.size() > 2:  # (then: choose that option, and a shot of the next page)
		var es0: EventStage = m._overlay
		var force := OS.get_environment("SHOT_OUTCOME")  # (an outcome index: that one, not a random one)
		if force != "":  # (two 50/50 outcomes: a seed whose first roll lands on that one)
			for sd in 200:
				var r := RandomNumberGenerator.new()
				r.seed = sd
				if (r.randf() >= 0.5) == (int(force) == 1):
					m.run.rng.seed = sd
					break
		var bs0: Array = es0._btn_row.get_children().filter(func(c): return c is Button)
		(bs0[int(args[2])] as Button).pressed.emit()  # (as a click on that option's button)
		await t.create_timer(0.5).timeout
		t.root.get_texture().get_image().save_png("%s/%s_picked_0.5.png" % [out, id])
		await t.create_timer(5.5).timeout
		t.root.get_texture().get_image().save_png("%s/%s_picked.png" % [out, id])
		if args.size() > 3:  # (then: the result's button, and shots as it plays out)
			var es: EventStage = m._overlay
			var bs: Array = es._btn_row.get_children().filter(func(c): return c is Button)
			(bs[-1] as Button).pressed.emit()
			for k in 5:
				await t.create_timer(0.4).timeout
				t.root.get_texture().get_image().save_png("%s/%s_after_%d.png" % [out, id, k])
	t.quit()
