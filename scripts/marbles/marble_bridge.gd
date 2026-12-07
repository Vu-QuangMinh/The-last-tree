class_name MarbleBridge
extends Fight
## The main game's fight screen (FightScreen) running the new rules (2026-11-22, the user: "the exact same physic and
## layout as the old main game mode, just with the new cards and new enemy behavior").
##
## The screen stays exactly as it was: the puppets on their ropes, the intent signs, the marbles rolling into the Bag
## strip, the chant rings, the cards, the spell effects and the hit reactions. Underneath, this Fight hands every action
## to MarblesFight (the new cards, the marbles' rules, the new enemies' moves) and plays what happened back to the
## screen as the old Fight's own events (spell, spell_effect, effect, enemy_turn, attack, enemy_move...). Each new event
## carries the numbers as they were at that moment (StageFight.snapshots), so every bar drops when its blow lands.
##
## Mirrors kept in step: player (HP, Shield, Burn...), player.stock (the marbles in the storage row, by their uid),
## enemies (each Foe's EnemyState, with "hp" / "max_hp" / "shield" / "statuses" metas: EnemyView draws an HP bar),
## loadout (one spell dict per card, its id unique), charges / used / cooldowns / silenced / broken.

var m: MarblesFight
var mrun: MarblesRun
var rs: RunState
var _sid: Array = []  # card index -> the spell id the screen knows it by
var _note_evs := {}  # chant place -> the events of that marble's carving (played when the screen reads it: on_note)
var _hold_text := false  # (while the chant's carvings play: a card's words change only when its boost line lands)


func _init(p_db: SpellDB, p_player: PlayerState) -> void:
	super(p_db, p_player)
	no_release = true  # (after the chant: cast the awake cards; the turn ends when they are all cast, or on Pass)


## Takes over from the old Fight the run made (its rng, artifacts) and starts the new fight.
func begin(p_rs: RunState, ids: Array, old: Fight) -> void:
	rs = p_rs
	rng.seed = old.rng.seed
	artifacts = old.artifacts
	artifact_plus = old.artifact_plus
	act = old.act
	depth = old.depth
	talk_id = old.talk_id
	player.reset_fight()
	mrun = rs.marble_run()
	m = MarblesFight.new()
	m.snapshots = true
	m.setup(mrun, rs.marble_ids(ids))
	m.events.clear()
	turn = 1
	_build_loadout()
	_b_show(m.snap())
	_b_sync()


## The loadout board can change your active cards after the fight was made (main._begin_stage_fight): take them
## again before the first turn.
func reload_cards() -> void:
	var mr2 := rs.marble_run()
	for k in ["cards", "backpack", "levels", "perm", "fused", "patterns", "mods"]:
		mrun.set(k, mr2.get(k))
	_build_loadout()
	_b_sync()


func _build_loadout() -> void:
	loadout.clear()
	_sid.clear()
	var seen := {}
	for ci in mrun.cards.size():
		var c := m.card(ci)
		var d := MarbleCards.spell_of(c)
		var id := String(d.id) if String(d.id) != "" else "card"
		while seen.has(id):
			id += "+"
		seen[id] = true
		d.id = id
		var fx := MarblesFight.fx_of(c)
		var tgt := "target" if m.needs_target(ci) else ("self" if String(fx.get("to", "you")) == "you" else "all")  # (a Power has no fx: it is cast on you)
		d.effects = [{"op": String(fx.get("op", "passive")), "n": int(fx.get("n", 1)), "target": tgt}]
		d["ci"] = ci
		d["live_text"] = true  # (its words can change in the fight: Water Gun's X, Durability left...)
		_sid.append(id)
		loadout.append(d)
	spellbook = loadout.duplicate()


func _ci(id: String) -> int:
	return _sid.find(id)


## The card's words as they come out if it is cast on enemy `idx` now (the screen shows them while you aim: the enemy's
## Expose, Armor, Vulnerable and flight count). "": no change.
func words_vs(id: String, idx: int) -> String:
	var ci := _ci(id)
	if ci < 0:
		return ""
	var t := m.card_text_vs(ci, idx)
	if t == "":
		return ""
	return MarbleCards.with_durability(t, m.durability_left(ci) if m.card(ci).p.has("dur") else -1)


# ------------------------------------------------------------------ mirrors

## The numbers of one moment (StageFight.snap) onto the player and the enemies the screen draws.
func _b_show(s: Dictionary) -> void:
	if s.is_empty():
		return
	player.hp = float(s.hp)
	player.max_hp = float(s.max_hp)
	player.shield = float(s.block)
	player.lasting = 0.0
	player.burn = int(s.burn)
	player.vulnerable = int(s.vulnerable)
	player.weak = int(s.get("weak", 0))
	player.expose = int(s.get("expose", 0))
	player.stun_turns = int(s.stunned)
	player.aegis = int(s.get("dodge", 0))  # (Dodge: the HUD's badge)
	player.thorns_turn = m.my_thorns  # (your Thorns and your Power: badges of their own, 2026-11-27)
	player.set_meta("power", m.power_now())
	var fs: Array = s.foes
	for i in mini(fs.size(), m.foes.size()):
		var f: StageFight.Foe = m.foes[i]
		var es: EnemyState = f.es
		if not (es in enemies):
			enemies.append(es)
		var d: Dictionary = fs[i]
		es.set_meta("hp", int(d.hp))
		es.set_meta("max_hp", int(d.max_hp))
		es.set_meta("shield", int(d.block))
		es.power = int(d.power)
		es.weak_turns = int(d.weak)
		es.stun_turns = int(d.stun)
		es.thorns = int(d.thorns)
		es.intent = (d.intent as Dictionary).duplicate(true) if int(d.hp) > 0 and f.id != "briar_hedge" else {}  # (the Bramble Matron's hedges do nothing: no intent)
		es.set_meta("statuses", _status_words(d))
		es.set_meta("status_list", _status_list(d))  # (the screen shows them as symbols: StatusInfo)
		es.set_meta("shown_flying", int(d.get("fly", 0)) > 0)  # (in the air as of THIS step: it falls with the hit that takes its Flying to 0, the user 2026-11-28)
		es.set_meta("anti", d.get("anti", []) if int(d.hp) > 0 else [])  # (test mana hungry_1: its move and big move as anti-spell cards)
		es.set_meta("behind_hedges", f.shielded())  # (the Bramble Matron behind her standing hedges: drawn behind them, no HP bar)


## An enemy's statuses as [id, number] pairs (StatusInfo ids), in the order they show.
static func _status_list(d: Dictionary) -> Array:
	var out := []
	for k in ["burn", "weak", "vulnerable", "expose", "armor", "thorns", "power", "dodge"]:
		if int(d.get(k, 0)) > 0:
			out.append([k, int(d[k])])
	if int(d.get("fly", 0)) > 0:
		out.append(["flying", int(d.fly)])
	if int(d.get("stun", 0)) > 0:
		out.append(["stun", int(d.stun)])
	if int(d.get("ethereal", 0)) > 0:
		out.append(["ethereal", 0])
	return out


static func _status_words(d: Dictionary) -> Array:
	var out := []
	for pair in [["burn", "Burn %d"], ["weak", "Weakened %d"], ["vulnerable", "Vulnerable %d"], ["expose", "Expose %d"],
			["armor", "Armor %d"], ["thorns", "Thorns %d"], ["power", "Might %d"], ["dodge", "Dodge %d"]]:
		if int(d.get(pair[0], 0)) > 0:
			out.append(String(pair[1]) % int(d[pair[0]]))
	if int(d.get("fly", 0)) > 0:
		out.append("Flying %d (in the air every hit on it deals only 1; %d more hit%s and it falls)" % [int(d.fly), int(d.fly), "" if int(d.fly) == 1 else "s"])
	if int(d.get("stun", 0)) > 0:
		out.append("Stunned")
	if int(d.get("ethereal", 0)) > 0:
		out.append("Ethereal")
	return out


## Combat log: what the screen's mirrors show right now, and a [CHECK] wherever it differs from the fight's real numbers.
func _cl_ui(label: String) -> void:
	if not CombatLog.on:
		return
	var parts := []
	if int(player.hp) != m.run.hp or int(player.shield) != m.block:
		parts.append("[CHECK: screen shows you HP %d Shield %d, real is HP %d Shield %d]" % [player.hp, player.shield, m.run.hp, m.block])
	for f: StageFight.Foe in m.foes:
		var es: EnemyState = f.es
		var shown_hp := int(es.get_meta("hp", -1))
		var shown_sh := int(es.get_meta("shield", -1))
		if shown_hp != f.hp or shown_sh != f.block:
			parts.append("[CHECK: screen shows %s HP %d Block %d, real is HP %d Block %d]" % [es.name, shown_hp, shown_sh, f.hp, f.block])
		parts.append("%s: HP bar %d/%d, statuses {%s}, sign \"%s\"" % [es.name, shown_hp, int(es.get_meta("max_hp", 0)), ", ".join(es.get_meta("statuses", [])),
			StageFight.intent_text(es.intent, f) if not es.intent.is_empty() else "-"])
	CombatLog.line("  [SCREEN %s] you: HP %d/%d, Shield %d, statuses {%s} | %s" % [label, player.hp, player.max_hp, player.shield, ", ".join(player.describe_statuses()), " | ".join(parts)])


## Cards, the chant and your storage row as they are now.
func _b_sync() -> void:
	charges.clear()
	used.clear()
	player.cooldowns.clear()
	player.silenced.clear()
	player.locks.clear()
	player.used_powers.clear()
	broken.clear()
	hammer_hits.clear()
	for ci in _sid.size():
		var id: String = _sid[ci]
		var now_text := MarbleCards.with_durability(String(m.card(ci).get("text", "")), m.durability_left(ci) if m.card(ci).p.has("dur") else -1)
		if not _hold_text and not m.card(ci).has("parts") and now_text != "" and String(loadout[ci].desc) != now_text:
			loadout[ci].desc = now_text  # (a number on the card changed: Knivel's Innocence)
		if int(m.charges.get(ci, 0)) > 0:
			charges[id] = int(m.charges[ci])
		if int(m.casts.get(ci, 0)) > 0:
			used[id] = int(m.casts[ci])
		if m.cooldown.has(ci):
			player.cooldowns[id] = int(m.cooldown[ci])
		if m.silenced.has(ci) or m.cocooned.has(ci):
			player.silenced[id] = 1
		if m.locks.has(ci):  # (test mana hungry_1: the Bramble Matron's Overgrowth)
			player.locks[id] = String(m.locks[ci])
		if m.power_used.has(ci):
			player.used_powers[id] = true
		if int(m.hammered.get(ci, 0)) > 0:
			hammer_hits[id] = int(m.hammered[ci])
		if int(m.hammered.get(ci, 0)) >= StageFight.HAMMER_BREAKS or m.durability_left(ci) == 0:
			broken[id] = true
	chant.clear()
	chant_syms.clear()
	for c in m.chant_letters():
		chant.append("?" if c == "*" else String(c))
	for cm in m.chant:
		chant_syms.append("gone" if bool(cm.get("gone", false)) else String(cm.get("sym", "")))  # (a used-up Ghost marble: faded)
	player.stock.clear()
	for mm in m.hand:
		var star := String(mm.get("sym", "")) == "star"
		# (the Mirror Fairy's Blind is an illusion on the slot machine only: what comes out is your own marbles, shown as
		# they are, the user 2026-11-22)
		player.stock.append({"el": "?" if star else String(mm.get("c", "F")), "sym": String(mm.get("sym", "")), "temp": mm.has("temp"),
			"frozen": bool(mm.get("frozen", false)), "freeze_n": 0, "uid": int(mm.get("uid", 0)) + 100000})
	player.blind_turns = 1 if m.alive().any(func(x): return x.id in MarblesFight.BLINDERS) else 0  # (Blind: the reels show "?")
	player.bottles = mrun.bottles
	player.next_draw.clear()  # (next turn's marbles: the slot machine's reels show them)
	for nm in m.next_draw_known():
		player.next_draw.append({"el": "?" if String(nm.get("sym", "")) == "star" else String(nm.get("c", "F")), "sym": String(nm.get("sym", "")), "temp": false})
	turn = m.turn


# ------------------------------------------------------------------ the screen asks

## A big card (the user 2026-11-30): the stage lights go down for it alone. One that breaks after a single use
## (Durability 1), one that Stuns, or one whose pattern is 4 marbles or more.
func _big_card(ci: int) -> bool:
	return is_big(m.card(ci).get("p", {}), String(loadout[ci].get("pattern", "")) if ci < loadout.size() else "")


## `pr`: the card's numbers at its level (MarbleCards' "p"), `pattern`: its marbles.
static func is_big(pr: Dictionary, pattern: String) -> bool:
	return pr.has("stun") or (pr.has("dur") and int(pr.dur) <= 1) or pattern.length() >= 4


## The two events that show card `cid` being cast: [its cast (the card lifts, gathers, flashes), its effect (CardFx /
## SpellFx, from the card to `targets`)]. The fight sends exactly these, and Test mode's card lab sends the very same
## (the user 2026-11-30: one version, the game's). `fx`: what it does ({op, to, n}; empty: only the cast is needed).
static func cast_shows(cid: String, sp: Dictionary, fx: Dictionary, targets: Array, big: bool, drawn := [], info := {}) -> Array:
	var lift := {"type": "spell", "spell": sp, "big": big}
	if fx.is_empty():
		return [lift, {}]
	var eff := {"op": String(fx.op), "n": int(fx.n), "target": "self" if String(fx.to) == "you" else "target"}
	return [lift, {"type": "spell_effect", "op": String(fx.op), "eff": eff, "targets": targets, "spell": sp, "from_artifact": "",
		"drawn": drawn, "card": cid, "big": big, "info": info}]


func durability_left(spell: Dictionary) -> int:
	var ci := _ci(String(spell.get("id", "")))
	return m.durability_left(ci) if ci >= 0 else -1


func durability_max(spell: Dictionary) -> int:
	var ci := _ci(String(spell.get("id", "")))
	return int(m.card(ci).p.get("dur", -1)) if ci >= 0 else -1


func target_candidates() -> Array:
	var out := []
	for i in m.targets(-1):
		if int(i) < enemies.size():
			out.append(int(i))
	return out


func preview(c: String, _raw := true) -> Dictionary:
	var spells := {}
	for ci in _sid.size():
		if not m.usable(ci):
			continue
		var pat := String(loadout[ci].pattern)
		var n := Chant.occurrences(pat, c).size() if pat != "" else (1 if c != "" else 0)
		if n > 0:
			spells[_sid[ci]] = n
	return {"removed": {}, "dies": [], "spells": spells, "invoke": {}}


func has_valid_move() -> bool:
	return not over and not charges.is_empty()


# ------------------------------------------------------------------ your turn

func cast_chant(stock_indices: Array) -> void:
	if over or stock_indices.is_empty() or m.chanted:
		return
	var picked := []
	for i in stock_indices:
		if int(i) < m.hand.size():
			picked.append(m.hand[int(i)])
	for mm in picked:
		m.hand.erase(mm)
	m.chant.clear()
	m.chant.append_array(picked)
	m.do_chant()
	spoken = true
	var evs := []
	_note_evs.clear()
	for e in _b_take():
		if e.has("note"):  # (a carving: it plays when the reading gets to its marble)
			if not _note_evs.has(int(e.note)):
				_note_evs[int(e.note)] = []
			_note_evs[int(e.note)].append(e)
		else:
			evs.append(e)
	_hold_text = true
	_b_sync()
	# (the numbers carvings change show as each one is read: show the state before them first)
	if not _note_evs.is_empty():
		var first: Dictionary = _note_evs[_note_evs.keys().min()][0]
		if first.has("_snap"):
			_b_show(first._snap)
	await anim.call({"type": "chant", "chant": chant_string()})
	var hits := []
	for ci in _sid.size():
		var n := int(m.charges.get(ci, 0))
		if n <= 0:
			continue
		var pat := String(loadout[ci].pattern)
		var starts: Array = Chant.occurrences(pat, chant_string()) if pat != "" else []
		hits.append({"id": _sid[ci], "starts": starts.slice(0, n), "len": pat.length()})
	await anim.call({"type": "charged", "hits": hits})
	await _b_play(evs, false)
	_hold_text = false
	_cl_ui("after chant")
	_b_after()


func resolve_spell(id: String, target_idx := -1) -> void:
	var ci := _ci(id)
	if ci < 0 or not m.can_cast(ci):
		return
	CombatLog.line("  [SCREEN before cast] spell \"%s\" shows: \"%s\"" % [String(loadout[ci].get("name", id)), String(loadout[ci].get("desc", ""))])
	m.cast(ci, target_idx)
	await _b_play(_b_take(), false)
	if m.pending_infuse > 0:
		await _pick_infuse()
	await _place_pending(loadout[ci])
	if m.pending_replace >= 0:
		await _self_replace()
	_b_sync()
	_cl_ui("after cast")
	_b_after()


## Infuse (Aole's Magic, Insight of the Pianist): each new marble rises off the card and you drag it to any spot of the
## chant, as the old game's Infuse (FightInput._placer); then the chant is counted again and what it completes wakes.
func _place_pending(sp: Dictionary) -> void:
	while not m.pending_place.is_empty() and not over:
		_b_sync()
		var mb: Dictionary = m.pending_place[0]
		var el := "?" if String(mb.get("sym", "")) == "star" else String(mb.get("c", "A"))
		var at: int = await placer.call(sp, el) if placer.is_valid() else m.chant.size()
		var before := {}
		for ci in _sid.size():
			before[ci] = int(m.charges.get(ci, 0))
		m.place_pending(at)
		_b_sync()
		# the chant is sung again (the old game's Extension, the user 2026-11-30): the marbles that woke more cards light up
		# in turn, those cards wake, "Extension!" on each
		var hits := []
		for ci in _sid.size():
			var gained := int(m.charges.get(ci, 0)) - int(before[ci])
			if gained <= 0:
				continue
			var pat := String(loadout[ci].pattern)
			var starts: Array = Chant.occurrences(pat, chant_string()) if pat != "" else []
			hits.append({"id": _sid[ci], "starts": starts.slice(maxi(0, starts.size() - gained)), "len": pat.length()})
		if not hits.is_empty():
			await anim.call({"type": "extension", "hits": hits})
		await _b_play(_b_take(), false)
		await anim.call({"type": "refresh"})  # (the chant with it in its place, and the cards it woke, at once)


## Insight of the Pianist: you open your bag and pick the marble(s) added to the end of your chant (the ticket picker).
func _pick_infuse() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var layer := CanvasLayer.new()
	layer.layer = 20
	tree.root.add_child(layer)
	while m.pending_infuse > 0 and not over:
		var idx := m.infuse_choices()
		if idx.is_empty():
			m.infuse_pick(-1)
			continue
		var got := await PickOverlay.ask(layer, "Insight of the Pianist", "Choose a marble from your bag: it joins the end of your chant.",
			idx.map(func(i): return PickOverlay.marble_view(mrun.bag[int(i)], 72.0)), 1, false)
		m.infuse_pick(int(idx[int(got[0])]) if not got.is_empty() else -1)
		_b_sync()
		await _b_play(_b_take(), false)
	layer.queue_free()


## Self-replace (Alchemy, Random Things Go!): you pick a backpack card to take the cast card's place (for the run);
## "Keep it" leaves the row as it is. The fight screen's spell chooser shows the backpack.
func _self_replace() -> void:
	var spells := []
	var at := []  # (backpack index of each card shown)
	for b in mrun.backpack.size():
		var bid := String(mrun.backpack[b])
		if not MarbleCards.has(bid):
			continue
		spells.append(MarbleCards.as_spell(bid, int(mrun.levels.get(bid, 0)), mrun.perm))
		at.append(b)
	var k := -1
	if not spells.is_empty() and spell_chooser.is_valid():
		k = await spell_chooser.call(spells, "swap")
	m.replace_with(int(at[k]) if k >= 0 and k < at.size() else -1)
	_b_take()  # (its "replaced" event: the row is rebuilt below)
	if k >= 0:
		_build_loadout()
		_b_sync()
		await anim.call({"type": "loadout_changed"})


func use_bottle(i: int, target_idx := -1) -> void:
	if over or i < 0 or i >= mrun.bottles.size():
		return
	var it := MarbleItems.bottle(String(mrun.bottles[i]))
	m.use_bottle(i, target_idx)
	await anim.call({"type": "bottle", "bottle": {"name": String(it.get("name", "Bottle"))}})
	await _b_play(_b_take(), false)
	_b_sync()
	_cl_ui("after bottle")
	_b_after()


## A ticket used in the fight (see Tickets, MarblesFight.use_ticket): it leaves your slots, works, and the screen
## plays what it did. Marble / Greater Marble / Duplication bring new marbles out into the storage row.
func use_ticket(slot: int, arg: Dictionary = {}) -> void:
	if over or slot < 0 or slot >= rs.tickets.size():
		return
	var id := String(rs.tickets[slot])
	rs.tickets.remove_at(slot)
	if id == "mystery":
		for k in 2:
			rs.gain_ticket(Tickets.random(rs.rng, ["mystery"]))
		return
	m.use_ticket(id, arg)
	if id == "timeout":
		_build_loadout()
		_b_sync()
		await anim.call({"type": "loadout_changed"})
	await anim.call({"type": "bottle", "bottle": {"name": String(Tickets.get_def(id).get("name", "Ticket"))}})
	await _b_play(_b_take(), false)
	_b_sync()
	_cl_ui("after ticket")
	_b_after()


## The Flying Turtle's thanks (you helped him up): before the first turn he swings in on his string and knocks one enemy,
## picked at random. turtle_target(): the enemy he will hit (null: none, or he isn't coming); turtle_hit(): the knock
## lands (fixed damage, no Power or carvings), and the screen plays the hit.
func turtle_target() -> EnemyState:
	if int(mrun.start.get("turtle", 0)) <= 0:
		return null
	var up: Array = []
	for i in m.foes.size():
		if not (m.foes[i] as StageFight.Foe).dead():
			up.append(i)
	return null if up.is_empty() else _es(int(up[rng.randi() % up.size()]))


func turtle_hit(e: EnemyState) -> void:
	for f: StageFight.Foe in m.foes:
		if f.es == e:
			m._hit_plain(f, int(mrun.start.get("turtle", 10)))
	mrun.start.erase("turtle")
	await _b_play(_b_take(), false)
	_b_after()


func pass_turn() -> void:
	await finish_turn()


## Your turn ends (Release / Pass): the enemies act one by one, then your next turn starts (new marbles roll in).
func finish_turn() -> void:
	if over:
		return
	var before := {}
	for es in enemies:
		before[es] = es.intent.duplicate(true)
	m.end_turn()
	await _b_play(_b_take(), true, before)
	if m.pending_replace >= 0 and not over:  # (the Switcheroo: a spell hammered to pieces in the enemies' turn replaces itself)
		await _self_replace()
	_b_show(m.snap())
	_b_sync()
	_cl_ui("after enemy phase")
	spoken = false
	if not over:
		await anim.call({"type": "intents_shown"})
	_b_after()


## The screen reads the spoken chant left to right (FightScreen._sing): marble i is read now. Its carving works: the
## reading waits while it plays.
func on_note(i: int) -> void:
	if not _note_evs.has(i):
		return
	var evs: Array = _note_evs[i]
	_note_evs.erase(i)
	await _b_play(evs, false, {}, false)
	_b_show(_note_state(i))


## The numbers once marble i's carving has worked: the snapshot of the next carving's first event, or now's.
func _note_state(i: int) -> Dictionary:
	var later := _note_evs.keys().filter(func(k): return int(k) > i)
	if later.is_empty():
		return m.snap()
	var nxt: Dictionary = _note_evs[later.min()][0]
	return nxt.get("_snap", m.snap())


# ------------------------------------------------------------------ playing the new fight's events

func _b_take() -> Array:
	var evs := m.events.duplicate()
	m.events.clear()
	return evs


func _es(i: int) -> EnemyState:
	return m.foes[i].es if i >= 0 and i < m.foes.size() else null


## The state after event k (an attack is told before it lands: the next event's numbers, or now's).
func _after_snap(evs: Array, k: int) -> Dictionary:
	for j in range(k + 1, evs.size()):
		if evs[j].has("_snap"):
			return evs[j]._snap
	return m.snap()


func _b_play(evs: Array, enemy_phase: bool, intents := {}, finish := true) -> void:
	var cur: EnemyState = null
	var hit_no := 0
	var last_fx := {}  # (the cast's spell effect, for fx_again)
	for k in evs.size():
		var ev: Dictionary = evs[k]
		var t := String(ev.type)
		var s: Dictionary = ev.get("_snap", {})
		var foe := _es(int(ev.get("foe", -1))) if ev.has("foe") else null
		if enemy_phase and t == "your_turn":
			for k2 in m.foes.size():  # (a countered enemy's stun lasts that turn only)
				var cf := _es(k2)
				if cf != null and cf.has_meta("countered"):
					cf.remove_meta("countered")
			if cur != null:
				await anim.call({"type": "enemy_done", "enemy": cur})
				cur = null
			continue
		if enemy_phase and foe != null and foe != cur and t != "dies" and t != "spawn":
			if cur != null:
				await anim.call({"type": "enemy_done", "enemy": cur})
			cur = foe
			hit_no = 0
			await anim.call({"type": "enemy_turn", "enemy": cur, "move": intents.get(cur, cur.intent), "stunned": t == "foe_stunned"})
		match t:
			"art":  # (a carnival artifact did something: its slot lights up, the light flies to where it acts)
				_b_show(s)
				await anim.call({"type": "artifact_fx", "id": String(ev.id), "text": String(ev.get("text", "")),
					"enemy": foe, "big": bool(ev.get("big", false))})
			"cast":
				_b_show(s)
				var ci := int(ev.ci)
				var sp: Dictionary = loadout[ci]
				var big := _big_card(ci)
				var fx: Dictionary = ev.get("fx", {})
				var cid := String(m.card(ci).get("id", ""))
				if fx.is_empty() and CardFx.has(cid):
					fx = {"op": "passive", "to": "you", "n": 1}  # (a Power: its own calm show too, see CardFx)
				await anim.call(cast_shows(cid, sp, {}, [], big)[0])  # (the card's cast: the same event Test mode's card lab plays)
				if not fx.is_empty():
					var targets := []
					match String(fx.to):
						"foe":
							var e := _es(int(ev.get("target", -1)))
							if e == null:
								var ts := m.targets(ci)
								e = _es(int(ts[0])) if not ts.is_empty() else null
							if e != null:
								targets.append(e)
						"all":
							targets = alive()
					var drawn := []
					if String(fx.op) == "draw":  # (the marbles it adds to next turn's draw: the real ones, from your bag)
						var nd := m.next_draw_known()
						for dk in mini(int(fx.n), nd.size()):
							var dm: Dictionary = nd[nd.size() - 1 - dk]
							var dsym := String(dm.get("sym", ""))
							drawn.append("?" if dsym == "star" else String(dm.get("c", "F")) + ("|" + dsym if dsym != "" else ""))
					if cid in ["geyser", "elizes_hesitation"]:  # (only charging, or does it go off? its show differs: a gathering, or the blast)
						var fires := false
						for k2 in range(k + 1, evs.size()):
							var t2 := String(evs[k2].type)
							if t2 == "cast":
								break
							if t2 in ["hit", "stun", "foe_stunned"]:
								fires = true
						if not fires:
							cid += ":charge"
					var hits := 0
					for k3 in range(k + 1, evs.size()):
						if String(evs[k3].type) == "cast":
							break
						if String(evs[k3].type) == "hit":
							hits += 1
						if String(evs[k3].type) == "self_damage" and cid in ["embracing_the_pain", "full_glass"] and evs[k3].has("_snap"):
							player.hp = float(evs[k3]._snap.hp)  # (your HP drops as the blood is drawn out, not after: the user 2026-11-28)
					last_fx = cast_shows(cid, sp, fx, targets, big, drawn, {"hits": hits, "bag": m.mrun.bag.map(func(mb): return String(mb.get("c", "F")))})[1]
					await anim.call(last_fx)
			"thunder":  # (Thunderstorm: a bolt from the cloud; "at", not "foe", so it is not taken for that enemy's turn)
				var tz := _es(int(ev.get("at", -1)))
				if tz != null:
					await anim.call({"type": "thunder", "enemy": tz})
			"forgery":  # (Forgery: each new ticket is forged on the dimmed screen; a click sends it to its slot)
				_b_show(s)
				await anim.call({"type": "forgery", "tickets": ev.tickets})
			"fx_again":  # (a card that repeats: its spell effect plays again for each repeat: Focus Fire)
				if not last_fx.is_empty():
					await anim.call(last_fx)
			"hit", "redirected":
				_b_show(s)
				var e2 := _es(int(ev.get("to", ev.get("foe", -1))))
				if e2 != null:
					CombatLog.line("  [SCREEN] hit number %d floats on %s (its HP bar in that moment: %d/%d, Block %d)" % [int(ev.get("n", 0)), e2.name, int(e2.get_meta("hp", -1)), int(e2.get_meta("max_hp", 0)), int(e2.get_meta("shield", 0))])
					await anim.call({"type": "effect", "op": "strike", "eff": {"op": "strike", "n": int(ev.get("n", 0))}, "targets": [e2]})
			"foe_burn", "stun", "foe_weak", "foe_expose", "foe_vulnerable":
				_b_show(s)
				var op: String = {"foe_burn": "burn", "stun": "freeze", "foe_weak": "weak", "foe_expose": "expose", "foe_vulnerable": "expose"}[t]
				var what: String = {"foe_burn": "Burn", "stun": "Stunned", "foe_weak": "Weakened", "foe_expose": "Expose", "foe_vulnerable": "Vulnerable"}[t]
				if foe != null and not enemy_phase:
					await anim.call({"type": "effect", "op": op, "eff": {"op": op, "n": int(ev.get("n", 1)), "what": what}, "targets": [foe]})
				elif foe != null:
					await anim.call({"type": "dot", "enemy": foe, "burn": false})
			"burn":
				_b_show(s)
				if foe != null:
					await anim.call({"type": "dot", "enemy": foe, "burn": true})
			"block", "heal", "thorns", "dodge_up", "cleanse":
				_b_show(s)
				var op2: String = {"block": "shield", "heal": "heal", "thorns": "thorns", "dodge_up": "aegis", "cleanse": "cleanse"}[t]
				var what2: String = {"block": "Shield", "heal": "Heal", "thorns": "Thorns", "dodge_up": "Dodge", "cleanse": "Cleanse"}[t]
				if not enemy_phase:
					await anim.call({"type": "effect", "op": op2, "eff": {"op": op2, "n": int(ev.get("n", 1)), "what": what2}, "targets": []})
			"attack":
				var hp0 := player.hp
				var sh0 := player.shield
				_b_show(_after_snap(evs, k))
				var lost := int(maxf(0.0, hp0 - player.hp))
				var e3: EnemyState = foe if foe != null else cur
				CombatLog.line("  [SCREEN] attack on you from %s shows -%d HP (your HP bar %d -> %d, Shield %d -> %d); the fight said the blow was %d before Shield%s" % [
					e3.name if e3 != null else "?", lost, hp0, player.hp, sh0, player.shield, int(ev.get("n", 0)),
					"  [CHECK: shows 0 but the blow was %d]" % int(ev.get("n", 0)) if lost == 0 and int(ev.get("n", 0)) > 0 and sh0 <= player.shield else ""])
				if e3 != null:
					await anim.call({"type": "attack", "enemy": e3, "n": lost, "blocked": sh0 > player.shield or lost == 0,
						"part": "", "throw": "", "hit": hit_no, "hits": int(e3.intent.get("hits", 1))})
				hit_no += 1
			"self_damage", "you_burn", "ignite_burns", "debuff", "you_stunned", "you_stunned_self":
				var hp1 := player.hp
				_b_show(_after_snap(evs, k) if t == "debuff" else s)
				if t == "you_burn":
					await anim.call({"type": "burn_tick"})
				elif hp1 != player.hp or t == "debuff":
					if t == "debuff" and foe != null:  # (an enemy curses you: the curse flies from it into your chant, as your own spells of that kind: 2026-11-30)
						await anim.call({"type": "foe_hex", "enemy": foe, "what": String(ev.get("what", ""))})
					await anim.call({"type": "effect", "op": "curse", "eff": {"op": "curse", "n": int(ev.get("n", 0)), "what": String(ev.get("what", ""))}, "targets": []})
			"boost":  # (something raised something else: a line from the one to the other)
				var src := {"kind": String(ev.from), "k": int(ev.get("k", 0)), "id": _sid[int(ev.src)] if ev.has("src") and int(ev.src) < _sid.size() else ""}
				var cis: Array = ev.get("cis", [ev.ci] if ev.has("ci") else [])
				var dsts := []
				if String(ev.to) == "you":
					dsts.append({"kind": "you", "id": ""})
				for bci in cis:
					if int(bci) >= 0 and int(bci) < loadout.size():
						dsts.append({"kind": "card", "id": _sid[int(bci)]})
						# (its new number, shown when the line lands: FightScreen._boost_landed refreshes the card)
						var at_now: Dictionary = ev.get("texts", {})  # (the card's words at that moment of the count, else now)
						var words := String(at_now.get(int(bci), at_now.get(bci, m.card(int(bci)).text)))
						loadout[int(bci)].desc = MarbleCards.with_durability(words, m.durability_left(int(bci)) if m.card(int(bci)).p.has("dur") else -1)
				if not ev.has("note") or String(ev.get("col", "")) == "ghost":
					_b_show(s)  # (a Ghost: its Dodge is in; the HUD shows it as the little ghost lands)
				if not dsts.is_empty():
					await anim.call({"type": "boost_line", "src": src, "dsts": dsts, "col": String(ev.get("col", "other"))})
			"spawn":
				_b_show(s)
				var e4 := _es(int(ev.get("foe", -1)))
				if e4 != null:
					if not (e4 in enemies):
						enemies.append(e4)
					await anim.call({"type": "spawn", "enemy": e4})
			"dies":
				_b_show(s)
				var e5 := _es(int(ev.get("foe", -1)))
				if e5 != null and not (e5.id in defeated):
					defeated.append(e5.id)
				await anim.call({"type": "enemy_dies", "enemy": e5})  # (2026-11-27: the kill is a moment of its own: FightAnim)
			"casts" when ev.has("do"):  # (an enemy's big move goes off: its card on its head casts it, with the look of what it does, test mana hungry_1)
				await anim.call({"type": "anti_cast", "enemy": foe, "name": String(ev.get("name", "")), "do": ev["do"]})
				_b_show(s)
				await anim.call({"type": "refresh"})
			"foe_block", "foe_heal", "foe_power", "foe_thorns", "foe_dodge_up", "foe_regen", "foe_ethereal", "foe_takes_off", "foe_rests", "foe_cleansed", "foe_deflect", "casts", "charging", "phase2", "transform":
				_b_show(s)
				if foe != null:
					var mv: Dictionary = intents.get(foe, foe.intent)
					await anim.call({"type": "enemy_move", "enemy": foe, "kind": String(mv.get("kind", t)), "move": mv, "items": []})
			"unlocked":  # (your chant breaks a lock on one of your cards, test mana hungry_1)
				_b_sync()
				await anim.call({"type": "unlock", "spell": _sid[int(ev.ci)]})
			"interrupted":  # (your chant cancels an enemy's move: the chant's marbles hit its card one by one and it breaks, test mana hungry_1)
				await anim.call({"type": "move_cancelled", "enemy": foe, "name": String(ev.get("name", ""))})
				_b_show(s)
				await anim.call({"type": "refresh"})
			"foe_stunned", "dodged", "immune", "charge_cut", "deflected":
				_b_show(s)
				await anim.call({"type": "sfx", "name": "ui_click"})
			_:
				_b_show(s)
	if cur != null:
		await anim.call({"type": "enemy_done", "enemy": cur})
	if finish:
		_b_show(m.snap())


func dispose() -> void:
	super()
	rs = null


func song_ends() -> void:
	if over or m == null:
		return
	m.piece_ended()
	_b_after()


## Over: the run takes back what changed (HP, coins, marbles), and the screen ends the fight.
func _b_after() -> void:
	while not m.pending_place.is_empty():  # (something infused outside a cast of yours: it joins the end of the chant)
		m.place_pending(m.chant.size())
	_b_sync()
	if m.over and not over:
		CombatLog.line("##### FIGHT OVER: %s. HP %d/%d, turn %d #####" % ["WON" if m.won else "LOST", m.run.hp, m.run.max_hp, m.turn])
		over = true
		won = m.won
		var had_samurai_dead := false
		var had_retainer_alive := false
		for f: StageFight.Foe in m.foes:
			if f.dead():
				if not (f.id in defeated):
					defeated.append(f.id)
				if f.id == "bramble_matron" and not ("blanket" in drops):
					drops.append("blanket")
				if f.id == "samurai":
					had_samurai_dead = true
			elif f.id == "samurai_retainer":
				had_retainer_alive = true
		if had_samurai_dead and had_retainer_alive and not ("sake_bottle" in drops):
			drops.append("sake_bottle")
		m.finish()
		rs.take_back(mrun)
