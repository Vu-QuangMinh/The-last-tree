extends RefCounted
## See tools/enemy_fx_shot.gd. Each shot: every other frame for ~2 s (<id>_<what>_fNN.jpg).

const SHOTS := ["rolling_bear:6", "ashling:4", "purple_slime:4", "stone_knight:12", "leech_bat:4", "storm_imp:5"]


func run(t: SceneTree) -> void:
	var root: Window = t.root
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var shots: Array = Array(args[1].split(",")) if args.size() > 1 else SHOTS
	var save = root.get_node("SaveManager")
	save.use_test_file("user://enemy_fx_shot.json")
	save.data.settings["theme"] = "puppet"
	var m: Main = load("res://scripts/main.gd").new()
	root.add_child(m)
	await t.create_timer(0.5).timeout
	m.start_run()
	await t.create_timer(0.5).timeout
	for shot in shots:
		var id := String(shot).split(":")[0]
		var what := String(shot).split(":")[1]
		m._start_fight([id])
		await t.create_timer(5.0).timeout
		var fs: FightScreen = m.current
		root.warp_mouse(Vector2(1900, 1070))
		var br: MarbleBridge = fs.fight
		var e = br.alive()[0]
		if what.is_valid_int():
			fs._anim({"type": "attack", "enemy": e, "n": int(what), "blocked": false})
		else:
			fs._anim({"type": "enemy_move", "enemy": e, "kind": what, "move": {"kind": what, "n": 2}})
		for fr in 130:
			await t.process_frame
			if fr % 2 == 0:
				var img := root.get_texture().get_image()
				img.resize(960, 540)
				img.save_jpg("%s/%s_%s_f%03d.jpg" % [out, id, what, fr], 0.9)
		await t.create_timer(1.0).timeout
		print("SHOT ", id, " ", what, " ", EnemyFx.style_of(id))
