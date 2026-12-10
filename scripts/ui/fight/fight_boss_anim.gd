class_name FightBossAnim
extends RefCounted
## Enemy/boss turn banners, weapon strikes, steals, and boss set-piece animations (extracted from fight_anim.gd).

var scr: FightScreen


func _init(p_owner: FightScreen) -> void:
	scr = p_owner


## The Retainer's support moves: the hand goes down and comes up fast and the bottle flies to the Samurai, the fan waves, the gong is struck (see Creature.retainer_play).
func _retainer_acts(v: EnemyView, ev: Dictionary) -> void:
	var wait := v.creature.retainer_play(String(ev.kind))
	if ev.kind == "bottle":
		await scr._h_anim._wait(RetainerRig.release_time())  # (the hand goes down, stops, and starts to come up: the bottle leaves it now)
		_throw_bottle(v)
		wait -= RetainerRig.release_time()
	await scr._h_anim._wait(maxf(0.1, wait - 0.5))


## The bottle leaves the Retainer's hand and curves over to the Samurai (an arc, as if thrown).
func _throw_bottle(v: EnemyView) -> void:
	var target: EnemyView = null
	for e in scr._views:
		if is_instance_valid(scr._views[e]) and e.has_passive("avenger") and not e.is_dead():
			target = scr._views[e]
	var path := Creature.enemy_path("samurai_bottle.png", 2)
	if target == null or path == "":
		return
	var held: Array = v.creature.retainer_bottle()
	var from: Vector2 = held[0]
	var to := target.creature.global_position + target.creature.size * Vector2(0.5, 0.4)
	var bottle := Sprite2D.new()
	bottle.texture = load(path)
	var k: float = float(held[1]) / float(bottle.texture.get_width())
	bottle.scale = Vector2.ONE * k
	bottle.global_position = from
	scr._fx.add_child(bottle)
	var arc := maxf(70.0, absf(from.x - to.x) * 0.25)
	var tw := scr.create_tween()
	tw.tween_method(func(q: float): bottle.global_position = from.lerp(to, q) + Vector2(0.0, -arc * sin(q * PI)), 0.0, 1.0, 0.65)
	tw.parallel().tween_property(bottle, "rotation", -TAU * 1.5, 0.65)
	await tw.finished
	bottle.queue_free()


## The Samurai has fallen: his Retainer says so, kneels, and leaves the stage.
func _retainer_yields(r: EnemyState) -> void:
	var rv: EnemyView = scr._views.get(r)
	if rv != null and is_instance_valid(rv):
		rv.creature.retainer_yield()
	await scr._h_talk._speech(r, "I yield.", 1.6)
	await scr._h_talk._speech(r, "You defeated my master honorably. Cheers to you.", 2.6)  # (and his sake is yours: Fight.drops)
	var v: EnemyView = scr._views.get(r)
	if v != null and is_instance_valid(v):
		var tw := v.create_tween().set_parallel()
		tw.tween_property(v, "position:y", v.position.y + 40.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_property(v, "modulate:a", 0.0, 0.6)
		await tw.finished


## The Veiled Eyes' laser: a violet beam from its eyes to you (the hit lands right after).
func _eye_laser(e: EnemyState) -> void:
	var v: EnemyView = scr._views.get(e)
	if v == null or not is_instance_valid(v.creature):
		return
	var cr := v.creature
	var from := cr.global_position + Vector2(cr.size.x * 0.5, cr.size.y * (0.5 if e.phase < 2 else 0.4))
	if cr._puppet:
		from = cr.veil_eyes_point()  # (its purple eyes are at the same height in both phases)
	var to := scr._h_anim._attack_point()
	Audio.play("spell_glow")
	var fx := Vfx.make(scr._fx, 80)
	fx.shaker = scr._h_anim._shake
	for k in 2:  # (soft beams, like the glow of its eyes)
		var gap := Vector2(-22.0 if k == 0 else 22.0, 0)
		var beam := SoftBeam.new()
		beam.a = from + gap - scr._fx.global_position
		beam.b = to - scr._fx.global_position
		beam.color = Color(0.7, 0.35, 1.0)
		beam.width = 9.0
		beam.life = 0.42
		scr._fx.add_child(beam)
	fx.glow(from, 90, Color(0.75, 0.4, 1.0, 0.9), 0.35)
	fx.glow(to, 120, Color(0.75, 0.4, 1.0, 0.8), 0.3, 0.1)
	fx.shake(6.0, 0.1)
	await scr._h_anim._wait(0.22)


## The theft: it is pulled up out of sight, drops on its thread right in front of you, picks one of your spells
## up, is pulled up again with it, and comes back down to its place (the cocoon appears next).
func _spider_steal(e: EnemyState, sp: Dictionary) -> void:
	var v: EnemyView = scr._views.get(e)
	var card := scr._h_anim._card_for(sp.id)
	if v == null or not is_instance_valid(v.creature):
		return
	var cr := v.creature
	while is_instance_valid(cr) and cr.unveiling():  # (it is still coming out of its veil: the theft comes after)
		await FightWait.frame(scr)
	if not is_instance_valid(cr):
		return
	var z := cr.z_index
	var slow := FightScreen.SPIDER_SLOW
	cr.z_index = 120
	Audio.play("elem_pickup")
	var up := cr.create_tween()
	up.tween_property(cr, "global_position:y", -cr.size.y - 40.0, 0.35 * slow).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	await up.finished
	var grab := Vector2(960, 700)
	if card:
		grab = card.global_position + Vector2(card.size.x * card.scale.x / 2.0, 0)
	cr.global_position = Vector2(grab.x - cr.size.x / 2.0, -cr.size.y - 40.0)
	var down := cr.create_tween()
	down.tween_property(cr, "global_position:y", grab.y - cr.size.y * 0.85, 0.4 * slow).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await down.finished
	cr.hit(0.4)  # (it snatches)
	# it changes its stance (the legs fold in and down) and the card is taken into them, in front of its fangs
	var pose := cr.create_tween().set_parallel()
	pose.tween_property(cr, "steal_pose", 1.0, 0.3 * slow).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var ghost: SpellCard = null
	if card:
		ghost = SpellCard.make(sp)
		ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ghost.z_index = 119  # (behind the spider: its legs are over the card's edges)
		scr._fx.add_child(ghost)
		ghost.global_position = card.global_position
		ghost.scale = card.scale
		card.modulate.a = 0.0
		var spot: Array = cr.steal_card_spot()
		var want := float(spot[1]) / maxf(1.0, ghost.size.x)
		pose.tween_property(ghost, "global_position", spot[0], 0.3 * slow).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		pose.tween_property(ghost, "scale", Vector2(want, want), 0.3 * slow).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	Audio.play("elem_remove")
	await pose.finished
	await scr._h_anim._wait(0.2 * slow)
	# it is pulled up with the card
	var off := cr.create_tween().set_parallel()
	var lift: float = (-cr.size.y - 300.0) - cr.global_position.y
	off.tween_property(cr, "global_position:y", -cr.size.y - 300.0, 0.45 * slow).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if ghost:
		off.tween_property(ghost, "global_position:y", ghost.global_position.y + lift, 0.45 * slow).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)  # (the card rides up with it)
	await off.finished
	if ghost:
		ghost.queue_free()
	cr.steal_pose = 0.0
	cr.z_index = z
	scr._spider_away = e  # (it stays up there: the cocoon is let down first, then the spider comes back, see _spider_return)
	# up there, out of sight, it rolls the card into a cocoon: the rolling sound plays right through, and only then is the cocoon let down
	Audio.play("sfx_cocoon_roll")
	await scr._h_anim._wait(maxf(1.0, Audio.get_sfx_length("sfx_cocoon_roll")))


func _slow_of(e: EnemyState) -> float:
	return FightScreen.SPIDER_SLOW if e != null and (e.id == "veiled_eyes" or e.id.begins_with("spiderling") or e.id == "spider_cocoon") else 1.0


## The puppet of a view lifted by `off` px (0 = standing; ENEMY_UP = up in the ropes, out of sight). It moves the Creature's own edges, so the row's layout leaves it alone.
func _lift_creature(cr: Creature, off: float) -> void:
	if not cr.has_meta("base_edges"):
		cr.set_meta("base_edges", Vector2(cr.offset_top, cr.offset_bottom))
	var base: Vector2 = cr.get_meta("base_edges")
	cr.offset_top = base.x + off
	cr.offset_bottom = base.y + off


## A rebuilt view of the spider that is up in the ropes: out of sight, high above its place (it is let down by _spider_return).
func _hold_spider_up(v: EnemyView) -> void:
	v.modulate.a = 0.0
	_lift_creature(v.creature, FightScreen.ENEMY_UP)


## A puppet that arrives in the middle of a fight (the Silk Cocoon) is let down from above on its rope: a fall, then a few bobs. At the spiders' slow speed.
func _drop_view_in(v: EnemyView) -> void:
	if not is_instance_valid(v) or not is_instance_valid(v.creature):
		return
	var slow := _slow_of(v.enemy)
	var cr := v.creature
	_lift_creature(cr, FightScreen.ENEMY_UP)
	v.modulate.a = 1.0
	var tw := scr.create_tween()
	tw.tween_method(func(t: float):
		if not is_instance_valid(cr):
			return
		var off := 0.0
		if t < FightScreen.ENEMY_LET_DOWN:
			var u := t / FightScreen.ENEMY_LET_DOWN
			off = FightScreen.ENEMY_UP * (1.0 - u * u)
		else:
			var sec := t - FightScreen.ENEMY_LET_DOWN
			off = 20.0 * exp(-4.5 * sec) * sin(TAU * 1.8 * sec)
		_lift_creature(cr, off), 0.0, FightScreen.ENEMY_LET_DOWN + FightScreen.ENEMY_SPRING, (FightScreen.ENEMY_LET_DOWN + FightScreen.ENEMY_SPRING) * slow)
	await tw.finished
	if is_instance_valid(cr):
		_lift_creature(cr, 0.0)


## The spider comes back down to its place after the cocoon has been let down.
func _spider_return(e: EnemyState) -> void:
	if e != scr._spider_away:
		return  # (it has come back already: the cocoon's drop called for it)
	scr._spider_away = null
	var v: EnemyView = scr._views.get(e)
	if v == null or not is_instance_valid(v.creature):
		return
	var cr := v.creature
	_lift_creature(cr, FightScreen.ENEMY_UP)
	v.modulate.a = 1.0
	var back := scr.create_tween()
	back.tween_method(func(o: float):
		if is_instance_valid(cr):
			_lift_creature(cr, o), FightScreen.ENEMY_UP * 0.4, 0.0, 0.45 * FightScreen.SPIDER_SLOW).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await back.finished
	if is_instance_valid(cr):
		_lift_creature(cr, 0.0)


## Mend: a ball of light flies from the enemy that mends to each new Essence (in its own or an ally's row), the same comet as
## a spell's "gain Essence next turn"; each new Essence appears as its ball lands.
func _mend_light(caster: EnemyState, gains: Array) -> void:
	var cv: EnemyView = scr._views.get(caster)
	if cv == null or not is_instance_valid(cv.creature):
		await scr._h_anim._wait(0.2)
		return
	await FightWait.frame(scr)  # (the rows were just rebuilt: let them lay out first)
	var from := cv.creature.get_global_rect().get_center()
	var dests := []
	var i := 0
	for g in gains:
		var tv: EnemyView = scr._views.get(g.enemy)
		if tv == null or int(g.index) >= tv._hp_icons.size():
			continue
		var icon: Control = tv._hp_icons[int(g.index)]
		var at := tv.hp_point(int(g.index))
		dests.append({"body": at, "row": at, "el": g.el, "px": icon.size.x, "ghost": false})
		icon.modulate.a = 0.0  # (it shows when its ball lands)
		var tw := icon.create_tween()
		tw.tween_interval(i * 0.13 + 0.62)
		tw.tween_property(icon, "modulate:a", 1.0, 0.25)
		i += 1
	if dests.is_empty():
		await scr._h_anim._wait(0.2)
		return
	var dur := SpellFx.play(scr._fx, "draw", {"op": "draw", "n": dests.size()}, from, dests, Color.WHITE, Vector2.ZERO, scr._h_anim._shake, scr._h_anim._hitstop)
	await scr._h_anim._wait(maxf(dur, 0.62 + dests.size() * 0.13 + 0.25))


## An enemy steps forward and says what it's about to do.
func _enemy_turn_start(ev: Dictionary) -> void:
	var actor: EnemyView = scr._views.get(ev.enemy)
	for v in scr._views.values():
		v.modulate = Color.WHITE if v == actor else Color(0.55, 0.55, 0.6)
	if actor == null:
		return
	ShowFx.enemy_turn(scr, actor)
	if not ev.enemy.has_passive("behind_shield"):  # (the Necromancer doesn't step forward: he leans out, see _necro_peek)
		var tw := actor.creature.create_tween()
		actor.creature.pivot_offset = actor.creature.size / 2.0
		tw.tween_property(actor.creature, "scale", Vector2(1.12, 1.12), 0.15)
		tw.tween_property(actor.creature, "scale", Vector2.ONE, 0.2)
	if is_instance_valid(actor.creature):  # (2026-11-30: the lights go down to a red spotlight on whoever acts: it moves from enemy to enemy)
		var ab := actor.creature.global_position + actor.creature.size / 2.0
		scr._h_anim._spot([Vector3(ab.x, ab.y, _body_r(actor.creature) * 1.7)], FightScreen.TURN_READ_TIME + 0.8, StageLight.DANGER)
	var m: Dictionary = ev.move
	var words := "💫 Stunned: it skips its turn." if ev.get("stunned", false) else _move_words(m, ev.enemy)
	await _file_turn_box()  # (in case the last one is still up)
	# what it's about to do, in a box at the top of the screen; it stays up while the enemy acts
	var box := scr._h_anim._callout_panel("[b]%s[/b]\n%s" % [ev.enemy.name, Keywords.colorize(words)], Color(1, 0.55, 0.4))
	box.custom_minimum_size.x = 420
	_turn_box = box
	await FightWait.frame(scr)
	if not is_instance_valid(box):
		return
	box.position = Vector2(960.0 - box.size.x / 2.0, FightScreen.TURN_BOX_Y)
	box.pivot_offset = box.size / 2.0
	box.modulate.a = 0.0
	box.scale = Vector2(0.85, 0.85)
	var pop := box.create_tween().set_parallel(true)
	pop.tween_property(box, "modulate:a", 1.0, 0.15)
	pop.tween_property(box, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await scr._h_anim._wait(FightScreen.TURN_READ_TIME)  # a moment to read it before it happens


var _turn_box: PanelContainer


## Once the enemy has acted, its box quietly fades away (its line is already in the log).
func _file_turn_box() -> void:
	var box := _turn_box
	_turn_box = null
	if box == null or not is_instance_valid(box):
		return
	var tw := box.create_tween()
	tw.tween_property(box, "modulate:a", 0.0, 0.3)
	tw.tween_callback(box.queue_free)
	await scr._h_anim._wait(0.15)


func _move_words(m: Dictionary, e: EnemyState) -> String:
	var parts := []
	while not m.is_empty():
		var look: Array = IntentChip.LOOK.get(m.kind, ["", Color.WHITE])
		if m.kind == "attack":
			var hits: int = m.get("hits", 1)
			parts.append("%s Attack %d%s" % [look[0], IntentChip.attack_damage(m, e), (" × %d" % hits) if hits > 1 else ""])
		else:
			parts.append("%s %s" % [look[0], EnemyDefs.describe_move(IntentChip._single(m), e.dmg_bonus)])
		m = m.get("also", {})
	return " + ".join(parts)


## The Bug Hunter strikes its own head: the striker swings up onto the bell, it rings and shakes. `alarm`: it rings the
## alarm for a Sentinel (three strikes, louder, longer). Returns when the first ring lands (the hit shows then).
func _bell_strike(v: EnemyView, alarm: bool) -> void:
	if not is_instance_valid(v) or not is_instance_valid(v.creature):
		return
	var c := v.creature
	if c.has_bug():
		# its pieces act it out (BugHunterRig, the PDF): the arm lowers slowly, then comes up fast onto the bell: that instant is the blow (sound, rings, shudder)
		var hits: Array = c.bug_strike(3 if alarm else 1)
		await scr._h_anim._wait(maxf(0.0, float(hits[0]) - 0.05))  # (the sounds start a hair before their blow)
		Audio.play("bell_alarm" if alarm else "bell_strike", -2.0)
		await scr._h_anim._wait(0.05)
		scr._h_anim._shake(3.0 if alarm else 2.0)
		for i in range(1, hits.size()):  # (the alarm: the other two blows, on their beat)
			await scr._h_anim._wait(float(hits[i]) - float(hits[i - 1]))
			scr._h_anim._shake(3.0)
		return
	var dur := 1.0
	var tw := c.create_tween()
	tw.tween_property(c, "bell_t", 1.0, dur).from(0.0)
	if alarm:
		tw.tween_property(c, "bell_t", 1.0, dur).from(0.0)
		tw.tween_property(c, "bell_t", 1.0, dur).from(0.0)
	tw.tween_callback(func(): c.bell_t = -1.0)
	await scr._h_anim._wait(dur * 0.28)
	Audio.play("bell_alarm" if alarm else "bell_strike", -2.0)
	scr._h_anim._shake(3.0 if alarm else 2.0)


## The attacker lunges at you: slash marks, a shake, and the HP bar (or the Shield glass) takes the hit.
func _enemy_attack(ev: Dictionary) -> void:
	var v: EnemyView = scr._views.get(ev.enemy)
	var target := scr._h_anim._attack_point()
	var styled := false
	var hedge: HedgeWall = v.hedges_by_side.get(ev.get("part", ""), null) if v else null
	if is_instance_valid(hedge):
		# one of the Matron's walls attacks: the hedge itself lunges
		var toward := (target - (hedge.global_position + hedge.size / 2.0)).normalized() * 60.0
		var tw := hedge.create_tween()
		tw.tween_property(hedge, "offset", -toward * 0.3, 0.12)
		tw.parallel().tween_property(hedge, "squash", 0.92, 0.12)
		tw.tween_property(hedge, "offset", toward, 0.09)
		tw.parallel().tween_property(hedge, "squash", 1.2, 0.09)
		tw.tween_interval(0.12)
		tw.tween_property(hedge, "offset", Vector2.ZERO, 0.2)
		tw.parallel().tween_property(hedge, "squash", 1.0, 0.2)
		await scr._h_anim._wait(0.2)
	elif v and String(ev.get("throw", "")) != "":
		target = await OrphanFx.throw_item(scr, v.creature.global_position + Vector2(v.creature.size.x * 0.5, 40.0), target, String(ev.throw))  # (the hit shows where it lands)
	elif v and v.creature.has_rig() and ev.enemy.id == "hand_spear":
		target = await _spear_stab(v, float(ev.n))  # (the spear thrusts up into your HP bar: the hit lands there)
	elif v and v.creature.has_rig() and ev.enemy.id == "hand_sword":
		target = await _sword_slash(v, float(ev.n))  # (the blade cuts across your HP bar: the hit lands there)
	elif v and v.creature.has_rig() and ev.enemy.id == "hand_crossbow" and _arrow_tex() != null:
		target = await _arrow_shot(v, float(ev.n))  # (the bolt flies up and sticks in your HP bar: the hit lands there)
	elif v and ev.enemy.id == "bug_hunter":
		await _bell_strike(v, false)  # (it strikes its own head: the bell rings, and that is the hit)
	elif v and v.creature.has_samurai():
		await scr._h_anim._wait(v.creature.samurai_strike(int(ev.get("hit", 0)), int(ev.get("hits", 1))))  # (the swing plays; the blow lands when his sword comes down)
	elif v and v.creature.has_rig():
		# a Handyman hand: the arm winds back and swings down at you (about its shoulder and its elbow)
		_arm_swing(v.creature, 1.0)
		await scr._h_anim._wait(0.23)
	elif v and not v.creature.is_dragon():
		styled = true
		await _foe_strike(v, ev, target)  # (2026-11-30: a warning, its own kind of blow, and the swing back)
	elif v:
		v.creature.dragon_fx()
		var c := v.creature
		var home := c.position
		var toward := (target - (c.global_position + c.size / 2.0)).normalized() * 70.0
		c.pivot_offset = c.size / 2.0
		var sl := _slow_of(ev.enemy)  # (the spiders move at half speed)
		var tw := c.create_tween()
		tw.tween_property(c, "position", home - toward * 0.3, 0.12 * sl)  # wind up
		tw.parallel().tween_property(c, "scale", Vector2(0.92, 0.92), 0.12 * sl)
		tw.tween_property(c, "position", home + toward, 0.09 * sl)  # lunge
		tw.parallel().tween_property(c, "scale", Vector2(1.3, 1.3), 0.09 * sl)
		tw.tween_interval(0.12 * sl)
		tw.tween_property(c, "position", home, 0.2 * sl)
		tw.parallel().tween_property(c, "scale", Vector2.ONE, 0.2 * sl)
		await scr._h_anim._wait(maxf(0.2 * sl, c.dragon_hit_time()))  # (the Winter Wyvern's bite or slam takes longer to land)
	var was_blocked: bool = ev.get("blocked", false)
	if styled and ev.n > 0:
		_punch(clampf(float(ev.n) / maxf(1.0, scr.fight.player.max_hp * 0.25), 0.0, 1.0))
	if not styled or was_blocked or EnemyFx.style_of(String(ev.enemy.id)) == "blade":  # (the styled blows have their own impact; the blade's is these cuts, and a blocked blow's the blue ones)
		SaberSlash.hit(scr._fx, _slash_point(), was_blocked and ev.n == 0, float(ev.n), scr.fight.player.max_hp)  # (the light-saber cuts, sparks and red vignette: the two cuts cross on the bar at the HP you have left)
	Audio.play("sfx_player_hit" if ev.n > 0 else "release_armour_block")
	if was_blocked:
		scr._hp_bar.crack()
	# bigger hits feel bigger: more shake, a red flash, and a moment's hit-stop on heavy blows
	var hurt: float = float(ev.n) / maxf(1.0, scr.fight.player.max_hp)
	scr._h_anim._shake(clampf(7.0 + ev.n * 0.9, 7.0, 30.0) if ev.n > 0 else 5.0)
	SaberSlash.chroma(scr, clampf(0.9 + hurt * 2.0, 0.9, 1.6) if ev.n > 0 else 0.5)
	if ev.n > 0:
		scr._danger.flash(0.35 + hurt * 3.0)
		if ev.n >= 10:
			scr._h_anim._hitstop(0.05 + minf(ev.n, 40) / 500.0)
	if ev.n > 0:
		scr._h_anim._pop_number("-%d" % ev.n, target + Vector2(0, -80), UiTheme.DANGER, clampf(float(ev.n) / 20.0, 0.2, 1.0))  # (2026-11-27: it pops, like the hits you deal)
		var tw2 := scr._player_panel.create_tween()
		tw2.tween_property(scr._player_panel, "modulate", Color(1.6, 0.6, 0.6), 0.08)
		tw2.tween_property(scr._player_panel, "modulate", Color.WHITE, 0.3)
	else:
		scr._h_anim._float_text("Blocked!", target + Vector2(-40, -70), Color(0.6, 0.85, 1))
	scr._h_hud._refresh_all()
	await scr._h_anim._wait(0.6)


## An enemy's blow in three beats (2026-11-30, the user: "spectacular", "match what the enemy IS"; see EnemyFx):
## the warning: a red spotlight on it and on your chant, it rears back on its rope (a heavy body rises instead) while
## its colour gathers on it and a glint flashes; a big hit (a quarter of your HP or more) winds up longer, with a
## closing red ring and a rumble. The strike: it lunges (a thrower only leans in) and its blow leaves it (EnemyFx.strike).
## The recovery: it swings back home on its rope and wobbles. Returns once the blow has landed.
func _foe_strike(v: EnemyView, ev: Dictionary, target: Vector2) -> void:
	var c := v.creature
	var id := String(ev.enemy.id)
	var st := EnemyFx.style_of(id)
	var col := EnemyFx.color_of(id)
	var n := int(ev.n)
	var heavy := clampf(float(n) / maxf(1.0, scr.fight.player.max_hp * 0.25), 0.0, 1.0)
	var sl := _slow_of(ev.enemy)
	var body := c.global_position + c.size / 2.0
	scr._h_anim._spot([Vector3(body.x, body.y, _body_r(c) * 1.7), Vector3(target.x, target.y, 280.0)], 2.2, StageLight.DANGER)
	var home := c.position
	var toward := (target - body).normalized()
	var rises := st in EnemyFx.RISE
	var ranged := st in EnemyFx.RANGED
	c.pivot_offset = c.size / 2.0
	# the warning
	var wind := (0.32 + 0.22 * heavy) * sl
	var back := Vector2(0.0, -(80.0 + 50.0 * heavy)) if rises else -toward * (46.0 + 34.0 * heavy)
	var tw := c.create_tween()
	tw.tween_property(c, "position", home + back, wind).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(c, "scale", Vector2(0.93, 1.09) if rises else Vector2(1.07, 0.9), wind).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	c.kick(signf(toward.x) * 0.9)  # (it leans away on its rope)
	var at := body - scr._fx.global_position
	var fx := Vfx.make(scr._fx, 64)
	var r := _body_r(c)
	fx.glow(at, r * 3.2, Color(col, 0.4), wind + 0.2)
	VfxAtmos.charge(scr._fx, c, at, col, wind, r)
	for i in 16:
		var ang := randf() * TAU
		var dd := randf_range(r * 1.4, r * 2.4)
		var p := fx.part(at + Vector2.from_angle(ang) * dd, -Vector2.from_angle(ang) * dd / wind, col.lerp(Color.WHITE, 0.4), wind, randf_range(3.0, 6.0), Vfx.SPARK, randf() * wind * 0.4)
		p.stretch = 0.12
		p.size1 = 1.5
	fx.flare(at + Vector2(r * 0.35, -r * 0.4), r * 3.0, Color(1.0, 0.95, 0.9), 0.24, maxf(0.0, wind - 0.1))  # (the glint just before it strikes)
	if heavy >= 0.5:
		fx.ring(at, r * 2.6, r * 0.5, Color(1.0, 0.25, 0.2, 0.85), wind, 5.0)
		fx.sigil(at + Vector2(0, r * 0.9), r * 1.5, Color(1.0, 0.3, 0.25, 0.8), wind + 0.4, 6, 0.0, 0.3, 2.0)
		scr._h_anim._quake(wind, 3.0 + 4.0 * heavy)
	Audio.play("spell_glow", -10.0, 0.7)
	var path := AttackPath.make(scr._fx, body - scr._fx.global_position, target - scr._fx.global_position, col.lerp(Color(1.0, 0.3, 0.25), 0.4), wind * 0.9)  # (its way to you draws itself while it winds up, the user 2026-12-02)
	await scr._h_anim._wait(wind)
	if is_instance_valid(path):
		path.fire()
	if not is_instance_valid(c):
		return
	# the strike
	var reach := (40.0 if ranged else 120.0) + 30.0 * heavy
	var hit_pos := home + toward * reach if not rises else home + Vector2(0.0, 30.0) + toward * 50.0
	var tw2 := c.create_tween()
	tw2.tween_property(c, "position", hit_pos, (0.08 if not rises else 0.1) * sl).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw2.parallel().tween_property(c, "scale", Vector2(1.18, 0.86) if rises else Vector2(1.12, 1.22), 0.08 * sl)
	tw2.tween_interval(0.14 * sl)
	tw2.tween_property(c, "position", home, 0.42 * sl).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw2.parallel().tween_property(c, "scale", Vector2.ONE, 0.42 * sl).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	await scr._h_anim._wait((0.1 if rises else 0.06) * sl)
	if not is_instance_valid(c):
		return
	var from := c.global_position + c.size / 2.0
	var land := EnemyFx.strike(scr._fx, id, from, target, n, heavy, scr._h_anim._shake, scr._h_anim._hitstop)
	c.kick(-signf(toward.x) * Creature.SWING_PUSH * 0.8)  # (the follow-through: it swings on past and wobbles home)
	await scr._h_anim._wait(land)


## About how big a puppet's body is (half of it), whatever the size of its box: for its spotlight and glows.
func _body_r(c: Control) -> float:
	return clampf(minf(c.size.x, c.size.y) * 0.42, 90.0, 190.0)


## A punch of the camera at you when a blow lands: the whole screen swells a little and settles (with the shake).
func _punch(heavy: float) -> void:
	scr.pivot_offset = scr.size / 2.0
	var tw := scr.create_tween()
	tw.tween_property(scr, "scale", Vector2.ONE * (1.012 + 0.02 * heavy), 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(scr, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## The Winter Wyvern's Fireball leaves its hover, curves across the stage into your HP bar and bursts there. Returns the point it burst at.
func _fireball_fly(v: EnemyView) -> Vector2:
	var cr: Creature = v.creature
	var target := scr._hp_bar.get_global_rect().get_center()
	var ft: Texture2D = cr.dragon_fx_tex("fireball")
	var from := cr.dragon_ball_point()
	var sc0 := cr.dragon_ball_width() / float(ft.get_width())
	cr.dragon_hide_ball()
	var ball := Sprite2D.new()
	ball.texture = ft
	ball.z_as_relative = false
	ball.z_index = 300
	ball.global_position = from
	ball.scale = Vector2(sc0, sc0)
	scr.add_child(ball)
	Audio.play(FightScreen.LAUNCH_SFX.get("F", "elem_pickup"))
	var mid := (from + target) * 0.5 + Vector2(0.0, -140.0)  # (it arcs up and over, then drops on the bar)
	var tw := scr.create_tween()
	tw.tween_method(func(u: float) -> void:
		if not is_instance_valid(ball):
			return
		var k := u * u * (3.0 - 2.0 * u) * 0.35 + u * 0.65  # (slow to leave, quick to land)
		var p := from.lerp(mid, k).lerp(mid.lerp(target, k), k)
		var dir := (p - ball.global_position)
		if dir.length() > 0.5:
			ball.rotation = dir.angle() + PI  # (its flame tail is on the right of the picture)
		ball.global_position = p
		ball.scale = Vector2(sc0, sc0) * (1.0 + 0.4 * k), 0.0, 1.0, 0.62)
	await scr._h_anim._wait(0.62)
	if is_instance_valid(ball):
		ball.queue_free()
	var bt: Texture2D = cr.dragon_fx_tex("burst")
	if bt != null:
		var star := Sprite2D.new()
		star.texture = bt
		star.z_as_relative = false
		star.z_index = 300
		star.global_position = target
		var s0 := 150.0 / float(bt.get_width())
		star.scale = Vector2(s0, s0)
		scr.add_child(star)
		var tb := star.create_tween()
		tb.tween_property(star, "scale", Vector2(s0, s0) * 2.6, 0.4).set_ease(Tween.EASE_OUT)
		tb.parallel().tween_property(star, "modulate:a", 0.0, 0.4)
		tb.tween_callback(star.queue_free)
	Audio.play(FightScreen.IMPACT_SFX.get("F", "sfx_damage_hit"))
	return target


## The Sword Hand strikes: its arm reaches up over the screen to your HP bar, the blade held back at one side, then cuts across the part of the bar the
## hit takes away. Returns the point the blade lands on (the caller plays the impact and the damage there).
func _sword_slash(v: EnemyView, _dmg: float) -> Vector2:
	var cr: Creature = v.creature
	var target := scr._hp_bar.get_global_rect().get_center() + Vector2(-20.0, 0.0)  # (the whole bar, not the part this hit took: that part moves with your HP, and so would the cut; 20 px to the left of the middle)
	cr.tip_z = PuppetStage.CEILING_Z + 3
	cr.poke_target = target + Vector2(-110.0, -45.0)  # (wound up: above and behind the bar)
	var reach := scr.create_tween()
	reach.tween_property(cr, "poke", 1.0, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await reach.finished
	await scr._h_anim._wait(0.15)
	var cut := scr.create_tween()  # (the cut: fast, down and across the bar)
	cut.tween_property(cr, "poke_target", target + Vector2(110.0, 25.0), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await cut.finished
	scr._h_anim._cards._hammer_retreat(cr)
	return target


func _arrow_tex() -> Texture2D:
	var path := Creature.enemy_path("handyman/arrow.png", 1)
	return load(path) as Texture2D if path != "" else null


## Where the saber cuts cross: on the HP bar at the HP you have left (HP is already down when the attack plays): 35 HP and a 5 damage hit = the 30 HP mark,
## the edge between the part that stays and the part the hit took.
func _slash_point() -> Vector2:
	var mx := maxf(1.0, scr.fight.player.max_hp)
	var frac := clampf(scr.fight.player.hp / mx, 0.02, 0.98)
	var r := scr._hp_bar.get_global_rect()
	return Vector2(r.position.x + r.size.x * frac, r.position.y + r.size.y * 0.5)


## Where the bolt sticks in the HP bar: the middle of the part the hit has just taken away (HP is already down when the attack plays).
func _arrow_target(dmg: float) -> Vector2:
	var mx := maxf(1.0, scr.fight.player.max_hp)
	var frac := clampf((clampf(scr.fight.player.hp, 0.0, mx) + dmg * 0.5) / mx, 0.03, 0.97)
	var r := scr._hp_bar.get_global_rect()
	return Vector2(r.position.x + r.size.x * frac, r.position.y + r.size.y * 0.5)


func _arrow_shot(v: EnemyView, dmg: float) -> Vector2:
	var tex := _arrow_tex()
	var cr: Creature = v.creature
	var sc := FightScreen.ARROW_LEN / float(tex.get_width())
	var arrow := Sprite2D.new()
	arrow.texture = tex
	arrow.z_as_relative = false
	arrow.z_index = 300
	arrow.modulate.a = 0.0
	var hand := cr.hand_global()
	var bow := float(Creature.AIM_BOW["hand_crossbow"])
	var rest_dir := float(cr._rig.theta2) + bow  # (where the bow points while it idles)
	var target := _arrow_target(dmg)
	var aim_dir := (target - hand).angle()
	arrow.global_position = hand + Vector2.from_angle(rest_dir) * FightScreen.ARROW_NOCK
	arrow.rotation = rest_dir + PI  # (the head is on the left of the picture)
	arrow.scale = Vector2(sc, sc) * 0.8
	scr.add_child(arrow)
	var tw := arrow.create_tween()
	tw.tween_property(arrow, "modulate:a", 1.0, 0.2)
	tw.parallel().tween_property(arrow, "scale", Vector2(sc, sc), 0.2)
	await scr._h_anim._wait(0.3)  # (it lies on the bow a moment)
	var fin := [rest_dir]  # (the direction the bolt ends up pointing in)
	var turn := scr.create_tween()  # (arm, hand, bow and bolt turn as one, then hold the aim for a second, trembling a little)
	turn.tween_method(func(u: float) -> void:
		if not is_instance_valid(cr) or not is_instance_valid(arrow):
			return
		var k := smoothstep(0.0, 0.35, u)  # (0.35 s of turning, then the hold)
		cr.aim_dir = (target - cr.hand_global()).angle()  # (the hand moves as the arm turns: aim from where it is now)
		cr.aim = k
		var d := lerp_angle(rest_dir, cr.aim_dir, k) + (sin(u * 60.0) * 0.015 if u > 0.4 else 0.0)
		fin[0] = d
		arrow.global_position = cr.hand_global() + Vector2.from_angle(d) * FightScreen.ARROW_NOCK
		arrow.rotation = d + PI, 0.0, 1.35, 1.35)
	await scr._h_anim._wait(1.35)
	aim_dir = cr.aim_dir
	var aim_rot: float = float(fin[0]) + PI
	var dir := Vector2.from_angle(aim_dir)
	var stuck := target + dir * 12.0 - dir * FightScreen.ARROW_LEN * 0.5  # (the head goes in a little past the surface)
	var from := arrow.global_position
	_arm_swing(cr, 0.4)  # (the bow kicks)
	var fly := arrow.create_tween()
	fly.tween_property(arrow, "global_position", from + (stuck - from), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await scr._h_anim._wait(0.3)
	var wob := arrow.create_tween()  # (it shudders in the wood)
	wob.tween_property(arrow, "rotation", aim_rot + 0.07, 0.05)
	wob.tween_property(arrow, "rotation", aim_rot - 0.05, 0.07)
	wob.tween_property(arrow, "rotation", aim_rot, 0.08)
	var gone := arrow.create_tween()
	gone.tween_interval(FightScreen.ARROW_STAY)
	gone.tween_property(arrow, "modulate:a", 0.0, 0.25)
	gone.tween_callback(arrow.queue_free)
	scr._h_input._aim_release(cr)
	return target


## The Spear Hand strikes: the spear reaches up below your HP bar, then thrusts up into the part of the bar the hit takes away.
func _spear_stab(v: EnemyView, _dmg: float) -> Vector2:
	var cr: Creature = v.creature
	var target := scr._hp_bar.get_global_rect().get_center()
	cr.tip_z = PuppetStage.CEILING_Z + 3
	var turn := scr.create_tween()  # (the arm turns until the point of the spear aims straight at the bar)
	turn.tween_method(func(u: float) -> void:
		if is_instance_valid(cr):
			cr.aim_dir = (target - (cr.hand_global() - cr.lunge)).angle()
			cr.aim = smoothstep(0.0, 1.0, u), 0.0, 1.0, 0.5)
	await turn.finished
	var dist := (target - (cr.hand_global() - cr.lunge)).length()
	var dir := Vector2.from_angle(cr.aim_dir)
	var far := maxf(0.0, dist - FightScreen.SPEAR_TIP_LEN + 15.0)  # (until the point is a little way in)
	var back := scr.create_tween()  # (pulls back a little)
	back.tween_property(cr, "lunge", -dir * 40.0, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await back.finished
	await scr._h_anim._wait(0.15)
	var stab := scr.create_tween()  # (the thrust: fast, straight along the spear)
	stab.tween_property(cr, "lunge", dir * far, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await stab.finished
	_spear_back(cr)
	return target


func _spear_back(cr: Creature) -> void:
	await scr._h_anim._wait(0.5)
	if not is_instance_valid(cr):
		return
	var back := scr.create_tween().set_parallel()
	back.tween_property(cr, "lunge", Vector2.ZERO, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	back.tween_property(cr, "aim", 0.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await back.finished
	if is_instance_valid(cr):
		cr.aim = 0.0
		cr.aim_dir = INF
		cr.tip_z = 0


## A Handyman hand that is down for good breaks like the other puppets. Its arm is not one picture, so the arm is drawn once, as it stands,
## into a picture of its own first (a SubViewport, like the spell cards that shatter), and that picture is broken into pieces.
func _shatter_arm(c: Creature) -> void:
	if not c.is_inside_tree() or c._enemy == null:
		return
	var vp_size := Vector2i(1500, 1000)
	var mid := c.global_position + c.size / 2.0  # (the hand marker)
	var enemy: EnemyState = c._enemy
	var reach := c.reach
	var reach_angle := c.reach_angle
	var csize := c.size
	var vp := SubViewport.new()
	vp.size = vp_size
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	scr.add_child(vp)
	var copy := Creature.new()
	copy.setup(enemy)
	copy.size = csize
	copy.reach = reach
	copy.reach_angle = reach_angle
	copy.position = Vector2(vp_size) / 2.0 - csize / 2.0
	vp.add_child(copy)
	await FightWait.frame(scr)
	await FightWait.frame(scr)
	var tex := ImageTexture.create_from_image(vp.get_texture().get_image())
	vp.queue_free()
	PuppetShatter.spawn_picture(scr, tex, Rect2(mid - Vector2(vp_size) / 2.0, Vector2(vp_size)), mid.y + 90.0)


## A Handyman hand's swing: it winds up (a little the other way), strikes, holds a moment and settles back. `power` 1 is a full blow.
func _arm_swing(c: Creature, power: float) -> void:
	var tw := c.create_tween()
	tw.tween_property(c, "swing", -0.4 * power, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "swing", power, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.14)
	tw.tween_property(c, "swing", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## An enemy steals Essence from your bag (the Tweezer Hand): its arm pinches, the stolen Essence lift out of the bag one after another (a pick-up
## sound), fly over to the thief and drop onto its row of Essence (a clack), and a line says what was taken.
func _steal_fx(ev: Dictionary, v: EnemyView) -> void:
	var items: Array = ev.get("items", [])
	var thief := ev.enemy.name as String
	var to := (v.creature.global_position + v.creature.size / 2.0) if v else Vector2(960, 300)
	if v and v.creature.has_rig() and Creature.POKE_TIP.has(ev.enemy.id) and not items.is_empty():
		await _steal_poke(ev, v, items)  # (the Tweezer Hand reaches into the bag for each Essence)
		return
	if v and v.creature.has_rig() and Creature.POKE_TIP.has(ev.enemy.id) and items.is_empty():
		await _steal_nothing(thief, v)  # (the Tweezer Hand grabs at the empty bag three times)
		return
	if v and v.creature.has_rig():
		_arm_swing(v.creature, 0.6)
	if items.is_empty():
		scr._h_anim._float_text("%s finds nothing to steal" % thief, scr._stock_row.global_position + Vector2(300, -30), Color(0.8, 0.8, 0.85))
		await scr._h_anim._wait(0.6)
		scr._h_hud._sync_views()
		scr._h_hud._refresh_all()
		return
	await scr._h_anim._wait(0.22)
	var names: Array = []
	for k in items.size():
		var it: Dictionary = items[k]
		names.append(Elements.NAMES.get(it.el, it.el))
		var from := scr._h_hud._bag_center(it.uid)
		var bag_icon: Control = scr._bag_icons.get(it.uid)
		if bag_icon != null and is_instance_valid(bag_icon):
			bag_icon.modulate.a = 0.0  # (it has left the bag)
		_steal_orb(String(it.el), from, to, k * 0.2, v)
	scr._h_anim._float_text("%s steals %s" % [thief, ", ".join(names)], scr._stock_row.global_position + Vector2(260, -40), Color(1, 0.55, 0.45))
	await scr._h_anim._wait(0.2 * items.size() + 0.75)
	scr._h_hud._sync_views()
	scr._h_hud._refresh_all()


## The bag is empty: the Tweezer Hand reaches down into it and snaps at three different places, comes up with nothing, the Handyman's face cries, a line says
## so, and the arm goes back.
func _steal_nothing(thief: String, v: EnemyView) -> void:
	var cr: Creature = v.creature
	cr.tip_z = PuppetStage.CEILING_Z + 3
	var base := scr._stock_row.global_position
	var spots := [Vector2(140.0, 34.0), Vector2(380.0, 34.0), Vector2(260.0, 34.0)]
	for k in spots.size():
		if not is_instance_valid(cr):
			return
		cr.poke_target = base + spots[k]
		var reach := scr.create_tween()
		reach.tween_property(cr, "poke", 1.0, 0.35 if k == 0 else 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		await reach.finished
		Audio.play("sfx_steal_miss" if Audio.has_sfx("sfx_steal_miss") else "elem_pickup", 0.0, randf_range(0.97, 1.03))  # (the tweezers snap shut on nothing: fx_evasion_2, once per grab)
		await scr._h_anim._wait(0.2)
		if k < spots.size() - 1:
			var lift := scr.create_tween()  # (up a little, and over to the next place)
			lift.tween_property(cr, "poke", 0.55, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			await lift.finished
	if is_instance_valid(cr):
		scr.get_tree().call_group("handyman_body", "cry", 2.0)
	scr._h_anim._float_text("%s finds nothing to steal" % thief, base + Vector2(300, -30), Color(0.8, 0.8, 0.85))
	await scr._h_anim._wait(0.9)
	if is_instance_valid(cr):
		var back := scr.create_tween()
		back.tween_property(cr, "poke", 0.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await back.finished
	if is_instance_valid(cr):
		cr.poke = 0.0
		cr.tip_z = 0
	scr._h_hud._sync_views()
	scr._h_hud._refresh_all()


## The Tweezer Hand steals: for every Essence the arm reaches out over the screen (over the chant, the bag...) and its tweezers close on that very Essence,
## the Essence comes away with the tip as the arm pulls back, and is dropped onto the thief's row.
func _steal_poke(ev: Dictionary, v: EnemyView, items: Array) -> void:
	var cr: Creature = v.creature
	var thief := ev.enemy.name as String
	cr.tip_z = PuppetStage.CEILING_Z + 3  # (the tweezers go over the HUD: only the lower stick, the upper one stays under the Handyman's body)
	var names: Array = items.map(func(it): return Elements.NAMES.get(it.el, it.el))
	scr._h_anim._float_text("%s steals %s" % [thief, ", ".join(names)], scr._stock_row.global_position + Vector2(260, -40), Color(1, 0.55, 0.45))
	await scr._h_anim._wait(0.12)
	# the stolen Essence already sit in the thief's row (the fight did that): show the row as it will be, the new ones still invisible, each shows up
	# when its Essence arrives
	var old_n: int = ev.enemy.elements.size() - items.size()
	v.refresh({})
	for j in range(old_n, old_n + items.size()):
		if j >= 0 and j < v._hp_icons.size():
			v._hp_icons[j].modulate.a = 0.0
	for k in items.size():
		var it: Dictionary = items[k]
		if not is_instance_valid(cr):
			break
		var from := scr._h_hud._bag_center(it.uid)
		cr.poke_target = from
		var reach := scr.create_tween()
		reach.tween_property(cr, "poke", 1.0, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		await reach.finished
		if not is_instance_valid(cr):
			break
		# the tweezers close on it: it leaves the bag and hangs on the tip
		var bag_icon: Control = scr._bag_icons.get(it.uid)
		if bag_icon != null and is_instance_valid(bag_icon):
			bag_icon.modulate.a = 0.0
		Audio.play("sfx_steal" if UiSkin.is_puppet() else "elem_pickup", -3.0, randf_range(0.95, 1.05))
		var ic := ElementIcon.make(String(it.el), FightScreen.BAG_PX)
		ic.size = Vector2(FightScreen.BAG_PX, FightScreen.BAG_PX)
		ic.pivot_offset = ic.size / 2.0
		ic.z_index = PuppetStage.CEILING_Z + 5
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		scr._fx.add_child(ic)
		ic.position = from - scr._fx.global_position - ic.size / 2.0
		await scr._h_anim._wait(0.08)
		# the arm pulls back; the Essence rides on the tip first, then slides on to its place in the thief's row, arriving as the arm settles
		var slot := old_n + k
		var ratio := 0.6
		if slot >= 0 and slot < v._hp_icons.size() and is_instance_valid(v._hp_icons[slot]):
			ratio = float(v._hp_icons[slot].size.x) / FightScreen.BAG_PX
		var back := scr.create_tween()
		back.tween_property(cr, "poke", 0.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		back.parallel().tween_method(func(u: float) -> void:
			if is_instance_valid(ic) and is_instance_valid(cr):
				var w := smoothstep(0.3, 1.0, u)
				ic.position = cr.tool_tip().lerp(v.hp_point(slot), w) - scr._fx.global_position - ic.size / 2.0
				ic.scale = Vector2.ONE * lerpf(1.0, ratio, w), 0.0, 1.0, 0.55)
		await back.finished
		if is_instance_valid(ic):
			ic.queue_free()
		if slot >= 0 and slot < v._hp_icons.size() and is_instance_valid(v._hp_icons[slot]):
			v._hp_icons[slot].modulate.a = 1.0  # (it takes its place)
		if is_instance_valid(cr):
			cr.flash = 0.7
	if is_instance_valid(cr):
		cr.poke = 0.0
	if is_instance_valid(cr):
		cr.tip_z = 0
	scr._h_hud._sync_views()
	scr._h_hud._refresh_all()


## One stolen Essence: pops out of the bag, flies in an arc to `to` and lands on the thief (which flashes).
func _steal_orb(el: String, from: Vector2, to: Vector2, delay: float, v: EnemyView) -> void:
	var ic := ElementIcon.make(el, FightScreen.BAG_PX)
	ic.size = Vector2(FightScreen.BAG_PX, FightScreen.BAG_PX)
	ic.pivot_offset = ic.size / 2.0
	ic.z_index = 60
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.modulate = Color(1.5, 1.4, 1.3, 0.0)
	scr._fx.add_child(ic)
	ic.position = from - scr._fx.global_position - ic.size / 2.0
	var mid := (from + to) / 2.0 + Vector2(0, -120.0)
	var tw := scr.create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func():
		Audio.play("sfx_steal" if UiSkin.is_puppet() else "elem_pickup", -3.0, randf_range(0.95, 1.05))
		if is_instance_valid(ic):
			ic.modulate.a = 1.0)
	tw.tween_method(func(t: float) -> void:
		if is_instance_valid(ic):
			var pt := from.lerp(mid, t).lerp(mid.lerp(to, t), t)
			ic.position = pt - scr._fx.global_position - ic.size / 2.0
			ic.rotation = -t * TAU
			ic.scale = Vector2.ONE * lerpf(1.0, 0.7, t), 0.0, 1.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		if not UiSkin.is_puppet():
			Audio.play("sfx_ball_clack", -4.0, randf_range(0.95, 1.1))
		if is_instance_valid(ic):
			ic.queue_free()
		if v != null and is_instance_valid(v):
			v.creature.flash = 0.7)


## Anything else an enemy does: debuffs fly at you, buffs glow on the enemy.
func _enemy_move_fx(ev: Dictionary) -> void:
	var v: EnemyView = scr._views.get(ev.enemy)
	var kind: String = ev.kind
	if kind in ["freeze", "hex", "invert", "steal", "drain_essence"]:
		await scr._h_machine._rolls_done()  # (it lands on your Essence: wait until they have stopped rolling)
	if kind == "steal":
		await _steal_fx(ev, v)
		return
	if kind == "summon" and v and ev.enemy.id == "bug_hunter":
		await _bell_strike(v, true)  # (it rings the alarm: a Sentinel is on its way)
		await scr._h_anim._wait(1.6)
	var move_sfx := String(ev.get("move", {}).get("sfx", ""))
	if move_sfx == "gong":
		Audio.play("gong", -2.0)
	elif move_sfx != "":
		Audio.play(move_sfx)  # (a sound of the move's own: the Rot Snake's hiss)
	elif FightScreen.ENEMY_KIND_SFX.has(kind):
		Audio.play(FightScreen.ENEMY_KIND_SFX[kind])
	var look: Array = IntentChip.LOOK.get(kind, ["✦", Color.WHITE])
	if v and v.creature.has_rig():  # (a Handyman hand: its arm acts it out, a little gentler than a blow)
		_arm_swing(v.creature, 0.6)
		await scr._h_anim._wait(0.23)
	if (kind in Fight.AT_PLAYER or kind in ["virus", "vulnerable", "weak", "expose"]) and v and not v.creature.has_rig():
		await _foe_hex(v, kind)  # (2026-11-30: a curse thrown at you looks like what it does, as your own spells do)
	elif (kind in Fight.AT_PLAYER or kind in ["virus", "vulnerable"]) and v:
		var from := v.creature.global_position + v.creature.size / 2.0
		var to := scr._h_anim._attack_point()
		var comet := Comet.launch(scr._fx, from, to, (look[1] as Color).lightened(0.3))
		comet.rise = 60.0
		await scr._h_anim._wait(0.45)
		scr._h_anim._shake(4.0)
	elif v and v.creature.has_rig():
		v.creature.flash = 0.7  # (a hand of the Handyman that charges or buffs only glows: hit_flash would make it blink and his face cry as if it had been struck)
	elif v and ev.enemy.id == "samurai_retainer":
		await _retainer_acts(v, ev)
	elif v and v.creature.is_dragon():
		v.hit_flash()
		v.creature.dragon_fx()  # (the Winter Wyvern's Fireball / roar)
	elif v:
		await _foe_self(v, kind)  # (2026-11-30: its own look for each kind of move: a shield forms, light heals, it swells with power...)
	scr._h_hud._sync_views()
	scr._h_hud._refresh_all()
	await scr._h_anim._wait(0.5)


const HEX_KIND := {"Weakened": "weak", "Exposed": "expose", "Expose": "expose", "Vulnerable": "vulnerable", "Stunned": "stun",
	"Ignite": "burn", "Burn": "burn", "Confused": "curse", "Locked": "lock", "Silenced": "silence"}
const HEX_OP := {"burn": "burn", "ignite_spell": "burn", "freeze": "freeze", "stun": "freeze", "weak": "weak",
	"vulnerable": "expose", "expose": "expose", "brittle": "expose"}


## An enemy curses you (Burn, Freeze, Weaken, Expose, Lock, Silence...): a red spotlight, it gathers the curse's colour
## and throws it the way your own spell of that kind would fly (SpellFx), into your chant.
func _foe_hex(v: EnemyView, kind: String) -> void:
	var c := v.creature
	var body := c.global_position + c.size / 2.0
	var to := scr._h_anim._attack_point()
	scr._h_anim._spot([Vector3(body.x, body.y, _body_r(c) * 1.7), Vector3(to.x, to.y, 280.0)], 2.0, StageLight.DANGER)
	var look: Array = IntentChip.LOOK.get(kind, ["✦", Color(0.8, 0.5, 1.0)])
	var col: Color = (look[1] as Color).lightened(0.25)
	var fx := Vfx.make(scr._fx, 64)
	var at := body - scr._fx.global_position
	fx.sigil(at, _body_r(c) * 1.2, Color(col, 0.9), 0.7, 5, 0.0, 1.0, 1.6)
	fx.glow(at, _body_r(c) * 3.2, Color(col, 0.45), 0.5)
	c.pivot_offset = c.size / 2.0
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2(1.08, 1.08), 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	await scr._h_anim._wait(0.24)
	var rect := scr._hp_bar.get_global_rect() if is_instance_valid(scr._hp_bar) else Rect2(to - Vector2(125, 22), Vector2(250, 44))
	var dest := {"body": to, "row": to, "rect": rect, "feet": to + Vector2(0, 40)}
	var land := SpellFx.play(scr._fx, String(HEX_OP.get(kind, "curse")), {"n": 1}, body, [dest], col, to, scr._h_anim._shake, scr._h_anim._hitstop)
	await scr._h_anim._wait(minf(land, 0.7))


## An enemy's move on itself, each kind with its own look: Block / Armor a shield of light forming round it, a heal a
## column of rising light, a power-up it swelling with a flare, a ring and embers, thorns bursting out, a summon a beam
## of light from the flies, a dodge a ghostly shimmer. A warm spotlight on it while it does.
func _foe_self(v: EnemyView, kind: String) -> void:
	var c := v.creature
	var body := c.global_position + c.size / 2.0
	var r := _body_r(c)
	scr._h_anim._spot([Vector3(body.x, body.y, r * 1.8)], 1.6)
	var area := {"body": body, "row": body, "rect": c.get_global_rect(), "feet": body + Vector2(0, c.size.y * 0.45)}
	var at := body - scr._fx.global_position
	var fx := Vfx.make(scr._fx, 66)
	var op := ""
	match kind:
		"block", "armor", "guard", "deflect", "hammer":
			op = "shield"
		"heal", "mend", "regen", "regrow", "revive", "resurrect":
			op = "heal"
		"thorns", "thorns_team", "grow_thorns":
			op = "thorns"
		"cleanse_self", "cleanse":
			op = "cleanse"
		"foe_dodge", "ethereal", "mirror":
			op = "ethereal"
	var self_word := {"block": "Shield", "armor": "Armor", "guard": "Guard", "heal": "Heal", "mend": "Heal", "regen": "Regen",
		"regrow": "Regrow", "revive": "Revive", "resurrect": "Revive", "thorns": "Thorns", "thorns_team": "Thorns", "grow_thorns": "Thorns",
		"cleanse_self": "Cleanse", "cleanse": "Cleanse", "foe_dodge": "Dodge", "ethereal": "Ethereal", "mirror": "Mirror",
		"power": "Might", "empower": "Might", "charge": "Charge", "charging": "Charging", "summon": "Summon", "summon_clock": "Summon"}
	if self_word.has(kind):  # (its word rises off it, in its keyword's colour: 2026-11-30)
		scr._h_anim.pop_word(String(self_word[kind]), body + Vector2(0, -r * 0.9), 0.25)
	if op != "":
		var oc := Color(0.5, 0.8, 1.0) if op == "shield" else Color(0.5, 1.0, 0.6)
		var land := SpellFx.play(scr._fx, op, {"n": 1}, body, [area], oc, body, scr._h_anim._shake, scr._h_anim._hitstop)
		await scr._h_anim._wait(minf(maxf(land, 0.35), 0.7))
		return
	if kind in ["summon", "summon_clock"]:
		# a beam of light comes down from the flies onto it, and a ring opens on the floor
		var top := Vector2(at.x, -40.0)
		fx.beam(top, at, Color(1.0, 0.92, 0.7, 0.7), 0.7, r * 1.2)
		fx.beam(top, at, Color(1, 1, 1, 0.9), 0.5, r * 0.3)
		fx.ring(at + Vector2(0, r * 0.9), 20.0, r * 2.6, Color(1.0, 0.9, 0.6), 0.6, 8.0, 0.1, 0.3)
		fx.burst(at, 24, Color(1.0, 0.95, 0.75), Vector2(60, 220), Vector2(0.6, 1.2), Vector2(3, 6), Vfx.STAR, 0.1)
		await scr._h_anim._wait(0.5)
		return
	# a power-up (and anything else): it swells, flares red-gold, a ring bursts off it and embers rise
	var col := Color(1.0, 0.45, 0.2) if kind in ["power", "empower", "charge", "charging", "glow"] else Color(1.0, 0.85, 0.55)
	c.pivot_offset = c.size / 2.0
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2(1.18, 1.18), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	fx.glow(at, r * 3.4, Color(col, 0.55), 0.6)
	fx.glow(at, r * 1.4, Color(1, 1, 1, 0.7), 0.15, 0.1)
	fx.flare(at, r * 5.0, col.lerp(Color.WHITE, 0.4), 0.3, 0.1)
	fx.ring(at, r * 0.6, r * 2.8, col, 0.45, 9.0, 0.1)
	fx.sigil(at + Vector2(0, r * 0.9), r * 1.6, Color(col, 0.85), 0.9, 6, 0.0, 0.3, 1.8)
	for e in fx.burst(at + Vector2(0, r * 0.4), 22, col.lerp(Color.WHITE, 0.3), Vector2(40, 160), Vector2(0.7, 1.3), Vector2(3, 6), Vfx.GLOW, 0.1, PI * 0.7, -PI / 2.0):
		e.grav = Vector2(0, -120)
		e.wobble = 18.0
	scr._h_anim._shake(4.0)
	await scr._h_anim._wait(0.45)
