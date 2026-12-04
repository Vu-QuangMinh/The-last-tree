extends RefCounted
## See tools/infuse_place_shot.gd: a chant of two marbles, a Star waiting to be placed; it rises off the card, then is
## put at the front; frames before, waiting, and after (and the chant the fight holds).


func run(t: SceneTree) -> void:
	var root: Window = t.root
	var out: String = OS.get_cmdline_user_args()[0]
	var save = root.get_node("SaveManager")
	save.use_test_file("user://infuse_place_shot.json")
	save.data.settings["theme"] = "puppet"
	var m: Main = load("res://scripts/main.gd").new()
	root.add_child(m)
	await t.create_timer(0.5).timeout
	m.start_run()
	await t.create_timer(0.5).timeout
	m._start_fight(["ashling"])
	await t.create_timer(5.0).timeout
	var fs: FightScreen = m.current
	var br: MarbleBridge = fs.fight
	var mf = br.m
	mf.chanted = true
	mf.chant = [{"c": "F", "sym": "", "src": -1, "uid": 9001}, {"c": "W", "sym": "", "src": -1, "uid": 9002}]
	fs.phase = "spells"
	br._b_sync()
	fs._h_hud._refresh_all()
	mf.pending_place.append({"c": "A", "sym": "star", "src": -1, "uid": 9003})
	(func() -> void: await br._place_pending(br.loadout[0])).call()
	await t.create_timer(1.6).timeout
	root.get_texture().get_image().save_jpg(out + "/i1_waiting.jpg", 0.9)
	fs._chant_done.emit(0)
	for k in 16:  # (the chant sung again: a frame every 0.15 s)
		await t.create_timer(0.15).timeout
		root.get_texture().get_image().save_jpg(out + "/i2_placed_%02d.jpg" % k, 0.9)
	print("INFUSE chant=", "".join(mf.chant_letters()), " pending=", mf.pending_place.size())
