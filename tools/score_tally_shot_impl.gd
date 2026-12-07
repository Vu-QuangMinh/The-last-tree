extends RefCounted
func run(t: SceneTree) -> void:
	var root: Window = t.root
	var out: String = OS.get_cmdline_user_args()[0]
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await t.create_timer(1.5).timeout
	var done := [false]
	var go := func():
		await ScoreTally.play(main.overlay_layer, "The Catch", [
			{"label": "Small fish", "icon": "event_fish_clownfish", "count": 9, "each": 1},
			{"label": "Medium fish", "icon": "event_fish_swordfish", "count": 4, "each": 3},
			{"label": "Big fish", "icon": "event_fish_whale", "count": 2, "each": 5}], "points", 6)
		done[0] = true
	go.call()
	for s in [0.6, 1.6, 3.0, 4.5, 7.0]:
		await t.create_timer(s - (0.0 if s == 0.6 else 0.0)).timeout
		root.get_texture().get_image().save_png("%s/tally_%s.png" % [out, s])
	var tally: ScoreTally = main.overlay_layer.get_child(main.overlay_layer.get_child_count() - 1)
	tally._click()
	await t.create_timer(0.5).timeout
	print("tally closed: ", done[0])
	t.quit()
