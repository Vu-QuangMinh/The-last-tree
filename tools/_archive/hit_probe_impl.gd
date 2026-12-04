extends RefCounted


func run(t: SceneTree) -> void:
	var root: Window = t.root
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var id: String = args[1] if args.size() > 1 else "rolling_bear"
	var save = root.get_node("SaveManager")
	save.use_test_file("user://hit_probe.json")
	save.data.settings["theme"] = "puppet"
	save.data.settings["clipfx_bignum"] = false
	var m: Main = load("res://scripts/main.gd").new()
	root.add_child(m)
	await t.create_timer(0.5).timeout
	m.start_run()
	await t.create_timer(0.5).timeout
	m._start_fight([id])
	await t.create_timer(7.0).timeout
	var fs := m.current as FightScreen
	var v: EnemyView = fs._views.values()[0]
	var cr := v.creature
	print("before pos ", cr.position, " scale ", cr.scale, " rot ", cr.rotation, " view ", v.position, " xf ", cr._art_xf)
	fs._h_anim._hit_juice(v, 10)
	for i in 30:
		await t.process_frame
		await t.process_frame
		print("f%02d pos %s scale %s rot %.3f view %s %s swing %.3f xf %s" % [i, cr.position, cr.scale, cr.rotation, v.position, v.scale, cr._swing_a, cr._art_xf.origin])
		if i % 3 == 0:
			root.get_texture().get_image().save_jpg("%s/h_%02d.jpg" % [out, i], 0.85)
	await t.create_timer(1.5).timeout
	# a killing blow: the swing it breaks in, and the pieces flying on
	var e: EnemyState = fs.fight.enemies[0]
	cr.hit_side = 1.0
	e.set_meta("hp", 0)
	e.elements.clear()
	fs._h_anim._hit_juice(v, 20)
	fs._h_anim._anim({"type": "enemy_dies", "enemy": e})
	for i in 24:
		await t.process_frame
		root.get_texture().get_image().save_jpg("%s/k_%02d.jpg" % [out, i], 0.85)
