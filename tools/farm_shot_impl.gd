extends RefCounted
## (see farm_shot.gd)
var out := ""


func _shot(t: SceneTree, name: String) -> void:
	await t.process_frame
	t.root.get_texture().get_image().save_png("%s/farm_%s.png" % [out, name])


func _shoot(g: FarmGame, at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = at
	g._gui_input(e)


func run(t: SceneTree) -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if not args.is_empty() else "user://farm"
	DirAccess.make_dir_recursive_absolute(out)
	var save = t.root.get_node("SaveManager")
	save.use_test_file("user://farm_shot_save.json")
	var m = load("res://scripts/main.gd").new()
	t.root.add_child(m)
	await t.create_timer(0.5).timeout
	m.start_run()
	await t.create_timer(0.5).timeout
	m._overlay.chosen.emit(0)
	await t.create_timer(4.0).timeout
	var ev := MapEvents.get_event("farmer_farm")
	m._events._show_event(ev)
	for s in [0.15, 0.35, 0.7]:
		await t.create_timer(0.2 if s < 0.3 else 0.3).timeout
		await _shot(t, "0_enter_%s" % s)
	await t.create_timer(5.0).timeout
	await _shot(t, "1_open")
	m._events._farm_game(ev)
	await t.create_timer(6.0).timeout
	var g: FarmGame = null
	for n in t.root.find_children("*", "FarmGame", true, false):
		g = n
	var shots := 0
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 6000 and g != null:
		await t.process_frame
		for h in g._heads:
			if h.dead_t < 0.0 and h.age > 0.3 and h.kind != "hobgoblin":
				var box: Rect2 = g._art_rect(h, UiSkin.tex("event_%s_head" % h.kind))
				_shoot(g, box.position + box.size * Vector2(0.5, 0.3))
				shots += 1
				await t.process_frame
				await _shot(t, "2_hit_%d_a" % shots)
				await t.create_timer(0.1).timeout
				await _shot(t, "2_hit_%d_b" % shots)
				await t.create_timer(0.25).timeout
				await _shot(t, "2_hit_%d_c" % shots)
				break
		if shots >= 4:
			break
	print("shots ", shots, " score ", g._score if g else {})
	print(m.run.farm_reward(30, 4, 1).text)
	t.quit()
