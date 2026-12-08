extends TestCase
## Regression tests for StudioCardData, layered 3:4 SpellCard, and CardTubeVfx persistence.


func _cleanup_tmp(path: String) -> void:
	var gpath: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(gpath):
		DirAccess.remove_absolute(gpath)


func test_studio_data_all_marble_cards_and_levels() -> void:
	assert_true(StudioCardData.has_studio_data(), "data/studio_cards.json loads cleanly")
	var ids: Array = MarbleCards.C.keys()
	assert_true(ids.size() >= 100, "MarbleCards.C has at least 100 cards")

	for raw_id in ids:
		var cid: String = String(raw_id)
		for lv in 3:
			var sp: Dictionary = MarbleCards.as_spell(cid, lv)
			var view: Dictionary = StudioCardData.resolve(sp)
			assert_eq(String(view["base_id"]), cid, "base_id resolves for %s L%d" % [cid, lv])
			assert_eq(int(view["upgrade_lv"]), lv, "upgrade_lv resolves for %s L%d" % [cid, lv])
			assert_true(int(view["sockets"]) >= 1 and int(view["sockets"]) <= 5, "socket count 1..5 for %s" % cid)

	# Verify Spark upgrades: 3 -> 5 -> 7 damage and 2 repeatable
	for pair in [[0, "3"], [1, "5"], [2, "7"]]:
		var lv_i: int = int(pair[0])
		var want_dmg: String = String(pair[1])
		var sp_s: Dictionary = MarbleCards.as_spell("spark", lv_i)
		var v_s: Dictionary = StudioCardData.resolve(sp_s)
		var slots: Array = v_s["slots"]
		assert_eq(slots.size(), 2, "Spark L%d has 2 stat badges (damage + repeatable)" % lv_i)
		assert_eq(String((slots[0] as Dictionary)["value"]), want_dmg, "Spark L%d damage=%s" % [lv_i, want_dmg])
		assert_eq(String((slots[1] as Dictionary)["value"]), "2", "Spark L%d repeatable=2" % lv_i)

	# Verify MarbleBridge duplicate ID suffix stripping ("spark++") + live combat buff override
	var dup_sp: Dictionary = MarbleCards.as_spell("spark", 0)
	dup_sp["id"] = "spark++"
	dup_sp["desc"] = "Deal 12 damage. Repeatable 2."
	dup_sp["live_text"] = true
	var v_live: Dictionary = StudioCardData.resolve(dup_sp)
	assert_eq(String(v_live["base_id"]), "spark", "strips trailing + from duplicate loadout IDs")
	assert_eq(String(((v_live["slots"] as Array)[0] as Dictionary)["value"]), "12", "live combat damage overrides base 3 -> 12")
	assert_eq(int(((v_live["slots"] as Array)[0] as Dictionary)["mod"]), 1, "buffed live damage flagged mod=+1")

	# Verify ghost_of_the_well fallback metadata
	var g_sp: Dictionary = MarbleCards.as_spell("ghost_of_the_well", 0)
	var v_g: Dictionary = StudioCardData.resolve(g_sp)
	assert_eq(String(v_g["base_id"]), "ghost_of_the_well", "ghost_of_the_well resolves")
	assert_eq(String(v_g["family"]), "brass", "unique ghost_of_the_well uses brass frame")
	assert_true(not bool(v_g["has_art"]), "ghost_of_the_well gracefully uses fallback art")


func test_spell_card_instantiation_live_refresh_and_orbs() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var holder := Control.new()
	tree.root.add_child(holder)

	var sp: Dictionary = MarbleCards.as_spell("spark", 1)
	sp["live_text"] = true
	var card: SpellCard = SpellCard.make(sp)
	holder.add_child(card)
	assert_eq(card.custom_minimum_size, Vector2(SpellCard.W, SpellCard.H), "3:4 portrait size 180x240")
	assert_eq(card.live_orbs().size(), 1, "Spark has 1 live orb")

	# Live combat boost pulse
	card.spell["desc"] = "Deal 9 damage. Repeatable 2."
	card.pulse_numbers(Color(1.0, 0.7, 0.2))
	assert_eq(String(((card._view["slots"] as Array)[0] as Dictionary)["value"]), "9", "pulse_numbers updates live stat badge")

	# Durability card & fill update
	var sp_dur: Dictionary = MarbleCards.as_spell("steam_gun", 1)
	var card_d: SpellCard = SpellCard.make(sp_dur)
	card_d.durability_max = 2
	card_d.durability_left = 1
	holder.add_child(card_d)
	assert_true(bool(card_d._view["has_dur"]), "Steam Gun detected as durability card")
	assert_near(card_d._tube_left.target_fill, 0.5, 0.01, "Durability 1/2 sets left glass tube fill to 50%")

	holder.free()


func test_card_tube_vfx_assignments_and_persistence() -> void:
	var orig_path: String = CardTubeVfx.get_config_path()
	var tmp_path: String = "user://test_card_tube_vfx.json"
	_cleanup_tmp(tmp_path)
	CardTubeVfx.set_config_path(tmp_path)

	assert_eq(CardTubeVfx.all_presets().size(), 18, "CardTubeVfx exposes all 18 VFX Test presets")
	assert_eq(CardTubeVfx.resolve_tube_vfx("steam_gun", "Offensive", true, false, false, "left"), "astral_rift", "default durability role resolves")
	assert_eq(CardTubeVfx.resolve_tube_vfx("geyser", "Offensive", false, true, false, "right"), "gilded_void", "default charge role resolves")
	assert_eq(CardTubeVfx.resolve_tube_vfx("spark", "Offensive", false, false, true, "right"), "solar_flame_jet", "default awake role resolves")

	# Override role, category, and per-card and verify precedence + reload persistence
	CardTubeVfx.set_role_vfx("durability_left", "emerald_stream")
	CardTubeVfx.set_category_vfx("Defensive", "left", "hydro_wave_jet")
	CardTubeVfx.set_card_vfx("spark", "left", "crimson_core")
	CardTubeVfx.set_card_vfx("spark", "right", "void_oblivion_bolt")

	CardTubeVfx.reload()
	assert_eq(CardTubeVfx.resolve_tube_vfx("steam_gun", "Offensive", true, false, false, "left"), "emerald_stream", "saved role persists")
	assert_eq(CardTubeVfx.resolve_tube_vfx("ocean", "Defensive", false, false, false, "left"), "hydro_wave_jet", "saved category override persists")
	assert_eq(CardTubeVfx.resolve_tube_vfx("spark", "Offensive", false, false, false, "left"), "crimson_core", "per-card left override wins")
	assert_eq(CardTubeVfx.resolve_tube_vfx("spark", "Offensive", false, false, true, "right"), "void_oblivion_bolt", "per-card right override wins over awake role")

	CardTubeVfx.set_card_vfx("spark", "left", "")
	assert_eq(CardTubeVfx.resolve_tube_vfx("spark", "Offensive", false, false, false, "left"), "", "clearing per-card override restores fallback")

	_cleanup_tmp(tmp_path)
	CardTubeVfx.set_config_path(orig_path)
	var live_json: String = FileAccess.get_file_as_string("res://data/card_tube_vfx.json")
	assert_true(live_json.begins_with("{\n\t\"roles\":") and not live_json.contains("void_oblivion_bolt"), "test never touches res://data/card_tube_vfx.json")


func test_marble_cards_balance_override_and_hot_reload() -> void:
	var orig_bal: String = MarbleCards.get_balance_path()
	var tmp_bal: String = "user://test_spell_balance.json"
	_cleanup_tmp(tmp_bal)

	var override_payload := {
		"version": 1,
		"cards": {
			"spark": {
				"n": "Spark",
				"p": "FA",
				"rarity": "rare",
				"t": true,
				"power": false,
				"eph": false,
				"shorten": false,
				"L": [
					{"d": 6, "rep": 3},
					{"d": 9, "rep": 3},
					{"d": 13, "rep": 99},
				],
				"texts": [
					"Deal 6 damage. Repeatable 3.",
					"Deal 9 damage. Repeatable 3.",
					"Deal 13 damage. Repeatable INF.",
				],
			}
		}
	}
	var f := FileAccess.open(tmp_bal, FileAccess.WRITE)
	f.store_string(JSON.stringify(override_payload))
	f.close()

	MarbleCards.set_balance_path(tmp_bal)
	var c0: Dictionary = MarbleCards.card("spark", 0)
	var c2: Dictionary = MarbleCards.card("spark", 2)
	assert_eq(String(c0["pattern"]), "FA", "balance override updates pattern F -> FA")
	assert_eq(String(c0["rarity"]), "rare", "balance override updates rarity common -> rare")
	assert_eq(typeof((c0["p"] as Dictionary)["d"]), TYPE_INT, "JSON float sanitized to TYPE_INT")
	assert_eq(int((c0["p"] as Dictionary)["d"]), 6, "balance override updates Lv0 damage 3 -> 6")
	assert_eq(int((c2["p"] as Dictionary)["rep"]), 99, "balance override updates Lv2 rep -> 99")
	assert_eq(String(c2["text"]), "Deal 13 damage. Repeatable INF.", "balance override updates Lv2 text")

	# Verify live SpellCard.reload_from_studio() picks up updated pattern & text
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var holder := Control.new()
	tree.root.add_child(holder)
	var sp: Dictionary = MarbleCards.as_spell("spark", 0)
	var card: SpellCard = SpellCard.make(sp)
	holder.add_child(card)
	assert_eq(card.live_orbs().size(), 2, "overridden Spark starts with 2 orbs (FA)")

	# Restore original balance path and hot-reload the live card
	MarbleCards.set_balance_path(orig_bal)
	card.reload_from_studio()
	assert_eq(card.live_orbs().size(), 1, "reload_from_studio restores live card orbs to 1 (F)")
	assert_eq(int((MarbleCards.card("spark", 0)["p"] as Dictionary)["d"]), 3, "restoring balance path restores base damage 3")

	holder.free()
	_cleanup_tmp(tmp_bal)


func test_spell_card_hover_no_border_durability_rift_and_charge_emerald() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var holder := Control.new()
	tree.root.add_child(holder)

	# 1. Hover border removed (SpellCard._Edge and Wiggle halo on SpellCard)
	var sp_hover: Dictionary = MarbleCards.as_spell("spark", 0)
	var c_hover: SpellCard = SpellCard.make(sp_hover)
	holder.add_child(c_hover)
	var wig: Wiggle = Wiggle.attach(c_hover)
	c_hover._on_hover(true)
	c_hover._lean(0.2)
	assert_near(c_hover._edge.on, 0.0, 0.001, "Hovered SpellCard keeps code-drawn _Edge off")
	assert_true(is_instance_valid(c_hover._zoom), "Hover spawns magnified copy")
	if is_instance_valid(c_hover._zoom):
		c_hover._zoom._lean(0.2)
		assert_near(c_hover._zoom._edge.on, 0.0, 0.001, "Hovered zoom copy keeps code-drawn _Edge off")
	assert_true(Wiggle._is_spell_card_node(c_hover), "Wiggle recognizes SpellCard to skip border halo")
	wig._process(0.1)
	c_hover.drop_zoom()

	# 2. Durability cracks (PuppetShatter power diagram + Astral Rift) widen on each loss + grayscale at 0
	var sp_dur: Dictionary = MarbleCards.as_spell("steam_gun", 2)  # Durability 3
	var c_dur: SpellCard = SpellCard.make(sp_dur)
	c_dur.durability_max = 3
	c_dur.durability_left = 3
	holder.add_child(c_dur)
	c_dur.size = Vector2(SpellCard.W, SpellCard.H)
	c_dur.refresh()
	assert_true(not c_dur._dur_rift.visible, "Full durability (3/3) shows no cracks")
	assert_true(not c_dur._gray_overlay.visible, "Full durability (3/3) is not grayscale")

	c_dur.durability_left = 2
	c_dur.refresh()
	assert_true(c_dur._dur_rift.visible, "Losing 1 durability (2/3) shows Astral Rift cracks")
	var w1: float = c_dur._dur_rift.crack_width
	assert_true(w1 > 0.0, "Crack width > 0 after losing 1 durability")
	assert_true(not c_dur._gray_overlay.visible, "Still colored at 2/3 durability")

	c_dur.durability_left = 1
	c_dur.refresh()
	var w2: float = c_dur._dur_rift.crack_width
	assert_true(w2 > w1, "Crack widens when durability drops 2 -> 1")
	assert_true(not c_dur._gray_overlay.visible, "Still colored at 1/3 durability")

	c_dur.durability_left = 0
	c_dur.state = "broken"
	c_dur.refresh()
	var w3: float = c_dur._dur_rift.crack_width
	assert_true(w3 > w2, "Crack widens further when durability hits 0")
	assert_true(c_dur._gray_overlay.visible, "Depleted durability card turns black-and-white")
	assert_eq(c_dur.modulate, Color.WHITE, "Root modulate stays WHITE so Astral Rift VFX keeps full color")

	# 3. Charge Emerald Stream border intensity (0.3 .. 1.0) & max charge orange blink
	assert_near(CardVfxOverlays.compute_charge_intensity(0, 3), 0.0, 0.001, "0 charges -> 0 intensity")
	assert_near(CardVfxOverlays.compute_charge_intensity(1, 3), 0.3, 0.001, "At 3 Charges: 1 charge -> 0.3")
	assert_near(CardVfxOverlays.compute_charge_intensity(2, 3), 1.0, 0.001, "At 3 Charges: 2 charges (max) -> 1.0")
	assert_near(CardVfxOverlays.compute_charge_intensity(1, 4), 0.3, 0.001, "At 4 Charges: 1 charge -> 0.3")
	assert_near(CardVfxOverlays.compute_charge_intensity(2, 4), 0.65, 0.001, "At 4 Charges: 2 charges (mid) -> 0.65")
	assert_near(CardVfxOverlays.compute_charge_intensity(3, 4), 1.0, 0.001, "At 4 Charges: 3 charges (max) -> 1.0")
	assert_near(CardVfxOverlays.compute_charge_intensity(1, 2), 1.0, 0.001, "At 2 Charges: 1 charge (ready) -> 1.0")

	var sp_chg: Dictionary = MarbleCards.as_spell("geyser", 0)  # At 3 Charges
	var c_chg: SpellCard = SpellCard.make(sp_chg)
	c_chg.charge_at = 3
	c_chg.charge_count = 0
	holder.add_child(c_chg)
	c_chg.refresh()
	assert_true(not c_chg._charge_border.visible, "0 charges hides Emerald Stream border")
	assert_true(not c_chg.is_max_charge(), "0 charges is not max charge")

	c_chg.charge_count = 1
	c_chg.refresh()
	assert_true(c_chg._charge_border.visible, "1 charge shows Emerald Stream border")
	assert_near(c_chg._charge_border.glow_intensity, 0.3, 0.001, "1/3 charge sets Emerald Stream glow intensity to 0.3")
	assert_true(not c_chg.is_max_charge(), "1/3 charge is not max charge")

	c_chg.charge_count = 2
	c_chg.refresh()
	assert_near(c_chg._charge_border.glow_intensity, 1.0, 0.001, "2/3 charge (ready) sets glow intensity to 1.0")
	assert_true(c_chg.is_max_charge(), "2/3 charge enters max charge ready state")
	c_chg._process(0.15)
	assert_true(c_chg._canvas.modulate.r > c_chg._canvas.modulate.b + 0.1, "Max charge pulses card orange")

	holder.free()
