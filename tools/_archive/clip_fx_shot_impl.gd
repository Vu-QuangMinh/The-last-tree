extends RefCounted

const SHOTS := {"wash": [0.1], "tint_spots": [0.5], "lit": [0.06], "deep": [0.5], "sigil": [0.15, 0.45], "shapes": [0.12],
	"dome": [0.3, 0.75], "wipe": [0.15], "bignum": [0.3], "broken": [0.25], "flush": [0.18], "outline": [0.3], "banner": [0.45]}


func run(t: SceneTree) -> void:
	var root: Window = t.root
	var out: String = OS.get_cmdline_user_args()[0]
	var save = root.get_node("SaveManager")
	save.use_test_file("user://clip_fx_shot.json")
	save.data.settings["theme"] = "puppet"
	var m: Main = load("res://scripts/main.gd").new()
	root.add_child(m)
	await t.create_timer(0.5).timeout
	m.start_run()
	await t.create_timer(0.5).timeout
	m._start_fight(["rolling_bear"])
	await t.create_timer(7.0).timeout
	var fs := m.current as FightScreen
	var lab: ShowFx = null
	for c in fs.get_children():
		if c is ShowFx:
			lab = c
	t.root.get_texture().get_image().save_jpg("%s/00_base.jpg" % out, 0.85)
	for key: String in SHOTS:
		lab._preview_el = 0 if key != "banner" else 1
		lab.preview(key)
		var tt := 0.0
		for i in SHOTS[key].size():
			var at: float = SHOTS[key][i]
			await t.create_timer(at - tt).timeout
			tt = at
			t.root.get_texture().get_image().save_jpg("%s/%s_%d.jpg" % [out, key, i], 0.85)
		await t.create_timer(2.2).timeout
	lab._toggle_panel()
	await t.create_timer(0.3).timeout
	t.root.get_texture().get_image().save_jpg("%s/zz_panel.jpg" % out, 0.85)
