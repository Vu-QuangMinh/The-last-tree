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
