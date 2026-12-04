extends RefCounted


func run(t: SceneTree) -> void:
	var root: Window = t.root
	var args := OS.get_cmdline_user_args()
	var dir: String = args[0] if args.size() > 0 else "C:/temp"
	var save = root.get_node("SaveManager")
	save.use_test_file("user://card_row_shot.json")
	save.data.settings["theme"] = args[1] if args.size() > 1 else "new_ui"
	var gd = root.get_node("GameData")
	var ids := ["tailwind", "flame_lash", "hush_of_rain", "updraft", "ember", "droplet", "whisper", "fire_ball"]
	for count in [3, 5, 8]:
		var rs := RunState.new()
		rs.setup(gd.db, save.unlocked_spells(), save.unlocked_artifacts(), 42)
		rs.loadout = ids.slice(0, count).filter(func(id): return not gd.db.get_spell(id).is_empty())
		for id in save.unlocked_spells():  # (the names above that are gone from the game: the row is filled up with spells there are)
			if rs.loadout.size() < count and not (id in rs.loadout):
				rs.loadout.append(id)
		var f := rs.make_fight(["greenseer"])
		var fs := FightScreen.new()
		fs.setup(rs, f)
		root.add_child(fs)
		await t.create_timer(4.0).timeout
		root.get_texture().get_image().save_png("%s/cards_%d.png" % [dir, count])
		var xs := []
		for c in fs._cards:
			var r: Rect2 = c.get_global_rect()
			xs.append("%d-%d" % [roundi(r.position.x), roundi(r.end.x)])
		print("%d cards: %s" % [count, " ".join(xs)])
		if fs._cards.size() > 1:  # (the second card as under the mouse: it grows to its full size)
			fs._h_anim._card_zoom(fs._cards[1], true)
			await t.create_timer(0.5).timeout
			root.get_texture().get_image().save_png("%s/cards_%d_hover.png" % [dir, count])
			fs._h_anim._card_zoom(fs._cards[1], false)
			if UiSkin.is_carnival() and fs.fight.player.stock.size() > 1:  # (two marbles into the chant row: the button says Clear; one back: the jar takes it)
				fs._h_input._add_stock_index(0)
				await t.create_timer(0.6).timeout
				fs._h_input._add_stock_index(1)
				await t.create_timer(1.5).timeout
				root.get_texture().get_image().save_png("%s/cards_%d_chant.png" % [dir, count])
				print("button: ", fs._end_btn.text, " chant ", fs.chant_idx)
				fs._h_input._clear_chant()
				await t.create_timer(2.0).timeout
				root.get_texture().get_image().save_png("%s/cards_%d_back.png" % [dir, count])
				print("button after clear: ", fs._end_btn.text)
		fs.queue_free()
		await t.process_frame
	t.quit()
