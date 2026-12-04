extends RefCounted



func _cast_spark(t: SceneTree, fs: FightScreen) -> void:
	var br := fs.fight as MarbleBridge
	br.m.hand.clear()
	br.m._uid += 1
	br.m.hand.append({"c": "F", "sym": "", "src": -1, "uid": br.m._uid, "frozen": false, "hidden": false})
	br._b_sync()
	fs._h_hud._sync_views()
	fs._h_hud._refresh_all()
	await t.create_timer(0.6).timeout
	fs._h_input._add_stock_index(0)
	await t.create_timer(0.4).timeout
	fs._h_input._on_cast()
	for k in 40:
		await t.create_timer(0.1).timeout
		if fs.phase == "spells" and not fs.busy:
			break
	var spark: SpellCard = null
	for c in fs._cards:
		if is_instance_valid(c) and String(c.spell.get("name", "")) == "Spark":
			spark = c
	print("phase ", fs.phase, " busy ", fs.busy, " spark ", spark, " charges ", spark.charges if spark else -1)
	if spark != null:
		fs._h_input._on_card_clicked(spark)


func run(t: SceneTree) -> void:
	var root: Window = t.root
	var out: String = OS.get_cmdline_user_args()[0]
	var save = root.get_node("SaveManager")
	save.use_test_file("user://real_hit_probe.json")
	save.data.settings["theme"] = "puppet"
	save.data.settings["clipfx_bignum"] = false
	var m: Main = load("res://scripts/main.gd").new()
	root.add_child(m)
	await t.create_timer(0.5).timeout
	m.start_run()
	await t.create_timer(0.5).timeout
	m._start_fight(["rolling_bear"])
	await t.create_timer(8.0).timeout
	var fs := m.current as FightScreen
	var v: EnemyView = fs._views.values()[0]
	var cr := v.creature
	print("rowy before cast ", fs._enemy_row.position.y)
	await _cast_spark(t, fs)
	for i in 200:
		await t.process_frame
		if not is_instance_valid(cr):
			break
		if i % 2 == 0:
			print("h%03d crlocal %s holder %s offs %.1f %.1f anchors %.2f %.2f lifted %s meta %s fly %s kids %s" % [i, cr.position, v._holder.position, cr.offset_top, cr.offset_bottom, cr.anchor_top, cr.anchor_bottom, v._lifted, v.enemy.get_meta("shown_flying", "none"), v.enemy.flying, v.get_children().map(func(c): return "%s:%s:%s" % [c.get_class(), c.position, c.size]) ])
		if i % 6 == 0:
			root.get_texture().get_image().save_jpg("%s/h_%03d.jpg" % [out, i], 0.85)
	await t.create_timer(2.5).timeout
	# a killing cast: its HP down to 1 first
	var e: EnemyState = fs.fight.enemies[0]
	var br := fs.fight as MarbleBridge
	var f0 = br.m.foes[0]
	f0.hp = 1
	br._b_sync()
	print("rowy before kill cast ", fs._enemy_row.position.y)
	await _cast_spark(t, fs)
	for i in 220:
		await t.process_frame
		if Engine.time_scale < 0.5:
			print("FROZEN at kill frame ", i)
		if i % 2 == 0:
			root.get_texture().get_image().save_jpg("%s/k_%03d.jpg" % [out, i], 0.85)
	print("dead ", e.is_dead(), " ko ", e.has_meta("ko_done"))
