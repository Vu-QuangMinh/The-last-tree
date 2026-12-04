extends RefCounted


func run(t: SceneTree) -> void:
	var root: Window = t.root
	var save = root.get_node("SaveManager")
	save.use_test_file("user://shop_zoom_probe.json")
	save.data.settings["theme"] = "puppet"
	var m: Main = load("res://scripts/main.gd").new()
	root.add_child(m)
	await t.create_timer(0.5).timeout
	m.start_run()
	await t.create_timer(3.0).timeout
	var stock := m.run.shop_stock(0.0)
	m._show_shop(stock)
	await t.create_timer(6.0).timeout
	var st: PuppetStage = (m.current as FightScreen).get_stage()
	print("rest ", st.scale, " ", st.position)
	var sh: ShopScreen = m._overlay
	for k in 40:
		if sh._intro_done and sh._arrived:
			break
		await t.create_timer(0.25).timeout
	print("ready ", sh._intro_done, " ", sh._arrived)
	sh._zoom_in()
	await t.create_timer(2.0).timeout
	print("zoomed ", st.scale)
	m._show_shop(stock, false)  # (as when coming back from a card choice)
	await t.create_timer(2.5).timeout
	print("rebuilt, still zoomed: stage ", st.scale, " world ", (m._overlay as ShopScreen)._world.scale)
	var sh2: ShopScreen = m._overlay
	sh2._zoom_out()
	await t.create_timer(2.5).timeout
	print("after zoom out ", st.scale, " ", st.position)
