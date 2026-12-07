extends RefCounted
## Fisher's Fish on its stage: the gun, the tube, a right-colour hit, a wrong-colour hit (the fish speeds up).
func run(t: SceneTree) -> void:
	var root: Window = t.root
	var out: String = OS.get_cmdline_user_args()[0]
	var save = root.get_node("SaveManager")
	save.use_test_file("user://fish_gun_shot.json")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await t.create_timer(1.5).timeout
	main._test_event("elemental_fishing")
	await t.create_timer(3.0).timeout
	(main._overlay as EventStage)._choose(0)
	await t.create_timer(2.0).timeout
	(main._overlay as EventStage)._choose(0)  # (Enough talking)
	await t.create_timer(4.0).timeout
	var g: FishGame = main._overlay as FishGame
	print("game up: ", g != null)
	g.test_aim = Vector2(700, 300)
	await t.create_timer(0.3).timeout
	root.get_texture().get_image().save_png(out + "/fish_gun_0_rules.png")
	await t.create_timer(4.0).timeout
	root.get_texture().get_image().save_png(out + "/fish_gun_0_rules_later.png")
	g._start()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # (an off-screen, unfocused window stops drawing while the pointer is hidden)
	await t.create_timer(5.5).timeout
	g._fire(true)  # (right click: thrown away)
	await t.create_timer(0.15).timeout
	root.get_texture().get_image().save_png(out + "/fish_gun_1_throw.png")
	await t.create_timer(0.5).timeout
	for k in 3:  # right colour at the nearest fish's front orb
		var live: Array = g._fish.filter(func(fi): return fi.dead_t < 0.0 and fi.x < 1700.0 and fi.x > 300.0)
		if live.is_empty():
			await t.create_timer(1.0).timeout
			continue
		var f: Dictionary = live[0]
		g.test_aim = Vector2(f.x - 70.0, FishGame.LANES[f.lane])
		await t.process_frame
		await t.process_frame
		g._loaded = String(f.els[0])
		var before: int = f.els.size()
		g._fire()
		await t.create_timer(0.2).timeout
		root.get_texture().get_image().save_png(out + "/fish_gun_fly_%d.png" % k)
		await t.create_timer(0.4).timeout
		root.get_texture().get_image().save_png(out + "/fish_gun_hit_%d.png" % k)
		print("right colour: orbs ", before, " -> ", f.els.size())
		await t.create_timer(0.5).timeout
	var live2: Array = g._fish.filter(func(fi): return fi.dead_t < 0.0 and fi.x < 1700.0 and fi.x > 300.0)
	if not live2.is_empty():
		var f2: Dictionary = live2[0]
		g.test_aim = Vector2(f2.x - 70.0, FishGame.LANES[f2.lane])
		await t.process_frame
		await t.process_frame
		g._loaded = {"F": "W", "W": "A", "A": "F"}[String(f2.els[0])]
		var n: int = f2.els.size()
		g._fire()
		await t.create_timer(0.5).timeout
		print("wrong colour: orbs ", n, " -> ", f2.els.size(), " fast ", f2.fast)
		root.get_texture().get_image().save_png(out + "/fish_gun_wrong.png")
	t.quit()
