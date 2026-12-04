extends RefCounted


func _cast(t: SceneTree, fs: FightScreen, pat: String, name: String) -> void:
	var br := fs.fight as MarbleBridge
	br.m.hand.clear()
	for c in pat:
		br.m._uid += 1
		br.m.hand.append({"c": c, "sym": "", "src": -1, "uid": br.m._uid, "frozen": false, "hidden": false})
	br._b_sync()
	fs._h_hud._sync_views()
	fs._h_hud._refresh_all()
	await t.create_timer(0.6).timeout
	for i in pat.length():
		fs._h_input._add_stock_index(0)
		await t.create_timer(0.15).timeout
	fs._h_input._on_cast()
	for k in 40:
		await t.create_timer(0.1).timeout
		if fs.phase == "spells" and not fs.busy:
			break
	for c in fs._cards:
		if is_instance_valid(c) and String(c.spell.get("name", "")) == name:
			fs._h_input._on_card_clicked(c)
			return
	print("no card ", name)


func _play(fs: FightScreen, ev: Dictionary, hit: Dictionary) -> void:
	await fs._anim(ev)
	await fs._anim(hit)


func run(t: SceneTree) -> void:
	var root: Window = t.root
	var out: String = OS.get_cmdline_user_args()[0]
	var save = root.get_node("SaveManager")
	save.use_test_file("user://water_gun_probe.json")
	save.data.settings["theme"] = "puppet"
	save.data.settings["clipfx_bignum"] = false
	var m: Main = load("res://scripts/main.gd").new()
	root.add_child(m)
	await t.create_timer(0.5).timeout
	m.start_run()
	await t.create_timer(0.5).timeout
	m.run.loadout = ["spark", "splash", "water_gun"]
	m.run.spellbook = m.run.loadout.duplicate()
	m._start_fight(["rolling_bear"])
	await t.create_timer(8.0).timeout
	var fs := m.current as FightScreen
	var br := fs.fight as MarbleBridge
	var cid := "water_gun"
	var c := MarbleCards.card(cid)
	var fx := MarblesFight.fx_of(c)
	var foes: Array = br.alive()
	var sp: Dictionary = m.run.spell(cid)
	var shows := MarbleBridge.cast_shows(cid, sp, fx, [foes[0]], MarbleBridge.is_big(c.get("p", {}), String(sp.get("pattern", ""))), [], {"hits": 1, "bag": []})
	var ev: Dictionary = shows[1]
	var card: SpellCard = null
	for cc in fs._cards:
		if is_instance_valid(cc) and String(cc.spell.get("name", "")) == "Water Gun":
			card = cc
	ev["from_pos"] = card.get_global_rect().get_center()
	CardFx._last.erase(cid)
	_play(fs, ev, {"type": "effect", "op": String(fx.op), "eff": shows[1].eff, "targets": [foes[0]]})
	for i in 130:
		await t.process_frame
		if i % 3 == 0:
			root.get_texture().get_image().save_jpg("%s/w_%03d.jpg" % [out, i], 0.85)
