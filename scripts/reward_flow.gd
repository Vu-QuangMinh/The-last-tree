class_name RewardFlow
extends RefCounted
## Post-fight reward pipeline, marble/card pickers, backpack make-room, and run-end screen (extracted from main.gd).

var m: Main


func _init(p_main: Main) -> void:
	m = p_main


func after_fight(f: Fight) -> void:
	m._room_bg = "screen_reward"
	var kind := m.run.current_kind()
	if not (kind in ["fight", "elite", "boss"]):
		kind = "fight"
	for id in ([] if m._test_mode else SaveManager.add_to_codex(f.defeated)):
		Events.toast.emit("New Codex entry: %s" % EnemyDefs.get_def(id).name, Color(1, 0.9, 0.5))
	if f.won:
		for aid in f.talk_rewards:
			m.run.gain_artifact(aid)
			if not m._test_mode and SaveManager.unlock_artifact(aid):
				Events.toast.emit("%s unlocked" % Artifacts.get_def(aid).name, Color(1, 0.85, 0.4))
	for spell_name in ([] if m._test_mode else SaveManager.boss_unlocks(f.defeated)):
		Events.toast.emit("New spell unlocked: %s" % spell_name, Color(1, 0.85, 0.4))
	var act_before := m.run.act
	if not f.won and m.run.trial_fight:
		m.run.finish_fight(f)
		Events.toast.emit("The trial is over. You wake at 1 HP.", Color(1, 0.85, 0.5))
		m.show_map()
		return
	if not f.won and m.run.can_revive():
		m.run.revive()
		Events.toast.emit("The Seed of Life gives you a second chance", Color(0.75, 1.0, 0.6))
		m._show_loadout(m._last_ids)
		return
	m.run.finish_fight(f)
	if m._test_mode:
		m.run.act = act_before
	if m.run.over:
		end_run()
		return
	var steps: Array = []
	var banner := func(words: String) -> Callable:
		return func(go):
			await WinBanner.play(m.overlay_layer, words)
			go.call()
	var marbles := kind in ["fight", "elite"] and m.run.reward_kind() == "marble"
	var offer := [] if marbles else m.run.spell_offer(3, kind)
	var title: String = {"fight": "Victory", "elite": "The mini boss falls", "boss": "The boss falls: legendary spells"}.get(kind, "Victory")
	if marbles:
		var ms := m.run.marble_offer(3, RunState.ELITE_CARVED if kind == "elite" else RunState.CARVED)
		steps.append(banner.call("You won a Marble!"))
		steps.append(func(go): marble_choice(title, "Choose a marble for your bag.", ms, go))
	if not offer.is_empty():
		steps.append(banner.call("You won a spell!"))
		steps.append(func(go):
			var ch := choice(title, "Take one spell. One you already have is upgraded instead.", offer, [], true)
			ch.chosen.connect(func(i):
				if i < 0:
					go.call()
				else:
					learn(String(offer[i].id), go)))
	var dropped := f.drops.filter(func(aid): return not (aid in m.run.artifacts))
	if not dropped.is_empty() or kind in ["elite", "boss"]:
		steps.append(banner.call("You won an Artifact!"))
	for aid in dropped:
		steps.append(func(go):
			m.run.gain_artifact(aid)
			go.call())
	if kind == "elite" and dropped.is_empty():
		var ao := m.run.artifact_offer(3)
		if not ao.is_empty():
			steps.append(func(go):
				var ch := choice("The elite dropped a relic", "Take one artifact.", [], ao, true)
				ch.chosen.connect(func(i):
					if i >= 0:
						m._pick_artifact(ao[i].id)
					go.call()))
	if kind == "boss":
		var relics := m.run.boss_relic_offer()
		if not relics.is_empty():
			steps.append(func(go):
				var ch := choice("Legendary relic", "Only bosses drop these: more Essence every turn, or more spell slots.", [], relics, false)
				ch.chosen.connect(func(i):
					m._pick_artifact(relics[i].id)
					go.call()))
	if m.run.reward_ticket != "":
		var tid := m.run.reward_ticket
		m.run.reward_ticket = ""
		steps.append(banner.call("And also a Ticket!"))
		steps.append(func(go):
			await m._tickets.offer(tid)
			go.call())
	if act_before == 2 and m.run.act == 3 and not m._test_mode:
		MatadorLore.flag("act2_end")
	if m.run.act != act_before:
		steps.append(func(go):
			var s := m._message("Act %d cleared" % act_before, "You heal half your HP and press deeper into the wood.", ["Onward"], Color(0.9, 0.7, 1))
			s.pressed.connect(func(_i): go.call()))
	run_steps(steps, 0)


func learn(id: String, then: Callable) -> void:
	if m.run.has_room(id):
		m.run.learn_spell(id)
		then.call()
		return
	make_room(id, then, true)


func make_room(id: String, then: Callable, take: bool) -> void:
	var back := m.run.backpack()
	var ch := choice("Your backpack is full", "Throw a spell away to make room for %s, or skip to leave it." % m.run.db.get_spell(id).get("name", id),
		back.map(func(b): return m.run.spell(b)), [], true)
	ch.chosen.connect(func(k):
		if k >= 0:
			m.run.throw_away(String(back[k]))
			if take:
				m.run.learn_spell(id)
		then.call())


func marble_choice(title: String, words: String, ms: Array, go: Callable) -> void:
	var ov := Control.new()
	ov.size = Vector2(1920, 1080)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.size = Vector2(1920, 1080)
	ov.add_child(dim)
	var box := VBoxContainer.new()
	box.size = Vector2(1920, 1080)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 24)
	ov.add_child(box)
	var t := UiTheme.heading(title, 44, Color(1, 0.9, 0.55))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var w := UiTheme.label(words, 24, Color(0.95, 0.9, 0.8))
	w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(w)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 70)
	box.add_child(row)
	for mb in ms:
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_BEGIN
		var mv := MarbleView.make(mb, 110.0)
		mv.pressed.connect(func():
			m.run.marble_bag.append(mb)
			Juice.pop(m.get_tree(), Juice.center(mv), MarbleView.COLS.get(String(mb.c), Color.WHITE), "", true)
			Audio.play("elem_pickup")
			ov.queue_free()
			go.call())
		var cc := CenterContainer.new()
		cc.add_child(mv)
		Wiggle.attach(mv)
		col.add_child(cc)
		var words2: String = "Any colour" if String(mb.sym) == "star" else String({"F": "Fire", "W": "Water", "A": "Wind"}[mb.c])
		if String(mb.sym) != "" and String(mb.sym) != "star":
			words2 += "\n" + String(MarbleView.SYM_WORDS.get(mb.sym, ""))
		var l := UiTheme.label(words2, 19, Color(0.95, 0.9, 0.8))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(240, 0)
		col.add_child(l)
		row.add_child(col)
	var skip := UiTheme.button("Skip", func():
		ov.queue_free()
		go.call(), 22)
	skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(skip)
	m.overlay_layer.add_child(ov)


func run_steps(steps: Array, i: int) -> void:
	if i >= steps.size():
		m.show_map()
		return
	steps[i].call(func(): run_steps.call_deferred(steps, i + 1))


func choice(title: String, sub: String, spells: Array, arts: Array, can_skip: bool, pulse := false, hang := false) -> ChoiceScreen:
	var c := ChoiceScreen.new()
	c.pulse = pulse
	c.hang = hang
	c.title = title
	c.subtitle = sub
	c.spells = spells
	c.artifacts = arts
	c.can_skip = can_skip
	c.act = m.run.act
	c.chosen.connect(func(i):
		if i >= 0:
			Audio.play("artifact_get" if not arts.is_empty() else "discovery_unlock"))
	m._put(c)
	return c


func end_run() -> void:
	if m._test_mode:
		m.run.over = false
		m.run.won = false
		m.run.player.hp = m.run.player.max_hp
		m._test_flow.show_room_test()
		return
	m._room_bg = "" if m.run.won else "screen_defeat"
	if not (is_instance_valid(m.current) and m.current.has_meta("result_sfx")):
		Audio.play("victory_fanfare" if m.run.won else "defeat_stinger")
	Audio.stop_music()
	if not m._jump_test:  # (Test mode's Run test: nothing recorded, and your saved run is left alone)
		SaveManager.record_run(m.run.act, m.run.kills, m.run.won)
		SaveManager.clear_run()
	var title := "The last tree stands!" if m.run.won else "The last tree has fallen"
	var body := "Act %d reached · %d enemies defeated · %d spells learned" % [m.run.act, m.run.kills, m.run.spellbook.size() - 4]
	if m.run.player.death_note != "":
		body = m.run.player.death_note + "\n\n" + body
	var again := "Back to Test mode" if m._jump_test else "Play again"
	var s := m._message(title, body, [again, "Main menu"], Color(0.6, 1, 0.5) if m.run.won else UiTheme.DANGER)
	s.pressed.connect(func(i):
		if i == 0 and m._jump_test:
			m.run = null
			m._jump_test = false
			m._test_flow.open_test_mode()
		elif i == 0:
			m.start_run()
		else:
			m.run = null
			m.show_menu())
