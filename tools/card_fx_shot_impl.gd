extends RefCounted
## See tools/card_fx_shot.gd. Each card: a frame before (<id>_base.jpg) and every other frame of its effect (<id>_fNN.jpg).

const IDS := ["spark", "paper_cut", "hail", "laser_beam", "heat_wave", "moth_to_flame", "splash", "heed_my_call",
	"steam_engine", "bite", "fire_storm", "chosen_one"]


func run(t: SceneTree) -> void:
	var root: Window = t.root
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var ids: Array = Array(args[1].split(",")) if args.size() > 1 else IDS
	var save = root.get_node("SaveManager")
	save.use_test_file("user://card_fx_shot.json")
	save.data.settings["theme"] = "puppet"
	var m: Main = load("res://scripts/main.gd").new()
	root.add_child(m)
	await t.create_timer(0.5).timeout
	m.start_run()
	await t.create_timer(0.5).timeout
	m._start_fight(["iceling", "zephling", "ashling"])
	await t.create_timer(6.0).timeout
	var fs: FightScreen = m.current
	root.warp_mouse(Vector2(1900, 1070))  # (no hover tooltips in the pictures)
	fs.get_viewport().gui_release_focus()
	var br: MarbleBridge = fs.fight
	for id in ids:
		var c := MarbleCards.card(String(id))
		var fx := MarblesFight.fx_of(c)
		if fx.is_empty():
			fx = {"op": "passive", "to": "you", "n": 1}
		var targets := []
		match String(fx.to):
			"foe": targets = [br.alive()[int(OS.get_environment("SHOT_TARGET")) if OS.get_environment("SHOT_TARGET") != "" else 1]]
			"all": targets = br.alive()
		var eff := {"op": String(fx.op), "n": int(fx.n), "target": "self" if String(fx.to) == "you" else "target"}
		var sp: Dictionary = br.loadout[0]
		var base := root.get_texture().get_image()
		base.resize(960, 540)
		base.save_jpg("%s/%s_base.jpg" % [out, id], 0.9)
		var info := {"hits": 3, "bag": br.m.mrun.bag.map(func(mb): return String(mb.get("c", "F")))}
		if String(id) == "glass_cannon":  # (no chant on screen here: three marbles where the chant row is)
			var cr: Vector2 = fs._chant_row.get_global_rect().position + Vector2(40, 30)
			info["chant"] = [[cr, "F"], [cr + Vector2(60, 0), "W"], [cr + Vector2(120, 0), "A"]]
		if String(id) == "thunderstorm":  # (the cast, then the cloud strikes twice)
			fs._anim({"type": "spell_effect", "op": "passive", "eff": eff, "targets": [], "spell": sp, "from_artifact": "", "drawn": [], "card": "thunderstorm", "info": info})
			(func() -> void:
				await t.create_timer(0.9).timeout
				fs._anim({"type": "thunder", "enemy": br.alive()[1]})
				await t.create_timer(0.6).timeout
				fs._anim({"type": "thunder", "enemy": br.alive()[0]})).call()
		elif OS.get_environment("SHOT_CAST") != "":  # (the whole cast: the card's wind-up, then its effect)
			var c0: SpellCard = fs._cards[0] if not fs._cards.is_empty() else null
			var sp0: Dictionary = c0.spell if c0 != null else sp
			fs._anim({"type": "spell", "spell": sp0, "big": OS.get_environment("SHOT_BIG") != ""})
			var tg := targets
			(func() -> void:
				await t.create_timer(0.4).timeout
				fs._anim({"type": "spell_effect", "op": String(fx.op), "eff": eff, "targets": tg, "spell": sp0, "from_artifact": "", "drawn": [], "card": String(id), "info": info, "big": OS.get_environment("SHOT_BIG") != ""})).call()
		else:
			fs._anim({"type": "spell_effect", "op": String(fx.op), "eff": eff, "targets": targets, "spell": sp, "from_artifact": "", "drawn": [], "card": String(id), "info": info})
		for fr in (int(OS.get_environment("SHOT_FRAMES")) if OS.get_environment("SHOT_FRAMES") != "" else 84):  # (every other frame for ~1.4 s: tools pick the frames where most is happening)
			await t.process_frame
			if fr % 2 == 0:
				var img := root.get_texture().get_image()
				img.resize(960, 540)
				img.save_jpg("%s/%s_f%02d.jpg" % [out, id, fr], 0.9)
		await t.create_timer(1.0).timeout
		print("SHOT ", id, " ", CardFx.family(String(id)))
