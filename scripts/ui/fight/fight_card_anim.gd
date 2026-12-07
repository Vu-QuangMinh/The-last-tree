class_name FightCardAnim
extends RefCounted
## Card hammer/shatter/annihilate, anti-spell break/cast, and ticket forgery animations (extracted from fight_anim.gd).

var scr: FightScreen


func _init(p_owner: FightScreen) -> void:
	scr = p_owner


## The screen dims; Fire, Water and Air float softly out of the card and shine. Pick one (click, or F / W / A):
## the other two drift back into the card and vanish, and the chosen one shakes violently, cracks and shatters.
## A charge goes off: its hourglass runs out and crumbles to dust (0.75 s), then the hit.
func _hourglass_dust(e: EnemyState) -> void:
	var v: EnemyView = scr._views.get(e)
	var chip: Control = v.intent_chip() if v else null
	if chip == null:
		return
	# a picture of the bubble (a copy, drawn on its own), which then turns to dust in its place (see DustCloud)
	var pad := Vector2(4, 4)
	var vp := SubViewport.new()
	vp.size = Vector2i(chip.size + pad * 2.0)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	scr.add_child(vp)
	var copy := IntentChip.make(e)
	copy.position = pad
	copy.size = chip.size
	vp.add_child(copy)
	await FightWait.frame(scr)
	await FightWait.frame(scr)
	var img := vp.get_texture().get_image()
	vp.queue_free()
	chip.modulate.a = 0.0
	DustCloud.crumble(scr._fx, img, chip.global_position - pad * chip.get_global_transform().get_scale(), chip.get_global_transform().get_scale().x, 0.75)
	Audio.play("sfx_dust")
	await scr._h_anim._wait(0.75)


## The Hammer Hand strikes a spell: a thump, the card jolts and cracks. On the last hit it's broken: cracked all over, grey.
func _hammer_fx(ev: Dictionary) -> void:
	var card := scr._h_anim._card_for(ev.id)
	var v: EnemyView = scr._views.get(ev.enemy)
	var cr: Creature = v.creature if v else null
	var reached := card != null and cr != null and cr.has_rig() and Creature.POKE_TIP.has(ev.enemy.id)
	if reached:  # (the Hammer Hand's arm reaches over the screen and brings the hammer down ON the card)
		cr.tip_z = PuppetStage.CEILING_Z + 3
		cr.poke_target = card.global_position + card.size * card.scale / 2.0
		var reach := scr.create_tween()
		reach.tween_property(cr, "poke", 1.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await reach.finished
		_hammer_retreat(cr)
	elif v and v.creature.has_rig():  # (no art to reach with: it swings in place)
		scr._h_anim._boss._arm_swing(v.creature, 1.0)
		await scr._h_anim._wait(0.23)
	if card and v and not reached:
		var from := v.creature.global_position + v.creature.size / 2.0
		var to := card.global_position + card.size * card.scale / 2.0
		Comet.launch(scr._fx, from, to, Color(0.75, 0.62, 0.5))
		await scr._h_anim._wait(0.4)
	if not UiSkin.is_puppet():  # (Puppet: sfx_card_hit / sfx_card_break play with the planks)
		Audio.play("sfx_hammer_thump")
	scr._h_anim._shake(8.0)
	if card == null:
		return
	if ev.broken:
		# broken: it stays in the row, cracked all over and greyed out (it can't be cast for the rest of the fight)
		card.cracks = 3
		card.refresh()
		if UiSkin.is_puppet():
			await _split_card(card, 3, true)
			Audio.play("sfx_card_break")
		else:
			Audio.play("sfx_hammer_thump")
		scr._h_hud._refresh_all()
		await scr._h_anim._wait(0.3)
		return
	card.cracks = ev.hits
	card.refresh()
	if UiSkin.is_puppet():  # (the card is cut into planks that stay together: 1 hit 5, 2 hits 10)
		await _split_card(card, int(ev.hits), true)
		await scr._h_anim._wait(0.2)
		return
	var home := card.position
	var tw := card.create_tween()
	tw.tween_property(card, "position", home + Vector2(0, 10), 0.05)
	tw.tween_property(card, "position", home, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Vfx.make(scr._fx, 70).burst(card.global_position + card.size * card.scale / 2.0, 10, Color(0.9, 0.95, 1.0), Vector2(60, 200), Vector2(0.2, 0.45), Vector2(2, 4), Vfx.SHARD)
	await scr._h_anim._wait(0.35)


## After the blow the hammer stays on the card a moment, then the arm goes back to its place.
func _hammer_retreat(cr: Creature) -> void:
	await scr._h_anim._wait(0.5)
	if not is_instance_valid(cr):
		return
	var back := scr.create_tween()
	back.tween_property(cr, "poke", 0.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await back.finished
	if is_instance_valid(cr):
		cr.poke = 0.0
		cr.tip_z = 0


## A picture of a spell card (as it is, without cracks), with 8 px of margin: (texture, margin).
func _card_picture(card: SpellCard) -> Array:
	var pad := Vector2(8, 8)
	var vp := SubViewport.new()
	vp.size = Vector2i(Vector2(SpellCard.W, SpellCard.H) + pad * 2.0)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	scr.add_child(vp)
	var copy := SpellCard.make(card.spell)
	copy.is_zoom_copy = true
	copy.position = pad
	vp.add_child(copy)
	await FightWait.frame(scr)
	await FightWait.frame(scr)
	var tex := ImageTexture.create_from_image(vp.get_texture().get_image())
	vp.queue_free()
	return [tex, pad]


## Puppet Stage: a card the Hammer Hand has hit `hits` times is cut into planks (CardSplit) that stay in place; `thump` plays the blow.
func _split_card(card: SpellCard, hits: int, thump: bool) -> void:
	if not is_instance_valid(card) or card.get_meta("split_level", 0) == hits:
		return
	card.set_meta("split_level", hits)
	var pic: Array = await _card_picture(card)
	if not is_instance_valid(card):
		return
	var old: Node = card.get_meta("split_node") if card.has_meta("split_node") else null  # (get_meta with a null default prints an error in Godot 4)
	if is_instance_valid(old):
		old.queue_free()
	var sp := CardSplit.make(pic[0], pic[1], Vector2(SpellCard.W, SpellCard.H), hits)
	card.add_child(sp)
	card.set_meta("split_node", sp)
	if thump:
		sp.thump()
		Audio.play("sfx_card_hit")


## Puppet Stage: the third blow. The card breaks like a puppet that dies (PuppetShatter): ten planks, but they only fall where they are.
func _break_card_wood(card: SpellCard) -> void:
	var pic: Array = await _card_picture(card)
	var pad: Vector2 = pic[1]
	var tex: Texture2D = pic[0]
	var sc := card.scale
	var rect := Rect2(card.global_position - pad * sc, tex.get_size() * sc)
	card.modulate.a = 0.0
	var old: Node = card.get_meta("split_node") if card.has_meta("split_node") else null  # (get_meta with a null default prints an error in Godot 4)
	if is_instance_valid(old):
		old.queue_free()
	PuppetShatter.spawn_picture(scr, tex, rect, card.global_position.y + SpellCard.H * sc.y + 30.0, "sfx_card_break")
	await scr._h_anim._wait(1.0)


## A spell card breaks like glass: a picture of it is cut into shards (a Delaunay triangulation, denser around the
## impact) that burst out, tumble and fall, then fade. The sound of breaking glass, then the pieces clinking down.
func _shatter_card(card: SpellCard) -> void:
	var card_size := Vector2(SpellCard.W, SpellCard.H)
	var pad := Vector2(8, 8)
	var vp := SubViewport.new()
	vp.size = Vector2i(card_size + pad * 2.0)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	scr.add_child(vp)
	var copy := SpellCard.make(card.spell)
	copy.is_zoom_copy = true
	copy.cracks = 2
	copy.position = pad
	vp.add_child(copy)
	await FightWait.frame(scr)
	await FightWait.frame(scr)
	var tex: Texture2D = vp.get_texture()
	var origin := card.global_position - pad * card.scale
	var sc := card.scale
	card.modulate.a = 0.0
	Audio.play("sfx_glass_break")
	# the cut: corners, edge points, and more points near the impact
	var impact := pad + card_size * Vector2(randf_range(0.35, 0.65), randf_range(0.35, 0.6))
	var pts := PackedVector2Array([pad, pad + Vector2(card_size.x, 0), pad + card_size, pad + Vector2(0, card_size.y)])
	for i in 6:
		pts.append(pad + Vector2(card_size.x * randf(), 0))
		pts.append(pad + Vector2(card_size.x * randf(), card_size.y))
	for i in 3:
		pts.append(pad + Vector2(0, card_size.y * randf()))
		pts.append(pad + Vector2(card_size.x, card_size.y * randf()))
	for i in 10:
		pts.append(pad + Vector2(randf() * card_size.x, randf() * card_size.y))
	for i in 8:
		pts.append(impact + Vector2.from_angle(randf() * TAU) * randf_range(8, 45))
	var tris := Geometry2D.triangulate_delaunay(pts)
	var shards := []
	for t in range(0, tris.size(), 3):
		var a := pts[tris[t]]
		var b := pts[tris[t + 1]]
		var c := pts[tris[t + 2]]
		var mid := (a + b + c) / 3.0
		var poly := Polygon2D.new()
		poly.texture = tex
		poly.polygon = PackedVector2Array([a - mid, b - mid, c - mid])
		poly.uv = PackedVector2Array([a, b, c])
		poly.position = origin + mid * sc
		poly.scale = sc
		poly.z_index = 60
		scr._fx.add_child(poly)
		var out := (mid - impact).normalized() if mid.distance_to(impact) > 1.0 else Vector2.UP
		shards.append({"n": poly, "p0": poly.position, "v": out * randf_range(90, 260) + Vector2(0, randf_range(-220, -60)),
			"w": randf_range(-9.0, 9.0)})
	var dur := 1.1
	var t0 := Time.get_ticks_msec() / 1000.0
	var clinks := [0.32, 0.5, 0.7]
	while true:
		var t := Time.get_ticks_msec() / 1000.0 - t0
		if not clinks.is_empty() and t >= clinks[0]:
			clinks.pop_front()
			Audio.play("sfx_glass_clank", -4.0, randf_range(0.85, 1.25))
		for sh in shards:
			var n: Polygon2D = sh.n
			n.position = sh.p0 + sh.v * t + Vector2(0, 900.0) * t * t * 0.5
			n.rotation = sh.w * t
			n.modulate.a = clampf((dur - t) / 0.4, 0.0, 1.0)
		if t >= dur:
			break
		await FightWait.frame(scr)
	for sh in shards:
		sh.n.queue_free()
	if is_instance_valid(vp):
		vp.queue_free()


## Shake an orb hard while cracks spread across it, then burst it into sparks.
func _crack_and_shatter(ic: ElementIcon, strength: float, dur: float) -> void:
	var home := ic.position
	Audio.play("sfx_lock_break")
	var cr := ic.create_tween()
	cr.tween_property(ic, "cracked", 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	scr._h_anim._quake(dur, 20.0)
	var steps := int(dur / 0.035)
	var sh := ic.create_tween()
	for k in steps:
		var amp := strength * (0.4 + 0.6 * float(k) / steps)
		sh.tween_property(ic, "position", home + Vector2(randf_range(-amp, amp), randf_range(-amp, amp)), 0.035)
	var redraw := func(): if is_instance_valid(ic): ic.queue_redraw()
	for k in steps:
		scr.get_tree().create_timer(k * 0.035).timeout.connect(redraw)
	await scr._h_anim._wait(dur)
	if not is_instance_valid(ic):
		return
	ShardBurst.burst(scr._fx, ic.global_position + ic.size / 2.0, Elements.COLORS.get(ic.el, Color.WHITE), ic.size.x * ic.scale.x)
	scr._h_anim._shake(strength * 0.6)
	var boom := ic.create_tween().set_parallel(true)
	boom.tween_property(ic, "scale", ic.scale * 1.6, 0.18)
	boom.tween_property(ic, "modulate:a", 0.0, 0.18)
	boom.chain().tween_callback(ic.queue_free)
	await scr._h_anim._wait(0.45)


## Every Essence of that element on the enemies shakes, cracks and bursts, the same way.
func _annihilate_enemies(el: String, targets: Array) -> void:
	var icons := []
	for e in targets:
		var v: EnemyView = scr._views.get(e)
		if v == null:
			continue
		for ic in v._hp_icons:
			if is_instance_valid(ic) and ic.el == el:
				icons.append(ic)
	if icons.is_empty():
		return
	for ic in icons:
		ic.pivot_offset = ic.size / 2.0
		_crack_on_the_spot(ic)
	scr._h_anim._quake(1.4, 18.0)
	await scr._h_anim._wait(1.55)
	scr._h_anim._shake(14.0)
	Audio.play("sfx_damage_hit")
	await scr._h_anim._wait(0.2)


## Like _crack_and_shatter, for an orb that sits in a row (its container owns its position, so it shakes by
## rotation and a small nudge of its drawing instead).
func _crack_on_the_spot(ic: ElementIcon) -> void:
	var cr := ic.create_tween()
	cr.tween_property(ic, "cracked", 1.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	var sh := ic.create_tween()
	for k in 40:
		var amp := 0.1 + 0.35 * k / 40.0
		sh.tween_property(ic, "rotation", randf_range(-amp, amp), 0.035)
	sh.tween_property(ic, "rotation", 0.0, 0.03)
	var boom := ic.create_tween()
	boom.tween_interval(1.42)
	boom.tween_callback(func(): if is_instance_valid(ic): ShardBurst.burst(scr._fx, ic.global_position + ic.size / 2.0, Elements.COLORS.get(ic.el, Color.WHITE), ic.size.x))
	boom.tween_property(ic, "scale", Vector2(1.5, 1.5), 0.15)
	boom.parallel().tween_property(ic, "modulate:a", 0.0, 0.15)


## Your chant breaks an enemy's anti-spell (the user 2026-11-29): the marbles of the chant that match its pattern fly
## at it one at a time, each to its orb, each a crack; then it shatters into pieces that fall to the stage and fade.
func _break_anti(ev: Dictionary) -> void:
	var v: EnemyView = scr._views.get(ev.get("enemy"))
	var card: SpellCard = v.take_anti(String(ev.get("name", ""))) if v != null and is_instance_valid(v) else null
	if card == null:
		Audio.play("spell_glow")
		await scr._h_anim._wait(0.3)
		return
	card.visible = true
	card.set_doomed(true)
	var pat := String(card.spell.get("pattern", ""))
	var chant := String(scr.fight.call("chant_string")) if scr.fight.has_method("chant_string") else ""
	var starts: Array = Chant.occurrences(pat, chant) if pat != "" and chant != "" else []
	var st: int = int(starts[0]) if not starts.is_empty() else -1
	var slots: Array = scr._chant_row.get_children().filter(func(n): return n is Panel and not n.is_queued_for_deletion()) if is_instance_valid(scr._chant_row) else []
	var orbs: Array = card.live_orbs()
	var fly := 0.3
	for j in orbs.size():
		var o: Control = orbs[j]
		if not is_instance_valid(o) or not is_instance_valid(card):
			break
		var el := pat[j] if j < pat.length() else "F"
		var from: Vector2 = scr._chant_row.get_global_rect().get_center() if is_instance_valid(scr._chant_row) else Vector2(960, 800)
		if st >= 0 and st + j < slots.size():
			for ic in slots[st + j].get_children():
				if ic is ElementIcon:
					from = ic.get_global_rect().get_center()
					el = String(ic.el)
					scr._h_anim._hop(ic, 16.0)
		var col: Color = Elements.COLORS.get(el, Color(1.0, 0.9, 0.5))
		var cm := Comet.launch(scr._fx, from, o.get_global_rect().get_center(), col)
		cm.dur = fly
		cm.rise = 90.0
		Audio.play(FightScreen.LAUNCH_SFX.get(el, "elem_pickup"), -6.0)
		var hit := func() -> void:
			if not is_instance_valid(card) or not is_instance_valid(o):
				return
			var at := o.get_global_rect().get_center() - scr._fx.global_position
			var fx := Vfx.make(scr._fx, 84)
			fx.glow(at, 90.0, col.lightened(0.4), 0.25)
			fx.burst(at, 14, col.lightened(0.3), Vector2(120, 360), Vector2(0.2, 0.4), Vector2(3, 7))
			o.pivot_offset = o.size / 2.0
			var ot := o.create_tween()
			ot.tween_property(o, "scale", Vector2(1.5, 1.5), 0.06)
			ot.parallel().tween_property(o, "modulate", Color(2.2, 2.2, 2.2), 0.06)
			ot.tween_property(o, "scale", Vector2.ONE, 0.16)
			ot.parallel().tween_property(o, "modulate", Color(0.55, 0.55, 0.55), 0.16)  # (spent: dark)
			card.pivot_offset = card.size / 2.0
			var ct := card.create_tween()
			for w in 3:
				ct.tween_property(card, "rotation", 0.045 * (1.0 - w * 0.3) * (1.0 if w % 2 == 0 else -1.0), 0.035)
			ct.tween_property(card, "rotation", 0.0, 0.04)
			if card._cracks != null:
				card._cracks.set_level(mini(2, 1 + j * 2 / maxi(1, orbs.size() - 1)), String(card.spell.get("id", "")))
			Audio.play("sfx_glass_clank", -8.0)
		scr.get_tree().create_timer(fly).timeout.connect(hit)
		await scr._h_anim._wait(0.17)
	await scr._h_anim._wait(fly + 0.15)
	if is_instance_valid(card):
		ShowFx.broken(scr, card, "Countered!")
		if v != null and is_instance_valid(v) and v.enemy != null:  # (the move is broken: the enemy is stunned for the rest of this turn, the user 2026-12-06; a look only, it had nothing else to do)
			v.enemy.set_meta("countered", true)
			Audio.play("sfx_stun_apply", -4.0)
			scr._h_hud._refresh_all()
		await _shatter_anti(card, v)


## The card bursts into glass-like shards (a picture of it as it looks now, cut from the impact point outwards) that
## fall onto the stage, bounce a little and fade.
func _shatter_anti(card: SpellCard, v: EnemyView) -> void:
	var vp := card.get_viewport()
	var img: Image = vp.get_texture().get_image() if vp != null else null
	var sz := card.size
	var gx := card.get_global_transform()
	var cx := card.get_global_transform_with_canvas()
	var vis := vp.get_visible_rect().size if vp != null else Vector2.ZERO
	var tex: Texture2D = null
	if img != null and not img.is_empty() and vis.x > 0.0:
		var k := minf(img.get_width() / vis.x, img.get_height() / vis.y)
		var off := (Vector2(img.get_width(), img.get_height()) - vis * k) / 2.0
		var p0 := cx * Vector2.ZERO * k + off
		var p1 := cx * sz * k + off
		var r := Rect2i(Vector2i(p0.floor()), Vector2i((p1 - p0).ceil())).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
		if r.size.x > 4 and r.size.y > 4:
			tex = ImageTexture.create_from_image(img.get_region(r))
	if tex == null:  # (no picture to cut: it fizzles away as before)
		await card.fizzle_out()
		card.queue_free()
		return
	var at0 := gx * (sz / 2.0) - scr._fx.global_position
	var flash := Vfx.make(scr._fx, 86)
	flash.glow(at0, 260.0, Color(1.0, 0.35, 0.3, 0.9), 0.35)
	flash.glow(at0, 120.0, Color(1, 1, 1, 1.0), 0.15)
	flash.ring(at0, 20.0, 240.0, Color(1.0, 0.45, 0.4), 0.4, 8.0)
	flash.burst(at0, 26, Color(1.0, 0.85, 0.9), Vector2(200, 600), Vector2(0.3, 0.6), Vector2(3, 7))
	Audio.play("sfx_glass_break")
	scr._h_anim._shake(7.0)
	scr._h_anim._hitstop(0.06)
	var gs := gx.get_scale()
	var origin := gx * Vector2.ZERO - scr._fx.global_position
	var floor_y := origin.y + sz.y * gs.y + 260.0
	if v != null and is_instance_valid(v) and is_instance_valid(v.creature):
		floor_y = v.creature.get_global_rect().end.y - scr._fx.global_position.y - 6.0
	card.queue_free()
	# the cut: from an impact point near the middle, jittered points round the edge, a fan of slices, each cut in two
	var imp := sz * Vector2(randf_range(0.4, 0.6), randf_range(0.4, 0.6))
	var edge: Array = [Vector2.ZERO, Vector2(sz.x, 0), sz, Vector2(0, sz.y)]
	for q in 10:
		var t := randf() * 2.0 * (sz.x + sz.y)
		if t < sz.x:
			edge.append(Vector2(t, 0))
		elif t < sz.x + sz.y:
			edge.append(Vector2(sz.x, t - sz.x))
		elif t < 2.0 * sz.x + sz.y:
			edge.append(Vector2(2.0 * sz.x + sz.y - t, sz.y))
		else:
			edge.append(Vector2(0, 2.0 * (sz.x + sz.y) - t))
	edge.sort_custom(func(a, b): return (a - imp).angle() < (b - imp).angle())
	var polys: Array = []
	for i in edge.size():
		var a: Vector2 = edge[i]
		var b: Vector2 = edge[(i + 1) % edge.size()]
		if a.distance_to(b) < 2.0:
			continue
		var qa: Vector2 = imp.lerp(a, randf_range(0.35, 0.6))
		var qb: Vector2 = imp.lerp(b, randf_range(0.35, 0.6))
		polys.append([imp, qa, qb])
		polys.append([qa, a, b, qb])
	var holder := Node2D.new()
	holder.z_index = 60
	scr._fx.add_child(holder)
	var tsz := tex.get_size()
	var shards: Array = []
	for pts in polys:
		var c := Vector2.ZERO
		for p in pts:
			c += p
		c /= pts.size()
		var poly := Polygon2D.new()
		poly.texture = tex
		var pv := PackedVector2Array()
		var uv := PackedVector2Array()
		for p in pts:
			pv.append((p - c) * gs)
			uv.append(p / sz * tsz)
		poly.polygon = pv
		poly.uv = uv
		poly.position = origin + c * gs
		holder.add_child(poly)
		var out := (c - imp).normalized() if c.distance_to(imp) > 1.0 else Vector2.UP
		shards.append({"n": poly, "v": out * randf_range(90.0, 330.0) + Vector2(0, -randf_range(60.0, 260.0)), "w": randf_range(-7.0, 7.0), "rest": false})
	var life := 1.6
	var step := func(t: float) -> void:
		for sh in shards:
			var n: Polygon2D = sh.n
			if not is_instance_valid(n):
				continue
			var dt := 1.0 / 60.0
			if not sh.rest:
				sh.v += Vector2(0, 1500.0) * dt
				n.position += sh.v * dt
				n.rotation += sh.w * dt
				if n.position.y > floor_y and sh.v.y > 0.0:
					n.position.y = floor_y
					sh.v = Vector2(sh.v.x * 0.45, -sh.v.y * 0.28)
					sh.w *= 0.4
					if absf(sh.v.y) < 60.0:
						sh.rest = true
			n.modulate.a = clampf((life - t) / 0.55, 0.0, 1.0)
	var tw := holder.create_tween()
	tw.tween_method(step, 0.0, life, life)
	tw.tween_callback(holder.queue_free)
	await scr._h_anim._wait(0.45)


## An enemy's big move goes off (test mana hungry_1, the user 2026-11-29): its card on its head lights up and casts it
## the way your own spells look (a strike, fire, a curse, a heal, a shield...), from the card to where it lands; the
## card is used up.
func _anti_cast(ev: Dictionary) -> void:
	var e: EnemyState = ev.get("enemy")
	var v: EnemyView = scr._views.get(e) if e != null else null
	if v == null or not is_instance_valid(v):
		return
	var card: SpellCard = v.take_anti(String(ev.get("name", "")))
	var from: Vector2 = v.creature.get_global_rect().get_center() if is_instance_valid(v.creature) else Vector2(960, 400)
	if card != null:
		card.visible = true
		card.pivot_offset = card.size / 2.0
		from = card.get_global_transform() * (card.size / 2.0)
		var gt := card.create_tween()
		gt.tween_property(card, "scale", Vector2(1.14, 1.14) * card.base_scale, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		gt.parallel().tween_property(card, "self_modulate", Color(1.8, 1.5, 1.6), 0.16)
		var at := from - scr._fx.global_position
		var fx := Vfx.make(scr._fx, 84)
		fx.glow(at, 300.0, Color(0.95, 0.4, 0.9, 0.8), 0.45)
		fx.ring(at, 30.0, 220.0, Color(1.0, 0.6, 0.95), 0.4, 7.0)
	var pp := scr._player_panel.get_global_rect().get_center()
	scr._h_anim._spot([Vector3(from.x, from.y, 240.0), Vector3(pp.x, pp.y, 260.0)], 2.0)  # (the lights go down on the enemy's big move too)
	Audio.play("spell_glow")
	await scr._h_anim._wait(0.4)
	if card != null and is_instance_valid(card):
		card.fizzle_out()
		scr._h_anim.get_tree_timer(0.6).connect(card.queue_free)
	var parts: Array = []
	var d = ev.get("do", {})
	while d is Dictionary and not d.is_empty():
		parts.append(d)
		d = d.get("also", null)
	var player := scr._player_panel.get_global_rect().get_center()
	for p in parts:
		var kind := String(p.get("kind", ""))
		var n := int(p.get("n", 1))
		var op := ""
		var dests: Array = []
		var on_you := {"body": scr._h_anim._attack_point(), "row": scr._h_anim._attack_point(), "rect": scr._chant_panel.get_global_rect() if is_instance_valid(scr._chant_panel) else Rect2(scr._h_anim._attack_point() - Vector2(200, 50), Vector2(400, 100))}
		var foes: Array = []
		for w in scr._views.values():
			if is_instance_valid(w) and is_instance_valid(w.creature) and not w.enemy.is_dead():
				if kind.ends_with("_all") or w == v:
					var r: Rect2 = w.creature.get_global_rect()
					foes.append({"body": r.get_center(), "row": r.get_center(), "rect": r, "feet": Vector2(r.get_center().x, r.end.y)})
		match kind:
			"attack":
				op = "strike"
				dests = [on_you]
				n = maxi(1, int(p.get("hits", 1)))
			"burn":
				op = "burn"
				dests = [on_you]
			"weak":
				op = "weak"
				dests = [on_you]
			"vulnerable", "expose":
				op = "expose"
				dests = [on_you]
			"confuse", "lock_cards", "silence", "freeze", "stun":
				op = "curse"
				dests = [on_you]
			"heal", "heal_all":
				op = "heal"
				dests = foes
			"block", "block_all":
				op = "shield"
				dests = foes
			"thorns":
				op = "thorns"
				dests = foes
			"power", "power_all":
				for f in foes:  # (a red-gold surge rising through it)
					var at2: Vector2 = f.body - scr._fx.global_position
					var pfx := Vfx.make(scr._fx, 84)
					pfx.glow(at2, 260.0, Color(1.0, 0.45, 0.15, 0.85), 0.6)
					pfx.ring(at2, 20.0, 200.0, Color(1.0, 0.75, 0.3), 0.5, 9.0)
					pfx.burst(at2 + Vector2(0, 60), 30, Color(1.0, 0.7, 0.25), Vector2(120, 360), Vector2(0.4, 0.8), Vector2(4, 9), Vfx.SPARK, 0.0, 0.9, -PI / 2.0)
				Audio.play("spellfx_power" if Audio.has_sfx("spellfx_power") else "spell_glow")
				await scr._h_anim._wait(0.6)
				continue
			"summon", "summon_slime":
				var at3 := from - scr._fx.global_position
				var sfx := Vfx.make(scr._fx, 84)
				sfx.glow(at3, 320.0, Color(0.5, 1.0, 0.55, 0.8), 0.6)
				sfx.ring(at3, 30.0, 320.0, Color(0.6, 1.0, 0.6), 0.6, 10.0)
				await scr._h_anim._wait(0.45)
				continue
		if op == "" or dests.is_empty():
			continue
		var fx_group: String = FightScreen.EFFECT_FX.get(op, "")
		if fx_group != "" and Audio.has_sfx("spellfx_" + fx_group):
			Audio.play("spellfx_" + fx_group)
		var wait := SpellFx.play(scr._fx, op, {"op": op, "n": n}, from, dests, Color(0.95, 0.45, 0.9), player, scr._h_anim._shake, scr._h_anim._hitstop)
		if wait > 0.0:
			await scr._h_anim._wait(wait)


## FORGERY (was Alchemy; the user, 2026-11-28): for each new ticket the screen dims; bubbles of the three colours rise
## from the card, twisting round each other, and meet in a ball of light in the middle of the screen, which becomes the
## ticket, a shining light turning behind it. Click it: it shrinks and flies to its place, top left.
func _forgery(ids: Array) -> void:
	var r := scr.run
	var bar: TicketBar = null
	for n in scr.get_tree().root.find_children("*", "TicketBar", true, false):
		bar = n
	var first := r.tickets.size() - ids.size()
	var hidden := []
	if bar != null:  # (the new tickets are in your slots already: kept out of sight until they land there)
		for c in bar.get_children():
			if c is TicketView and int((c as TicketView).slot) >= first:
				(c as TicketView).modulate.a = 0.0
				hidden.append(c)
	var card := scr._h_anim._card_for("alchemy")
	var from := (card.global_position + card.size * card.scale / 2.0) if card else Vector2(960, 800)
	for k in ids.size():
		await _forge_one(String(ids[k]), from, bar, first + k)
	for c in hidden:
		if is_instance_valid(c):
			(c as TicketView).modulate.a = 1.0


func _forge_one(id: String, from: Vector2, bar: TicketBar, slot: int) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 6
	scr.add_child(layer)
	var ov := Control.new()
	ov.size = Vector2(1920, 1080)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(ov)
	var mid := Vector2(960, 470)
	var st := {"t": 0.0, "rays": 0.0, "spin": 0.0}
	ov.draw.connect(func():
		ov.draw_rect(Rect2(Vector2.ZERO, ov.size), Color(0, 0, 0, minf(0.7, float(st.t) * 2.0)))
		var g: float = st.rays
		if g <= 0.0:
			return
		for ring in 4:  # (the shining light turning behind the ticket: soft rays, a glow)
			var rr := 640.0 * g * (0.35 + ring * 0.22)
			for k in 18:
				var a0: float = float(st.spin) + TAU * k / 18.0
				ov.draw_colored_polygon(PackedVector2Array([mid, mid + Vector2.from_angle(a0) * rr, mid + Vector2.from_angle(a0 + TAU / 40.0) * rr]), Color(1.0, 0.92, 0.6, 0.11 * (1.0 - ring * 0.2)))
		for k in 6:
			ov.draw_circle(mid, (230.0 - k * 34.0) * g, Color(1.0, 0.85, 0.45, 0.07)))
	var ticker := func(dt: float) -> void:
		st.t = float(st.t) + dt
		st.spin = float(st.spin) + dt * 0.35
		ov.queue_redraw()
	var tk := Timer.new()  # (its own clock for the dim and the rays)
	tk.wait_time = 1.0 / 60.0
	tk.timeout.connect(func(): ticker.call(1.0 / 60.0))
	ov.add_child(tk)
	tk.start()
	var fx := Vfx.make(ov, 5)
	var cols := [Color(1.0, 0.45, 0.25), Color(0.35, 0.65, 1.0), Color(0.45, 0.95, 0.5)]
	var rise := 1.0
	for ci in 3:  # (three strands of bubbles, one per colour, twisting round each other as they rise and meet)
		var col: Color = cols[ci]
		var a0 := ci * TAU / 3.0
		fx.emit(from, rise, 0.0, func(vv: Vfx, it: Vfx.Item, d: float) -> void:
			var tt := it.t()
			var axis := from.lerp(mid, tt * tt * (3.0 - 2.0 * tt))
			var rad := 70.0 * (1.0 - tt) + 6.0
			var ang := a0 + tt * 14.0
			var p := axis + Vector2(cos(ang) * rad, sin(ang) * rad * 0.5)
			if randf() < 40.0 * d:
				var b := vv.part(p + SpellFx._jit(6), Vector2(0, -randf_range(10, 40)), col, randf_range(0.35, 0.6), randf_range(6, 12), Vfx.BUBBLE)
				b.add = false
				b.size1 = b.size0 * 0.6
			var gl := vv.part(p, Vector2.ZERO, Color(col, 0.55), 0.12, 16.0)
			gl.size1 = 4.0)
	fx.glow(mid, 120.0, Color(1, 1, 1, 0.9), 0.5, rise - 0.15)  # (the ball of light they make)
	fx.glow(mid, 260.0, Color(1.0, 0.9, 0.6, 0.6), 0.7, rise - 0.15)
	fx.ring(mid, 10.0, 260.0, Color(1, 0.95, 0.75), 0.45, 9.0, rise)
	await scr.get_tree().create_timer(rise + 0.1).timeout
	if not is_instance_valid(ov):
		return
	st.rays = 1.0
	fx.flare(mid, 700.0, Color(1, 0.95, 0.8, 0.9), 0.35)
	fx.burst(mid, 30, Color(1, 0.95, 0.75), Vector2(200, 560), Vector2(0.4, 0.8), Vector2(4, 9))
	var tv := TicketView.make(id, 200.0)
	tv.size = tv.custom_minimum_size
	tv.position = mid - tv.size / 2.0
	tv.pivot_offset = tv.size / 2.0
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.scale = Vector2(0.1, 0.1)
	layer.add_child(tv)  # (over the dimmed screen, not in it: the dim fades away as it flies)
	tv.create_tween().tween_property(tv, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	var name_l := UiTheme.heading(String(Tickets.get_def(id).get("name", "")), 40, Color(1.0, 0.9, 0.55))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.size = Vector2(1920, 60)
	name_l.position = Vector2(0, mid.y + 130)
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(name_l)
	Audio.play("spell_glow", -2.0)
	var clicked := [false]
	ov.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			clicked[0] = true)
	while not clicked[0] and is_instance_valid(ov):  # (it waits for your click)
		await scr.get_tree().process_frame
	if not is_instance_valid(ov):
		return
	name_l.queue_free()
	var to := Vector2(140, 140)
	var to_h := TicketBar.H
	if bar != null:
		for c in bar.get_children():
			if c is TicketView and int((c as TicketView).slot) == slot:
				to = (c as Control).get_global_rect().get_center()
	var tw := tv.create_tween().set_parallel()
	tw.tween_property(tv, "position", to - tv.size / 2.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(tv, "scale", Vector2.ONE * (to_h / 200.0), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var fade := ov.create_tween()
	fade.tween_property(ov, "modulate:a", 0.0, 0.4)
	await tw.finished
	if bar != null:
		for c in bar.get_children():
			if c is TicketView and int((c as TicketView).slot) == slot:
				(c as TicketView).modulate.a = 1.0
	Juice.pop(scr.get_tree(), to, Color(1.0, 0.85, 0.45))
	Audio.play("elem_pickup")
	layer.queue_free()
