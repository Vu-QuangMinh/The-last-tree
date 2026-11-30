extends RefCounted


func _shot(t: SceneTree, out: String, nm: String) -> void:
	t.root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, nm], 0.85)


func run(t: SceneTree) -> void:
	var root: Window = t.root
	var out: String = OS.get_cmdline_user_args()[0]
	var save = root.get_node("SaveManager")
	save.use_test_file("user://anti_break_shot.json")
	save.data.settings["theme"] = "puppet"
	var m: Main = load("res://scripts/main.gd").new()
	root.add_child(m)
	await t.create_timer(0.5).timeout
	m.start_run()
	await t.create_timer(0.5).timeout
	# 1: match the big move's pattern, chant, watch it break
	m._start_fight(["rolling_bear"])
	await t.create_timer(7.0).timeout
	var fs := m.current as FightScreen
	var br := fs.fight as MarbleBridge
	var f = br.m.foes[0]
	var pat := String(br.m.bigs[f].b.orbs) if br.m.bigs.has(f) else ""
	print("pattern ", pat, " left ", br.m.bigs[f].left if br.m.bigs.has(f) else -1)
	br.m.hand.clear()
	for c in pat:
		br.m._uid += 1
		br.m.hand.append({"c": c, "sym": "", "src": -1, "uid": br.m._uid, "frozen": false, "hidden": false})
	br._b_sync()
	fs._h_hud._sync_views()
	fs._h_hud._refresh_all()
	await t.create_timer(1.5).timeout
	for i in pat.length() - 1:
		fs._h_input._add_stock_index(i)
	await t.create_timer(0.8).timeout
	_shot(t, out, "a_partial")
	fs._h_input._add_stock_index(pat.length() - 1)
	await t.create_timer(0.8).timeout
	_shot(t, out, "b_full")
	fs._h_input._on_cast()
	await t.create_timer(3.0).timeout
	for k in 30:
		await t.create_timer(0.1).timeout
		_shot(t, out, "c_break_%02d" % k)
	await t.create_timer(4.0).timeout
	# 2: a big move going off
	m._start_fight(["rolling_bear"])
	await t.create_timer(7.0).timeout
	fs = m.current as FightScreen
	br = fs.fight as MarbleBridge
	fs._h_input._on_end_turn()
	await t.create_timer(6.0).timeout
	_shot(t, out, "d_next_turn")
	fs._h_input._on_end_turn()
	for k in 40:
		await t.create_timer(0.12).timeout
		_shot(t, out, "e_cast_%02d" % k)
