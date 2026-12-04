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
		var what := String(shot).split(":", true, 1)[1]
		m._start_fight(Array(id.split("+")))
		await t.create_timer(5.0).timeout
		var fs: FightScreen = m.current
		root.warp_mouse(Vector2(1900, 1070))
		var br: MarbleBridge = fs.fight
		var e = br.alive()[0]
		if id.contains("+"):  # (each enemy attacks in turn: the spotlight moves on, the last one lingers)
			(func() -> void:
				for foe in br.alive():
					await fs._anim({"type": "attack", "enemy": foe, "n": int(what), "blocked": false})).call()
		elif what.begins_with("hex:"):  # (an enemy's curse on you, as the fight sends it: thrown, then its word)
			var w := what.substr(4)
			(func() -> void:
				await fs._anim({"type": "foe_hex", "enemy": e, "what": w})
				fs._anim({"type": "effect", "op": "curse", "eff": {"op": "curse", "n": 1, "what": w}, "targets": []})).call()
		elif what.begins_with("word:"):  # (an effect landing on an enemy: its word)
			fs._anim({"type": "effect", "op": what.substr(5), "eff": {"op": what.substr(5), "n": 2}, "targets": [e]})
		elif what.is_valid_int():
			fs._anim({"type": "attack", "enemy": e, "n": int(what), "blocked": false})
		else:
			fs._anim({"type": "enemy_move", "enemy": e, "kind": what, "move": {"kind": what, "n": 2}})
		for fr in (200 if id.contains("+") else 130):
			await t.process_frame
			if fr % 2 == 0:
				var img := root.get_texture().get_image()
				img.resize(960, 540)
				img.save_jpg("%s/%s_%s_f%03d.jpg" % [out, id.replace("+", "-"), what.replace(":", "-"), fr], 0.9)
		await t.create_timer(1.0).timeout
		print("SHOT ", id, " ", what, " ", EnemyFx.style_of(id))
