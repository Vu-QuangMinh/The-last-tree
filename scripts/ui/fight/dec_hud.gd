class_name DecHud
extends RefCounted
## The December HUD console (themes "dec_1" .. "dec_8", Dec 1 .. Dec 8): laid out directly from
## assets/Workplace/December HUD.pdf (pages 2 & 3, 1920 x 1080 = 1 pt per design px), using the
## 8 painted asset packs in assets/Puppet/UI/Dec1/ .. Dec8/ (DecArt).

const LEFT_PANEL := Rect2(0.0, 776.0, 944.5, 304.0)
const RIGHT_PANEL := Rect2(939.0, 776.0, 981.0, 304.0)
const CARD_SLOT_X0 := 16.85
const CARD_SLOT_Y := 820.5
const CARD_SLOT_STEP := 182.50
const CARD_SLOT_SIZE := Vector2(177.9, 235.8)
const CHANT_STRIP := Rect2(1015.4, 799.8, 554.2, 60.7)
const BAG_TRAY := Rect2(1015.5, 862.7, 553.5, 62.1)
const TICKET_BOX := Rect2(957.8, 934.9, 254.8, 65.6)
const ART_SLOT_X0 := 958.2
const ART_SLOT_Y := 1008.6
const ART_SLOT_STEP := 64.26
const ART_SLOT_SIZE := Vector2(62.2, 62.2)
const MENU_ACT_BAR := Rect2(1614.8, 1017.7, 288.0, 43.8)
const MENU_CAP_RECT := Rect2(1614.8, 1017.7, 79.5, 43.8)

## Per-theme Slot Machine geometry (screen px, measured 1:1 from each option_1..8 asset pack).
const MACHINE_SPECS := {
	1: {
		"body": Rect2(1701.21, 806.18, 177.88, 134.82),
		"funnel": Rect2(1814.5, 773.59, 47.29, 42.35),
		"reel_x": [1723.8, 1767.66, 1811.52],
		"reel_y": 855.59,
		"reel_size": Vector2(42.86, 43.76),
		"lamp_x": [1723.09, 1742.3, 1761.51, 1780.72, 1799.93, 1819.14, 1838.36, 1857.57],
		"lamp_y": 833.36,
		"lamp_size": Vector2(14.2, 14.2),
		"lever_ball": Rect2(1875.59, 828.07, 18.35, 17.65),
		"lever_stick": Rect2(1880.53, 844.3, 8.47, 52.24),
		"lever_hub": Rect2(1876.3, 894.42, 25.41, 28.94),
		"lever_pivot": Vector2(1884.42, 909.59),
	},
	2: {
		"body": Rect2(1701.58, 803.14, 176.43, 137.86),
		"funnel": Rect2(1815.5, 787.28, 44.29, 17.86),
		"reel_x": [1728.01, 1770.72, 1813.43],
		"reel_y": 856.0,
		"reel_size": Vector2(41.71, 42.14),
		"lamp_x": [1723.28, 1742.34, 1761.39, 1780.44, 1799.5, 1818.55, 1837.61, 1856.66],
		"lamp_y": 832.43,
		"lamp_size": Vector2(14.2, 14.2),
		"lever_ball": Rect2(1882.24, 827.43, 18.57, 17.14),
		"lever_stick": Rect2(1887.95, 844.57, 7.14, 52.14),
		"lever_hub": Rect2(1875.81, 891.0, 31.43, 33.57),
		"lever_pivot": Vector2(1891.17, 908.14),
	},
	3: {
		"body": Rect2(1701.21, 813.94, 177.88, 127.06),
		"funnel": Rect2(1725.92, 782.76, 128.47, 33.18),
		"funnel_mouth_x": 1838.0,
		"reel_x": [1723.8, 1766.02, 1808.24],
		"reel_y": 855.59,
		"reel_size": Vector2(41.22, 43.06),
		"lamp_x": [1723.09, 1742.3, 1761.51, 1780.72, 1799.93, 1819.14, 1838.36, 1857.57],
		"lamp_y": 839.7,
		"lamp_size": Vector2(14.2, 14.2),
		"lever_ball": Rect2(1875.59, 826.64, 19.06, 17.65),
		"lever_stick": Rect2(1879.83, 844.29, 10.59, 50.12),
		"lever_hub": Rect2(1876.3, 895.82, 26.12, 27.53),
		"lever_pivot": Vector2(1885.12, 909.59),
	},
	4: {
		"body": Rect2(1701.21, 813.24, 177.88, 127.76),
		"funnel": Rect2(1815.0, 791.95, 46.59, 23.29),
		"reel_x": [1723.8, 1766.02, 1808.24],
		"reel_y": 855.59,
		"reel_size": Vector2(41.22, 43.06),
		"lamp_x": [1723.09, 1742.3, 1761.51, 1780.72, 1799.93, 1819.14, 1838.36, 1857.57],
		"lamp_y": 838.3,
		"lamp_size": Vector2(14.2, 14.2),
		"lever_ball": Rect2(1875.59, 827.36, 19.06, 17.65),
		"lever_stick": Rect2(1880.53, 844.3, 8.47, 49.41),
		"lever_hub": Rect2(1876.3, 893.0, 25.41, 29.65),
		"lever_pivot": Vector2(1884.76, 907.83),
	},
	5: {
		"body": Rect2(1701.58, 804.57, 177.14, 136.43),
		"funnel": Rect2(1815.5, 787.28, 44.29, 19.29),
		"reel_x": [1723.72, 1767.86, 1812.0],
		"reel_y": 856.71,
		"reel_size": Vector2(43.14, 42.86),
		"lamp_x": [1723.37, 1742.5, 1761.63, 1780.76, 1799.89, 1819.02, 1838.15, 1857.29],
		"lamp_y": 832.78,
		"lamp_size": Vector2(14.2, 14.2),
		"lever_ball": Rect2(1875.22, 827.43, 17.86, 17.86),
		"lever_stick": Rect2(1880.22, 844.57, 7.86, 50.71),
		"lever_hub": Rect2(1875.93, 894.57, 25.71, 28.57),
		"lever_pivot": Vector2(1884.15, 908.86),
	},
	6: {
		"body": Rect2(1701.21, 803.35, 177.88, 137.65),
		"funnel": Rect2(1815.0, 786.29, 45.88, 19.06),
		"reel_x": [1728.03, 1769.07, 1810.11],
		"reel_y": 857.0,
		"reel_size": Vector2(40.04, 40.24),
		"lamp_x": [1723.09, 1742.3, 1761.51, 1780.72, 1799.93, 1819.14, 1838.36, 1857.57],
		"lamp_y": 832.64,
		"lamp_size": Vector2(14.2, 14.2),
		"lever_ball": Rect2(1882.54, 826.64, 18.35, 18.35),
		"lever_stick": Rect2(1886.77, 845.0, 9.18, 50.82),
		"lever_hub": Rect2(1876.89, 885.23, 31.06, 43.76),
		"lever_pivot": Vector2(1891.36, 908.17),
	},
	7: {
		"body": Rect2(1701.21, 804.06, 177.88, 136.94),
		"funnel": Rect2(1813.5, 774.3, 50.12, 31.76),
		"reel_x": [1723.8, 1767.66, 1811.52],
		"reel_y": 855.59,
		"reel_size": Vector2(42.86, 43.06),
		"lamp_x": [1723.09, 1742.3, 1761.51, 1780.72, 1799.93, 1819.14, 1838.36, 1857.57],
		"lamp_y": 834.77,
		"lamp_size": Vector2(14.2, 14.2),
		"lever_ball": Rect2(1875.59, 827.36, 18.35, 17.65),
		"lever_stick": Rect2(1881.24, 844.3, 7.06, 50.12),
		"lever_hub": Rect2(1876.3, 892.3, 25.41, 30.35),
		"lever_pivot": Vector2(1884.42, 908.17),
	},
	8: {
		"body": Rect2(1700.86, 802.65, 178.59, 138.35),
		"funnel": Rect2(1814.0, 766.53, 48.0, 38.12),
		"reel_x": [1723.45, 1765.67, 1807.89],
		"reel_y": 854.89,
		"reel_size": Vector2(41.22, 43.06),
		"lamp_x": [1722.83, 1742.11, 1761.4, 1780.69, 1799.98, 1819.27, 1838.55, 1857.84],
		"lamp_y": 831.94,
		"lamp_size": Vector2(14.2, 14.2),
		"lever_ball": Rect2(1881.49, 825.24, 19.06, 19.76),
		"lever_stick": Rect2(1885.72, 844.3, 9.18, 51.53),
		"lever_hub": Rect2(1876.55, 885.24, 31.76, 41.65),
		"lever_pivot": Vector2(1890.31, 907.47),
	},
}


## Exact screen coordinates for the active December HUD theme's Slot Machine.
static func machine_spec() -> Dictionary:
	var idx := UiSkin.dec_index()
	if MACHINE_SPECS.has(idx):
		return MACHINE_SPECS[idx] as Dictionary
	return MACHINE_SPECS[1] as Dictionary


## Applies December HUD Page 2 coordinates onto NewUiLayout (called from NewUiLayout.use).
static func apply() -> void:
	var L = NewUiLayout
	# Bag row tray: 1015.5..1569.0, center y = 893.8 (BAG_AT.y + PuppetLayout.AXIS_Y 45.0 = 893.8)
	L.BAG_AT = Vector2(1006.0, 848.8)
	L.MOUTH_X = 539.0
	L.REST_END = 534.0
	L.TUBE_AT = Vector2(545.0, -4.0)
	L.TUBE_CLAMP_AT = Vector2(539.0, -4.0)
	L.MACHINE_SCALE = 1.0
	L.MACHINE_POS = Vector2.ZERO
	# Active Chant row: 10 cups centered at x = 1044.97 + i * 54.99, y = 830.11
	L.CHANT_AT = Vector2(-5.13, -63.39)
	L.RING_PX = 48.0
	L.RING_STEP = 54.99
	# CHANT on top (screen 1582.0, 802.5), CLEAR/PASS directly below (screen 1582.0, 866.2)
	L.BTN_CHANT = Rect2(581.13, 17.09, 99.5, 55.0)
	L.BTN_PASS = Rect2(581.13, 80.79, 99.5, 55.0)
	L.BTN_CLEAR = L.BTN_PASS
	# Status/Debuff icons above the HP bar; HP circular medallion + long pill tube
	L.DEBUFF_AT = Vector2(1318.0, 913.0)
	L.DEBUFF_STEP = 31.0
	L.DEBUFF_PX = 28.0
	L.DEBUFF_COLS = 17
	L.HP_BAR = Rect2(1317.5, 946.1, 550.6, 43.1)
	L.HP_FILL = Rect2(5.4, 5.6, 539.8, 32.0)
	L.HP_CAP = Rect2(-84.9, -10.9, 65.0, 65.0)
	# Tickets / Bottles inside the middle-left box (957.8, 934.9, 254.8 x 65.6)
	L.BOTTLE_AT = Vector2(960.0, 938.7)
	L.BOTTLE_CELL = Vector2(50.0, 58.0)
	# 10 Artifact slots along bottom-left of Right panel; MENU cap + Act/Floor/Turn bar on bottom-right
	L.ART_AT = Vector2(ART_SLOT_X0, ART_SLOT_Y)
	L.ART_CELL = Vector2(ART_SLOT_STEP, ART_SLOT_SIZE.y)
	L.ART_COLS = 10
	L.ART_PX = 48.0
	L.MENU_BTN = Rect2(1617.2, 1019.9, 75.7, 39.4)
	L.ACT_TEXT = Rect2(1696.0, 1023.2, 198.0, 32.8)
	# 5 portrait Spell Cards centered on the 5 card slots of Left panel
	L.SPELL_CENTER_X = 470.80
	L.SPELL_BOTTOM = 1048.9


static func _pic(ci: Control, tex_name: String, r: Rect2, mod := Color.WHITE) -> void:
	var t := UiSkin.tex(tex_name)
	if t != null:
		ci.draw_texture_rect(t, r, false, mod)


## Draws the complete December HUD console back layer (screen px; ci is NewUiLayout.Back).
static func draw_back(ci: Control, debuffs: int, menu_state := 0) -> void:
	_pic(ci, "dec_left_panel", LEFT_PANEL)
	_pic(ci, "dec_right_panel", RIGHT_PANEL)
	var card_slot := UiSkin.tex("dec_card_slot")
	if card_slot != null:
		for i in 5:
			ci.draw_texture_rect(card_slot, Rect2(Vector2(CARD_SLOT_X0 + i * CARD_SLOT_STEP, CARD_SLOT_Y), CARD_SLOT_SIZE), false)
	_pic(ci, "dec_chant_strip", CHANT_STRIP)
	_pic(ci, "dec_bag_tray", BAG_TRAY)
	_pic(ci, "dec_ticket_box", TICKET_BOX)
	for i in NewUiLayout.ART_COLS:
		var slot_tex := UiSkin.tex("dec_art_slot_%d" % i)
		if slot_tex != null:
			ci.draw_texture_rect(slot_tex, Rect2(Vector2(ART_SLOT_X0 + i * ART_SLOT_STEP, ART_SLOT_Y), ART_SLOT_SIZE), false)
	_pic(ci, "dec_menu_act_bar", MENU_ACT_BAR)
	if menu_state != 0:
		var mod: Color = Color(1.22, 1.18, 1.10) if menu_state == 1 else Color(0.72, 0.70, 0.68)
		_pic(ci, "dec_menu_cap", MENU_CAP_RECT, mod)
	var rows := maxi(1, ceili(debuffs / float(NewUiLayout.DEBUFF_COLS)))
	var ring_tex := UiSkin.tex("carnival_debuff_ring")
	for k in debuffs:
		var at := NewUiLayout.debuff_slot(k, rows)
		if ring_tex != null:
			ci.draw_texture_rect(ring_tex, Rect2(at, Vector2.ONE * NewUiLayout.DEBUFF_PX), false)
		else:
			ci.draw_arc(at + Vector2.ONE * NewUiLayout.DEBUFF_PX / 2.0, NewUiLayout.DEBUFF_PX / 2.0, 0.0, TAU, 32, Color(0.88, 0.68, 0.3, 0.65), 1.5, true)
