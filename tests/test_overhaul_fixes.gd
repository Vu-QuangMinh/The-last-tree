extends TestCase
## Regression tests for Phase 1 overhaul fixes (Marbles/Bridge/Events/SaveManager/HP math).


func _marble_run(seed_v := 11) -> RunState:
	var db := SpellDB.from_marbles()
	var r := RunState.new()
	var all_ids := db.all_spells.map(func(s): return String(s.id))
	r.setup(db, all_ids, [], seed_v)
	return r


func test_marbles_hp_of_matches_spawn_def() -> void:
	var mr := MarblesRun.new()
	mr.setup(7)
	mr.act = 1
	var mf := MarblesFight.new()
	mf.setup(mr, ["ashling"])
	for id in ["ashling", "bramble_back", "greenseer", "rolling_bear", "purple_slime", "leech_bat"]:
		var def := EnemyDefs.get_def(id)
		if def.is_empty():
			continue
		var spawned := mf._spawn_def(def)
		assert_eq(MarblesFight.hp_of(id, 1), spawned.max_hp, "hp_of(%s, 1) matches _spawn_def" % id)


func test_marble_note_and_church_resolve_trade_winds() -> void:
	var r := _marble_run(13)
	assert_eq(r.note_spell_id(), "aoles_last_wish", "fresh marble note resolves trade_winds to aoles_last_wish")
	var ev := MapEvents.get_event("church_of_aole")
	var page: Dictionary = ev.options[0].next.options[0].next.options[0].next
	page = page.options[0].next
	page = page.options[1].next
	var right: Dictionary = page.options[1]
	var res := r.event_outcome(right)
	assert_eq(String(res.get("spell", "")), "aoles_last_wish", "Church of Aole grants aoles_last_wish in marble mode")
	assert_true("aoles_last_wish" in r.spellbook, "aoles_last_wish added to spellbook")
	r.player.hp = 10.0
	var res2 := r.event_outcome(right)
	assert_eq(int(r.player.hp), int(r.player.max_hp), "repeat Church of Aole heals to full when already owned")
	assert_true(not res2.has("spell"), "repeat Church of Aole does not re-grant spell")


func test_merchant_reward_2_discounts_tickets() -> void:
	var r := _marble_run(17)
	r.gain_artifact(MerchantQuests.ITEMS[2])
	var stock := r.shop_stock()
	r.merchant_reward(2, stock)
	var tickets := stock.filter(func(it): return it.kind == "ticket")
	assert_true(not tickets.is_empty(), "shop stocks tickets")
	for it in tickets:
		assert_eq(int(it.price), 0, "merchant reward 2 makes shop tickets free")


func test_save_manager_unlocked_spells_supports_recycler_in_marble_mode() -> void:
	var unlocked: Array = SaveManager.unlocked_spells()
	assert_true(unlocked.size() > 10, "SaveManager unlocks marble pool spells")
	var r := RunState.new()
	r.setup(GameData.db, unlocked, [], 19)
	var offer := r.recycle_offer("spell", r.spellbook[0], true)
	assert_true(offer.size() >= 3, "Recycler finds at least 3 marble spells of matching rarity")


func test_marble_bridge_copies_talk_id_and_drops_blanket() -> void:
	var r := _marble_run(23)
	r.kills = 1
	var f := r.make_fight(["bramble_matron"])
	assert_true(f is MarbleBridge, "marble run produces MarbleBridge")
	var br := f as MarbleBridge
	for foe in br.m.foes:
		foe.hp = 0
	br.m.over = true
	br.m.won = true
	br._b_after()
	assert_true("blanket" in br.drops, "defeating bramble_matron drops blanket in MarbleBridge")
	br.dispose()
