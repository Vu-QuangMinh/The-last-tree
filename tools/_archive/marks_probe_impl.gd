extends RefCounted


func _shot(t: SceneTree, out: String, nm: String) -> void:
	t.root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, nm], 0.85)


func run(t: SceneTree) -> void:
	var root: Window = t.root
	var out: String = OS.get_cmdline_user_args()[0]
	var save = root.get_node("SaveManager")
	save.use_test_file("user://marks_probe.json")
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
	var caster = load("res://tools/real_hit_probe_impl.gd").new()
	await caster._cast_spark(t, fs)
	await t.create_timer(2.5).timeout
	_shot(t, out, "a_scorch")
	# a card held: the magnified copy under the mouse, toward its right side
	var card: SpellCard = fs._cards[1]
	var r := card.get_global_rect()
	root.warp_mouse(r.position + Vector2(r.size.x * 0.9, r.size.y * 0.5))
	await t.process_frame
	card._on_hover(true)
	await t.create_timer(0.6).timeout
	print("hover_off ", SpellCard.hover_off, " zoom ", card._zoom)
	_shot(t, out, "b_held")
	card._on_hover(false)
	card.aiming = true
	root.warp_mouse(card.get_global_rect().get_center() + Vector2(500, -400))
	await t.create_timer(0.6).timeout
	_shot(t, out, "b_aim")
	card.aiming = false
	root.warp_mouse(Vector2(960, 300))
	await t.create_timer(0.3).timeout
	fs._h_input._on_end_turn()
	for i in 40:
		await t.create_timer(0.1).timeout
		_shot(t, out, "c_%02d" % i)
	await t.create_timer(3.0).timeout
	var br := fs.fight as MarbleBridge
	br.m.foes[0].hp = 1
	br._b_sync()
	await caster._cast_spark(t, fs)
	await t.create_timer(2.0).timeout
	_shot(t, out, "d_splinters")
