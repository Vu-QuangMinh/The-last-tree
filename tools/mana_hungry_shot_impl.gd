extends RefCounted
## See tools/mana_hungry_shot.gd. Each fight: a picture at its start (fight_<k>.jpg); the Bramble Matron's also after
## her first turn, with your cards locked (fight_<k>_locks.jpg).

const FIGHTS_ALL := [["purple_slime", "green_slime", "yellow_slime"], ["bramble_back"], ["mirror_fairy"], ["greenseer"],
	["winged_tortoise"], ["bramble_matron"], ["invoker"], ["triplet_fire", "triplet_water", "triplet_air"]]


var FIGHTS: Array = []


func run(t: SceneTree) -> void:
	FIGHTS = FIGHTS_ALL if OS.get_environment("MH_DEBUG") == "" else [["mirror_fairy"], ["bramble_matron"]]
	if OS.get_environment("MH_SEQ") != "":  # (frames of a fight's start: the enemies come up with their intentions)
		FIGHTS = [["triplet_fire", "triplet_water", "triplet_air"]] if OS.get_environment("MH_SEQ") == "1" else [Array(OS.get_environment("MH_SEQ").split(","))]
	var root: Window = t.root
	var out: String = OS.get_cmdline_user_args()[0]
	var save = root.get_node("SaveManager")
	save.use_test_file("user://mana_hungry_shot.json")
	save.data.settings["theme"] = "puppet"
	var m: Main = load("res://scripts/main.gd").new()
	root.add_child(m)
	await t.create_timer(0.5).timeout
	m.start_run()
	await t.create_timer(0.5).timeout
	if OS.get_environment("MH_TICKETS") != "":  # (two tickets in your slots: where they stand in a fight)
		for k2 in 2:
			m.run.gain_ticket(Tickets.random(m.run.rng, []))
	var k := 0
	for ids in FIGHTS:
		m._start_fight(ids)
		if OS.get_environment("MH_SEQ") != "":
			for fr in 36:
				await t.create_timer(0.25).timeout
				root.get_texture().get_image().save_jpg("%s/seq_%02d.jpg" % [out, fr], 0.85)
		await t.create_timer(6.0).timeout
		root.warp_mouse(Vector2(1900, 1070))
		await t.create_timer(0.3).timeout
		root.get_texture().get_image().save_jpg("%s/fight_%d.jpg" % [out, k], 0.9)
		if OS.get_environment("MH_DEBUG") != "":
			for v in (m.current as FightScreen)._views.values():
				for c in v._anti_cards:
					if is_instance_valid(c):
						print("CARD ", v.enemy.id, " ", c.get_global_rect(), " vis=", c.is_visible_in_tree(), " mod=", c.modulate, " viewmod=", v.modulate, " z=", c.z_index)
		if "bramble_matron" in ids:
			var br := (m.current as FightScreen).fight as MarbleBridge
			br.m.end_turn()
			br._b_show(br.m.snap())
			br._b_sync()
			(m.current as FightScreen)._h_hud._refresh_all()
			await t.create_timer(1.0).timeout
			root.get_texture().get_image().save_jpg("%s/fight_%d_locks.jpg" % [out, k], 0.9)
		k += 1
