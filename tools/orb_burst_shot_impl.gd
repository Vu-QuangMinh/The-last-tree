extends RefCounted
## (see orb_burst_shot.gd)


func run(t: SceneTree) -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else "user://orb_shots"
	DirAccess.make_dir_recursive_absolute(out)
	var bg := ColorRect.new()
	bg.color = Color(0.16, 0.12, 0.1)
	bg.size = Vector2(1920, 1080)
	t.root.add_child(bg)
	var r := RunState.new()
	r.setup(SpellDB.load_from("res://data/spells.json"), ["fire_ball"], [], 3)
	r.spellbook = ["primitive_engine"]
	r.card_levels["primitive_engine"] = 1
	var o := ShortenOverlay.new()
	o.run = r
	o.card_id = "primitive_engine"
	t.root.add_child(o)
	for i in 20:
		await t.process_frame
	t.root.get_texture().get_image().save_png("%s/orb_0_pick.png" % out)
	o._pick(1)
	var at := [0.35, 0.8, 1.15, 1.38, 1.47, 1.6, 1.85, 2.4]
	var start := Time.get_ticks_msec() / 1000.0
	for k in at.size():
		while Time.get_ticks_msec() / 1000.0 - start < at[k]:
			await t.process_frame
		t.root.get_texture().get_image().save_png("%s/orb_%d_%03d.png" % [out, k + 1, int(at[k] * 100)])
	print("pattern now: ", r.spell("primitive_engine").pattern, " shorts ", r.shorts)
	t.quit()
