extends TestCase
## Regression tests for VfxTestScreen: verifies 5 existing EnergyPillar entries come first,
## 13 new stylized VFXs (ProjectileVfx, ExplosionVfx, LightningVfx) follow directly after,
## dynamic parameter sliders rebuild cleanly per VFX family, and auto-save/reset persist safely.


func _cleanup_test_file(path: String) -> void:
	var gpath: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(gpath):
		DirAccess.remove_absolute(gpath)


func test_vfx_order_sliders_and_persistence() -> void:
	var orig_path: String = EnergyPillar.params_file
	var tmp_path: String = "user://test_vfx_test_params.json"
	_cleanup_test_file(tmp_path)
	EnergyPillar.params_file = tmp_path

	var screen := VfxTestScreen.new()
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(screen)

	assert_eq(screen.entry_count(), 21, "VfxTestScreen has 5 pillars + 7 projectiles + 3 explosions + 3 lightning + 3 crafted pro")

	# Verify exact order: 0..4 pillars, 5..11 projectiles, 12..14 explosions, 15..17 lightning, 18..20 crafted
	for i in 5:
		assert_eq(String(screen.get_entry(i)["kind"]), "pillar", "entry %d stays EnergyPillar" % i)
	for i in range(5, 12):
		assert_eq(String(screen.get_entry(i)["kind"]), "projectile", "entry %d is ProjectileVfx" % i)
	for i in range(12, 15):
		assert_eq(String(screen.get_entry(i)["kind"]), "explosion", "entry %d is ExplosionVfx" % i)
	for i in range(15, 18):
		assert_eq(String(screen.get_entry(i)["kind"]), "lightning", "entry %d is LightningVfx" % i)
	for i in range(18, 21):
		assert_eq(String(screen.get_entry(i)["kind"]), "crafted", "entry %d is CraftedVfx" % i)

	# Click every VFX and verify sliders match the active family's PARAM_SPECS
	for i in screen.entry_count():
		screen._select_vfx(i)
		var kind: String = String(screen.get_entry(i)["kind"])
		var expected_specs: Array[Dictionary] = screen._specs_for_kind(kind)
		assert_eq(screen._sliders.size(), expected_specs.size(), "slider count matches specs for idx %d (%s)" % [i, kind])
		for spec in expected_specs:
			var k: String = String(spec["key"])
			assert_true(screen._sliders.has(k), "slider '%s' exists for idx %d" % [k, i])
		screen._replay_active()

	# Test live parameter editing, auto-save flush, reload on re-select, and Reset on a new VFX (Solar Flame Jet = idx 7)
	screen._select_vfx(7)
	var sl_inten: HSlider = screen._sliders["intensity"]
	sl_inten.value = 1.66
	screen._flush_save()

	# Switch to an Explosion (idx 13), tweak spike_power, switch back to idx 7 and confirm persistence
	screen._select_vfx(13)
	var sl_spike: HSlider = screen._sliders["spike_power"]
	sl_spike.value = 1.75
	screen._flush_save()

	screen._select_vfx(7)
	assert_near(float(screen._active_params["intensity"]), 1.66, 0.005, "saved projectile intensity persists across switch")
	screen._reset_current_params()
	assert_near(float(screen._active_params["intensity"]), 1.20, 0.005, "reset restores Solar Flame Jet default intensity")

	screen._select_vfx(13)
	assert_near(float(screen._active_params["spike_power"]), 1.75, 0.005, "saved explosion spike_power persists across switch")
	screen._reset_current_params()
	assert_near(float(screen._active_params["spike_power"]), 1.20, 0.005, "reset restores Inferno Detonation default spike_power")

	# Test Lightning persistence & reset (Sky Thunder Strike = idx 15)
	screen._select_vfx(15)
	var sl_jag: HSlider = screen._sliders["jaggedness"]
	sl_jag.value = 1.65
	screen._flush_save()
	screen._select_vfx(0)
	screen._select_vfx(15)
	assert_near(float(screen._active_params["jaggedness"]), 1.65, 0.005, "saved lightning jaggedness persists")
	screen._reset_current_params()
	assert_near(float(screen._active_params["jaggedness"]), 1.05, 0.005, "reset restores Sky Thunder Strike default jaggedness")

	# Test CraftedVfx persistence & reset (Inferno Nova Pro = idx 18)
	screen._select_vfx(18)
	var sl_ero: HSlider = screen._sliders["erosion"]
	sl_ero.value = 1.45
	screen._flush_save()
	screen._select_vfx(0)
	screen._select_vfx(18)
	assert_near(float(screen._active_params["erosion"]), 1.45, 0.005, "saved crafted erosion persists")
	screen._reset_current_params()
	assert_near(float(screen._active_params["erosion"]), 1.00, 0.005, "reset restores Inferno Nova Pro default erosion")

	screen.free()
	_cleanup_test_file(tmp_path)
	EnergyPillar.params_file = orig_path
