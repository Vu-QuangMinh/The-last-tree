class_name FightChoosers
extends RefCounted
## Modal spell/element/chant choosers and interactive arrangers/placers for FightScreen (extracted from fight_input.gd).


static func spell_chooser(scr: FightScreen, spells: Array, why := "grimoire") -> int:
	if spells.is_empty():
		return -1
	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 90
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(shade)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 18)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(v)
	var title := "Your Power takes hold: choose a spell to take its place for this fight" if why == "power" else "Grimoire Ink: choose a spell to join your active spells for this fight"
	if why == "swap":
		title = "Self-replace: choose a spell from your backpack to take its place"
	var t := UiTheme.heading(title, 28, Color(1, 0.9, 0.55))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ribbon := UiSkin.box("banner_grimoire_ink", [184, 0, 174, 0], [110, 10, 110, 22]) if why == "grimoire" else null
	if ribbon != null:
		t.add_theme_color_override("font_color", Color(0.28, 0.16, 0.1))
		var rb := PanelContainer.new()
		rb.add_theme_stylebox_override("panel", ribbon)
		rb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		rb.custom_minimum_size = Vector2(0, 110)
		rb.add_child(t)
		v.add_child(rb)
	else:
		v.add_child(t)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1800, 470)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.custom_minimum_size = Vector2(1780, 0)
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 12)
	scroll.add_child(flow)
	var center := CenterContainer.new()
	center.add_child(scroll)
	v.add_child(center)
	for i in spells.size():
		var card := SpellCard.make(spells[i])
		var k := i
		card.clicked.connect(func(_c): scr._spell_chosen.emit(k))
		flow.add_child(card)
	var skip := UiTheme.button({"power": "Leave it empty", "swap": "Keep it"}.get(why, "Keep the ink (choose nothing)"), func(): scr._spell_chosen.emit(-1), 20)
	skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(skip)
	scr.add_child(overlay)
	var idx: int = await scr._spell_chosen
	overlay.queue_free()
	return idx


static func placer(inp: FightInput, spell: Dictionary, el: String) -> int:
	var scr := inp.scr
	if inp.infuse_at >= 0:
		var at := clampi(inp.infuse_at, 0, scr.fight.chant.size())
		inp.infuse_at = -1
		return at
	scr.chant_mode = "insert"
	scr.tut.emit("placing", null)
	scr.chant_i = scr.fight.chant.size()
	scr._prompt.text = "%s: drag the glowing %s from the spell into your chant" % [spell.name, Elements.NAMES.get(el, "marble")]
	scr._h_hud._refresh_all()
	scr._h_anim._spawn_infuse_orb(spell, el)
	var i: int = await scr._chant_done
	scr._infuse_dragging = false
	if is_instance_valid(scr._infuse_orb):
		scr._infuse_orb.queue_free()
	scr._infuse_orb = null
	await hide_drag(scr)
	scr.chant_mode = ""
	scr._h_hud._refresh_all()
	scr.tut.emit("placed", i)
	return i


static func infuse_grab(scr: FightScreen, pointer: Vector2) -> void:
	if scr._infuse_dragging or not is_instance_valid(scr._infuse_orb):
		return
	scr._infuse_orb.visible = false
	var els: Array = scr.fight.chant.duplicate()
	els.append(scr._infuse_el)
	var live := []
	for k in els.size():
		live.append(k == els.size() - 1)
	for c in scr._chant_row.get_children():
		c.queue_free()
	var d := ChantDrag.new()
	d.els = els
	d.live = live
	d.slots = scr._h_hud._chant_rings()
	var lay := scr._h_hud._chant_layout(els.size())
	d.px = lay.x
	d.sep = lay.y
	scr._chant_row.add_child(d)
	d.begin_external(els.size() - 1, pointer)
	scr._drag = d
	scr._infuse_dragging = true
	Audio.play("elem_pickup")


static func infuse_drop(scr: FightScreen) -> void:
	var res: Dictionary = scr._drag.external_result()
	scr._infuse_dragging = false
	if res.inside and scr._allowed("place", res.to):
		scr._chant_done.emit(res.to)
		return
	scr._drag.queue_free()
	scr._drag = null
	scr._h_hud._refresh_chant()
	if is_instance_valid(scr._infuse_orb):
		scr._infuse_orb.visible = true
		scr._infuse_orb.scale = Vector2(0.6, 0.6)
		scr._infuse_orb.create_tween().tween_property(scr._infuse_orb, "scale", Vector2.ONE, 0.15)


static func wild_arranger(scr: FightScreen, spell: Dictionary) -> Array:
	scr.chant_mode = "arrange"
	var in_chant: bool = scr.fight.spoken and scr.fight.chant.size() > 1
	if in_chant:
		var live := []
		for c in scr.fight.chant:
			live.append(true)
		show_drag(scr, scr.fight.chant.duplicate(), live, true)
		scr._drag.dropped.connect(func(from, to): scr._arrange_done.emit([from, to]))
	var rows := []
	for e in scr.fight.alive():
		var v: EnemyView = scr._views.get(e)
		if v != null and e.size() > 1 and not e.has_passive("briar_walls"):
			v.move_mode = true
			rows.append(v)
	scr._prompt.text = "%s: drag an Essence to another spot, in your chant or in an enemy's row  ·  right-click: keep them" % spell.name
	scr._h_hud._refresh_all()
	await FightWait.frame(scr)
	var drags := []
	for v in rows:
		var d: ChantDrag = v.begin_row_drag(scr)
		var idx: int = scr.fight.enemies.find(v.enemy)
		d.dropped.connect(func(from, to): scr._arrange_done.emit([from, to, idx]))
		drags.append(d)
	var mv: Array = await scr._arrange_done
	await scr._h_anim._wait(0.25)
	for d in drags:
		d.queue_free()
	for v in rows:
		v.end_row_drag()
		v.move_mode = false
	if in_chant:
		await hide_drag(scr)
	scr.chant_mode = ""
	scr._h_hud._refresh_all()
	return mv


static func wild_painter(inp: FightInput, spell: Dictionary) -> Array:
	var scr := inp.scr
	var st := {"done": false}
	var on_chant := func(i: int) -> void:
		if not st.done:
			st.done = true
			scr._wild_painted.emit(["chant", i])
	var on_enemy := func(pair: Array) -> void:
		if not st.done:
			st.done = true
			scr._wild_painted.emit(["enemy", pair[0], pair[1]] if pair.size() == 2 else [])
	scr._chant_done.connect(on_chant)
	scr._any_picked.connect(on_enemy)
	if scr.fight.spoken and not scr.fight.chant.is_empty():
		scr.chant_mode = "pick"
		scr.chant_i = 0
		scr.chant_block = scr.fight.paint_to
		if scr._chant_blocked(0):
			scr.chant_i = scr._chant_next(0, 1, scr.fight.chant.size())
	inp._pick_any_essence(spell, false, null, "brush")
	if scr.chant_mode == "pick":
		scr._prompt.text = "%s: paint an enemy's Essence, or click one of your chant" % spell.name
		scr._h_hud._refresh_chant()
	var got: Array = await scr._wild_painted
	scr._chant_done.disconnect(on_chant)
	scr._any_picked.disconnect(on_enemy)
	scr.chant_block = ""
	if got.size() == 2 and scr._picking_any:
		scr._any_picked.emit([])
	scr.chant_mode = ""
	scr._h_hud._refresh_all()
	return got


static func arranger(scr: FightScreen, spell: Dictionary) -> Array:
	scr.chant_mode = "arrange"
	var live := []
	for c in scr.fight.chant:
		live.append(true)
	show_drag(scr, scr.fight.chant.duplicate(), live, true)
	scr._prompt.text = "%s: grab any Essence of your chant and drag it to another spot  ·  Tab + Left / Right + Enter  ·  right-click: keep it" % spell.name
	scr._h_hud._refresh_all()
	scr._drag.dropped.connect(func(from, to): scr._arrange_done.emit([from, to]))
	var mv: Array = await scr._arrange_done
	await hide_drag(scr)
	scr.chant_mode = ""
	scr._h_hud._refresh_all()
	return mv


static func show_drag(scr: FightScreen, els: Array, live: Array, same_spot_is_no_move: bool) -> void:
	for c in scr._chant_row.get_children():
		c.queue_free()
	var d := ChantDrag.new()
	d.els = els
	d.live = live
	d.slots = scr._h_hud._chant_rings()
	var lay := scr._h_hud._chant_layout(els.size())
	d.px = lay.x
	d.sep = lay.y
	d.same_spot_is_no_move = same_spot_is_no_move
	scr._chant_row.add_child(d)
	scr._drag = d


static func hide_drag(scr: FightScreen) -> void:
	await scr._h_anim._wait(0.3)
	if is_instance_valid(scr._drag):
		scr._drag.queue_free()
	scr._drag = null


static func chant_picker(scr: FightScreen, spell: Dictionary) -> int:
	scr.chant_mode = "pick"
	scr.chant_i = 0
	if scr.fight.current_eff.get("op", "") == "retain":
		scr._prompt.text = "%s: which Essence of the chant comes back to your bag after the Release?  ·  click it, or Tab + Enter" % spell.name
		scr.chant_mode = "pick"
		scr.chant_i = 0
		scr._h_hud._refresh_all()
		var r: int = await scr._chant_done
		scr.chant_mode = ""
		scr._h_hud._refresh_all()
		return r
	var self_paint: bool = scr.fight.current_eff.get("op", "") == "self_repaint"
	var to: String = scr.fight.current_eff.get("to", "?")
	scr._prompt.text = ("%s: which Essence of the chant should be repainted %s?  ·  click it, or Tab + Enter" % [spell.name, "Any" if to == "?" else Elements.NAMES[to]]) if self_paint else \
		"%s: which Essence of the chant should be duplicated?  ·  click it, or Tab + Enter" % spell.name
	scr.chant_block = to if self_paint else ""
	if scr._chant_blocked(scr.chant_i):
		scr.chant_i = scr._chant_next(scr.chant_i, 1, scr.fight.chant.size())
	scr._h_hud._refresh_all()
	var i: int = await scr._chant_done
	scr.chant_block = ""
	scr.chant_mode = ""
	scr._h_hud._refresh_all()
	return i


static func attune_chooser(scr: FightScreen, spell: Dictionary) -> String:
	var card := scr._h_anim._card_for(spell.id)
	var from := (card.global_position + card.size * card.scale / 2.0) if card else Vector2(960, 620)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.z_index = 70
	scr.add_child(dim)
	dim.create_tween().tween_property(dim, "color:a", 0.7, 0.35)
	var title := UiTheme.label("%s: pick an Essence to gain every turn" % spell.name, 34, Color(1.0, 0.92, 0.7))
	title.add_theme_constant_override("outline_size", 8)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size = Vector2(1920, 50)
	title.position = Vector2(0, 250)
	title.z_index = 72
	title.modulate.a = 0.0
	scr.add_child(title)
	title.create_tween().tween_property(title, "modulate:a", 1.0, 0.4)
	var els := []
	for ch in String(spell.get("pattern", "FWA")):
		if ch in ["F", "W", "A"] and not (ch in els):
			els.append(ch)
	if els.is_empty():
		els = ["F", "W", "A"]
	var orbs := {}
	var px := 120.0
	for i in els.size():
		var el: String = els[i]
		var orb := ElementIcon.make(el, px)
		orb.size = Vector2(px, px)
		orb.pivot_offset = orb.size / 2.0
		orb.position = from - orb.size / 2.0
		orb.scale = Vector2(0.3, 0.3)
		orb.z_index = 72
		orb.highlight = true
		orb.mouse_filter = Control.MOUSE_FILTER_STOP
		orb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		scr.add_child(orb)
		var to := Vector2(960 + (i - (els.size() - 1) / 2.0) * 260, 440) - orb.size / 2.0
		var tw := orb.create_tween().set_parallel(true)
		tw.tween_property(orb, "position", to, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).set_delay(i * 0.12)
		tw.tween_property(orb, "scale", Vector2.ONE, 0.8).set_trans(Tween.TRANS_SINE).set_delay(i * 0.12)
		var glow := orb.create_tween().set_loops()
		glow.tween_property(orb, "modulate", Color(1.7, 1.6, 1.4), 0.6).set_trans(Tween.TRANS_SINE)
		glow.tween_property(orb, "modulate", Color(1.2, 1.15, 1.05), 0.6).set_trans(Tween.TRANS_SINE)
		orb.gui_input.connect(func(ev): if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT: scr._element_chosen.emit(el))
		orbs[el] = orb
	Audio.play("spell_glow")
	scr._choosing_el = true
	var chosen: String = await scr._element_chosen
	scr._choosing_el = false
	title.create_tween().tween_property(title, "modulate:a", 0.0, 0.25)
	for el in orbs:
		var o: ElementIcon = orbs[el]
		o.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if el != chosen:
			var gone := o.create_tween().set_parallel(true)
			gone.tween_property(o, "scale", Vector2(0.3, 0.3), 0.4)
			gone.tween_property(o, "modulate:a", 0.0, 0.4)
			gone.chain().tween_callback(o.queue_free)
	var ic: ElementIcon = orbs[chosen]
	var target := scr._status_row.global_position + Vector2(scr._status_row.size.x + 40.0, 16.0)
	var fly := ic.create_tween().set_parallel(true)
	fly.tween_property(ic, "position", target - ic.size / 2.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN).set_delay(0.15)
	fly.tween_property(ic, "scale", Vector2(0.22, 0.22), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN).set_delay(0.15)
	var fade := dim.create_tween()
	fade.tween_property(dim, "color:a", 0.0, 0.5)
	fade.tween_callback(dim.queue_free)
	await fly.finished
	ic.queue_free()
	title.queue_free()
	var col: Color = Elements.COLORS[chosen]
	var fx := Vfx.make(scr._fx, 70)
	fx.ring(target, 6, 60, col, 0.35, 5.0)
	fx.burst(target, 14, col.lightened(0.3), Vector2(80, 220), Vector2(0.2, 0.4), Vector2(3, 6), Vfx.GLOW)
	Audio.play("artifact_get", -6.0)
	return chosen


static func element_chooser(scr: FightScreen, spell: Dictionary, counts: Dictionary) -> String:
	var card := scr._h_anim._card_for(spell.id)
	var from := (card.global_position + card.size * card.scale / 2.0) if card else Vector2(960, 620)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.z_index = 70
	scr.add_child(dim)
	dim.create_tween().tween_property(dim, "color:a", 0.7, 0.35)
	var title := UiTheme.label("%s: choose an Essence to wipe out" % spell.name, 34, Color(1.0, 0.8, 0.85))
	title.add_theme_constant_override("outline_size", 8)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size = Vector2(1920, 50)
	title.position = Vector2(0, 250)
	title.z_index = 72
	title.modulate.a = 0.0
	scr.add_child(title)
	title.create_tween().tween_property(title, "modulate:a", 1.0, 0.4)
	var orbs := {}
	var els := ["F", "W", "A"]
	var px := 120.0
	for i in 3:
		var el: String = els[i]
		var orb := ElementIcon.make(el, px)
		orb.size = Vector2(px, px)
		orb.pivot_offset = orb.size / 2.0
		orb.position = from - orb.size / 2.0
		orb.scale = Vector2(0.3, 0.3)
		orb.z_index = 72
		orb.highlight = true
		orb.mouse_filter = Control.MOUSE_FILTER_STOP
		orb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		scr.add_child(orb)
		var n := UiTheme.label("−%d Essence" % counts.get(el, 0), 24, Color(1, 0.95, 0.85))
		n.add_theme_constant_override("outline_size", 6)
		n.add_theme_color_override("font_outline_color", Color.BLACK)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.size = Vector2(px + 80, 30)
		n.position = Vector2(-40, px + 12)
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		orb.add_child(n)
		var to := Vector2(960 + (i - 1) * 260, 440) - orb.size / 2.0
		var tw := orb.create_tween().set_parallel(true)
		tw.tween_property(orb, "position", to, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).set_delay(i * 0.12)
		tw.tween_property(orb, "scale", Vector2.ONE, 1.0).set_trans(Tween.TRANS_SINE).set_delay(i * 0.12)
		var glow := orb.create_tween().set_loops()
		glow.tween_property(orb, "modulate", Color(1.7, 1.6, 1.4), 0.6).set_trans(Tween.TRANS_SINE)
		glow.tween_property(orb, "modulate", Color(1.2, 1.15, 1.05), 0.6).set_trans(Tween.TRANS_SINE)
		orb.gui_input.connect(func(ev): if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT: scr._element_chosen.emit(el))
		orbs[el] = orb
	Audio.play("spell_glow")
	scr._choosing_el = true
	var chosen: String = await scr._element_chosen
	scr._choosing_el = false
	title.create_tween().tween_property(title, "modulate:a", 0.0, 0.25)
	for el in orbs:
		var o: ElementIcon = orbs[el]
		o.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if el == chosen:
			continue
		var back := o.create_tween().set_parallel(true)
		back.tween_property(o, "position", from - o.size / 2.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		back.tween_property(o, "scale", Vector2(0.2, 0.2), 0.8)
		back.tween_property(o, "modulate:a", 0.0, 0.8)
		back.chain().tween_callback(o.queue_free)
	var ic: ElementIcon = orbs[chosen]
	for c in ic.get_children():
		c.queue_free()
	await scr._h_anim._wait(0.35)
	await scr._h_anim._crack_and_shatter(ic, 16.0, 1.6)
	var fade := dim.create_tween()
	fade.tween_property(dim, "color:a", 0.0, 0.35)
	fade.tween_callback(dim.queue_free)
	title.queue_free()
	return chosen
