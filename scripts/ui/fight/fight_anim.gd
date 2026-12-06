class_name FightAnim
extends RefCounted
## Animations and effects (moved out of fight_screen.gd, docs/plan_dot3_kien_truc.md L15): the code is unchanged except that FightScreen's own members are reached through `scr.`.

var scr: FightScreen
var _cards: FightCardAnim
var _boss: FightBossAnim


func _init(p_owner: FightScreen) -> void:
	scr = p_owner
	_cards = FightCardAnim.new(p_owner)
	_boss = FightBossAnim.new(p_owner)


var _shot_fired := false  # the shot already showed the hit, so the spell's own fly-in is skipped


## The sound of an Essence you move: "grab" (it leaves the bag / is picked up), "place" (it drops into the chant), "remove" (it goes back).
## The Puppet Stage plays only its wooden sounds (a grab is silent: the "hole" sounds when it lands in the chant, a return is the low "colide").
func _elem_sound(kind: String) -> void:
	if scr._h_hud._puppet_strips():
		if kind == "place" or kind == "grab":  # (the recordings start with a little silence: skipped, so the sound is at the click)
			Audio.play("wooden_ball_hole", 0.0, 1.0, 0.06)
		elif kind == "remove":
			Audio.play("wooden_ball_colide", 0.0, 0.8, 0.1)  # (the same knock, 20% lower)
		return
	Audio.play("elem_remove" if kind == "remove" else "elem_pickup")


## The sounds of the balls: the Puppet Stage has wooden ones (wooden_ball_*), the other themes keep the old pair.
func _ball_sound(kind: String, volume_db := 0.0, pitch := 1.0) -> void:
	var names := {"roll": "sfx_ball_roll", "hit": "sfx_ball_clack", "hole": "sfx_ball_clack"}
	if scr._h_hud._puppet_strips():
		names = {"roll": "wooden_ball_roll", "hit": "wooden_ball_colide", "hole": "wooden_ball_hole", "swap": "wooden_ball_swap"}
	if names.has(kind):
		Audio.play(names[kind], volume_db, pitch)


func _card_zoom(card: SpellCard, big: bool) -> void:
	if not is_instance_valid(card):
		return
	card.z_index = 20 if big else 0
	var fit := card.base_scale
	var s := maxf(1.0, fit * 1.15) if big else fit  # (a card already bigger than its own size, the carnival row, still grows a little)
	# grow upwards and around its centre so it doesn't cover the chant area
	var off := Vector2(-(card.size.x * (s - fit)) / 2.0, -(card.size.y * (s - fit)))  # (card.size: landscape, or the carnival's portrait card)
	var tw := card.create_tween()
	tw.set_parallel()
	tw.tween_property(card, "scale", Vector2(s, s), 0.12)
	tw.tween_property(card, "position", off, 0.12)


## The Handyman's last stand: every hand lies on the floor. He turns to the crying face and shakes his whole body hard, then his own
## Essence steps out and he sucks the six hands up to his shoulders.
func _hm_rally_scene() -> void:
	var hands := func() -> Array:
		return scr._views.values().filter(func(v): return is_instance_valid(v) and is_instance_valid(v.creature) and v.creature.has_rig())
	if scr._hm_stage == null or not is_instance_valid(scr._hm_stage):
		scr._h_hud._sync_views()
		scr._h_hud._refresh_all()
		return
	scr._rally_hold = true
	for v in hands.call():
		v.creature.drop_hold = true  # (the fight state already has them up: the arms wait on the floor)
	_quake_body(FightScreen.RALLY_QUAKE)
	scr._h_hud._refresh_all()
	await _wait(1.0)
	scr._h_hud._sync_views()  # (his body steps out, with its one Essence: the shake goes on)
	scr._h_hud._refresh_all()
	_quake_body(FightScreen.RALLY_QUAKE - 1.0)
	await _wait(FightScreen.RALLY_QUAKE - 1.0)
	scr._rally_hold = false
	for v in hands.call():  # (he pulls the hands up one after another)
		v.creature.drop_hold = false
		scr._h_hud._refresh_all()
		Audio.play("enemy_spawn")
		await _wait(FightScreen.RALLY_GAP)
	await _wait(1.0)


## His body shakes hard for `t` seconds, crying: the plain picture of it and, if it already stands there as an enemy, its view.
func _quake_body(t: float) -> void:
	if scr._hm_stage != null and is_instance_valid(scr._hm_stage):
		scr._hm_stage.rally_quake(t)
	for e in scr._views:
		var v: EnemyView = scr._views[e]
		if e.id == "handyman" and is_instance_valid(v) and is_instance_valid(v.creature):
			v.creature.sad_forever = true
			v.creature.quake = t


## An element in the air, jumping between the bag and the chant on a little arc, growing or shrinking to the size
## of its new home. Its real icon waits (invisible) at the other end and pops in when this one lands.
func _fly(s: Dictionary, from: Vector2, to: Vector2, from_px: float, to_px: float) -> void:
	var uid: int = s.uid
	var ic := ElementIcon.make(FightScreen._shown_el(s), from_px)
	ic.carve = String(s.get("sym", ""))
	ic.size = Vector2(from_px, from_px)
	ic.pivot_offset = ic.size / 2.0
	ic.temp = s.temp
	ic.z_index = 60
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scr._fx.add_child(ic)
	var mid := (from + to) / 2.0 + Vector2(0, -46.0)
	var grow := to_px / from_px
	var tw := scr.create_tween()
	tw.tween_method(func(t: float):
		if not is_instance_valid(ic):
			return
		var pt := from.lerp(mid, t).lerp(mid.lerp(to, t), t)
		ic.position = pt - scr._fx.global_position - ic.size / 2.0
		ic.scale = Vector2.ONE * lerpf(1.0, grow, t), 0.0, 1.0, FightScreen.FLY_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		if is_instance_valid(ic):
			ic.queue_free()
		scr._flying.erase(uid)
		scr._h_hud._refresh_stock()
		_light_patterns()  # the Essence has landed: the spells it builds towards light up now
		if scr.phase == "build":  # once the chant is spoken, its row belongs to the Release
			scr._h_hud._refresh_chant()
		_land(uid))


## While you build the chant, every spell lights the orbs of its pattern that the chant is building towards, in
## order, as each Essence lands: FF lights its first orb on the first F, its second on the next. A full match lights
## them all; taking Essence back dims them again. (Essence still in the air don't count yet.)
var _lit := {}  # spell id -> how many of its orbs are lit


func _light_patterns() -> void:
	var c := ""
	if scr.phase == "build":
		for i in scr.chant_idx:
			var st: Dictionary = scr.fight.player.stock[i]
			if scr._flying.has(st.uid):
				break
			c += FightScreen._known_el(st)
	for card in scr._cards:
		if not is_instance_valid(card):
			continue
		var orbs: Array = card.live_orbs()
		var sp: Dictionary = card.spell
		var k := 0
		var gone: bool = card.state in ["silenced", "cooldown", "used"] or scr.fight.broken.has(sp.id)  # (silenced etc.: as if it weren't there)
		if scr.phase == "build" and c != "" and not sp.has("patterns") and not gone:
			k = _pattern_progress(String(sp.pattern), c)
		k = mini(k, orbs.size())
		var before: int = _lit.get(sp.id, 0)
		for j in orbs.size():
			var on := j < k
			if orbs[j].highlight != on:
				orbs[j].highlight = on
				orbs[j].queue_redraw()
		for j in range(before, k):
			_pop_orb(orbs[j])
		_lit[sp.id] = k
	if scr.phase == "build":
		_light_anti(c)


## The enemies' anti-spell cards (test mana hungry_1) light their orbs as your chant builds towards them, as your own
## cards do; a full match puts a faint red X and a veil over the card: this chant will break it (the user 2026-11-29).
func _light_anti(c: String) -> void:
	for v in scr._views.values():
		if not is_instance_valid(v):
			continue
		for card in v._anti_cards:
			if not is_instance_valid(card) or card.is_queued_for_deletion() or card.has_meta("breaking"):
				continue
			var pat := String(card.spell.get("pattern", ""))
			var orbs: Array = card.live_orbs()
			var k := mini(_pattern_progress(pat, c) if c != "" else 0, orbs.size())
			var key := "anti:%d" % card.get_instance_id()
			var before: int = _lit.get(key, 0)
			for j in orbs.size():
				var on := j < k
				if orbs[j].highlight != on:
					orbs[j].highlight = on
					orbs[j].queue_redraw()
			for j in range(before, k):
				_pop_orb(orbs[j])
			_lit[key] = k
			card.set_doomed(pat != "" and k >= pat.length())


## How far the chant has got towards this pattern: all of it if it appears anywhere, otherwise the longest start of
## the pattern that the chant ends with ("?" matches anything).
func _pattern_progress(pattern: String, c: String) -> int:
	if pattern == "":
		return 0
	if not Chant.occurrences(pattern, c).is_empty():
		return pattern.length()
	for k in range(mini(pattern.length() - 1, c.length()), 0, -1):
		if Chant.matches_at(pattern.substr(0, k), c, c.length() - k):
			return k
	return 0


## A small pop as an orb lights up.
func _pop_orb(ic: Control) -> void:
	if not is_instance_valid(ic):
		return
	ic.pivot_offset = ic.size / 2.0
	var tw := ic.create_tween()
	tw.tween_property(ic, "scale", Vector2(1.3, 1.3), 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ic, "modulate", Color(1.8, 1.75, 1.5), 0.07)
	tw.tween_property(ic, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ic, "modulate", Color.WHITE, 0.2)


## The element that just arrived gives a small bounce.
func _land(uid: int) -> void:
	var node: Control = scr._bag_icons.get(uid)
	if node == null:
		var pos := -1
		for k in scr.chant_idx.size():
			if scr.fight.player.stock[scr.chant_idx[k]].uid == uid:
				pos = k
		var slots := scr._chant_row.get_children().filter(func(c): return c is Panel)
		if pos >= 0 and pos < slots.size() and slots[pos].get_child_count() > 0:
			node = slots[pos].get_child(0)
	if node != null and is_instance_valid(node):
		node.pivot_offset = node.custom_minimum_size / 2.0
		node.scale = Vector2(1.18, 1.18)
		node.create_tween().tween_property(node, "scale", Vector2.ONE, 0.12)


# ------------------------------------------------------------------ chant input


## Make whatever the player should click next pulse.
func _pulse_next_thing() -> void:
	var targets: Array = []
	if scr.busy or scr.fight.over:
		return
	if scr.phase == "build":
		targets = [scr._cast_btn] if not scr.chant_idx.is_empty() else [scr._stock_row]
	elif not scr.aiming and scr.pick_view == null and scr.chant_mode == "":
		var alive := scr._cards.filter(func(c): return c.charges > 0)
		targets = alive if not alive.is_empty() else [scr._cast_btn]
	for t in targets:
		var tw := (t as Control).create_tween().set_loops(3)
		tw.tween_property(t, "modulate", Color(1.6, 1.5, 1.0), 0.25)
		tw.tween_property(t, "modulate", Color.WHITE, 0.25)


## Release: the chant flies at the enemies element by element, then they act and your next turn starts.
func _damage_step() -> void:
	if scr.busy or scr.fight.over:
		return
	scr.busy = true
	scr.end_confirm = false
	scr.tut.emit("releasing", null)
	scr._prompt.text = "Release!"
	scr._h_hud._refresh_all()
	await scr.fight.finish_turn()
	await _after_turn()


func _after_turn() -> void:
	scr.phase = "build"
	scr._step_pos = -1
	scr._released = false
	scr._h_hud._sync_views()
	scr.busy = false
	scr._h_hud._refresh_all()
	if scr.fight.over:
		await _finish()
	else:
		scr.tut.emit("turn_start", scr.fight.turn)
		ShowFx.your_turn(scr)
		if scr.fight.player.stun_turns > 0:
			await _stunned_turn()


## Stunned: the turn is skipped whole. A beat to see it, then the enemies act (you still got your Essence).
func _stunned_turn() -> void:
	scr.busy = true
	_banner("Stunned!", Color(1.0, 0.85, 0.3), 1.0)
	Audio.play("sfx_stun_apply")
	scr._h_hud._refresh_all()
	await FightWait.seconds(scr, 1.4)
	if scr.fight.over or not scr.is_inside_tree():
		return
	scr.chant_idx.clear()
	scr._prompt.text = "Stunned: the enemies act…"
	scr._h_hud._refresh_all()
	await scr.fight.pass_turn()
	await _after_turn()


func _charge_count() -> int:
	var n := 0
	for id in scr.fight.charges:
		n += scr.fight.charges[id]
	return n


func _finish() -> void:
	scr.busy = true
	for e in scr.fight.enemies:  # (any defeated enemy still standing breaks now)
		if e.is_dead():
			e.set_meta("ko_done", true)
	_cull_dead()
	var dillo: Array = scr.fight.enemies.filter(func(e): return e.has_passive("armadillo") and e.is_dead())
	if scr.fight.won and not dillo.is_empty():
		await scr._h_talk._armadillo_ending(dillo[0])
	for r in scr.fight.enemies.filter(func(e): return e.has_meta("yielded")):
		await _boss._retainer_yields(r)
	if scr.fight.won and scr.stage_flow and scr._stage != null:  # Puppet Stage: the Victory sign drops from behind the ceiling, the HUD sinks
		await FightWait.seconds(scr, 0.5)
		var perfect_run: bool = scr.fight.player.damage_taken <= 0.0
		var boss_win := scr.fight.enemies.any(func(e): return e.def.get("boss", false))
		if not boss_win:  # (a boss fight already played its own "boss_defeat": two victory sounds on top of each other were too much)
			Audio.result_sting("perfect_victory_fanfare" if perfect_run else "victory_fanfare")  # (the fight's music fades, the sound plays, then the map's music)
		else:
			Audio.fade_out_music()
			Audio.play_music_after("map", minf(Audio.get_sfx_length("boss_defeat"), 4.0))
		var sign_kind := "boss_defeated" if boss_win else ("perfect_victory" if perfect_run else "victory")  # (a boss always gets its own red board)
		var sign_text := "Boss Defeated!" if boss_win else ("Perfect Victory!" if perfect_run else "Victory!")
		scr._stage.clear_props()  # (the user 2026-12-01: while the sign hangs, the props go the way they came: lifted out on strings, folded down)
		await scr._stage.drop_sign(sign_text, Color(0.55, 0.08, 0.06) if boss_win else Color(0.30, 0.17, 0.07), sign_kind).finished
		await FightWait.seconds(scr, 1.0)
		await scr._h_hud._hud_down()
		scr._stage.lift_sign()
		await FightWait.seconds(scr, 0.5)
	elif scr.fight.won:
		await FightWait.seconds(scr, 0.3)
		var perfect: bool = scr.fight.player.damage_taken <= 0.0
		if not await _result_banner("perfect" if perfect else "victory"):
			if perfect:
				await _slam("Perfect Victory!", Color(0.55, 1.0, 0.75), Color(0.0, 0.3, 0.2), 120)
			else:
				await _slam("Victory!", Color(0.75, 1.0, 0.5), Color(0.1, 0.28, 0.05), 140)
		await FightWait.seconds(scr, 0.5)
	elif scr.run != null and scr.run.can_revive() and not scr.run.trial_fight:  # (the Matador's trial: no Seed of Life spent, you just wake on the map)
		await _seed_revival()
	else:
		if scr.stage_flow and scr._stage != null and ResourceLoader.exists(UiSkin.theme_dir() + "Stage/Shared/sign_defeat.png"):  # Puppet Stage: the Defeat board drops in
			Audio.result_sting("defeat_stinger", "")  # (the music fades; no music follows: the end screen)
			scr.set_meta("result_sfx", true)
			await scr._stage.drop_sign("Defeat", Color(0.3, 0.1, 0.08), "defeat").finished
			await FightWait.seconds(scr, 1.8)
		elif not await _result_banner("defeat"):
			_banner("The last tree falls…", UiTheme.DANGER, 1.6)
			await FightWait.seconds(scr, 1.6)
	scr.finished.emit(scr.fight.won)


## Losing with the Seed of Life: it shines on your artifact bar, flies to the middle of the screen growing as it goes,
## and bursts into a white flash; then the words, and the fight starts over (main.gd sends you back to the
## preparation of this same fight).
func _seed_revival() -> void:
	var from := Vector2(60, 70)
	for c in scr._arts.get_children():
		if c is ArtifactBar.ArtifactChip and c.id == "seed_of_life":
			from = c.get_global_rect().get_center()
	var seed_chip := ArtifactBar.ArtifactChip.make("seed_of_life")
	seed_chip.z_index = 90
	seed_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scr._fx.add_child(seed_chip)
	await FightWait.frame(scr)
	seed_chip.pivot_offset = seed_chip.size / 2.0
	seed_chip.position = from - seed_chip.size / 2.0 - scr._fx.global_position
	Audio.play("spell_glow")
	# it shines where it is
	var shine := seed_chip.create_tween()
	for k in 3:
		shine.tween_property(seed_chip, "modulate", Color(2.4, 2.4, 1.8), 0.12)
		shine.parallel().tween_property(seed_chip, "scale", Vector2(1.35, 1.35), 0.12)
		shine.tween_property(seed_chip, "modulate", Color(1.3, 1.3, 1.1), 0.12)
		shine.parallel().tween_property(seed_chip, "scale", Vector2.ONE, 0.12)
	await shine.finished
	# then flies to the middle, growing
	var mid := Vector2(960, 470) - seed_chip.size / 2.0 - scr._fx.global_position
	var fly := seed_chip.create_tween().set_parallel(true)
	fly.tween_property(seed_chip, "position", mid, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	fly.tween_property(seed_chip, "scale", Vector2(5, 5), 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	fly.tween_property(seed_chip, "modulate", Color(2.0, 2.0, 1.6), 0.8)
	var v := Vfx.make(scr._fx, 85)
	v.shaker = _shake
	v.emit(Vector2(960, 470), 0.8, 0.0, func(vv: Vfx, _it: Vfx.Item, _d: float) -> void:
		var p := seed_chip.global_position + seed_chip.size * seed_chip.scale / 2.0 - scr._fx.global_position
		var g := vv.part(p + Vector2(randf_range(-20, 20), randf_range(-20, 20)), Vector2(randf_range(-60, 60), randf_range(-60, 60)), Color(0.8, 1.0, 0.7, 0.8), 0.5, 10.0, Vfx.STAR)
		g.spin = 4.0)
	await fly.finished
	# the white flash
	Audio.play("boss_phase_change")
	var at := Vector2(960, 470)
	v.flash(Color(1, 1, 1, 1.0), 1.4)
	v.glow(at, 500, Color(0.85, 1.0, 0.8, 0.9), 0.9)
	v.ring(at, 30, 700, Color(0.8, 1.0, 0.7), 0.9, 18.0)
	v.burst(at, 60, Color(0.85, 1.0, 0.75), Vector2(300, 1100), Vector2(0.5, 1.0), Vector2(6, 12), Vfx.STAR)
	v.shake(10.0)
	seed_chip.queue_free()
	await _wait(0.5)
	_banner("The Seed of Life gives you a second chance", Color(0.75, 1.0, 0.6), 2.0)
	await _wait(2.2)


# ------------------------------------------------------------------ your statuses and bottles


## A Power is cast: its card flies to the middle of the screen and dissolves in its own way (burning up, melting,
## blowing away...) into particles that stream down to your statuses, where it becomes a badge for the fight.
func _power_fly(sp: Dictionary) -> void:
	var th := FightScreen.power_theme(sp)
	Audio.play("spell_glow")
	var card := _card_for(sp.id)
	var view_size := scr.get_viewport_rect().size
	var card_size := Vector2(SpellCard.W, SpellCard.H)
	var start: Vector2 = card.global_position if card else Vector2(view_size.x / 2.0, 700) - card_size / 2.0
	if card:
		card.modulate.a = 0.0  # (its copy flies; the card leaves the row once the Power is used)
	# a picture of the card (so the dissolve shader can eat it)
	var pad := Vector2(12, 12)
	var vp := SubViewport.new()
	vp.size = Vector2i(card_size + pad * 2.0)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	scr.add_child(vp)
	var copy := SpellCard.make(sp)
	copy.is_zoom_copy = true
	copy.position = pad
	vp.add_child(copy)
	var pic := TextureRect.new()
	pic.texture = vp.get_texture()
	pic.size = card_size + pad * 2.0
	pic.pivot_offset = pic.size / 2.0
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.z_index = 60
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/Global/Card/Shaders/power_dissolve.gdshader")
	mat.set_shader_parameter("from", th.from)
	mat.set_shader_parameter("edge_color", th.col)
	pic.material = mat
	scr._fx.add_child(pic)
	pic.global_position = start - pad
	# 1. it flies to the middle of the screen and swells, glowing
	var mid := Vector2(view_size.x / 2.0, 360.0)
	var tw := pic.create_tween().set_parallel()
	tw.tween_property(pic, "global_position", mid - pic.size / 2.0, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(pic, "scale", Vector2(1.3, 1.3), 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	var fx := Vfx.make(scr._fx, 70)
	fx.glow(mid, 260, Color(th.col, 0.6), 0.5)
	fx.ring(mid, 40, 220, th.col, 0.45, 6.0)
	await _wait(0.25)
	# 2. it dissolves its own way, and what it dissolves into streams down to your statuses
	var target := scr._status_row.global_position + Vector2(scr._status_row.size.x + 40.0, 16.0)
	var half := card_size * 1.3 / 2.0
	var from: Vector2 = th.from
	var across := Vector2(-from.y, from.x)
	var dur := 0.95
	var t0 := Time.get_ticks_msec() / 1000.0
	Audio.play("discovery_unlock", -4.0)
	while true:
		var t := clampf((Time.get_ticks_msec() / 1000.0 - t0) / dur, 0.0, 1.0)
		mat.set_shader_parameter("progress", t * 1.12)
		# the front: from the side that goes first, sweeping across the card
		var reach := absf(from.x) * half.x + absf(from.y) * half.y
		var front := mid + from * reach - from * (2.0 * reach) * t
		for k in 3:
			var at := front + across * randf_range(-1.0, 1.0) * (absf(across.x) * half.x + absf(across.y) * half.y)
			fx.part(at, -from * randf_range(40, 120) + Vector2(randf_range(-30, 30), randf_range(-30, 30)), th.col.lightened(randf() * 0.4), randf_range(0.35, 0.7), randf_range(4, 9), th.shape)
			if randf() < 0.45:
				fx.move(at, target + Vector2(randf_range(-20, 20), randf_range(-8, 8)), randf_range(0.45, 0.75), th.rise * randf_range(0.6, 1.2), th.col, randf_range(4, 7), 0.0)
		if t >= 1.0:
			break
		await FightWait.frame(scr)
	pic.queue_free()
	vp.queue_free()
	await _wait(0.55)
	# 3. it arrives: a little burst where it becomes a status
	fx = Vfx.make(scr._fx, 70)
	fx.ring(target, 6, 60, th.col, 0.35, 5.0)
	fx.burst(target, 14, th.col.lightened(0.3), Vector2(80, 220), Vector2(0.2, 0.4), Vector2(3, 6), th.shape)
	Audio.play("artifact_get", -6.0)


## The Release button shines in a slow pulse (brighter) while it's the thing to press.
func _pulse_release() -> void:
	if scr._cast_btn == null:
		return
	if scr._release_glow and not scr.busy and not scr._cast_btn.disabled:
		var s := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * TAU / 1.1)
		scr._cast_btn.modulate = Color(1.0 + 0.45 * s, 1.0 + 0.38 * s, 1.0 + 0.15 * s)
		# (the Release button only blinks brighter: it NEVER grows, in any theme)
	elif scr._cast_btn.scale != Vector2.ONE or scr._cast_btn.modulate != Color.WHITE:
		scr._cast_btn.modulate = Color.WHITE
		scr._cast_btn.scale = Vector2.ONE


func _draw_arrow() -> void:
	if not scr.aiming:
		return
	var a := scr.aim_from
	var b := scr.get_global_mouse_position()
	var hover := false
	for e in scr._views:
		var v: EnemyView = scr._views[e]
		if scr.fight.enemies.find(e) in scr.aim_cands and Rect2(v.global_position, v.size).has_point(b):
			hover = true
	var col := Color(1, 0.85, 0.35) if not hover else Color(1, 0.45, 0.35)
	# soft upward curve, like a thrown spell
	var ctrl := (a + b) / 2.0 + Vector2(0, -maxf(80.0, a.distance_to(b) * 0.35))
	var pts := []
	var n := 40
	for i in n + 1:
		var t := i / float(n)
		pts.append(a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t))
	# dots every ~24px along the curve
	var acc := 0.0
	for i in range(1, pts.size() - 2):
		acc += pts[i].distance_to(pts[i - 1])
		if acc >= 24.0:
			acc = 0.0
			var r := 4.0 + 3.0 * (i / float(n))
			scr._arrow.draw_circle(pts[i], r + 2.0, Color(0, 0, 0, 0.5))
			scr._arrow.draw_circle(pts[i], r, col)
	var dir: Vector2 = (pts[n] - pts[n - 3]).normalized()
	var side := Vector2(-dir.y, dir.x)
	var head := PackedVector2Array([b + dir * 6.0, b - dir * 26.0 + side * 16.0, b - dir * 18.0, b - dir * 26.0 - side * 16.0])
	var outline := PackedVector2Array([b + dir * 10.0, b - dir * 30.0 + side * 20.0, b - dir * 20.0, b - dir * 30.0 - side * 20.0])
	scr._arrow.draw_colored_polygon(outline, Color(0, 0, 0, 0.55))
	scr._arrow.draw_colored_polygon(head, col)


# ------------------------------------------------------------------ fight callbacks


var _cards_tween: Tween


## Steal: the spell row shrinks towards the chant (its bottom middle) and the cards stop magnifying under the mouse, so the enemies' Essence stay in view.
func _shrink_cards(on: bool) -> void:
	SpellCard.hover_off = on
	if on:
		for c in scr._cards:
			if is_instance_valid(c):
				c.drop_zoom()
	if scr._spell_row == null:
		return
	if _cards_tween != null and _cards_tween.is_valid():
		_cards_tween.kill()
	scr._spell_row.pivot_offset = Vector2(scr._spell_row.size.x / 2.0, scr._spell_row.size.y)
	_cards_tween = scr.create_tween()
	_cards_tween.tween_property(scr._spell_row, "scale", Vector2.ONE * (0.5 if on else 1.0), 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Remove spells: BANG. A gunshot, a muzzle flash where you aimed, the crosshair kicks, and the Essence takes a bullet
## hole before it's knocked off.
func _fire_shot(v: EnemyView, index: int) -> void:
	var at := v.hp_point(index)
	Audio.play_gunshot()
	if is_instance_valid(scr._aim_cursor):
		scr._aim_cursor.kick()
	var col: Color = Elements.COLORS.get(v.enemy.elements[index], Color.WHITE)
	var fx := Vfx.make(scr._fx, 80)
	fx.shaker = _shake
	fx.stopper = _hitstop
	# the tracer: a white-hot streak from below the screen straight into the Essence, gone in a blink
	var from := at + Vector2(randf_range(-120, 120), 900)
	var tracer := fx.beam(from, at, Color(1, 0.92, 0.7, 0.95), 0.09, 5.0)
	tracer.w0 = 2.0
	fx.beam(from, at, Color(col, 0.5), 0.14, 14.0)
	# the hit: muzzle-bright flash, a cross-shaped glint, a crack of shockwave
	fx.glow(at, 150, Color(1, 0.97, 0.85, 1.0), 0.1)
	fx.glow(at, 230, Color(col, 0.75), 0.4)
	fx.flare(at, 300, Color(1, 0.88, 0.5, 0.95), 0.16)
	fx.ring(at, 6, 95, Color(1, 0.95, 0.75), 0.22, 6.0)
	fx.ring(at, 10, 150, col, 0.38, 8.0, 0.03)
	fx.burst(at, 24, Color(1, 0.85, 0.4), Vector2(350, 900), Vector2(0.1, 0.25), Vector2(3, 6))
	var hole := fx.part(at, Vector2.ZERO, Color(0.05, 0.03, 0.03, 0.95), 0.7, 11.0, Vfx.SMOKE)
	hole.size1 = 11.0
	hole.hold = 0.6
	# the Essence breaks apart in its own colour, blown out the far side
	for s in fx.burst(at, 18, col, Vector2(200, 560), Vector2(0.5, 0.85), Vector2(6, 12), Vfx.SHARD, 0.0, PI * 0.9, -PI / 2.0):
		s.grav = Vector2(0, 1100)
		s.spin = randf_range(-14, 14)
		s.size1 = s.size0
	for i in 5:
		var sm := fx.part(at + Vector2(randf_range(-8, 8), 0), Vector2(randf_range(-40, 40), -randf_range(40, 110)), Color(0.12, 0.1, 0.1, 0.45), randf_range(0.6, 0.9), 8.0, Vfx.SMOKE)
		sm.size1 = 30.0
		sm.drag = 1.5
	fx.hitstop(0.07)
	fx.shake(9.0)
	_shot_fired = true


func _emit_chant_done(i: int) -> void:
	if scr._chant_blocked(i):  # (a Repaint can't paint an Essence that is already that colour: say so instead of ignoring the click)
		Audio.play("ui_error")
		scr._h_hud._refresh_chant()
		return
	if scr._allowed("place", i):
		scr._chant_done.emit(i)


## The infused element pops out of its spell's card and waits there, glowing and wiggling, to be grabbed.
func _spawn_infuse_orb(spell: Dictionary, el: String) -> void:
	var card := _card_for(spell.id)
	var at := (card.global_position + Vector2(card.size.x * card.scale.x / 2.0, -42)) if card else Vector2(960, 480)  # just above the card
	# first the spell's own elements twist together on the card and fuse into the new one
	var born := at
	if card:
		born = await _fuse_on_card(card, el)
		if scr.chant_mode != "insert" or not scr.is_inside_tree():
			return  # it was placed some other way (keyboard) while the elements were fusing
	var px := 64.0
	var orb := ElementIcon.make(el, px)
	orb.size = Vector2(px, px)
	orb.pivot_offset = orb.size / 2.0
	orb.position = born - orb.size / 2.0
	orb.create_tween().tween_property(orb, "position", at - orb.size / 2.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.12)
	orb.z_index = 60
	orb.highlight = true
	orb.mouse_filter = Control.MOUSE_FILTER_STOP
	orb.mouse_default_cursor_shape = Control.CURSOR_DRAG
	orb.tooltip_text = "Drag me into your chant"
	orb.gui_input.connect(func(ev): if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT: scr._h_input._infuse_grab(ev.global_position))
	scr.add_child(orb)
	scr._infuse_orb = orb
	scr._infuse_el = el
	orb.scale = Vector2(0.2, 0.2)
	var pop := orb.create_tween()
	pop.tween_property(orb, "scale", Vector2(1.15, 1.15), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(orb, "scale", Vector2.ONE, 0.1)
	var wig := orb.create_tween().set_loops()
	wig.tween_property(orb, "rotation", 0.14, 0.18).set_trans(Tween.TRANS_SINE)
	wig.tween_property(orb, "rotation", -0.14, 0.18).set_trans(Tween.TRANS_SINE)
	var glow := orb.create_tween().set_loops()
	glow.tween_property(orb, "modulate", Color(1.5, 1.45, 1.2), 0.5).set_trans(Tween.TRANS_SINE)
	glow.tween_property(orb, "modulate", Color.WHITE, 0.5).set_trans(Tween.TRANS_SINE)
	Audio.play("spell_glow")


## The card's pattern elements lift off its face, spiral around each other while drawing together, spinning
## and brightening, then fuse in a flash where the new element is born. Returns that point (on the card).
func _fuse_on_card(card: SpellCard, el: String) -> Vector2:
	var icons := []
	var starts := []
	for o in card.live_orbs():
		if not (o is ElementIcon):
			continue
		var r: Rect2 = o.get_global_rect()
		var ic := ElementIcon.make(o.el, r.size.x)
		ic.size = r.size
		ic.pivot_offset = r.size / 2.0
		ic.position = r.position
		ic.z_index = 61
		ic.highlight = true
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		scr.add_child(ic)
		icons.append(ic)
		starts.append(r.get_center())
	var center: Vector2 = card._pat.get_global_rect().get_center()
	if icons.is_empty():
		return center
	Audio.play("spell_glow")
	var dur := 1.1
	var twist := func(t: float) -> void:
		var e := t * t * (3.0 - 2.0 * t)
		for k in icons.size():
			var ic: ElementIcon = icons[k]
			if not is_instance_valid(ic):
				continue
			# spiral in: each keeps turning around the centre while its distance shrinks to nothing
			var off: Vector2 = starts[k] - center
			var lift := Vector2(0, -18.0 * sin(e * PI))
			ic.position = center + off.rotated(e * TAU * 1.4) * (1.0 - e) + lift - ic.size / 2.0
			ic.rotation = e * TAU * 1.5
			ic.scale = Vector2.ONE * (1.0 + 0.25 * sin(e * PI) - 0.3 * e)
			ic.modulate = Color.WHITE.lerp(Color(2.4, 2.3, 2.0), e)
	scr.create_tween().tween_method(twist, 0.0, 1.0, dur)
	await _wait(dur)
	for ic in icons:
		if is_instance_valid(ic):
			ic.queue_free()
	# the flash of the fusion
	ShardBurst.burst(scr._fx, center, Elements.COLORS.get(el, Color.WHITE), 34.0)
	Audio.play("elem_pickup")
	_shake(4.0)
	return center


func _anim(ev: Dictionary) -> void:
	await _anim_event(ev)
	_cull_dead()


## The Necromancer acts: he leans further out from behind his Shield Bearer, then back.
func _necro_peek(e: EnemyState) -> void:
	var v: EnemyView = scr._views.get(e)
	if v == null or not e.has_passive("behind_shield") or not is_instance_valid(v.creature):
		return
	v.creature.pivot_offset = Vector2(v.creature.size.x / 2.0, v.creature.size.y)  # (he leans from his feet)
	var tw := v.creature.create_tween()
	tw.tween_property(v.creature, "rotation", EnemyView.PEEK_TILT_ACT, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_interval(1.1)
	tw.tween_property(v.creature, "rotation", EnemyView.PEEK_TILT, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Whether a defeated enemy's puppet breaks now (the Veiled Eyes at 0 Essence do not break: the veil falls and the same puppet
## unfolds; the Invoker rises again: his own burst-and-reform plays; the Armadillo's ending plays; a knocked hand stays).
func _breaks_now(e: EnemyState) -> bool:
	return _breakable(e) and not scr._h_hud._awaits_ko(e)


func _breakable(e: EnemyState) -> bool:
	return e.is_dead() and not e.knocked and not scr._h_hud._hand_going_down(e) and not e.has_passive("armadillo") and not e.has_meta("yielded") and not (e.has_passive("veil_falls") and e.phase == 1) and not (e.has_passive("invoker_rebirth") and e.phase == 1) and not (e.has_passive("yy_rebirth") and e.phase == 1)


## Puppet Stage: the views of enemies that were defeated break into pieces and leave; the others stay as they are.
func _cull_dead() -> void:
	if scr._enemy_row == null:
		return
	for e in scr._views.keys():
		if _breaks_now(e):
			var old: EnemyView = scr._views[e]
			scr._views.erase(e)
			if is_instance_valid(old):
				if is_instance_valid(old.creature) and not old.creature.has_meta("shattered"):  # (already broken in its killing swing: "enemy_dies")
					if old.creature.has_rig():
						_boss._shatter_arm(old.creature)
					else:
						PuppetShatter.spawn(scr, old.creature)
				var par := old.get_parent()
				var at := old.get_index()
				var w := maxf(old.custom_minimum_size.x, old.size.x)
				scr._slot_w[e] = w
				par.remove_child(old)
				old.queue_free()
				if par == scr._enemy_row:
					var gap_slot := Control.new()  # (its place stays empty: nobody moves over)
					gap_slot.custom_minimum_size = Vector2(w, 1.0)
					gap_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
					gap_slot.set_meta("slot", true)
					scr._enemy_row.add_child(gap_slot)
					scr._enemy_row.move_child(gap_slot, at)


func _anim_event(ev: Dictionary) -> void:
	match ev.type:
		"conjure_split":
			# the conjuring spell glitches into static, then splits into its conjured spells, which slide into place
			var src := _card_for(ev.source)
			var from := src.global_position if src else Vector2(960, 560)
			Audio.play("spell_glow")
			if src:
				await src.static_up(0.3)
			scr._h_hud._build_spells()
			await FightWait.frame(scr)
			for id in ev.ids:
				var c := _card_for(id)
				if c:
					c.static_in(from)
			Audio.play("elem_pickup")
			await _wait(0.5)
			scr._h_hud._refresh_all()
		"conjure_merge":
			# the conjured spells still in the row (or the last one, just cast) glitch into static, slide together, and
			# settle back into the spell that conjured them
			var cards := []
			for id in ev.ids:
				var c := _card_for(id)
				if c:
					cards.append(c)
			var meet := Vector2(960, 560)
			if not cards.is_empty():
				meet = Vector2.ZERO
				for c in cards:
					meet += c.global_position
				meet /= cards.size()
				for c in cards:
					c.static_out_to(meet)
				Audio.play("elem_remove", -2.0)
				await _wait(0.4)
			scr._h_hud._build_spells()
			await FightWait.frame(scr)
			var back := _card_for(ev.source)
			if back:
				Audio.play("spell_glow")
				await back.static_in(meet)
			scr._h_hud._refresh_all()
		"ephemeral_gone":
			# like an old TV switching off: static, a bright line, a dot, gone
			var any := false
			for id in ev.ids:
				var card := _card_for(id)
				if card:
					card.fizzle_out()
					any = true
			if any:
				Audio.play("elem_remove", -2.0)
				await _wait(0.75)
			scr._h_hud._build_spells()
			scr._h_hud._refresh_all()
		"bottle":
			# the cork pops: a burst of light from the bottle
			Audio.play("elem_pickup")
			var v := Vfx.make(scr._fx)
			v.shaker = _shake
			v.glow(scr._bottle_from, 120, Color(0.6, 0.95, 1.0, 0.9), 0.35)
			v.ring(scr._bottle_from, 10, 90, Color(0.6, 0.95, 1.0), 0.4, 6.0)
			v.burst(scr._bottle_from, 18, Color(0.75, 1.0, 1.0), Vector2(120, 380), Vector2(0.3, 0.6), Vector2(4, 8), Vfx.STAR)
			scr._h_hud._refresh_all()
			await _wait(0.3)
		"refund":
			await scr._h_machine._refund_flight(ev)
		"boost_line":  # (the new fight: something raised something else: streaks of light from it to each thing it raised)
			if String(ev.col) == "ghost":
				await _ghost_to_dodge(_boost_point(ev.src), int(ev.src.get("k", -1)))
				return
			var bfrom := _boost_point(ev.src)
			var shot := false
			for dst in ev.get("dsts", [ev.get("dst", {})]):
				var bto := _boost_point(dst)
				if bfrom == Vector2.INF or bto == Vector2.INF:
					continue
				var line := BoostLine.shoot(scr._fx, bfrom - scr._fx.global_position, bto - scr._fx.global_position, String(ev.col))
				var d2: Dictionary = dst
				var kind := String(ev.col)
				line.on_land = func() -> void: _boost_landed(d2, kind)
				shot = true
			if shot:
				Audio.play("spell_glow", -12.0, 1.7)
				await _wait(BoostLine.FLY + 0.08)  # (it has landed: the count goes on)
		"next_rolled":
			pass  # (what the artifacts gave flies to the tray once the balls of this turn are in: see _process)
		"artifact_used":
			scr._arts.flash(ev.id)
			Audio.play("spell_glow")
		"artifact_fx":
			await _artifact_fx(ev)
		"mirror_shine":
			# the Mirror Fairy turns your spell away: her mirror flares white for a moment
			var mv: EnemyView = scr._views.get(ev.enemy)
			Audio.play("spell_glow")
			if mv != null and is_instance_valid(mv.creature):
				var cr := mv.creature
				var fx := Vfx.make(scr._fx, 70)
				fx.burst(cr.global_position + cr.size / 2.0, 24, Color(0.9, 0.97, 1.0), Vector2(120, 380), Vector2(0.25, 0.5), Vector2(4, 9), Vfx.SPARK)
				var tw := cr.create_tween()
				tw.tween_property(cr, "modulate", Color(2.6, 2.6, 2.8), 0.08)
				tw.tween_property(cr, "modulate", Color.WHITE, 0.45)
				await tw.finished
		"chant":
			scr._prompt.text = "Chanting " + " ".join(Array(ev.chant.split("")).map(func(c): return Elements.NAMES[c]))
			_chant_glow(String(ev.chant))
			await _wait(0.25)
		"paint":
			# Expose: a blotch of rainbow paint slaps onto the Essence, then fades away to reveal the Any Essence
			var pv: EnemyView = scr._views.get(ev.enemy)
			if pv:
				# the row just left pick mode: let it settle at its normal size before aiming at the orb
				await FightWait.frame(scr)
				await FightWait.frame(scr)
				var splash := PaintSplash.new()
				var ic: Control = pv._hp_icons[ev.index] if ev.index < pv._hp_icons.size() else null
				splash.el = String(ev.get("to", "?"))
				splash.radius = (ic.size.x if ic else 40.0) * 0.31  # (half the size it was)
				var at: Vector2 = ic.get_global_rect().get_center() if is_instance_valid(ic) and ic.is_inside_tree() else pv.hp_point(ev.index)  # (right on the Essence just painted)
				splash.position = at - scr._fx.global_position
				scr._fx.add_child(splash)
				scr._play_fx("repaint", "sfx_expose_apply")  # (the Repaint group: every brush stroke makes it)
				splash.play(scr._h_hud._refresh_all)  # the icon underneath turns Any while the paint covers it
				await _wait(0.25)
			else:
				scr._h_hud._refresh_all()
		"strike":
			scr._step_pos = -1
			var v: EnemyView = scr._views.get(ev.enemy)
			if v:
				v.hit_flash()  # it jolts, blinks and winces; the burst orbs show how much it lost
			Audio.play("sfx_damage_hit")
			scr._h_hud._refresh_all()
			await _wait(0.35)
		"chant_step":
			await _release_step(ev)
		"chant_changed":
			scr._play_fx(String(ev.get("fx", "")), "elem_pickup")  # (a repainted chant Essence: the Repaint group, not the pick-up click)
			scr._h_hud._refresh_all()
			await _wait(0.35)
		"trinity":
			# the three Fragments rise into a triangle and whirl into Trinity
			var froms := []
			for s in ev.parts:
				var c := _card_for(s.id)
				froms.append(c.global_position if c else Vector2(960, 760))
				if c:
					c.modulate.a = 0.0
			await TrinityScene.play(scr, ev.parts, froms, ev.result)
			scr._h_hud._build_spells()
			scr._h_hud._refresh_all()
		"loadout_changed":
			Audio.play("discovery_unlock")
			scr._h_hud._build_spells()
			scr._h_hud._refresh_all()
			await _wait(0.4)
		"charged":
			# every woken spell's chant elements light up and fly into its card, all at once
			scr._h_hud._refresh_chant()  # the spoken chant must be on the table before its elements can fly
			await FightWait.frame(scr)
			var hits: Array = ev.get("hits", [])
			# read the whole chant, left to right, note by note
			var all := []
			for i in scr.fight.chant.size():
				all.append(i)
			await _sing(all, hits)
			for h in hits:
				var card := _card_for(h.id)
				if card:
					card.charges = 0
					card.fires = 0
					card.refresh()
			await _wake_fx(hits, false)
			scr._h_hud._refresh_all()
			await _wait(0.3)
		"extension":
			# the chant changed and woke more spells: the same flight (all at once), then an "Extension!" slam each.
			# Show the spell just cast as spent, but hold back the new charges until their elements land.
			scr._h_hud._refresh_all()
			for h in ev.hits:
				var card := _card_for(h.id)
				if card:
					card.charges = scr.fight.charges.get(h.id, 0) - h.starts.size()
					card.refresh()
			# sing again, but only the elements that woke these spells
			var used := {}
			for h in ev.hits:
				for st in h.starts:
					for k in h.len:
						used[st + k] = true
			var idx := used.keys()
			idx.sort()
			await _sing(idx, ev.hits)
			await _wake_fx(ev.hits, true)
			scr._h_hud._refresh_all()
		"spell":
			if ev.spell.id == "attunement":
				# no dissolve: its Essence fly out of the card for you to pick one (_attune_chooser)
				var c := _card_for(ev.spell.id)
				if c:
					c.create_tween().tween_property(c, "modulate:a", 0.0, 0.25)
				Audio.play("spell_glow")
				return
			if ev.spell.get("power", false):
				await _power_fly(ev.spell)
				return
			Audio.play("spell_glow")
			# the card lifts and glows (its text is right there on the card); 2026-11-27: it also pops up with a ring of light and sparks rising off it
			var card: SpellCard = ev.get("card_node") if ev.get("card_node") is SpellCard and is_instance_valid(ev.get("card_node")) else _card_for(ev.spell.id)  # (Test mode's card lab: the card clicked there)
			if card:
				var tw := card.create_tween()
				tw.tween_property(card, "modulate", Color(1.5, 1.4, 1.1), 0.12)
				tw.tween_property(card, "modulate", Color.WHITE, 0.4)
				_cast_pop(card, bool(ev.get("big", false)))
			await _wait(0.4)
		"spell_effect":
			await _spell_fly(ev)
		"forgery":
			await _cards._forgery(ev.tickets)
		"thunder":
			await _thunder(ev.enemy)
		"power_proc":
			# a Power does something: its badge pops and shines, with a chime
			var pb := _power_badge(String(ev.id))
			if pb:
				pb.pivot_offset = pb.size / 2.0
				var tw := pb.create_tween()
				tw.tween_property(pb, "modulate", Color(2.0, 1.8, 1.3), 0.08)
				tw.parallel().tween_property(pb, "scale", Vector2(1.25, 1.25), 0.08)
				tw.tween_property(pb, "modulate", Color.WHITE, 0.35)
				tw.parallel().tween_property(pb, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK)
				var fx := Vfx.make(scr._fx, 75)
				var at := pb.global_position + pb.size / 2.0 - scr._fx.global_position + scr._fx.global_position
				fx.glow(at, 90, Color(1.0, 0.9, 0.5, 0.8), 0.35)
				fx.ring(at, 8, 60, Color(1.0, 0.9, 0.55), 0.3, 4.0)
			Audio.play("spell_glow")
			await _wait(0.3)
		"effect":
			var snd: String = FightScreen.EFFECT_SFX.get(ev.op, "")
			if snd == "sfx_magic_hit" and not UiSkin.is_puppet():
				snd = "sfx_damage_hit"  # (the magic hit sound is Puppet art)
			var fx_group: String = FightScreen.EFFECT_FX.get(ev.op, "")
			if ev.op == "barrage" and ev.targets.size() > 1:  # a volley (Elemental Fury: 6 shots): every shot has its own sound, one after the other
				scr._volley(ev.targets, fx_group if Audio.has_sfx("spellfx_" + fx_group) else "", snd)
				snd = ""
				fx_group = ""
			if fx_group == "repaint":
				snd = ""
				fx_group = ""  # (every stroke of the brush made the Repaint sound already: it does not play once more at the end)
			if fx_group == "shield" and ev.get("eff", {}).get("lasting", false):
				fx_group = "lasting_shield"
			if fx_group != "" and Audio.has_sfx("spellfx_" + fx_group):
				Audio.play("spellfx_" + fx_group)
			elif snd != "":
				Audio.play(snd)
			_effect_landed(ev)
			_effect_word(ev)
			scr._h_hud._sync_views()
			scr._h_hud._refresh_all()
			await _wait(maxf(0.3, 0.11 * ev.targets.size()) if ev.op == "barrage" else 0.3)  # (a volley lasts as long as its shots)
		"enemy_turn":
			_necro_peek(ev.enemy)
			await _boss._enemy_turn_start(ev)
		"enemy_done":
			for v in scr._views.values():
				v.modulate = Color.WHITE
			await _boss._file_turn_box()
		"attack":
			await _boss._enemy_attack(ev)
		"enemy_dies":  # (2026-11-27: a kill is a moment: a hit-stop, a shake, a burst of light from where it stood)
			Audio.play("enemy_defeat")
			if ev.enemy != null:
				ev.enemy.set_meta("ko_done", true)  # (its puppet stood until now: FightHud._awaits_ko)
			var dv: EnemyView = scr._views.get(ev.enemy)
			var shot := dv != null and is_instance_valid(dv) and is_instance_valid(dv.creature) and dv.creature.has_meta("shattered")
			if shot:  # (the killing blow already broke it as it landed, with its freeze and shake: _shot_break)
				await _wait(0.2)
			else:
				if dv != null and is_instance_valid(dv) and is_instance_valid(dv.creature) and _breaks_now(ev.enemy):
					_shot_break(dv, dv.creature.global_position + dv.creature.size / 2.0)  # (a death with no blow to carry it, Burn, Thorns: it breaks where it hangs)
				if dv != null and is_instance_valid(dv) and is_instance_valid(dv.creature):
					var at := dv.creature.global_position + dv.creature.size / 2.0 - scr._fx.global_position
					var fx := Vfx.make(scr._fx, 82)
					fx.glow(at, 300.0, Color(1.0, 0.85, 0.55), 0.5)
					fx.glow(at, 140.0, Color(1, 1, 1, 1.0), 0.18)
					fx.ring(at, 20.0, 260.0, Color(1.0, 0.9, 0.6), 0.5, 12.0)
					fx.ring(at, 10.0, 160.0, Color(1, 1, 1, 0.9), 0.3, 6.0, 0.06)
					fx.burst(at, 40, Color(1.0, 0.8, 0.45), Vector2(220, 640), Vector2(0.4, 0.8), Vector2(5, 11))
					fx.burst(at, 10, Color(0.5, 0.45, 0.4, 0.8), Vector2(40, 140), Vector2(0.7, 1.2), Vector2(14, 24), Vfx.SMOKE)
				_hitstop(0.1)
				_shake(10.0)
				await _wait(0.2)
		"move_cancelled":  # (your chant held an enemy move's pattern: its marbles hit the card one by one and it breaks, test mana hungry_1)
			await _cards._break_anti(ev)
		"anti_cast":  # (an enemy's big move goes off from its card, looking like what it does)
			await _cards._anti_cast(ev)
		"foe_hex":  # (an enemy curses you: Weaken, Expose, Lock... the curse flies from it into your chant)
			var hv: EnemyView = scr._views.get(ev.enemy)
			if hv != null and is_instance_valid(hv) and is_instance_valid(hv.creature):
				await _boss._foe_hex(hv, String(FightBossAnim.HEX_KIND.get(String(ev.get("what", "")), "curse")))
		"refresh":
			scr._h_hud._sync_views()
			scr._h_hud._refresh_all()
		"sfx":  # (a sound that goes with something the rules did and that has no picture of its own: the Sentinel waking, the lamp glowing...)
			Audio.play(String(ev.name))
			scr._h_hud._refresh_all()
			await _wait(0.25)
		"enemy_move":
			await _boss._enemy_move_fx(ev)
		"dot":
			var v: EnemyView = scr._views.get(ev.enemy)
			if v:
				v.hit_flash()
			if ev.get("burn", false):
				Audio.play("sfx_burn_tick")
			scr._h_hud._refresh_all()
			await _wait(0.5)
		"annihilate":
			await _cards._annihilate_enemies(ev.el, ev.targets)
		"take_off":
			# a knocked-down flyer gets back up into the air: its flying picture again, lifted, its shadow left on the floor
			Audio.play("sfx_ethereal_apply", -4.0, 1.3)
			var tv: EnemyView = scr._views.get(ev.enemy)
			scr._h_hud._refresh_all()
			if tv != null and is_instance_valid(tv.creature):
				var fx := Vfx.make(scr._fx, 10)
				fx.burst(tv.creature.global_position + Vector2(tv.creature.size.x / 2.0, tv.creature.size.y), 12, Color(0.85, 0.8, 0.7, 0.8), Vector2(60, 180), Vector2(0.3, 0.6), Vector2(5, 10))
			await _wait(0.45)
		"burn_fizzle":
			# Burn, 2026-11-12: its burning Essence fizzle out one by one, left to right, and it jerks at each
			var bv: EnemyView = scr._views.get(ev.enemy)
			if bv != null:
				for j in ev.idx:
					bv.fizzle(int(j))
					var at := bv.hp_point(int(j))
					var fx := Vfx.make(scr._fx, 10)
					fx.burst(at, 14, Color(1.0, 0.55, 0.15), Vector2(80, 260), Vector2(0.25, 0.5), Vector2(3, 7), Vfx.SPARK)
					fx.burst(at + Vector2(0, -6), 6, Color(0.35, 0.3, 0.28, 0.7), Vector2(30, 90), Vector2(0.5, 0.9), Vector2(8, 14))
					Audio.play("sfx_burn_tick", -3.0, randf_range(0.95, 1.15))
					await _wait(0.5)  # (half a second per Essence, so each one is seen)
				await _wait(0.12)
		"burn_off":
			# the Essence that caught fire last turn burns away (each one fizzled out already: "burn_fizzle")
			var v: EnemyView = scr._views.get(ev.enemy)
			if v:
				_float_text("-%d  Burned" % ev.n, v.global_position + Vector2(90, 200), Color(1, 0.6, 0.25))
			Audio.play("sfx_burn_tick")
			scr._h_hud._sync_views()
			scr._h_hud._refresh_all()
			await _wait(0.5)
		"mend":
			Audio.play("sfx_mend")
			scr._h_hud._sync_views()
			scr._h_hud._refresh_all()
			if not ev.get("gains", []).is_empty():
				await _boss._mend_light(ev.enemy, ev.gains)
			else:
				await _wait(0.2)
		"stolen":
			# the stolen orbs fly from the enemy into your elements
			var v: EnemyView = scr._views.get(ev.enemy)
			var from := (v.creature.global_position + v.creature.size / 2.0) if v else Vector2(960, 300)
			var to := scr._stock_row.global_position + Vector2(scr._stock_row.size.x * 0.4, 30)
			for el in ev.els:
				Comet.launch(scr._fx, from, to, Elements.COLORS[el])
			if not ev.els.is_empty():
				_float_text("Stolen: " + " ".join(ev.els), from + Vector2(-60, -40), Color(0.5, 0.9, 1))
			await _wait(0.5)
			scr._h_hud._refresh_all()
		"unlock":
			Audio.play("sfx_lock_break")
			scr._h_hud._refresh_all()
			await _wait(0.2)
		"thorns_proc":
			Audio.play("sfx_thorns_proc")
		"amplify":
			Audio.play("sfx_amplify")
			scr._h_hud._sync_views()
			scr._h_hud._refresh_all()
			await _wait(0.2)
		"laser":
			await _boss._eye_laser(ev.enemy)
		"veil_falls":
			Audio.play("boss_phase_change")
			scr._h_hud._sync_views()
			scr._h_hud._refresh_all()
			_callout_beside(scr._views.get(ev.enemy), "[i]The veil falls away. Something underneath unfolds its legs.[/i]", Color(0.75, 0.5, 1.0), 2.4)
			await _wait(1.4)
			var vv: EnemyView = scr._views.get(ev.enemy)
			while vv != null and is_instance_valid(vv.creature) and vv.creature.unveiling():  # (the Veiled Eyes' unveiling plays out before anything else)
				await FightWait.frame(scr)
		"spider_steal":
			await _boss._spider_steal(ev.enemy, ev.spell)
		"boss_phase":
			Audio.play("boss_phase_change")
		"boss_defeat":
			Audio.play("boss_defeat")
		"hm_rally":
			await _hm_rally_scene()
		"spawn":
			Audio.play("enemy_spawn")
			scr._h_hud._sync_views()
			var hedge_view: EnemyView = scr._views.get(ev.enemy) if ev.enemy.id == "briar_hedge" and scr.bramble_stage != null and is_instance_valid(scr.bramble_stage) else null
			if hedge_view != null:
				scr.bramble_stage.lower(hedge_view)  # (let down from the ceiling on its rope, 1 s; the other hedge comes down beside it)
				scr._h_hud._refresh_all()
				await _wait(0.3)
			else:
				var cocoon_view: EnemyView = scr._views.get(ev.enemy) if ev.enemy.id == "spider_cocoon" else null
				if cocoon_view != null:
					cocoon_view.modulate.a = 0.0  # (no first frame in its place: it is let down from above)
				scr._h_hud._refresh_all()
				if cocoon_view != null:
					var dropped := [false]
					(func():
						await _boss._drop_view_in(cocoon_view)
						dropped[0] = true).call()
					if scr._spider_away != null:  # the spider follows the cocoon down a second after it
						await _wait(1.0)
						await _boss._spider_return(scr._spider_away)
					while not dropped[0]:
						await FightWait.frame(scr)
				await _wait(0.25)
		"spider_return":
			await _boss._spider_return(ev.enemy)
		"meteor":
			# Chaos Meteor: a fireball falls from the sky onto this enemy
			var mv: EnemyView = scr._views.get(ev.enemy)
			if mv != null:
				var to := mv.anchor_point() + Vector2(randf_range(-30, 30), -40)
				var from := to + Vector2(randf_range(-420, -260), -900)
				var fx := Vfx.make(scr._fx, 80)
				fx.move(from, to, 0.42, 0.0, Color(1.0, 0.55, 0.15), 16.0, 0.0,
					func(vx: Vfx, it, _dt):
						vx.part(it.pos, Vector2(randf_range(-30, 30), randf_range(-60, -10)), Color(1.0, randf_range(0.3, 0.7), 0.1), randf_range(0.25, 0.45), randf_range(8, 14)),
					func(vx: Vfx, at: Vector2):
						vx.glow(at, 160, Color(1.0, 0.6, 0.2), 0.3)
						vx.ring(at, 8, 110, Color(1.0, 0.5, 0.15), 0.3, 6.0)
						vx.burst(at, 18, Color(1.0, 0.65, 0.2), Vector2(150, 420), Vector2(0.3, 0.55), Vector2(4, 8))
						vx.shake(6.0))
				Audio.play("sfx_burn_apply")
				await _wait(0.45)
		"meteor_hit":
			scr._h_hud._refresh_all()
		"revive":
			# a fallen hand gets back up: a golden flash as it rises
			var rv: EnemyView = scr._views.get(ev.enemy)
			scr._h_hud._sync_views()
			scr._h_hud._refresh_all()
			if rv != null:
				rv.modulate = Color(2.0, 1.8, 1.0)
				rv.create_tween().tween_property(rv, "modulate", Color.WHITE, 0.6)
			Audio.play("enemy_spawn")
		"intents_shown":
			scr._turn_batch_until = Time.get_ticks_msec() + 4000  # (Cirus: the Essence of the new turn come out of the tube)
			scr._h_hud._sync_views()
			scr._h_hud._refresh_all()
			await _wait(0.1)
			await _reveal_intents()
		"blind":
			Audio.play("sfx_blind_apply")
			scr._h_hud._refresh_all()
			await _wait(0.15)
		"frail":
			Audio.play("sfx_frail_apply")
			scr._h_hud._refresh_all()
			await _wait(0.15)
		"freeze_stock":
			await scr._h_machine._rolls_done()
			Audio.play("sfx_freeze_apply")
			scr._h_hud._refresh_all()
			await _wait(0.15)
		"silence":
			var head_v: EnemyView = scr._views.get(ev.get("enemy"))
			if ev.get("head", false) and head_v:
				Audio.play("sfx_head_scream")
				await FightWait.seconds(scr, 0.55)  # (he screams first, then it flies)
				head_v.creature.head_gone = true  # (the picture with the empty hand and no pumpkin, from the moment it leaves him)
				await OrphanFx.throw_item(scr, head_v.creature.global_position + Vector2(head_v.creature.size.x * 0.5, 40.0), _attack_point(), "head")
			Audio.play("sfx_silence_apply")
			scr._h_hud._refresh_all()
			await _wait(0.15)
		"invert_spells":
			# some of your spells flip (spell <-> anti-spell): the row is rebuilt with their new look
			Audio.play("sfx_silence_apply")
			scr._h_hud._build_spells()
			scr._h_hud._refresh_all()
			await _wait(0.6)
		"charge_tick":
			scr._h_hud._refresh_all()
			await _wait(0.3)
		"hourglass_dust":
			await _cards._hourglass_dust(ev.enemy)
		"hammer":
			await _cards._hammer_fx(ev)
		"invoke":
			var iv: EnemyView = scr._views.get(ev.enemy)
			if iv:
				iv.flash_invoked(ev.idx)
			Audio.play("spell_glow")
			await _wait(0.45)
		"hm_new_hands":
			await scr._h_talk._hm_new_hands(ev.ids, ev.lines)
		"song_pause":
			if scr._song != null:
				scr._song.pause()
		"song_resume":
			if scr._song != null:
				scr._song.resume()
		"page_turn":
			await scr._h_talk._page_turn(ev.enemy)
		"speech":
			await scr._h_talk._speech(ev.enemy, ev.text, float(ev.get("hold", 1.5)))
		"invoker_convert":
			# his move: the first Essence of each of his spells turns to Any (the cards are built again with the new pattern)
			Audio.play("spell_glow")
			scr._h_hud._refresh_all()
			await _wait(0.45)
		"invoker_summon":
			# a new set of spells: his line, and the cards buzz in out of him (see EnemyView._refresh_invoked)
			Audio.play("spell_glow")
			scr._h_hud._refresh_all()
			await scr._h_talk._speech(ev.enemy, ev.line, 1.5)
		"reform":
			# rising for his second phase: he bursts into pieces and they are pulled back into him along the same paths
			var rv: EnemyView = scr._views.get(ev.enemy)
			if ev.has("delay") and rv != null and is_instance_valid(rv.creature):
				rv.creature.visible = false  # (a Yin Yang Cub: hidden until the pieces have flown together into it)
				await _wait(float(ev.delay))
			if rv != null and is_instance_valid(rv.creature):
				var fx := PuppetShatter.spawn_reform(scr, rv.creature)
				if fx != null:
					rv.creature.visible = false
					scr._reforming[ev.enemy] = fx
					await fx.reformed
					scr._reforming.erase(ev.enemy)
					if is_instance_valid(rv) and is_instance_valid(rv.creature):
						rv.creature.visible = true
		"speech_lines":
			if is_instance_valid(scr._reforming.get(ev.enemy)):
				await scr._reforming[ev.enemy].reformed  # (he speaks once he is whole again)
			# a few sentences, one bubble each, held long enough to read (about 3 words a second, plus a moment)
			for line in ev.lines:
				await scr._h_talk._speech(ev.enemy, line, 1.0 + String(line).split(" ").size() / 3.0)
		"curse_pain":
			# the Curse of Pain: the sigil flares, and it hurts
			Audio.play("sfx_burn_apply", -2.0, 0.8)
			var pc := _card_for(ev.id)
			if pc:
				Vfx.make(scr._fx, 70).burst(pc.global_position + pc.size * pc.scale / 2.0, 18, Color(1.0, 0.25, 0.1), Vector2(80, 260), Vector2(0.25, 0.5), Vector2(4, 8), Vfx.SPARK)
			_shake(5.0)
			scr._h_hud._refresh_all()
			await _wait(0.3)
		"curse_fizzle":
			# the Curse of Betrayal: the spell gives out in a puff of smoke
			Audio.play("elem_remove", -2.0, 0.7)
			var fc := _card_for(ev.id)
			if fc:
				Vfx.make(scr._fx, 70).burst(fc.global_position + fc.size * fc.scale / 2.0, 22, Color(0.35, 0.3, 0.3), Vector2(40, 160), Vector2(0.5, 0.9), Vector2(8, 16), Vfx.SMOKE)
				_callout("[b]Fizzled![/b]", fc.global_position + Vector2(fc.size.x * fc.scale.x / 2.0, -10.0), Color(0.85, 0.8, 0.75), 1.2)
			scr._h_hud._refresh_all()
			await _wait(0.5)
		"ignite_spell":
			Audio.play("sfx_burn_apply")
			scr._h_hud._refresh_all()
			await _wait(0.15)
		"ignite_burn":
			# the burning card scorches you
			Audio.play("sfx_burn_apply")
			var card := _card_for(ev.id)
			if card:
				var fx := Vfx.make(scr._fx, 70)
				fx.burst(card.global_position + card.size * card.scale / 2.0, 16, Color(1.0, 0.55, 0.2), Vector2(80, 240), Vector2(0.25, 0.5), Vector2(4, 8), Vfx.SPARK)
			_shake(5.0)
			scr._h_hud._refresh_all()
			await _wait(0.25)
		"burn_tick":
			Audio.play("sfx_burn_tick")
			scr._h_hud._refresh_all()
			await _wait(0.15)
		_:
			scr._h_hud._sync_views()
			scr._h_hud._refresh_all()
			await _wait(0.25)


## The chant elements that woke these spells all light up at once (an Extension's also wiggle), lift off together
## and fly into their cards; every card flashes and comes alive as they land. An element that feeds two spells
## sends a comet to each. For an Extension, the slams follow: "Extension!", "Double Extension!", ...
## The chant is read out: left to right, each element hops, shines and sings its note, and the orb it fills
## on every spell it helps wake shines at the same moment.

## Where a boost line starts or ends (global): {kind: "chant", k} a marble of the chant, {kind: "card", id}, {kind: "you"}.
func _boost_point(d: Dictionary) -> Vector2:
	match String(d.get("kind", "")):
		"chant":  # (the ring itself: the chant row's k-th slot)
			var slots := scr._chant_row.get_children().filter(func(n): return n is Panel and not n.is_queued_for_deletion())
			var k := int(d.get("k", 0))
			if k >= 0 and k < slots.size():
				return (slots[k] as Control).get_global_rect().get_center()
			return scr._h_hud._chant_slot_center(k)
		"card":
			var c := _card_for(String(d.get("id", "")))
			return c.get_global_rect().get_center() if c != null and c.is_inside_tree() else Vector2.INF
		"you":
			return _player_point()
	return Vector2.INF


## A Ghost marble is used (the user 2026-11-23): it fades in the chant, and a small ghost floats up from it to your
## statuses, where it turns into your Dodge badge.
func _ghost_to_dodge(from: Vector2, k: int) -> void:
	if from == Vector2.INF:
		return
	var slots := scr._chant_row.get_children().filter(func(n): return n is Panel and not n.is_queued_for_deletion())
	if k >= 0 and k < slots.size():
		for ic in (slots[k] as Node).get_children():
			if ic is ElementIcon:
				(ic as ElementIcon).create_tween().tween_property(ic, "modulate:a", 0.3, 0.45)
	# the Dodge badge is made now but stays invisible until the ghost reaches it (it is the first badge: Dodge leads)
	var badge: Control = null
	var to := _player_point()
	if is_instance_valid(scr._status_row):
		scr._h_hud._refresh_statuses()
		await FightWait.frame(scr)
		await FightWait.frame(scr)
		var chips := scr._status_row.get_children().filter(func(n): return n is Control and not n.is_queued_for_deletion())
		if not chips.is_empty():
			badge = chips[0]
			badge.modulate.a = 0.0
			to = badge.get_global_rect().get_center()
	var g := UiTheme.label("👻", 58, Color.WHITE)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.z_index = 85
	g.size = Vector2(80, 80)
	g.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	g.pivot_offset = g.size / 2.0
	scr._fx.add_child(g)
	var a := from - scr._fx.global_position - g.size / 2.0
	var b := to - scr._fx.global_position - g.size / 2.0
	g.position = a
	g.modulate.a = 0.0
	Audio.play("spell_glow", -10.0, 1.3)
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.9, 0.15)
	tw.parallel().tween_property(g, "position:y", a.y - 30.0, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var wob := a + Vector2((b.x - a.x) * 0.5, -60.0)  # (it drifts up and over, a little ghostly wobble)
	tw.tween_method(func(u: float) -> void:
		var v := 1.0 - u
		g.position = (a + Vector2(0, -30)) * v * v + wob * 2.0 * v * u + b * u * u
		g.rotation = sin(u * TAU * 1.5) * 0.18, 0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	tw.tween_property(g, "scale", Vector2(1.5, 1.5), 0.1)
	tw.parallel().tween_property(g, "modulate", Color(2.0, 2.0, 1.6, 0.0), 0.2)
	await tw.finished
	g.queue_free()
	if badge != null and is_instance_valid(badge):  # (it materializes as your Dodge badge)
		badge.pivot_offset = badge.size / 2.0
		badge.scale = Vector2(1.6, 1.6)
		var bt := badge.create_tween()
		bt.tween_property(badge, "modulate", Color(2.0, 1.9, 1.4, 1.0), 0.08)
		bt.parallel().tween_property(badge, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		bt.tween_property(badge, "modulate", Color.WHITE, 0.3)
	else:
		scr._h_hud._refresh_statuses()
	var fx := Vfx.make(scr._fx, 70)
	fx.burst(to - scr._fx.global_position, 14, Color(1.0, 0.9, 0.5), Vector2(60, 180), Vector2(0.2, 0.4), Vector2(3, 6), Vfx.SPARK)
	await _wait(0.1)


## A boost line arrived: what it raised shakes a little and flashes in the line's colour (you: your HP tray).
func _boost_landed(d: Dictionary, kind := "other") -> void:
	var node: Control = _card_for(String(d.get("id", ""))) if String(d.get("kind", "")) == "card" else scr._player_panel
	if node == null or not is_instance_valid(node):
		return
	var col: Color = BoostLine.COLS.get(kind, BoostLine.COLS.other)
	if node is SpellCard:
		(node as SpellCard).pulse_numbers(col)  # (a card: only the number it raised reacts, the user 2026-11-22)
		return
	var flash := Color(1.0 + col.r * 0.9, 1.0 + col.g * 0.9, 1.0 + col.b * 0.9).lerp(Color(col.r * 2.2, col.g * 2.2, col.b * 2.2), 0.45)
	if node.has_meta("boost_tw"):
		var old: Tween = node.get_meta("boost_tw")
		if old != null and old.is_valid():
			old.kill()  # (another line landed on it: start over from its rest)
	var base_scale: Vector2 = node.get_meta("rest_scale", node.scale)
	node.set_meta("rest_scale", base_scale)
	node.scale = base_scale
	node.rotation = 0.0
	node.pivot_offset = node.size / 2.0
	var tw := node.create_tween()
	node.set_meta("boost_tw", tw)
	tw.tween_property(node, "modulate", flash, 0.05)
	tw.parallel().tween_property(node, "scale", base_scale * 1.07, 0.05)
	for k in 4:  # (a quick shake)
		tw.tween_property(node, "rotation", (0.05 if k % 2 == 0 else -0.05) * (1.0 - k * 0.22), 0.04)
	tw.tween_property(node, "rotation", 0.0, 0.04)
	tw.parallel().tween_property(node, "scale", base_scale, 0.16)
	tw.tween_property(node, "modulate", Color.WHITE, 0.25)


func _sing(indices: Array, hits: Array) -> void:
	for i in indices:
		if not scr.is_inside_tree():
			return
		# looked up afresh for every note: the chant row or a card may have been rebuilt while we waited
		var slots := scr._chant_row.get_children().filter(func(c): return c is Panel and not c.is_queued_for_deletion())
		if i < slots.size():
			for ic in slots[i].get_children():
				if ic is ElementIcon:
					_hop(ic, 18.0)
					Audio.play_note(ic.el)
		if scr.fight.no_release and scr.fight.has_method("on_note"):  # (the new fight: a carved marble works as it is read; the reading waits)
			await scr.fight.call("on_note", i)
		for h in hits:
			var card := _card_for(h.id)
			if card == null or not is_instance_valid(card._pat):
				continue
			for st in h.starts:
				if i >= st and i < st + h.len:
					var orbs := card.live_orbs()
					if i - st < orbs.size():
						_hop(orbs[i - st], 10.0)
		await _wait(0.3)
	await _wait(0.2)


## One quick hop with a shine, then back to rest.
func _hop(ic: Control, height: float) -> void:
	if not is_instance_valid(ic):
		return
	ic.pivot_offset = ic.size / 2.0
	if ic is ElementIcon:
		ic.highlight = true
		ic.queue_redraw()
	var tw := ic.create_tween()
	tw.tween_property(ic, "position:y", ic.position.y - height, 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ic, "modulate", Color(1.9, 1.85, 1.6), 0.11)
	tw.parallel().tween_property(ic, "scale", Vector2(1.22, 1.22), 0.11)
	tw.tween_property(ic, "position:y", ic.position.y, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ic, "modulate", Color.WHITE, 0.35)
	tw.parallel().tween_property(ic, "scale", Vector2.ONE, 0.22)
	tw.tween_callback(func():
		if is_instance_valid(ic) and ic is ElementIcon:
			ic.highlight = false
			ic.queue_redraw())


func _wake_fx(hits: Array, extension: bool) -> void:
	var slots := scr._chant_row.get_children().filter(func(c): return c is Panel)
	var flights := []  # [icon, card]
	var lit := {}
	for h in hits:
		var card := _card_for(h.id)
		if card == null:
			continue
		for st in h.starts:
			for k in h.len:
				var i: int = st + k
				if i >= slots.size():
					continue
				if not is_instance_valid(slots[i]):
					continue
				for ch in slots[i].get_children():
					if ch is ElementIcon:
						flights.append([ch, card])
						lit[ch] = true
	if flights.is_empty():
		for h in hits:
			var card := _card_for(h.id)
			if card:
				card.charges = scr.fight.charges.get(h.id, 0)
				card.refresh()
				var fl := card.create_tween()
				fl.tween_property(card, "modulate", Color(2.0, 1.6, 2.0), 0.08)
				fl.tween_property(card, "modulate", Color.WHITE, 0.3)
		if not hits.is_empty():
			Audio.play("spell_glow")
			await _wait(0.3)
		return
	for ic in lit:
		ic.highlight = true
		ic.queue_redraw()
		ic.pivot_offset = ic.size / 2.0
		var tw: Tween = ic.create_tween()
		if extension:
			for w in 3:
				tw.tween_property(ic, "rotation", 0.35, 0.05)
				tw.tween_property(ic, "rotation", -0.35, 0.05)
			tw.tween_property(ic, "rotation", 0.0, 0.05)
		tw.tween_property(ic, "scale", Vector2(1.3, 1.3), 0.14)
		tw.tween_property(ic, "scale", Vector2.ONE, 0.22)
	Audio.play("spell_glow")
	await _wait(0.5 if extension else 0.35)
	# everything lifts off at once
	var sounds := {}
	for fl in flights:
		if not is_instance_valid(fl[0]) or not is_instance_valid(fl[1]):
			continue  # the chant row or the card was rebuilt meanwhile
		var ic: ElementIcon = fl[0]
		var card: SpellCard = fl[1]
		var to := card.global_position + card.size * card.scale / 2.0
		var cm := Comet.launch(scr._fx, ic.global_position + ic.size / 2.0, to, Elements.COLORS.get(ic.el, Color(1, 0.9, 0.4)))
		cm.dur = 0.55
		cm.rise = 110.0
		if not sounds.has(ic.el):
			sounds[ic.el] = true
			Audio.play(FightScreen.LAUNCH_SFX.get(ic.el, "elem_pickup"), -4.0)
	await _wait(0.58)
	for ic in lit:
		if is_instance_valid(ic):
			ic.highlight = false
			ic.queue_redraw()
	for h in hits:
		var card := _card_for(h.id)
		if card == null:
			continue
		card.charges = scr.fight.charges.get(h.id, 0)
		card.refresh()
		var fl := card.create_tween()
		fl.tween_property(card, "modulate", Color(2.2, 2.0, 1.4), 0.07)
		fl.tween_property(card, "modulate", Color.WHITE, 0.3)
	Audio.play("spell_glow")
	if extension:
		for k in hits.size():
			await _extension_slam(k + 1)
			await _wait(0.15)
	else:
		await _wait(0.15)


## "Extension!" slams onto the table at a slant (low left, high right): it drops in huge, hits with a shake and a
## burst of sparks along its length, and fades. The 2nd one this turn says "Double Extension!", and so on.
func _extension_slam(count := 1) -> void:
	var text: String = FightScreen.EXTENSION_NAMES[count - 1] if count <= FightScreen.EXTENSION_NAMES.size() else "%d× Extension!" % count
	var words: Array = ["extension"] if count == 1 else [FightScreen.WORD_COUNTS[count - 2], "extension"] if count - 2 < FightScreen.WORD_COUNTS.size() else []  # (the carved wooden lettering, when the theme has it)
	await _slam(text, Color(1.0, 0.86, 0.25), Color(0.4, 0.08, 0.0), 128 if count == 1 else 104, words, "sfx_extension", 1.0 + 0.07 * (count - 1))  # (its own reward sound; each one in a row a little higher)


## The carved lettering of a slam: one picture per word, stacked, centred in a box the size of the text it replaces (null when a picture is missing).
func _art_words(words: Array) -> Control:
	var texs: Array = words.map(func(w): return UiSkin.tex("word_" + w))
	if texs.has(null):
		return null
	var box := Control.new()
	var row_h := 190.0 if texs.size() == 1 else 125.0
	var total := row_h * texs.size()
	for i in texs.size():
		var t: Texture2D = texs[i]
		var r := TextureRect.new()
		r.texture = t
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.size = Vector2(row_h * t.get_width() / t.get_height(), row_h)
		r.position = Vector2(750.0 - r.size.x / 2.0, 100.0 - total / 2.0 + i * row_h)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(r)
	return box


## Big slanted words slapped onto the table (Extension!, Perfect!): they drop in huge, hit with a shake and a
## burst of sparks along their length, bounce, and fade.
func _slam(text: String, col: Color, outline: Color, font_px: int, words := [], hit_sfx := "boss_phase_change", hit_pitch := 1.0) -> void:
	var art: Control = _art_words(words) if not words.is_empty() else null
	var l: Control = art if art != null else Label.new()
	if art == null:
		scr._h_hud._style_slam_label(l as Label, text, col, outline, font_px)
	await _slam_finish(l, hit_sfx, hit_pitch)


## The slam itself (shared by text and carved lettering): drops in huge, hits, bounces, fades.
func _slam_finish(l: Control, hit_sfx := "boss_phase_change", hit_pitch := 1.0) -> void:
	l.size = Vector2(1500, 200)
	l.position = Vector2(960 - 750, 330)
	l.pivot_offset = l.size / 2.0
	l.scale = Vector2(3.4, 3.4)
	l.rotation = deg_to_rad(FightScreen.SLAM_ANGLE - 12.0)
	l.modulate.a = 0.0
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.z_index = 60
	scr._fx.add_child(l)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(l, "modulate:a", 1.0, 0.08)
	tw.tween_property(l, "rotation", deg_to_rad(FightScreen.SLAM_ANGLE), 0.16)
	await tw.finished
	# the hit
	_shake(16.0)
	Audio.play(hit_sfx, 0.0, hit_pitch)
	var along := Vector2.from_angle(deg_to_rad(FightScreen.SLAM_ANGLE))
	for k in 4:
		ImpactFx.burst(scr._fx, l.position + l.size / 2.0 + along * randf_range(-420, 420), false)
	var bounce := l.create_tween()
	bounce.tween_property(l, "scale", Vector2(1.12, 0.9), 0.06)
	bounce.tween_property(l, "scale", Vector2(0.96, 1.05), 0.08)
	bounce.tween_property(l, "scale", Vector2.ONE, 0.1)
	await _wait(0.6)
	var out := l.create_tween().set_parallel(true)
	out.tween_property(l, "modulate:a", 0.0, 0.3)
	out.tween_property(l, "position:y", l.position.y - 60.0, 0.3)
	out.chain().tween_callback(l.queue_free)
	await _wait(0.15)


func _result_banner(kind: String) -> bool:
	var ribbon := UiSkin.tex(kind + "_banner")
	var lettering := UiSkin.tex(kind + "_text")
	if ribbon == null or lettering == null:
		return false
	var word := UiSkin.tex("perfect_word") if kind == "perfect" else null
	var stage := Control.new()
	stage.size = ribbon.get_size()
	stage.position = Vector2(960.0 - stage.size.x / 2.0, 600.0 - stage.size.y)  # the ribbon's lower edge rests at y=600
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.z_index = 60
	scr._fx.add_child(stage)
	var layers := {}
	for part in ["banner", "text", "word"]:  # PERFECT last, so it sits in front of the ribbon and VICTORY
		var tex: Texture2D = {"word": word, "banner": ribbon, "text": lettering}[part]
		if tex == null:
			continue
		var r := TextureRect.new()
		r.texture = tex
		r.size = stage.size
		r.pivot_offset = stage.size / 2.0
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.modulate.a = 0.0
		if part == "word":
			r.position.y = -FightScreen.PERFECT_RAISE  # above VICTORY instead of tucked behind it
		stage.add_child(r)
		layers[part] = r
	var drop := stage.size.y + 520.0
	var down := func(r: TextureRect, from_scale: float, fall: float) -> void:
		r.position.y = -drop
		r.scale = Vector2.ONE * from_scale
		r.modulate.a = 0.0
		var tw := r.create_tween().set_parallel(true)
		tw.tween_property(r, "position:y", 0.0, fall).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(r, "scale", Vector2.ONE, fall).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(r, "modulate:a", 1.0, fall * 0.4)
		await tw.finished
	var thud := func(r: TextureRect, shake_px: float, vol: float) -> void:
		_shake(shake_px)
		Audio.play("boss_phase_change", vol)
		for k in 3:
			ImpactFx.burst(scr._fx, stage.global_position + stage.size * Vector2(randf_range(0.15, 0.85), randf_range(0.35, 0.85)), false)
		var sq := r.create_tween()
		sq.tween_property(r, "scale", Vector2(1.05, 0.93), 0.06)
		sq.tween_property(r, "scale", Vector2(0.99, 1.03), 0.08)
		sq.tween_property(r, "scale", Vector2.ONE, 0.1)
	await down.call(layers["banner"], 1.12, 0.3)
	thud.call(layers["banner"], 18.0 if kind != "defeat" else 10.0, 0.0)
	await _wait(0.34)
	await down.call(layers["text"], 1.5, 0.22)
	thud.call(layers["text"], 12.0 if kind != "defeat" else 7.0, -5.0)
	await _wait(0.3)
	if word != null:  # PERFECT blinks on, above VICTORY
		var w: TextureRect = layers["word"]
		var fl := w.create_tween()
		for a in [1.0, 0.15, 1.0, 0.25, 1.0, 0.4, 1.0]:
			fl.tween_property(w, "modulate:a", a, 0.09)
		await fl.finished
		var glow := w.create_tween().set_loops(3)
		glow.tween_property(w, "modulate", Color(1.5, 1.3, 1.3), 0.25)
		glow.tween_property(w, "modulate", Color.WHITE, 0.25)
		await _wait(1.0)
	else:
		await _wait(0.9)
	var out := stage.create_tween().set_parallel(true)
	out.tween_property(stage, "modulate:a", 0.0, 0.3)
	out.tween_property(stage, "position:y", stage.position.y - 40.0, 0.3)
	out.chain().tween_callback(stage.queue_free)
	await _wait(0.15)
	return true


# ------------------------------------------------------------------ Annihilate


func _card_for(id: String) -> SpellCard:
	for c in scr._cards:
		if c.spell.id == id and is_instance_valid(c):
			return c
	return null


## A speech-bubble style callout that says what just happened, near whoever did it.
func _callout(bbcode: String, at: Vector2, col: Color, life := 1.0) -> void:
	var p := _callout_panel(bbcode, col)
	await FightWait.frame(scr)
	if not is_instance_valid(p):
		return
	p.position = Vector2(clampf(at.x - p.size.x / 2.0, 10, 1910 - p.size.x), clampf(at.y - p.size.y, 10, 1070 - p.size.y))
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.12)
	tw.tween_interval(life)
	tw.tween_property(p, "modulate:a", 0.0, 0.25)
	tw.tween_callback(p.queue_free)


## A callout about one enemy: it stands at the puppet's left, where its intent bubble is (on its right when there is no room), never over the puppet.
func _callout_beside(v: EnemyView, bbcode: String, col: Color, life := 1.0) -> void:
	if v == null or not is_instance_valid(v) or not v.puppet_global_rect().has_area():
		_callout(bbcode, Vector2(960, 600), col, life)
		return
	var p := _callout_panel(bbcode, col)
	await FightWait.frame(scr)
	if not is_instance_valid(p) or not is_instance_valid(v):
		return
	var r := v.puppet_global_rect()
	var left := r.position.x - 4.0 - p.size.x
	var x := left if left >= 10.0 else r.end.x + 4.0
	p.position = Vector2(clampf(x, 10.0, 1910.0 - p.size.x), clampf(r.get_center().y - p.size.y / 2.0, 10.0, 1070.0 - p.size.y))
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.12)
	tw.tween_interval(life)
	tw.tween_property(p, "modulate:a", 0.0, 0.25)
	tw.tween_callback(p.queue_free)


## The callout box itself (dark, with a coloured border), added to the effects layer but not placed yet.
func _callout_panel(bbcode: String, col: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.05, 0.94)
	sb.border_color = col
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	var callout_art := UiSkin.frame("bubble_dark", 16, [18, 10, 18, 10], col.lerp(Color.WHITE, 0.7))  # (a little of the callout's colour on the painted plaque)
	p.add_theme_stylebox_override("panel", (callout_art as StyleBox) if callout_art != null else sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.z_index = 60
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.custom_minimum_size = Vector2(340, 0)
	r.add_theme_font_size_override("normal_font_size", 19)
	r.add_theme_font_size_override("bold_font_size", 21)
	r.add_theme_color_override("default_color", Color(0.93, 0.95, 0.9))
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.text = "[center]" + bbcode + "[/center]"
	p.add_child(r)
	scr._fx.add_child(p)
	return p


# ------------------------------------------------------------------ spells, visibly


## A Power's badge under your HP (null if it isn't showing).
func _power_badge(id: String) -> Control:
	for c in scr._status_row.get_children():
		if c.get_meta("power_id", "") == id and not c.is_queued_for_deletion():
			return c
	return null


## Where an artifact sits on screen (its icon's middle), or `fallback`.
func _artifact_center(id: String, fallback: Vector2) -> Vector2:
	for c in scr._arts.get_children():
		if c is ArtifactBar.ArtifactChip and c.id == id:
			return c.global_position + c.size / 2.0
	return fallback


## Before a spell's effect lands, its own show plays out (see SpellFx): from the card to whatever it affects.
func _spell_fly(ev: Dictionary) -> void:
	if ev.op == "pluck" and _shot_fired:
		_shot_fired = false  # the gunshot was the hit
		return
	var card := _card_for(ev.spell.id)
	var from := (card.global_position + card.size * card.scale / 2.0) if card else Vector2(960, 620)
	if ev.has("from_pos"):
		from = ev.from_pos  # (Test mode's card lab: from the card that was clicked)
	var src: String = ev.get("from_artifact", "")
	if src.begins_with("power:"):
		var badge := _power_badge(src.substr(6))  # a Power repeats it: the show starts from its badge
		if badge:
			from = badge.global_position + badge.size / 2.0
	elif src != "":
		from = _artifact_center(src, from)  # an artifact repeats it: the show starts from the artifact
	var col := GameData.spell_color(ev.spell.get("full_pattern", ev.spell.pattern)).lightened(0.2)
	if ev.spell.has("bottle"):
		col = Color(0.6, 0.95, 1.0)
	if ev.spell.has("bottle"):
		from = scr._bottle_from
	var op: String = ev.op
	var cid := String(ev.get("card", ""))
	var targets: Array = ev.targets
	var dests := []
	if not targets.is_empty():
		for e in targets:
			var v: EnemyView = scr._views.get(e)
			if v == null:
				continue
			var body := v.creature.global_position + v.creature.size / 2.0
			var row := v.hp_point(e.size() / 2) if e.size() > 0 else body
			if op == "strike" and e.size() > 0:
				row = v.hp_point(e.size() - 1 if ev.eff.get("from", "right") == "right" else 0)
			dests.append({"body": body, "row": row, "feet": v.creature.global_position + Vector2(v.creature.size.x / 2.0, v.creature.size.y * 0.95)})
	elif op in FightScreen.SELF_OPS or (op == "ethereal" and ev.eff.get("target", "") == "scr"):
		dests.append(_area(scr._player_panel))
	elif op in SpellFx.CHANT_OPS:
		dests.append(_area(scr._chant_row))
	elif op == "draw":
		if CardFx.has(cid) and src == "":  # (its gust round the card, then the marble's own flight)
			CardFx.play(scr._fx, cid, from, [], Vector2.ZERO, Vector2.ZERO, 1, _shake, _hitstop)
		if scr._h_hud._circus_strips() and ev.eff.get("when", "next") != "now":
			var stash_wait := scr._h_machine._stash_flight(ev, from)  # (Cirus: the Essence slips in behind the tube)
			await _wait(stash_wait)
			return
		if scr._h_hud._puppet_strips():  # (Puppet Stage: the new Essence leave their source for the top funnel and come out of the port, see _puppet_launch)
			scr._bonus_from = from
			await _wait(0.1)
			return
		dests = _draw_slots(ev)
	var player := scr._player_panel.get_global_rect().get_center()
	for e in targets:  # (each target swings on its rope the way the projectile is going as it lands: the user, 2026-11-28)
		var tv: EnemyView = scr._views.get(e)
		if tv != null and is_instance_valid(tv.creature):
			tv.creature.hit_side = _arrival_side(from, tv.creature.global_position + tv.creature.size / 2.0)
			tv.creature.hit_dir = _arrival_dir(from, tv.creature.global_position + tv.creature.size / 2.0)
	if cid in ["embracing_the_pain", "full_glass"]:
		scr._h_hud._refresh_all()  # (the HP lost shows now, as the blood is drawn out)
	if cid in ["aoles_magic", "insight_of_the_pianist"] and src == "":  # (no show here: the new marble rises over the card for you to drag into the chant, MarbleBridge._place_pending; the user 2026-11-30)
		return
	var info: Dictionary = ev.get("info", {}).duplicate()
	if scr._hp_bar != null and is_instance_valid(scr._hp_bar):
		info["hp"] = scr._hp_bar.get_global_rect().get_center() - scr._fx.global_position  # (where your HP bar is: Elemental Core's two balls)
	if cid == "glass_cannon":
		var gm := _glass_marbles()
		if not gm.is_empty():
			info["chant"] = gm
	var on_foes := not targets.is_empty()
	if targets.any(func(e): return e.is_dead()):  # (a killing blow: none of its effects freeze the game, see _shot_break)
		_no_stop_until = Time.get_ticks_msec() + 2500
	var spots := [Vector3(from.x, from.y, 190.0)]
	for d: Dictionary in dests:
		spots.append(Vector3(d.body.x, d.body.y, 200.0 if on_foes else 280.0))
	var dims := bool(ev.get("big", false))  # (the house lights go down for big cards only: Durability 1, Stun, 4+ marbles; the user 2026-11-30)
	if dims:
		_spot(spots, 1.6, ShowFx.spot_tint(col))
	ShowFx.cast(scr, String(ev.spell.get("full_pattern", ev.spell.get("pattern", ""))), dests, col, dims)
	var big := dims or int(ev.eff.get("n", 1)) >= 8
	if CardFx.has(cid) and src == "" and op != "draw":  # (a marble card: its own effect, made of what it does and its name)
		var chant :=scr._chant_row.get_global_rect().get_center() if scr._chant_row != null and scr._chant_row.is_visible_in_tree() else from + Vector2(0, -200)
		var cw := CardFx.play(scr._fx, cid, from, dests, player, chant, int(ev.eff.get("n", 1)), _shake, _hitstop, _fx_behind(),
			scr._cards.filter(func(c): return is_instance_valid(c)),  # (your cards: Air's wind blows through them)
			scr._views.values().filter(func(vw): return is_instance_valid(vw) and is_instance_valid(vw.creature)).map(func(vw): return vw.creature.global_position + vw.creature.size / 2.0),  # (where the enemies are: Thunderstorm's cloud)
			info)  # (how many hits the cast makes, the marbles you own, your chant's marbles: Cyclone, Implosion, Glass Cannon)
		if cid == "thunderstorm":
			_storm_cloud()
		var wet := String(CardFx.CARDS.get(cid, ["", "", ""])[1]) == "water"
		if wet:
			_wet_until = Time.get_ticks_msec() + int((cw + 1.2) * 1000.0)  # (its hit lands as water too: _hit_juice)
		_after_cast(cw, dests, Color(CardFx.light_of(cid)), on_foes, big, dims, wet)
		if cw > 0.0:
			await _wait(cw)
		return
	var wait := SpellFx.play(scr._fx, op, ev.eff, from, dests, col, player, _shake, _hitstop)
	_after_cast(wait, dests, col, on_foes, big, dims)
	if wait > 0.0:
		await _wait(wait)


## The lights stay down until the spell has landed and settled; where it lands gets _impact_light.
func _after_cast(wait: float, dests: Array, col: Color, on_foes: bool, big: bool, dims := false, wet := false) -> void:  # (wet: water lands as water, no light: the user 2026-12-04)
	if dims and scr.stage_light != null and is_instance_valid(scr.stage_light):
		scr.stage_light.hold(wait + 0.9)
	if dests.is_empty():
		return
	if wait <= 0.0:
		if not wet:
			_impact_light(dests, col, on_foes, big)
			ShowFx.impact(scr, dests, col, on_foes, dims)
		return
	scr.get_tree().create_timer(wait).timeout.connect(func() -> void:
		if is_instance_valid(scr) and not wet:
			_impact_light(dests, col, on_foes, big)
			ShowFx.impact(scr, dests, col, on_foes, dims))


var _fx_back: Control
var _revealing := false


func get_tree_timer(sec: float) -> Signal:
	return scr.get_tree().create_timer(sec).timeout


## Into the Breach's way (the user, 2026-11-29): each enemy whose intention is new comes up with it in turn, left to
## right; the others dim while it does. Nothing new: nothing happens.
func _reveal_intents() -> void:
	if _revealing or not scr.is_inside_tree():
		return
	_revealing = true
	var all: Array = scr._views.values().filter(func(v): return is_instance_valid(v) and v.is_inside_tree())
	var todo: Array = all.filter(func(v): return v.needs_reveal())
	todo.sort_custom(func(a, b): return a.global_position.x < b.global_position.x)
	for v in todo:
		if not is_instance_valid(v):
			continue
		for o in all:
			if is_instance_valid(o):
				o.create_tween().tween_property(o, "modulate", Color.WHITE if o == v else Color(0.5, 0.5, 0.56), 0.12)
		var fl: Tween = v.create_tween()  # (it lights up as it decides)
		fl.tween_property(v, "modulate", Color(1.35, 1.3, 1.2), 0.1).set_delay(0.12)
		fl.tween_property(v, "modulate", Color.WHITE, 0.25)
		await _wait(0.15)
		if is_instance_valid(v):
			v.reveal()
			Audio.play("enemy_intent_show")
		await _wait(0.55)
	for o in all:
		if is_instance_valid(o):
			o.create_tween().tween_property(o, "modulate", Color.WHITE, 0.2)
	_revealing = false
var _storm: Control


## Glass Cannon: the marbles of the chant, left to right, each spun fast and faded as it turns into energy (CardFx takes
## it from there). [[where, letter], ...]
func _glass_marbles() -> Array:
	var out := []
	if scr._chant_row == null or not scr._chant_row.is_visible_in_tree():
		return out
	for s in scr._chant_row.get_children():
		if not (s is Panel):
			continue
		for ic in s.get_children():
			if ic is ElementIcon and String(ic.el) != "stone":
				out.append([ic.get_global_rect().get_center() - scr._fx.global_position, String(ic.el)])
				ic.pivot_offset = ic.size / 2.0
				var tw: Tween = ic.create_tween()
				tw.tween_property(ic, "rotation", TAU * 5.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tw.parallel().tween_property(ic, "scale", Vector2(1.15, 1.15), 0.55)
				tw.tween_property(ic, "modulate:a", 0.0, 0.1)
	return out


## Thunderstorm's cloud: over the enemies, for the rest of the fight (the user, 2026-11-28).
func _storm_cloud() -> Control:
	if is_instance_valid(_storm):
		return _storm
	var pts: Array = scr._views.values().filter(func(vw): return is_instance_valid(vw) and is_instance_valid(vw.creature)).map(func(vw): return vw.creature.global_position + vw.creature.size / 2.0)
	var xs: Array = pts.map(func(q): return Vector2(q).x)
	var w := 700.0 if xs.is_empty() else clampf(float(xs.max()) - float(xs.min()) + 380.0, 500.0, 1400.0)
	_storm = CardFx.storm_cloud(scr._fx, CardFx.cloud_point(pts) - scr._fx.global_position, w)
	return _storm


## Thunderstorm strikes: a bolt drops straight down from the cloud onto the enemy.
func _thunder(e: EnemyState) -> void:
	var cl := _storm_cloud()
	var v: EnemyView = scr._views.get(e)
	if v == null or not is_instance_valid(v.creature):
		return
	var to := v.creature.global_position + v.creature.size / 2.0 - scr._fx.global_position
	CardFx.zap(scr._fx, Vector2(to.x + randf_range(-18, 18), cl.position.y + 25.0), to, cl, _shake)
	Audio.play("sfx_magic_hit")
	await _wait(0.3)


## Aole's Magic, Insight of the Pianist (the user, 2026-11-28: the old infuse animation): the card's own elements twist
## together on it and fuse into a new marble, which flies to the end of your chant.
func _infuse_show(ev: Dictionary) -> void:
	var card := _card_for(ev.spell.id)
	if card == null:
		return
	var born := await _fuse_on_card(card, "?")
	var to := born + Vector2(0, -120)
	if scr._chant_row != null and scr._chant_row.is_visible_in_tree():
		var slots := scr._chant_row.get_children().filter(func(n): return n is Panel and not n.is_queued_for_deletion())
		var end_slot: Control = null
		for s in slots:
			if (s as Control).get_child_count() == 0:
				end_slot = s
				break
		if end_slot == null and not slots.is_empty():
			end_slot = slots[slots.size() - 1]
		if end_slot != null:
			to = end_slot.get_global_rect().get_center()
	var px := 56.0
	var orb := ElementIcon.make("?", px)
	orb.size = Vector2(px, px)
	orb.pivot_offset = orb.size / 2.0
	orb.position = born - orb.size / 2.0
	orb.z_index = 60
	orb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scr.add_child(orb)
	var tw := orb.create_tween()
	tw.tween_property(orb, "position", to - orb.size / 2.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(orb, "rotation", TAU, 0.45)
	tw.tween_property(orb, "modulate:a", 0.0, 0.15)
	tw.tween_callback(orb.queue_free)
	await _wait(0.5)


## Which way (+1 right, -1 left) a projectile from `from` is travelling as it reaches `to`, on CardFx's curve (it swings out
## over the top on the far side, then comes in).
## The way a spell is travelling as it lands (it flies on an arc: the end of the arc, see _arrival_side).
func _arrival_dir(from: Vector2, to: Vector2) -> Vector2:
	var d := to - from
	var side := d.orthogonal().normalized()
	if side.y > 0.0:
		side = -side
	var ctrl := (from + to) / 2.0 + side * d.length() * 0.77
	return (to - ctrl).normalized()


func _arrival_side(from: Vector2, to: Vector2) -> float:
	var d := to - from
	var side := d.orthogonal().normalized()
	if side.y > 0.0:
		side = -side
	var ctrl := (from + to) / 2.0 + side * d.length() * 0.77
	return 1.0 if to.x - ctrl.x >= 0.0 else -1.0


## A layer for effects drawn BEHIND the enemies (a glow, rolling smoke: depth), made once, just under the enemy row.
func _fx_behind() -> Control:
	if _fx_back == null or not is_instance_valid(_fx_back):
		if scr._enemy_row == null or scr._enemy_row.get_parent() != scr:
			return null
		_fx_back = Control.new()
		_fx_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_fx_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		scr.add_child(_fx_back)
		scr.move_child(_fx_back, scr._enemy_row.get_index())
	return _fx_back


## Gain Essence: one {body, el, px} per Essence gained, at the very slot it will appear in (the end of the
## "Coming next turn" row, or the end of your bag for "now").
func _draw_slots(ev: Dictionary) -> Array:
	var els: Array = ev.get("drawn", [])
	if els.is_empty():  # (no roll was passed along: show the element it names, or a random one)
		var el: String = ev.eff.get("el", "random")
		for i in int(ev.eff.get("n", 1)):
			els.append(["F", "W", "A"].pick_random() if el == "random" else el)
	var now: bool = ev.eff.get("when", "next") == "now"
	var out := []
	for i in els.size():
		var at: Vector2
		var px: float
		if now:
			px = FightScreen.BAG_PX
			var k := scr.fight.player.stock.size() + i
			at = scr._stock_row.global_position + scr._h_machine._bag_slot(k, k + 1) + Vector2(px, px) / 2.0
		else:
			px = 44.0
			var k := scr.fight.player.next_draw.size() + i
			if scr._h_hud._puppet_strips() and scr._machine != null:
				px = FightScreen.BAG_PX
				at = scr._stock_row.global_position + scr._machine.funnel_top_mouth()
			else:
				at = scr._next_row.global_position + Vector2(k * (px + 4.0), 0) + Vector2(px, px) / 2.0
		out.append({"body": at, "row": at, "el": els[i], "px": px})
	return out


func _area(c: Control) -> Dictionary:
	var r := c.get_global_rect()
	return {"body": r.get_center(), "row": r.get_center(), "rect": r}


## Once an effect has landed: flash whatever it touched and say what changed.
func _effect_landed(ev: Dictionary) -> void:
	var eff: Dictionary = ev.get("eff", {})
	if eff.is_empty():
		return
	if eff.op == "ethereal":  # it flickers out of step with the world, half there
		for e in ev.targets:
			var ev_view: EnemyView = scr._views.get(e)
			if ev_view:
				var tw := ev_view.creature.create_tween()
				for a in [0.25, 0.8, 0.15, 0.7, 0.35, 1.0]:
					tw.tween_property(ev_view.creature, "modulate:a", a, 0.07)
	var text := _effect_words(eff)
	if text == "":
		return
	var targets: Array = ev.targets
	if not targets.is_empty():
		for e in targets:
			var v: EnemyView = scr._views.get(e)
			if v:
				v.hit_flash()
				if text.begins_with("-") and text.substr(1).is_valid_int():
					_hit_juice(v, int(text.substr(1)))  # (2026-11-27: every hit lands with light, a number and weight)
				else:
					_float_text(text, v.global_position + Vector2(110, 180), Color(1, 0.85, 0.5))
	else:
		if not _you_juice(String(eff.op), int(eff.get("n", 0))):
			_float_text(text, _player_point() + Vector2(-40, -40), Color(0.6, 0.9, 1))


## Where what lands on you lands: the middle of the HP bar.
func _player_point() -> Vector2:
	return scr._player_panel.get_global_rect().get_center()


## Where the enemies' attacks land: the middle of your Chant bar (they used to go for the HP bar; the HP still drops, and its bar still cracks on a block).
func _attack_point() -> Vector2:
	if is_instance_valid(scr._chant_panel) and scr._chant_panel.is_inside_tree():
		return scr._chant_panel.get_global_rect().get_center()
	return _player_point()


func _effect_words(e: Dictionary) -> String:
	var n: int = int(e.get("n", 0))
	match e.op:
		"strike", "pluck", "purge", "siphon":
			return "-%d" % n
		"steal":
			return ""
		"burn":
			return "Burn %d" % n
		"weak":
			return "Weakened"
		"freeze":
			return "Frozen"
		"stun":
			return "Stunned"
		"expose":
			return ""  # the paint splashes say it
		"shield":
			return "+%d" % n  # (just the number, in blue: the user, 2026-11-28)
		"heal":
			return "+%d HP" % n
		"aegis":
			return "+Evasion"
		"thorns":
			return "+%d Thorns" % n
		"draw":
			return "+%d next turn" % n if e.when == "next" else "+%d now" % n
		"stoke":
			return "Burn ×2"
		"execute":
			return "Executed!"
		"cleanse":
			return "Cleansed"
	return ""


# ------------------------------------------------------------------ enemies, visibly


## A violent, building earthquake: the whole screen shakes harder and harder for `dur` seconds.
func _quake(dur: float, amount: float) -> void:
	var tw := scr.create_tween()
	var steps := int(dur / 0.03)
	for i in steps:
		var a := amount * (0.25 + 0.75 * float(i) / steps)
		tw.tween_property(scr, "position", Vector2(randf_range(-a, a), randf_range(-a, a)), 0.03)
	tw.tween_property(scr, "position", Vector2.ZERO, 0.05)


var _shake_tw: Tween


## A quick jolt of the whole screen. Shakes can overlap: each new one takes over and always settles back home.
func _shake(amount: float) -> void:
	if _shake_tw and _shake_tw.is_valid():
		_shake_tw.kill()
	_shake_tw = scr.create_tween()
	for i in 5:
		var a := amount * (1.0 - i * 0.15)
		_shake_tw.tween_property(scr, "position", Vector2(randf_range(-a, a), randf_range(-a, a)), 0.035)
	_shake_tw.tween_property(scr, "position", Vector2.ZERO, 0.05)


var _stop_until := 0  # (ticks msec) when the current hit-stop ends


var _stop_id := 0  # the latest hit-stop: only its own timer may end it


## Hit-stop: the game all but freezes for `sec` on a heavy impact. Overlapping stops don't add up: the later end wins.
var _no_stop_until := 0  # (ticks msec: no hit-stop until then; a killing blow keeps its motion, the user 2026-12-03)


func _hitstop(sec: float) -> void:
	if not scr.is_inside_tree() or Time.get_ticks_msec() < _no_stop_until:
		return
	var until := Time.get_ticks_msec() + int(sec * 1000.0)
	if until <= _stop_until:
		return
	_stop_until = until
	_stop_id += 1
	Engine.time_scale = 0.02  # (not 0: nothing ever divides by a zero frame time)
	scr.get_tree().create_timer(sec, true, false, true).timeout.connect(_end_hitstop.bind(_stop_id))


func _end_hitstop(id: int) -> void:
	if id == _stop_id:
		Engine.time_scale = 1.0


## One chant element lifts off as a comet and flies into every HP element it hits (or fizzles upward).
func _release_step(ev: Dictionary) -> void:
	scr._step_pos = ev.pos
	scr._released = true
	var slots := scr._chant_row.get_children().filter(func(c): return c is Panel)
	if ev.pos >= slots.size():
		return
	var slot: Panel = slots[ev.pos]
	var from := slot.global_position + slot.size / 2.0
	var el: String = ev.chant[ev.pos]
	var col: Color = Elements.COLORS[el]
	if ev.get("leftover", false):
		# nothing left to hit: it just fades quietly out of the chant
		for c in slot.get_children():
			c.create_tween().tween_property(c, "modulate:a", 0.0, 0.25)
		await _wait(0.05)
		return
	# the orb in the chant lights up, then empties as it leaves
	for c in slot.get_children():
		var tw := c.create_tween()
		tw.tween_property(c, "modulate", Color(2.2, 2.2, 2.0), 0.08)
		tw.tween_property(c, "modulate", Color(1, 1, 1, 0.25), 0.2)
	Audio.play(FightScreen.LAUNCH_SFX.get(el, "elem_pickup"))
	if ev.hits.is_empty():
		Comet.launch(scr._fx, from, from + Vector2(0, -170), col, true)
		await _wait(0.16)
		return
	var impact: String = FightScreen.IMPACT_SFX.get(el, "sfx_damage_hit")
	for h in ev.hits:
		var v: EnemyView = scr._views.get(h[0])
		if v == null:
			continue
		if h.size() > 2 and h[2]:
			_deflect_comet(from, v.hp_point(h[1]), col, h[0])
			continue
		var comet := Comet.launch(scr._fx, from, v.hp_point(h[1]), col)
		var j: int = h[1]
		comet.arrived.connect(func():
			if is_instance_valid(v): v.pop(j)
			Audio.play(impact))
	await _wait(0.46)


## The Samurai's Deflect: the chant Essence flies at its target as usual, but an air slash (a pale crescent) flies out
## of his sword and meets it on the way: a clang, sparks, a tiny freeze and shake, and the ball bounces off it, mirrored
## about the slash as a real deflection would be.
func _deflect_comet(from: Vector2, target: Vector2, col: Color, who: EnemyState = null) -> void:
	var meet := from.lerp(target, 0.62)
	var comet := Comet.launch(scr._fx, from, meet, col)
	var sword := meet + Vector2(0, -260)
	var guard: EnemyState = who
	if who != null and who.has_passive("retainer"):
		guard = null  # (the Retainer is guarded by his lord's sword)
	for e in scr._views:
		if (e == guard or (guard == null and e.has_passive("avenger"))) and is_instance_valid(scr._views[e]):
			var r: Rect2 = scr._views[e].puppet_global_rect()
			sword = r.position + Vector2(r.size.x * 0.3, r.size.y * 0.4)
	CrescentSlash.launch(scr._fx, sword, meet, comet.dur)
	# where it bounces: its way in at the moment of impact (the end of the comet's curve), reflected about the slash's
	# face (the slash flies along its own normal)
	var ctrl := (from + meet) / 2.0 + Vector2(0, -comet.rise)
	var v_in := (meet - ctrl).normalized()
	var n := (meet - sword).normalized()
	var v_out := v_in - 2.0 * v_in.dot(n) * n
	var away := meet + v_out * 460.0
	comet.arrived.connect(func():
		Audio.play("sword_clang", -3.0, randf_range(0.92, 1.08))
		var fx := Vfx.make(scr._fx, 70)
		fx.burst(meet, 14, Color(1.0, 0.95, 0.75), Vector2(160, 420), Vector2(0.15, 0.35), Vector2(2, 5), Vfx.SPARK)
		fx.flash(Color(1, 1, 1, 0.12), 0.08)
		_hitstop(0.05)  # (light: a blink of a freeze and a small shake)
		_shake(3.0)
		var bounce := Comet.launch(scr._fx, meet, away, col)
		bounce.rise = 30.0
		bounce.dur = 0.5
		bounce.ease_out = true)


func _wait(t: float) -> void:
	if is_instance_valid(scr) and not scr.is_inside_tree():  # (a screen that is out of the tree but alive: no wait, as before)
		return
	await FightWait.seconds(scr, t)  # (a screen that is gone: parked for good, see FightWait)


func _float_text(text: String, pos: Vector2, col: Color) -> void:
	# New theme: a plain "+3" heal rides on a painted green splat, in white digits (damage gets no splat: no blood)
	if text.length() > 1 and text[0] == "+" and text.substr(1).is_valid_int():
		var splat := UiSkin.tex("float_heal")
		var digits := UiSkin.number(text, 34, true) if splat != null else null
		if digits != null:
			var st := Control.new()
			st.size = splat.get_size() * 1.15
			st.position = pos - Vector2(st.size.x / 2.0 - 40.0, 10.0)
			st.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var bg := TextureRect.new()
			bg.texture = splat
			bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			bg.stretch_mode = TextureRect.STRETCH_SCALE
			bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			st.add_child(bg)
			var cc := CenterContainer.new()
			cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cc.add_child(digits)
			st.add_child(cc)
			scr._fx.add_child(st)
			var stw := st.create_tween()
			stw.set_parallel()
			stw.tween_property(st, "position:y", st.position.y - 60, 0.8)
			stw.tween_property(st, "modulate:a", 0.0, 0.8).set_delay(0.3)
			stw.chain().tween_callback(st.queue_free)
			return
	var l := UiTheme.label(text, 34, col)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.position = pos
	scr._fx.add_child(l)
	var tw := l.create_tween()
	tw.set_parallel()
	tw.tween_property(l, "position:y", pos.y - 60, 0.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)


func _banner(text: String, col: Color, life := 1.2) -> void:
	var l := UiTheme.label(text, 52, col)
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0, 250)
	l.size = Vector2(1920, 70)
	scr._fx.add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(life)
	tw.tween_property(l, "modulate:a", 0.0, 0.3)
	tw.tween_callback(l.queue_free)


## The colour of a carnival artifact's light (2026-11-27): heals green, Burn orange, Power red-gold, Shield blue,
## marbles their colour, the rest gold.
const ART_COL := {"thorn_heart": Color(0.5, 1.0, 0.55), "coal_heart": Color(1.0, 0.55, 0.2), "dark_heart": Color(0.75, 0.4, 1.0),
	"candy_apple": Color(0.5, 1.0, 0.55), "glow_stick": Color(0.55, 1.0, 0.4), "red_token": Color(1.0, 0.4, 0.25),
	"blue_token": Color(0.35, 0.65, 1.0), "green_token": Color(0.5, 1.0, 0.6), "rainbow_token": Color(1.0, 0.85, 1.0),
	"bulwark": Color(0.5, 0.8, 1.0), "cactus_plushie": Color(0.55, 0.9, 0.4), "kunai": Color(1.0, 0.95, 0.85),
	"hammer": Color(1.0, 0.7, 0.3), "mysterious_hand": Color(1.0, 0.45, 0.35), "blood_pact": Color(1.0, 0.25, 0.25),
	"monochrome_prism": Color(0.9, 0.95, 1.0)}


## A carnival artifact did something (MarbleBridge "art" event): its slot pops and glows, a burst of light and a ring
## leave it, then the light flies to where it acts (an enemy, or your HP bar) and lands with a flash, a ring and sparks;
## its number pops there. A big one (the Glow Stick, the Monochrome Prism, a heavy Hammer) adds a hit-stop, a shake and
## a faint flash of the whole screen. Layers: see the game-feel-vfx skill.
func _artifact_fx(ev: Dictionary) -> void:
	var id := String(ev.id)
	var col: Color = ART_COL.get(id, Color(1.0, 0.85, 0.4))
	var big := bool(ev.get("big", false))
	var fx := Vfx.make(scr._fx, 80)
	var off: Vector2 = scr._fx.global_position
	var c0v: Variant = scr._arts.chip_center(id) if scr._arts != null else null
	var bar := scr._hp_bar.get_global_rect().get_center() if scr._hp_bar != null else Vector2(400, 980)
	var from: Vector2 = (c0v as Vector2) - off if c0v != null else bar - off + Vector2(0, -60)
	scr._arts.flash(id)
	# the slot: a white-hot core, a swelling glow, a ring racing out, sparks
	fx.glow(from, 60.0, Color(1, 1, 1, 0.9), 0.14)
	fx.glow(from, 130.0 if big else 95.0, col, 0.4)
	fx.ring(from, 8.0, 85.0 if big else 62.0, col, 0.35, 6.0)
	fx.burst(from, 18 if big else 12, col.lerp(Color.WHITE, 0.4), Vector2(120, 340), Vector2(0.25, 0.5), Vector2(3, 7))
	Audio.play("spell_glow", -4.0 if big else -8.0, randf_range(0.95, 1.12))
	var to: Vector2
	var mv: EnemyView = scr._views.get(ev.enemy) if ev.get("enemy") != null else null
	if mv != null and is_instance_valid(mv):
		to = mv.anchor_point() + Vector2(0, -60)
	else:
		to = bar - off + Vector2(0, -6)
	if from.distance_to(to) > 40.0:
		var landed := [false]
		fx.move(from, to, 0.3, 70.0, col, 13.0 if big else 9.0, 0.05,
			func(vx: Vfx, it, _dt):
				vx.part(it.pos, Vector2(randf_range(-25, 25), randf_range(-40, 10)), col.lerp(Color.WHITE, 0.3), randf_range(0.2, 0.35), randf_range(4, 8)),
			func(vx: Vfx, at: Vector2):
				landed[0] = true
				vx.glow(at, 230.0 if big else 150.0, col, 0.45)
				vx.glow(at, 110.0 if big else 70.0, Color(1, 1, 1, 1.0), 0.16)
				vx.ring(at, 10.0, 160.0 if big else 100.0, col.lerp(Color.WHITE, 0.3), 0.38, 10.0)
				vx.ring(at, 6.0, 90.0 if big else 60.0, Color(1, 1, 1, 0.9), 0.22, 5.0, 0.05)
				vx.burst(at, 30 if big else 16, col.lerp(Color.WHITE, 0.35), Vector2(180, 520), Vector2(0.35, 0.65), Vector2(5, 10))
				vx.burst(at, 8 if big else 4, col, Vector2(60, 160), Vector2(0.6, 1.0), Vector2(9, 14), Vfx.GLOW))
		await _wait(0.36)
	else:
		await _wait(0.12)
	if String(ev.get("text", "")) != "":
		scr._float_text(String(ev.text), to + off + Vector2(0, -30), col.lerp(Color.WHITE, 0.25))
	if big:
		_hitstop(0.07)
		_shake(7.0)
		fx.flash(Color(col, 0.18), 0.25)
		Audio.play("elem_pickup", -2.0, 0.9)
	await _wait(0.12)


# ------------------------------------------------------------------ 2026-11-27: the light-and-impact pass (see the game-feel-vfx skill)

## A number that pops: it scales up fast past its size, settles, rises and fades. `big` 0..1 makes it larger and hotter.
func _pop_number(text: String, at: Vector2, col: Color, big := 0.0, outline := Color(0.12, 0.03, 0.02), outline_px := 12) -> void:
	var l := UiTheme.heading(text, int(lerpf(44.0, 78.0, clampf(big, 0.0, 1.0))), col)
	l.add_theme_constant_override("outline_size", outline_px)
	l.add_theme_color_override("font_outline_color", outline)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(240, 90)
	l.position = at - scr._fx.global_position - l.size / 2.0 + Vector2(randf_range(-18, 18), 0)
	l.pivot_offset = l.size / 2.0
	l.z_index = 90
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scr._fx.add_child(l)
	l.scale = Vector2.ONE * 0.3
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE * 1.3, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y - 70.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.45).set_delay(0.3)
	tw.tween_callback(l.queue_free)


## A hit lands on an enemy: a white-hot core, a swelling red-gold glow, a ring, sparks flying off and a few slower
## embers; the creature jolts (harder for bigger hits); the damage pops over it; and from 8 damage on a short hit-stop
## and a shake, bigger with the blow.
var _wet_until := 0  # (ticks msec: a water spell is landing; its hits show water, not light)


func _hit_juice(v: EnemyView, n: int) -> void:
	if not is_instance_valid(v) or not is_instance_valid(v.creature):
		return
	var k := clampf(float(n) / 20.0, 0.0, 1.0)
	var at := v.creature.global_position + v.creature.size * Vector2(0.5, 0.45) - scr._fx.global_position
	var fx := Vfx.make(scr._fx, 82)
	if Time.get_ticks_msec() < _wet_until:  # (a water hit: no flash, no glow, a splash; the swing, the number and the shake as always)
		fx.splash(at, Vector2(signf(v.creature.hit_side) if v.creature.hit_side != 0.0 else 1.0, -0.2), Color(0.35, 0.7, 1.0), 0.8 + k)
		if n > 0:
			v.creature.hit(lerpf(0.7, 2.0, k))
		_shake(lerpf(4.0, 11.0, k))
		ShowFx.big_number(scr, v, n)
		if v.enemy != null and _breakable(v.enemy) and not v.creature.has_meta("shattered"):
			_shot_break(v, at + scr._fx.global_position)
		return
	fx.glow(at, lerpf(60.0, 130.0, k), Color(1, 1, 1, 1.0), 0.1)
	fx.glow(at, lerpf(120.0, 260.0, k), Color(1.0, 0.55, 0.3), 0.32)
	fx.ring(at, 10.0, lerpf(70.0, 170.0, k), Color(1.0, 0.85, 0.6), 0.28, lerpf(5.0, 10.0, k))
	fx.burst(at, int(lerpf(10.0, 30.0, k)), Color(1.0, 0.75, 0.45), Vector2(160, lerpf(380.0, 680.0, k)), Vector2(0.2, 0.45), Vector2(3, 7))
	fx.burst(at, int(lerpf(2.0, 8.0, k)), Color(1.0, 0.5, 0.2), Vector2(40, 140), Vector2(0.5, 0.9), Vector2(6, 10), Vfx.GLOW)
	if n > 0:
		v.creature.hit(lerpf(0.7, 2.0, k))  # (its number pops from its HP bar: EnemyHpBar.pop)
	if n >= 8:
		_hitstop(lerpf(0.04, 0.1, k))
		_shake(lerpf(4.0, 11.0, k))
	ShowFx.big_number(scr, v, n)
	if v.enemy != null and _breakable(v.enemy) and not v.creature.has_meta("shattered"):
		_shot_break(v, at + scr._fx.global_position)


## The killing blow breaks the puppet on the frame it lands (the user 2026-12-01: "a swinging pendulum shot by a bullet"): the pieces blast
## out the way the blow was travelling, the piece on its string swings out hard, a freeze, a shake, a flash at the impact.
func _shot_break(v: EnemyView, impact: Vector2) -> void:
	var cr := v.creature
	if cr.has_rig() or cr.is_dragon() or not cr.rope_ok():
		return  # (a Handyman hand, the Wyvern: their own endings)
	var dir := cr.hit_dir
	if dir.length() < 0.01:
		var side := cr.hit_side if cr.hit_side != 0.0 else (1.0 if cr.global_position.x + cr.size.x / 2.0 > 960.0 else -1.0)
		dir = Vector2(side, -0.15)
	var ties: Array = []
	for fr in EnemyRopes.points(RopeSets.rope_key(v.enemy.id, v.enemy.yin, v.enemy.phase)):
		ties.append(cr.rope_point(fr))
	if not PuppetShatter.spawn_shot(scr, cr, dir, impact, ties):
		return
	cr.set_meta("shattered", true)
	cr.visible = false
	var at := impact - scr._fx.global_position
	var fx := Vfx.make(scr._fx, 84)
	fx.glow(at, 160.0, Color(1, 1, 1, 1.0), 0.12)
	fx.burst(at, 26, Color(1.0, 0.8, 0.5), Vector2(400, 1000), Vector2(0.2, 0.45), Vector2(3, 7), Vfx.SPARK, 0.0, 1.1, dir.angle())
	fx.burst(at, 26, Color(0.55, 0.38, 0.22), Vector2(450, 1250), Vector2(0.5, 0.95), Vector2(5, 11), Vfx.SHARD, 0.0, 1.2, dir.angle())  # (splinters: more, faster)
	fx.burst(at, 14, Color(0.4, 0.27, 0.15), Vector2(250, 700), Vector2(0.6, 1.1), Vector2(8, 14), Vfx.SHARD, 0.03, 1.6, (dir + Vector2.UP).angle())
	# (the user 2026-12-03: no freeze on a kill, it stopped the blow's momentum: a hard shake instead, and any freeze running ends now)
	_no_stop_until = Time.get_ticks_msec() + 400
	_stop_until = 0
	_stop_id += 1
	Engine.time_scale = 1.0
	_shake(18.0)


## Something good lands on you (heal, Shield, Power...): light at your HP, particles of its kind, a big number.
## Returns false when it has no show of its own here (the caller writes its words instead).
func _you_juice(op: String, n: int) -> bool:
	var cols := {"heal": Color(0.45, 1.0, 0.5), "shield": Color(0.45, 0.75, 1.0), "thorns": Color(0.6, 0.95, 0.4), "aegis": Color(1.0, 0.95, 0.6)}
	if not cols.has(op) or n <= 0:
		return false
	var col: Color = cols[op]
	var at := (scr._hp_bar.get_global_rect().get_center() if scr._hp_bar != null else _player_point()) - scr._fx.global_position
	if op == "heal":  # (a mist of green neon plus signs evaporating up, the user 2026-11-28)
		CardFx.heal_mist(scr._fx, at, n)
		_pop_number("+%d" % n, at + scr._fx.global_position + Vector2(0, -70), Color(0.45, 1.0, 0.55), 0.35, Color.BLACK, 16)
		return true
	if op == "shield":  # (little blue shields evaporating up, the user 2026-11-28)
		CardFx.shield_mist(scr._fx, at, n)
		_pop_number("+%d" % n, at + scr._fx.global_position + Vector2(0, -70), Color(0.35, 0.65, 1.0), 0.35, Color.BLACK, 16)
		return true
	if op == "aegis":  # (Dodge: its own show is the card's gust and dust wings, CardFx; here only "+1 Dodge", the user 2026-11-28)
		_pop_number("+%d Dodge" % n, at + scr._fx.global_position + Vector2(0, -70), Color(0.95, 0.95, 0.9), 0.35, Color.BLACK, 14)
		return true
	var fx := Vfx.make(scr._fx, 82)
	fx.glow(at, 170.0, col, 0.45)
	fx.glow(at, 70.0, Color(1, 1, 1, 0.9), 0.12)
	fx.ring(at, 12.0, 120.0, col.lerp(Color.WHITE, 0.3), 0.35, 7.0)
	var shape := {"heal": Vfx.CROSS, "shield": Vfx.SHIELD, "thorns": Vfx.THORN, "aegis": Vfx.STAR}[op] as int
	fx.burst(at, 14, col, Vector2(60, 220), Vector2(0.5, 0.9), Vector2(8, 13), shape, 0.0, PI, -PI / 2.0)
	var words := {"heal": "+%d", "shield": "+%d", "thorns": "Thorns +%d", "aegis": "+%d Dodge"}[op] as String  # (Shield: just "+2" in blue with a bold black outline, the user 2026-11-28)
	if op == "shield":
		_pop_number(words % n, at + scr._fx.global_position + Vector2(0, -70), Color(0.35, 0.65, 1.0), 0.35, Color.BLACK, 16)
	else:
		_pop_number(words % n, at + scr._fx.global_position + Vector2(0, -70), col.lerp(Color.WHITE, 0.2), 0.35)
	return true


## The word of an effect rises from where it landed (the user 2026-11-30): its keyword's colour, a bold black
## outline, as the Shield number; on each enemy it reached, or over your HP for what lands on you. Damage has its own
## numbers, so it says nothing here.
func _effect_word(ev: Dictionary) -> void:
	var eff: Dictionary = ev.get("eff", {})
	var w := String(eff.get("what", ""))
	if w == "":
		w = String({"burn": "Burn", "freeze": "Stunned", "stun": "Stunned", "weak": "Weakened", "expose": "Expose", "vulnerable": "Vulnerable",
			"shield": "Shield", "heal": "Heal", "thorns": "Thorns", "aegis": "Dodge", "cleanse": "Cleanse", "curse": "Cursed", "ethereal": "Ethereal"}.get(String(ev.get("op", "")), ""))
	if w == "":
		return
	var targets: Array = ev.get("targets", [])
	if targets.is_empty():
		var at := (scr._hp_bar.get_global_rect().get_center() if scr._hp_bar != null else _player_point()) + Vector2(0, -135)
		pop_word(w, at, 0.08)
		return
	for e in targets:
		var v: EnemyView = scr._views.get(e)
		if v != null and is_instance_valid(v) and is_instance_valid(v.creature):
			pop_word(w, v.creature.global_position + Vector2(v.creature.size.x * 0.5, v.creature.size.y * 0.12), 0.08)


## A word rises briefly and fades (an effect's name, "Repeated"...): `at` on the screen, in its keyword's colour unless
## `col` is given, with a bold black outline.
func pop_word(word: String, at: Vector2, delay := 0.0, col := Color(0, 0, 0, 0), px := 40) -> void:
	if col.a <= 0.0:
		col = Keywords.word_color(word)
	var l := UiTheme.heading(word, px, col)
	l.add_theme_constant_override("outline_size", int(px * 0.35))
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(320, 64)
	l.position = at - scr._fx.global_position - l.size / 2.0
	l.pivot_offset = l.size / 2.0
	l.z_index = 91
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.modulate.a = 0.0
	scr._fx.add_child(l)
	l.scale = Vector2.ONE * 0.5
	var tw := l.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(l, "modulate:a", 1.0, 0.06)
	tw.parallel().tween_property(l, "scale", Vector2.ONE * 1.15, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector2.ONE, 0.12)
	tw.parallel().tween_property(l, "position:y", l.position.y - 60.0, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.45)
	tw.tween_callback(l.queue_free)


## A card that the chant woke more than once (Repeatable): "Repeated" rises off it in gold.
func repeated_pop(card: Control) -> void:
	if not is_instance_valid(card) or not card.is_inside_tree():
		return
	var r := card.get_global_rect()
	pop_word("Repeated", r.get_center() + Vector2(0, -r.size.y * 0.45), 0.05, Color(1.0, 0.82, 0.3), 27)  # (small enough for the next card's)
	Audio.play("spell_glow", -12.0, 1.3)


## A card is cast: it pops up past its size and settles (its holder is scaled, about its middle: the card keeps its own
## scale and pivot), a ring of light and a glow open behind it, sparks rise off it. (2026-11-30: back to this one, the
## user preferred it to the wind-up; a big card still dims the stage.)
func _cast_pop(card: SpellCard, big := false) -> void:
	if not is_instance_valid(card):
		return
	var holder := card.get_parent() as Control
	if holder != null and not (holder is Container):
		holder.pivot_offset = holder.size / 2.0
		var tw := holder.create_tween()
		tw.tween_property(holder, "scale", Vector2.ONE * 1.14, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(holder, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var r := card.get_global_rect()
	var at := r.get_center() - scr._fx.global_position
	var fx := Vfx.make(scr._fx, 70)
	fx.glow(at, 190.0, Color(1.0, 0.85, 0.45), 0.35)
	fx.ring(at, 20.0, 150.0, Color(1.0, 0.9, 0.6), 0.32, 6.0)
	fx.burst(at, 16, Color(1.0, 0.9, 0.6), Vector2(120, 300), Vector2(0.35, 0.7), Vector2(3, 6), Vfx.SPARK, 0.0, PI * 0.8, -PI / 2.0)
	if big:  # (only a big card dims the house lights: the user 2026-11-30)
		_spot([Vector3(r.get_center().x, r.get_center().y - 20.0, maxf(r.size.x, r.size.y) * 0.95)], 1.4)


## A card's colour: its pattern's element(s), a little lighter.
func _card_col(card: SpellCard) -> Color:
	var sp: Dictionary = card.spell if card != null and card.spell is Dictionary else {}
	var pat := String(sp.get("full_pattern", sp.get("pattern", "")))
	return GameData.spell_color(pat).lightened(0.2) if pat != "" else Color(1.0, 0.85, 0.45)


## The house lights go down (StageLight) with a spotlight on each point: Vector3(global x, global y, radius).
func _spot(points: Array, hold := 1.2, tint := StageLight.WARM) -> void:
	var sl: StageLight = scr.stage_light
	if sl == null or not is_instance_valid(sl):
		return
	var o := sl.global_position
	var arr := []
	for p: Vector3 in points:
		arr.append(Vector3(p.x - o.x, p.y - o.y, p.z))
	sl.focus(arr, hold, tint)


## What every spell adds where it lands (2026-11-30, the seven layers): a white-hot core and a big soft light of its
## colour (the light it throws on the stage), a shockwave running along the floor, and embers that hang in the air and
## drift up for a second afterwards. On you (Shield, heals...) it is gentler: a rising ring of light.
func _impact_light(dests: Array, col: Color, on_foes: bool, big := false) -> void:
	var fx := Vfx.make(scr._fx, 66)
	var hot := col.lerp(Color.WHITE, 0.5)
	var k := 1.35 if big else 1.0
	var i := 0
	for d: Dictionary in dests:
		var body: Vector2 = d.get("body", Vector2.ZERO)
		var at := body - scr._fx.global_position
		var dl := i * 0.05
		i += 1
		if on_foes:
			var feet: Vector2 = Vector2(d.get("feet", body + Vector2(0, 110))) - scr._fx.global_position
			fx.glow(at, 70.0 * k, Color.WHITE, 0.12, dl)
			fx.glow(at, 300.0 * k, Color(hot, 0.55), 0.6, dl)
			fx.ring(feet, 16.0, 230.0 * k, Color(hot, 0.85), 0.45, 6.0, dl, 0.28)
			fx.ring(feet, 10.0, 150.0 * k, Color(col, 0.6), 0.6, 10.0, dl + 0.05, 0.28)
			fx.glow(feet, 220.0 * k, Color(col, 0.35), 0.7, dl)
			for e in 9:
				var p := fx.part(at + Vector2(randf_range(-60, 60), randf_range(-40, 50)), Vector2(randf_range(-30, 30), randf_range(-70, -25)),
					Color(hot, 0.9), randf_range(0.9, 1.6), randf_range(2.5, 4.5), Vfx.GLOW, dl + randf() * 0.15)
				p.size1 = 0.5
		else:
			fx.glow(at, 260.0, Color(hot, 0.45), 0.6, dl)
			fx.ring(at + Vector2(0, 50), 30.0, 200.0, Color(hot, 0.8), 0.5, 5.0, dl, 0.35)
			fx.burst(at + Vector2(0, 40), 12, Color(hot, 0.9), Vector2(40, 120), Vector2(0.8, 1.3), Vector2(3, 5), Vfx.GLOW, dl, PI * 0.6, -PI / 2.0)


## The Chant: each marble of the chant row lights up in turn (a glow and a little burst, 50 ms apart), left to right.
func _chant_glow(chant: String) -> void:
	var slots := scr._chant_row.get_children().filter(func(c): return c is Control and not c.is_queued_for_deletion())
	var fx := Vfx.make(scr._fx, 70)
	for i in mini(chant.length(), slots.size()):
		var at: Vector2 = (slots[i] as Control).get_global_rect().get_center() - scr._fx.global_position
		var col: Color = Elements.COLORS.get(chant[i], Color(1.0, 0.9, 0.6)) if Elements.COLORS.has(chant[i]) else Color(1.0, 0.9, 0.6)
		fx.glow(at, 90.0, col.lerp(Color.WHITE, 0.3), 0.35, i * 0.05)
		fx.ring(at, 6.0, 46.0, col.lerp(Color.WHITE, 0.4), 0.3, 4.0, i * 0.05)
		fx.burst(at, 6, col.lerp(Color.WHITE, 0.4), Vector2(60, 180), Vector2(0.25, 0.45), Vector2(2, 5), Vfx.SPARK, i * 0.05)

# ---- forwarders to FightCardAnim / FightBossAnim (for external callers and tools/)
func _hammer_fx(ev: Dictionary) -> void:
	await _cards._hammer_fx(ev)


func _split_card(card: SpellCard, hits: int, thump: bool) -> void:
	_cards._split_card(card, hits, thump)


func _shatter_card(card: SpellCard) -> void:
	await _cards._shatter_card(card)


func _crack_and_shatter(ic: ElementIcon, strength: float, dur: float) -> void:
	await _cards._crack_and_shatter(ic, strength, dur)


func _hold_spider_up(v: EnemyView) -> void:
	_boss._hold_spider_up(v)


func _retainer_yields(r: EnemyState) -> void:
	await _boss._retainer_yields(r)


func _bell_strike(v: EnemyView, alarm: bool) -> void:
	await _boss._bell_strike(v, alarm)


func _enemy_attack(ev: Dictionary) -> void:
	await _boss._enemy_attack(ev)


func _shatter_arm(c: Creature) -> void:
	_boss._shatter_arm(c)


func _arm_swing(c: Creature, power: float) -> void:
	_boss._arm_swing(c, power)


func _enemy_move_fx(ev: Dictionary) -> void:
	await _boss._enemy_move_fx(ev)
