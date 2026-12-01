extends RefCounted


func _shot(t: SceneTree, out: String, nm: String) -> void:
	t.root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, nm], 0.85)


func run(t: SceneTree) -> void:
	var root: Window = t.root
	var out: String = OS.get_cmdline_user_args()[0]
	var save = root.get_node("SaveManager")
	save.use_test_file("user://arrive_shot.json")
	save.data.settings["theme"] = "puppet"
	var m: Main = load("res://scripts/main.gd").new()
	root.add_child(m)
	await t.create_timer(0.5).timeout
	m.start_run()
	await t.create_timer(4.0).timeout
	_shot(t, out, "a_map")
	var fs := m.current as FightScreen
	for c in fs.get_children():
		if c is BackpackButton:
			print("backpack visible ", c.visible)
			c.pressed.emit()
	await t.create_timer(1.0).timeout
	_shot(t, out, "b_backpack")
	if is_instance_valid(m._book_overlay):
		m._book_overlay.closed.emit()
	await t.create_timer(0.5).timeout
	if OS.get_environment("ARRIVE_ROOMS") != "":
		m._show_shop(m.run.shop_stock(0.0))
		await t.create_timer(5.0).timeout
		_shot(t, out, "d_shop")
		m._events._show_event(MapEvents.get_event("well"))
		await t.create_timer(5.0).timeout
		_shot(t, out, "e_event")
		return
	m._show_loadout(m.run.encounter_ids())
	for i in 56:
		await t.create_timer(0.15).timeout
		_shot(t, out, "c_%02d" % i)
	print("current ", m.current, " overlay ", m._overlay)
	if OS.get_environment("ARRIVE_WIN") != "":
		var f2 := m.current as FightScreen
		f2.fight.set("won", true)
		f2.fight.set("over", true)
		f2._h_anim._finish()
		for i in 30:
			await t.create_timer(0.15).timeout
			_shot(t, out, "w_%02d" % i)
