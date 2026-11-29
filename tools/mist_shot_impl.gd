extends RefCounted
## See tools/mist_shot.gd.


func run(t: SceneTree) -> void:
	var root: Window = t.root
	var out: String = OS.get_cmdline_user_args()[0]
	var save = root.get_node("SaveManager")
	save.use_test_file("user://mist_shot.json")
	save.data.settings["theme"] = "puppet"
	var m: Main = load("res://scripts/main.gd").new()
	root.add_child(m)
	await t.create_timer(0.5).timeout
	m.start_run()
	await t.create_timer(0.5).timeout
	m._start_fight(["iceling", "zephling", "ashling"])
	await t.create_timer(6.0).timeout
	var fs: FightScreen = m.current
	root.warp_mouse(Vector2(1900, 1070))
	for kind in ["heal", "shield"]:
		fs._h_anim._you_juice(kind, 6)
		for fr in 90:
			await t.process_frame
			if fr % 6 == 0:
				var img := root.get_texture().get_image()
				img.save_jpg("%s/%s_f%02d.jpg" % [out, kind, fr], 0.9)
		await t.create_timer(0.8).timeout
