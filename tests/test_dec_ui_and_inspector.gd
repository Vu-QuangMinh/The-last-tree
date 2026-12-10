extends TestCase
## Regression tests for Dec 9 / Dec 9 arc HUD adjustments (ticket overlay, slot machine lamps/funnel/lever),
## plain colored basic orbs, and the F9 ObjectInspector tool.


func test_dec_machine_specs_funnel_right_and_lever_touching() -> void:
	for spec in [DecHud.MACHINE_SPECS[9] as Dictionary, DecHud.MACHINE_SPEC_DEC9_ARC]:
		var body: Rect2 = spec["body"] as Rect2
		var funnel: Rect2 = spec["funnel"] as Rect2
		var hub: Rect2 = spec["lever_hub"] as Rect2
		var stick: Rect2 = spec["lever_stick"] as Rect2
		assert_true(hub.position.x < body.end.x + 8.0, "Dec 9 lever_hub sits at body right wall")
		assert_true(stick.position.x > body.end.x, "Dec 9 lever_stick clears body right wall")
		assert_true(funnel.get_center().x > body.get_center().x, "Dec 9 funnel sits right of body center")
		assert_true(funnel.end.x <= body.end.x, "Dec 9 funnel stays within body roof right edge")


func test_ticket_bar_hides_faint_outline_on_dec_themes() -> void:
	var orig: String = UiSkin.theme_id()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var holder := Control.new()
	tree.root.add_child(holder)

	var live_count := func(n: Node) -> int:
		var k := 0
		for ch in n.get_children():
			if not ch.is_queued_for_deletion():
				k += 1
		return k

	var r := RunState.new()
	r.tickets = []
	UiSkin.set_theme("dec_9")
	var bar := TicketBar.new()
	holder.add_child(bar)
	bar._rebuild(r)
	assert_eq(live_count.call(bar), 0, "Dec theme hides faint 2-ticket overlay outlines")

	r.tickets = ["discount"]
	bar._rebuild(r)
	assert_eq(live_count.call(bar), 1, "Dec theme still renders owned TicketView")

	UiSkin.set_theme("new_ui")
	r.tickets = []
	bar._rebuild(r)
	assert_eq(live_count.call(bar), Tickets.SLOTS, "New UI keeps empty ticket outlines")

	holder.free()
	UiSkin.set_theme(orig)


func test_slot_machine_lamps_always_visible_chase_and_flash() -> void:
	var orig: String = UiSkin.theme_id()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var holder := Control.new()
	tree.root.add_child(holder)

	UiSkin.set_theme("dec_9")
	NewUiLayout.use(true)
	var m := SlotMachine.new()
	m.straight = true
	m.build()
	holder.add_child(m.front)

	assert_eq(m._lamps.size(), 8, "Dec 9 slot machine has 8 lamps")
	assert_eq(m._lamp_glows.size(), 8, "Dec 9 slot machine has 8 additive lamp glows")
	for i in m._lamps.size():
		var l: TextureRect = m._lamps[i] as TextureRect
		var g: TextureRect = m._lamp_glows[i] as TextureRect
		assert_true(l.texture != null, "Lamp %d texture always present at rest" % i)
		assert_true(not g.visible, "Lamp %d glow hidden at rest" % i)

	m.set_lamps(true)
	for i in m._lamps.size():
		var g2: TextureRect = m._lamp_glows[i] as TextureRect
		assert_true(g2.visible, "Lamp %d glow visible when lit" % i)

	m._chase_start(2.0)
	assert_true(m._chase_tw != null and m._chase_tw.is_valid(), "Chase tween starts cleanly")
	var fdur: float = m._flash()
	assert_near(fdur, 0.60, 0.01, "3 simultaneous flashes take 0.60s")
	assert_true(m._flash_tw != null and m._flash_tw.is_valid(), "Flash tween starts cleanly")

	var body: Rect2 = DecHud.MACHINE_SPECS[9]["body"] as Rect2
	var body_center_x: float = m._to_local(body.get_center()).x
	assert_true(m.funnel_top_mouth().x > body_center_x, "Funnel mouth is on the right side of cabinet")

	m._chase_stop()
	if m._flash_tw != null and m._flash_tw.is_valid():
		m._flash_tw.kill()
	m.back.free()
	m.behind.free()
	m.over.free()
	holder.free()
	UiSkin.set_theme(orig)
	NewUiLayout.use(UiSkin.is_console())


func test_basic_orbs_use_plain_color_textures() -> void:
	var orig: String = UiSkin.theme_id()
	UiSkin.set_theme("dec_9")
	for el in ["F", "W", "A", "?"]:
		assert_true(StudioCardData.orb_plain_tex(el) != null, "StudioCardData.orb_plain_tex(%s) exists" % el)
	assert_true(UiSkin.tex("essence_fire_plain") != null, "UiSkin finds essence_fire_plain")
	assert_true(UiSkin.tex("essence_water_plain") != null, "UiSkin finds essence_water_plain")
	assert_true(UiSkin.tex("essence_wind_plain") != null, "UiSkin finds essence_wind_plain")
	var inline_f: String = Keywords._element_pic("F", 22)
	assert_true(inline_f.contains("essence_fire_plain.png"), "Keywords inline Fire orb uses plain colored orb")
	UiSkin.set_theme(orig)


func test_object_inspector_f9_pause_select_move_resize_undo() -> void:
	assert_true(InputMap.has_action("dev_object_inspector"), "dev_object_inspector action registered in InputMap")
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var was_paused: bool = tree.paused
	tree.paused = false

	var layer := CanvasLayer.new()
	layer.layer = 10
	tree.root.add_child(layer)

	var box := ColorRect.new()
	box.name = "TestBox"
	box.position = Vector2(400.0, 300.0)
	box.size = Vector2(100.0, 80.0)
	layer.add_child(box)

	var comp := PanelContainer.new()
	comp.name = "TestCompound"
	comp.position = Vector2(700.0, 300.0)
	comp.size = Vector2(120.0, 90.0)
	var child_lbl := Label.new()
	child_lbl.text = "Hello"
	comp.add_child(child_lbl)
	layer.add_child(comp)

	ObjectInspector.toggle(layer)
	assert_true(ObjectInspector.is_open(), "ObjectInspector opens via toggle")
	assert_true(tree.paused, "ObjectInspector pauses scene tree")
	var ins: ObjectInspector = ObjectInspector.current()

	ins._on_catcher_press(Vector2(450.0, 340.0))
	assert_eq(ins._sel, box, "Left click selects TestBox under cursor")

	ins.nudge_selected(Vector2(10.0, -5.0))
	assert_eq(box.position, Vector2(410.0, 295.0), "Arrow nudge moves object by exact delta")

	var center_before: Vector2 = ObjectInspector._screen_rect(box).get_center()
	ins.resize_selected(1.2)
	assert_near(box.size.x, 120.0, 0.1, "Scroll resize scales leaf Control width")
	assert_near(box.size.y, 96.0, 0.1, "Scroll resize scales leaf Control height")
	var center_after: Vector2 = ObjectInspector._screen_rect(box).get_center()
	assert_near(center_after.x, center_before.x, 0.2, "Resize keeps screen center X fixed")
	assert_near(center_after.y, center_before.y, 0.2, "Resize keeps screen center Y fixed")

	ins.undo_last()
	assert_near(box.size.x, 100.0, 0.1, "Undo restores size")
	assert_near(box.position.x, 410.0, 0.1, "Undo restores position")

	ins.reset_selected()
	assert_eq(box.position, Vector2(400.0, 300.0), "Reset restores original position")
	assert_eq(box.size, Vector2(100.0, 80.0), "Reset restores original size")

	ins.select_node(comp)
	var comp_c0: Vector2 = ObjectInspector._screen_rect(comp).get_center()
	ins.resize_selected(1.1)
	assert_near(comp.scale.x, 1.1, 0.01, "Compound Control resizes via scale")
	var comp_c1: Vector2 = ObjectInspector._screen_rect(comp).get_center()
	assert_near(comp_c1.x, comp_c0.x, 0.5, "Compound resize keeps screen center X fixed")
	assert_near(comp_c1.y, comp_c0.y, 0.5, "Compound resize keeps screen center Y fixed")

	ObjectInspector.toggle(layer)
	assert_true(not tree.paused, "Closing ObjectInspector restores unpaused tree")
	if is_instance_valid(ins):
		ins.free()
	layer.free()
	tree.paused = was_paused


func test_dec9_theme_assets_and_layout() -> void:
	var orig: String = UiSkin.theme_id()
	assert_true("dec_9" in UiSkin.OPTIONS, "dec_9 registered in UiSkin.OPTIONS")
	assert_true("Dec 9" in UiSkin.LABELS, "Dec 9 registered in UiSkin.LABELS")
	UiSkin.set_theme("dec_9")
	assert_true(UiSkin.is_dec(), "dec_9 activates is_dec()")
	assert_true(UiSkin.is_dec9(), "dec_9 activates is_dec9()")
	assert_eq(UiSkin.dec_index(), 9, "dec_9 has dec_index == 9")
	NewUiLayout.use(true)
	assert_eq(NewUiLayout.ART_COLS, 5, "Dec 9 has 5 artifact columns")
	assert_true(NewUiLayout.MOUTH_X < 0.0, "Dec 9 marble outlet hole sits on left of Bag tray")
	assert_true(DecHud.MACHINE_SPECS.has(9), "DecHud has MACHINE_SPECS[9]")
	for tex_name in [
		"dec_left_panel", "dec_right_panel", "dec_light_string", "dec_btn_menu", "dec_card_slot",
		"dec_chant_strip", "dec_bag_tray", "dec_ticket_box", "dec_art_slot", "dec_menu_act_bar",
		"dec_menu_cap", "slot_body", "slot_funnel_top", "slot_reel", "slot_lamp_on", "slot_lamp_off",
		"slot_lever_ball", "slot_lever_stick", "slot_lever_hub", "nu_hp_lower", "nu_hp_upper",
		"button_chant_normal", "button_clear_normal", "button_pass_normal",
	]:
		assert_true(UiSkin.tex(tex_name) != null, "Dec 9 texture exists: %s" % tex_name)
	assert_true("dec_9_arc" in UiSkin.OPTIONS, "dec_9_arc registered in UiSkin.OPTIONS")
	assert_true("Dec 9 arc" in UiSkin.LABELS, "Dec 9 arc registered in UiSkin.LABELS")
	UiSkin.set_theme("dec_9_arc")
	assert_true(UiSkin.is_dec(), "dec_9_arc activates is_dec()")
	assert_true(UiSkin.is_dec9(), "dec_9_arc activates is_dec9()")
	assert_true(UiSkin.is_dec9_arc(), "dec_9_arc activates is_dec9_arc()")
	assert_eq(UiSkin.dec_index(), 9, "dec_9_arc maps to Dec9 asset folder (index 9)")
	assert_true(UiSkin.tex("dec_arc_bg") != null, "Dec 9 arc backdrop texture exists: dec_arc_bg")
	NewUiLayout.use(true)
	for arc_tex in [
		"dec_arc_left_panel", "dec_arc_red_board", "dec_arc_tube", "dec_arc_bag",
		"dec_arc_ticket_board", "dec_arc_info_board", "dec_arc_menu_btn", "dec_arc_menu_btn_press",
		"dec_arc_bulb_0", "dec_arc_bulb_1", "dec_arc_bulb_2", "dec_arc_bulb_3", "dec_arc_bulb_4", "dec_arc_bulb_5",
		"slot_funnel_top", "slot_lamp_on", "slot_lamp_off", "nu_hp_gloss",
		"button_chant_normal", "button_chant_pressed", "button_clear_normal", "button_clear_pressed",
		"button_pass_normal", "button_pass_pressed", "ticket_health", "ticket_shield",
	]:
		assert_true(UiSkin.tex(arc_tex) != null, "Dec 9 arc texture exists: %s" % arc_tex)
	assert_eq(DecHud.machine_spec(), DecHud.MACHINE_SPEC_DEC9_ARC, "Dec 9 arc uses dedicated PDF page 4 slot machine spec")
	UiSkin.set_theme(orig)
	NewUiLayout.use(UiSkin.is_console())


func test_fight_stage_opacity_and_new_icons() -> void:
	var orig: String = UiSkin.theme_id()
	UiSkin.set_theme("dec_9_arc")
	assert_true("dec_1" not in UiSkin.OPTIONS and "dec_8" not in UiSkin.OPTIONS, "Dec 1..8 removed from UiSkin.OPTIONS")
	for k in StatusInfo.DEFS.keys():
		assert_true(StatusInfo.art(String(k)) != "", "StatusInfo has painted art for %s" % String(k))
	for nm in ["status_might", "status_expose", "status_flying", "status_weak", "intent_take_off", "intent_mirror", "intent_slime_pick"]:
		assert_true(UiSkin.tex(nm) != null, "Painted icon loads: %s" % nm)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var holder := Control.new()
	tree.root.add_child(holder)
	var sp: Dictionary = MarbleCards.as_spell("spark", 1)
	var card: SpellCard = SpellCard.make(sp)
	holder.add_child(card)
	for st in ["spent", "used", "broken"]:
		card.state = st
		card.refresh()
		assert_near(card.modulate.a, 1.0, 0.001, "Card state '%s' stays opaque (alpha=1.0)" % st)
		assert_true(card.modulate.r < 0.7, "Card state '%s' darkens RGB" % st)
	holder.free()
	UiSkin.set_theme(orig)
