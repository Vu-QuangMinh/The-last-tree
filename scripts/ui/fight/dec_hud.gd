class_name DecHud
extends RefCounted
## The December HUD console (themes "dec_1" .. "dec_9", Dec 1 .. Dec 9): laid out from
## assets/Workplace/December HUD.pdf (Dec 1..8) and assets/Workplace/HUD Dec 9.pdf (Dec 9),
## using the painted asset packs in assets/Puppet/UI/Dec1/ .. Dec9/ (DecArt).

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

## Dec 9 wooden HUD layout (assets/Workplace/HUD Dec 9.pdf, page 2, 1920 x 1080).
const D9_LEFT_PANEL := Rect2(0.0, 775.0, 625.0, 305.0)
const D9_RIGHT_PANEL := Rect2(624.0, 670.0, 1296.0, 410.0)
const D9_ARC_BG := Rect2(502.5, 710.0, 1540.0, 558.5)
const D9_LIGHT_STRING := Rect2(19.0, 776.0, 587.0, 26.0)
const D9_TOP_MENU := Rect2(495.5, 719.0, 94.5, 48.0)
const D9_CARD_SLOT_X0 := 654.4
const D9_CARD_SLOT_Y := 708.6
const D9_CARD_SLOT_STEP := 255.05
const D9_CARD_SLOT_SIZE := Vector2(216.0, 352.1)
const D9_CHANT_STRIP := Rect2(18.4, 801.6, 575.1, 57.4)
const D9_BAG_TRAY := Rect2(18.4, 869.6, 575.1, 57.4)
const D9_TICKET_BOX := Rect2(18.4, 937.7, 315.6, 60.4)
const D9_ART_SLOT_X0 := 18.4
const D9_ART_SLOT_Y := 1010.5
const D9_ART_SLOT_STEP := 64.25
const D9_ART_SLOT_SIZE := Vector2(58.6, 58.6)
const D9_MENU_ACT_BAR := Rect2(355.6, 1019.0, 237.9, 41.4)
const D9_MENU_CAP_RECT := Rect2(355.6, 1019.0, 75.7, 41.4)

## Dec 9 arc wooden HUD layout (assets/Workplace/HUD Dec 9.pdf, page 4, 1920 x 1080).
const D9A_LEFT_PANEL := Rect2(0.0, 777.9, 627.4, 302.1)
const D9A_ARC_BG := Rect2(676.7, 696.9, 1243.3, 450.5)
const D9A_TUBE := Rect2(30.5, 694.5, 114.8, 210.0)
const D9A_CHANT_STRIP := Rect2(27.3, 803.9, 572.9, 57.7)
const D9A_CHANT_X0 := 161.6  # measured exact center x of hole[0] in dec_chant_strip.png
const D9A_CHANT_CY := 831.4  # measured exact center y of the 6 chant holes
const D9A_CHANT_STEP := 60.54  # measured exact center-to-center spacing of the 6 chant holes
const D9A_BAG_TRAY := Rect2(25.0, 870.1, 575.1, 57.7)
const D9A_BAG_HOLE_X := 64.0  # center x of the brass outlet hole on the left of bag.png
const D9A_BAG_RIGHT_WALL := 586.0  # inner right edge of the wooden bag channel (screen px)
const D9A_TICKET_BOX := Rect2(25.0, 936.1, 251.5, 60.9)
const D9A_HP_BAR := Rect2(344.5, 944.9, 251.3, 43.2)
const D9A_HP_GLASS_LOCAL := Rect2(3.0, 1.9, 245.3, 39.6)
const D9A_ART_SLOT_X0 := 25.0
const D9A_ART_SLOT_Y := 1008.5
const D9A_ART_SLOT_STEP := 62.925
const D9A_ART_SLOT_SIZE := Vector2(58.7, 58.6)
const D9A_INFO_BOARD := Rect2(370.8, 1011.1, 120.8, 53.4)
const D9A_MENU_BTN := Rect2(521.1, 1013.9, 74.7, 47.8)

## Slot Machine geometry for Theme "Dec 9 arc" (HUD Dec 9.pdf page 4).
const MACHINE_SPEC_DEC9_ARC := {
	"body": Rect2(108.5, 650.8, 179.0, 127.8),
	"funnel": Rect2(233.7, 636.1, 38.4, 15.2),
	"reel_x": [136.4, 177.9, 219.3],
	"reel_y": 693.6,
	"reel_size": Vector2(37.4, 41.1),
	"lamp_x": [129.75, 149.25, 168.75, 188.25, 207.75, 227.25, 246.75, 266.25],
	"lamp_y": 671.95,
	"lamp_size": Vector2(13.5, 13.5),
	"lever_ball": Rect2(284.9, 659.2, 17.4, 17.7),
	"lever_stick": Rect2(290.9, 675.3, 5.4, 56.7),
	"lever_hub": Rect2(287.5, 731.3, 22.3, 24.9),
	"lever_pivot": Vector2(293.6, 743.75),
	"use_lamp_off": true,
}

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
	9: {
		"body": Rect2(20.41, 653.90, 171.68, 121.02),
		"funnel": Rect2(107.0, 636.5, 45.0, 19.0),
		"reel_x": [43.0, 85.7, 128.4],
		"reel_y": 693.5,
		"reel_size": Vector2(40.5, 46.0),
		"lamp_x": [39.18, 58.34, 77.51, 96.67, 115.84, 135.0, 154.17, 173.34],
		"lamp_y": 677.1,
		"lamp_size": Vector2(14.0, 14.0),
		"lever_ball": Rect2(196.0, 667.0, 18.0, 18.0),
		"lever_stick": Rect2(201.5, 684.0, 7.0, 48.0),
		"lever_hub": Rect2(191.0, 728.0, 26.0, 29.0),
		"lever_pivot": Vector2(204.5, 742.5),
	},
}


## Exact screen coordinates for the active December HUD theme's Slot Machine.
static func machine_spec() -> Dictionary:
	if UiSkin.is_dec9_arc():
		return MACHINE_SPEC_DEC9_ARC
	var idx := UiSkin.dec_index()
	if MACHINE_SPECS.has(idx):
		return MACHINE_SPECS[idx] as Dictionary
	return MACHINE_SPECS[1] as Dictionary


## Applies December HUD coordinates onto NewUiLayout (called from NewUiLayout.use).
static func apply() -> void:
	if UiSkin.is_dec9_arc():
		_apply_dec9_arc()
		return
	if UiSkin.is_dec9():
		_apply_dec9()
		return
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


static func _apply_dec9() -> void:
	var L = NewUiLayout
	# Bag row tray: 18.4..593.5, center y = 898.3; left red outlet hole at x = 48.0, resting orbs x = 82..586
	L.BAG_AT = Vector2(63.9, 853.3)
	L.MOUTH_X = -15.9
	L.REST_END = 522.1
	L.TUBE_AT = Vector2(-24.0, -4.0)
	L.TUBE_CLAMP_AT = Vector2(-16.0, -4.0)
	L.MACHINE_SCALE = 1.0
	L.MACHINE_POS = Vector2.ZERO
	# Active Chant row: 6 cups centered at x = 154.03 + i * 60.78, y = 830.27; CLEAR left, CHANT right
	L.CHANT_AT = Vector2(46.03, -67.73)
	L.RING_PX = 43.0
	L.RING_STEP = 60.78
	L.BTN_PASS = Rect2(-87.43, 19.73, 95.5, 50.0)
	L.BTN_CLEAR = L.BTN_PASS
	L.BTN_CHANT = Rect2(384.07, 19.73, 95.5, 50.0)
	# Status/Debuff icons just above HP bar; pill-shaped HP bar on Row 3 right (no medallion)
	L.DEBUFF_AT = Vector2(357.0, 926.0)
	L.DEBUFF_STEP = 25.0
	L.DEBUFF_PX = 22.0
	L.DEBUFF_COLS = 9
	L.HP_BAR = Rect2(355.0, 949.0, 239.0, 38.0)
	L.HP_FILL = Rect2(6.0, 5.5, 227.0, 27.0)
	L.HP_CAP = Rect2(0.0, 0.0, 0.0, 0.0)
	# Tickets / Bottles inside Row 3 left box (18.4, 937.7, 315.6 x 60.4)
	L.BOTTLE_AT = Vector2(26.0, 939.0)
	L.BOTTLE_CELL = Vector2(60.0, 58.0)
	# 5 Artifact slots along Row 4 left; MENU cap + Act/Floor/Turn bar on Row 4 right
	L.ART_AT = Vector2(D9_ART_SLOT_X0, D9_ART_SLOT_Y)
	L.ART_CELL = Vector2(D9_ART_SLOT_STEP, D9_ART_SLOT_SIZE.y)
	L.ART_COLS = 5
	L.ART_PX = 46.0
	L.MENU_BTN = Rect2(355.6, 1020.0, 75.7, 39.4)
	L.ACT_TEXT = Rect2(432.0, 1023.3, 158.0, 32.8)
	# 5 large portrait Spell Cards centered on the 5 card slots of Right panel
	L.SPELL_CENTER_X = D9_CARD_SLOT_X0 + (4.0 * D9_CARD_SLOT_STEP + D9_CARD_SLOT_SIZE.x) / 2.0
	L.SPELL_BOTTOM = 1043.05


static func _apply_dec9_arc() -> void:
	var L = NewUiLayout
	# Bag row tray (bag.png): 25.0..600.1, center y = 898.95; brass outlet hole at x = 58.2
	L.BAG_AT = Vector2(70.5, 853.95)
	L.MOUTH_X = -12.3
	L.REST_END = 522.5
	L.TUBE_AT = Vector2(-24.0, -4.0)
	L.TUBE_CLAMP_AT = Vector2(-16.0, -4.0)
	L.MACHINE_SCALE = 1.0
	L.MACHINE_POS = Vector2.ZERO
	# Active Chant row: 6 recessed wooden holes measured directly from dec_chant_strip.png; larger orbs fill the holes cleanly
	L.CHANT_AT = Vector2(D9A_CHANT_X0 - 44.1 - L.BAG_AT.x, D9A_CHANT_CY - PuppetLayout.RING_CY - L.BAG_AT.y)
	L.RING_PX = 49.0
	L.RING_STEP = D9A_CHANT_STEP
	L.BTN_PASS = Rect2(-83.71, 20.78, 92.2, 47.8)
	L.BTN_CLEAR = L.BTN_PASS
	L.BTN_CHANT = Rect2(386.59, 20.78, 86.7, 47.8)
	# Status/Debuff icons just above HP bar; pill-shaped HP bar with glass capsule overlay
	L.DEBUFF_AT = Vector2(346.0, 922.0)
	L.DEBUFF_STEP = 25.0
	L.DEBUFF_PX = 22.0
	L.DEBUFF_COLS = 9
	L.HP_BAR = D9A_HP_BAR
	L.HP_FILL = Rect2(7.0, 6.0, 237.3, 31.2)
	L.HP_CAP = Rect2(0.0, 0.0, 0.0, 0.0)
	# Tickets inside the 2-slot red ticket board (25.0, 936.1, 251.5 x 60.9)
	L.BOTTLE_AT = D9A_TICKET_BOX.position
	L.BOTTLE_CELL = Vector2(D9A_TICKET_BOX.size.x / float(L.BOTTLE_MAX), D9A_TICKET_BOX.size.y)
	# 5 Artifact slots along Row 4 left (58x58 chip centered in each 58.7x58.6 wooden box, icon centered inside); chalk blackboard in middle; MENU button on Row 4 right
	L.ART_AT = Vector2(D9A_ART_SLOT_X0, D9A_ART_SLOT_Y)
	L.ART_CELL = Vector2(D9A_ART_SLOT_STEP, D9A_ART_SLOT_SIZE.y)
	L.ART_COLS = 5
	L.ART_PX = 58.0
	L.MENU_BTN = D9A_MENU_BTN
	L.ACT_TEXT = Rect2(D9A_INFO_BOARD.position + Vector2(6.0, 4.0), D9A_INFO_BOARD.size - Vector2(12.0, 8.0))
	# Fanned Spell Cards following the upper curve of the red wooden arc backdrop (676.7..1920.0)
	L.SPELL_CENTER_X = D9A_ARC_BG.position.x + D9A_ARC_BG.size.x / 2.0
	L.SPELL_BOTTOM = 1068.0


static func _pic(ci: Control, tex_name: String, r: Rect2, mod := Color.WHITE) -> void:
	var t := UiSkin.tex(tex_name)
	if t != null:
		ci.draw_texture_rect(t, r, false, mod)


## Draws the complete December HUD console back layer (screen px; ci is NewUiLayout.Back).
static func draw_back(ci: Control, debuffs: int, menu_state := 0) -> void:
	if UiSkin.is_dec9_arc():
		_draw_back_dec9_arc(ci, debuffs, menu_state)
		return
	if UiSkin.is_dec9():
		_draw_back_dec9(ci, debuffs, menu_state)
		return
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


static func _draw_back_dec9(ci: Control, debuffs: int, menu_state := 0) -> void:
	var arc := UiSkin.is_dec9_arc()
	if arc:
		_pic(ci, "dec_arc_bg", D9_ARC_BG)
	_pic(ci, "dec_left_panel", D9_LEFT_PANEL)
	if not arc:
		_pic(ci, "dec_right_panel", D9_RIGHT_PANEL)
	_pic(ci, "dec_light_string", D9_LIGHT_STRING)
	var menu_mod: Color = Color.WHITE if menu_state == 0 else (Color(1.22, 1.18, 1.10) if menu_state == 1 else Color(0.72, 0.70, 0.68))
	_pic(ci, "dec_btn_menu", D9_TOP_MENU, menu_mod)
	if not arc:
		var card_slot := UiSkin.tex("dec_card_slot")
		if card_slot != null:
			for i in 5:
				ci.draw_texture_rect(card_slot, Rect2(Vector2(D9_CARD_SLOT_X0 + i * D9_CARD_SLOT_STEP, D9_CARD_SLOT_Y), D9_CARD_SLOT_SIZE), false)
	_pic(ci, "dec_chant_strip", D9_CHANT_STRIP)
	_pic(ci, "dec_bag_tray", D9_BAG_TRAY)
	_pic(ci, "dec_ticket_box", D9_TICKET_BOX)
	var art_slot := UiSkin.tex("dec_art_slot")
	if art_slot != null:
		for i in 5:
			ci.draw_texture_rect(art_slot, Rect2(Vector2(D9_ART_SLOT_X0 + i * D9_ART_SLOT_STEP, D9_ART_SLOT_Y), D9_ART_SLOT_SIZE), false)
	_pic(ci, "dec_menu_act_bar", D9_MENU_ACT_BAR)
	if menu_state != 0:
		_pic(ci, "dec_menu_cap", D9_MENU_CAP_RECT, menu_mod)
	var rows := maxi(1, ceili(debuffs / float(NewUiLayout.DEBUFF_COLS)))
	var ring_tex := UiSkin.tex("carnival_debuff_ring")
	for k in debuffs:
		var at := NewUiLayout.debuff_slot(k, rows)
		if ring_tex != null:
			ci.draw_texture_rect(ring_tex, Rect2(at, Vector2.ONE * NewUiLayout.DEBUFF_PX), false)
		else:
			ci.draw_arc(at + Vector2.ONE * NewUiLayout.DEBUFF_PX / 2.0, NewUiLayout.DEBUFF_PX / 2.0, 0.0, TAU, 32, Color(0.88, 0.68, 0.3, 0.65), 1.5, true)


static func _draw_back_dec9_arc(ci: Control, debuffs: int, menu_state := 0) -> void:
	# 1. Curved brass pipe & red wooden arc behind the left panel and cards
	_pic(ci, "dec_arc_red_board", D9A_ARC_BG)
	_pic(ci, "dec_arc_tube", D9A_TUBE)
	# 2. White wooden left console board
	_pic(ci, "dec_arc_left_panel", D9A_LEFT_PANEL)
	# 3. Rows on the white console board (Chant strip, Bag tray, 2-slot red Ticket box, 5 Artifact slots, Info blackboard, Menu button)
	_pic(ci, "dec_chant_strip", D9A_CHANT_STRIP)
	_pic(ci, "dec_arc_bag", D9A_BAG_TRAY)
	_pic(ci, "dec_arc_ticket_board", D9A_TICKET_BOX)
	var art_slot := UiSkin.tex("dec_art_slot")
	if art_slot != null:
		for i in 5:
			ci.draw_texture_rect(art_slot, Rect2(Vector2(D9A_ART_SLOT_X0 + i * D9A_ART_SLOT_STEP, D9A_ART_SLOT_Y), D9A_ART_SLOT_SIZE), false)
	_pic(ci, "dec_arc_info_board", D9A_INFO_BOARD)
	if menu_state == 2 and UiSkin.tex("dec_arc_menu_btn_press") != null:
		_pic(ci, "dec_arc_menu_btn_press", D9A_MENU_BTN)
	else:
		var menu_mod: Color = Color(1.14, 1.10, 1.04) if menu_state == 1 else Color.WHITE
		_pic(ci, "dec_arc_menu_btn", D9A_MENU_BTN, menu_mod)
	var rows := maxi(1, ceili(debuffs / float(NewUiLayout.DEBUFF_COLS)))
	var ring_tex := UiSkin.tex("carnival_debuff_ring")
	for k in debuffs:
		var at := NewUiLayout.debuff_slot(k, rows)
		if ring_tex != null:
			ci.draw_texture_rect(ring_tex, Rect2(at, Vector2.ONE * NewUiLayout.DEBUFF_PX), false)
		else:
			ci.draw_arc(at + Vector2.ONE * NewUiLayout.DEBUFF_PX / 2.0, NewUiLayout.DEBUFF_PX / 2.0, 0.0, TAU, 32, Color(0.88, 0.68, 0.3, 0.65), 1.5, true)


## 6 colored carnival bulbs hung along a thin black wire following the upper curve of the red wooden arc (Dec 9 arc).
## Placed inside _top_layer (z = 0), strictly behind _spell_row (z = 1) so spell cards always sit over the lights.
class ArcLights extends Control:
	const BULB_XS := [0.135, 0.281, 0.427, 0.573, 0.719, 0.865]
	const WIRE_ANCHORS := [0.035, 0.135, 0.281, 0.427, 0.573, 0.719, 0.865, 0.965]
	const BULB_COLORS := [
		Color(1.0, 0.22, 0.18),   # Red
		Color(1.0, 0.86, 0.24),   # Yellow
		Color(0.28, 1.0, 0.38),   # Green
		Color(0.28, 0.58, 1.0),   # Blue
		Color(0.76, 0.34, 1.0),   # Purple
		Color(1.0, 0.36, 0.74),   # Pink
	]
	const BULB_H := 48.0

	var _t := 0.0
	var _bulbs: Array = []
	var _glows: Array = []
	var _phases: Array = [0.2, 1.7, 3.1, 4.4, 5.6, 2.5]
	var _speeds: Array = [2.1, 2.45, 1.95, 2.3, 2.6, 2.05]
	var _wire_pts := PackedVector2Array()
	var _pin_pts: Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(1920.0, 1080.0)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	static func _arc_rim_point(xn: float, y_offset: float) -> Vector2:
		var r := DecHud.D9A_ARC_BG
		var u := (xn - 0.5) * 2.0
		var yn := 0.49 * u * u + 0.062 * u * u * u * u
		return Vector2(r.position.x + xn * r.size.x, r.position.y + yn * r.size.y + y_offset)

	func _ready() -> void:
		_build_wire()
		_build_bulbs()

	func _build_wire() -> void:
		_wire_pts.clear()
		_pin_pts.clear()
		var anchors: Array = []
		for xn in WIRE_ANCHORS:
			var p := _arc_rim_point(float(xn), 16.0)
			anchors.append(p)
			_pin_pts.append(p)
		for s in anchors.size() - 1:
			var a: Vector2 = anchors[s]
			var b: Vector2 = anchors[s + 1]
			var sag := 10.0 if (s > 0 and s < anchors.size() - 2) else 6.0
			var steps := 10
			for k in steps:
				var f := float(k) / float(steps)
				var p := a.lerp(b, f)
				p.y += sin(f * PI) * sag
				_wire_pts.append(p)
		_wire_pts.append(anchors[anchors.size() - 1])

	func _build_bulbs() -> void:
		var glow_mat := CanvasItemMaterial.new()
		glow_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		var glow_tex := Vfx.glow_tex()
		for i in 6:
			var top_pt := _arc_rim_point(float(BULB_XS[i]), 16.0)
			var tex := UiSkin.tex("dec_arc_bulb_%d" % i)
			var aspect := float(tex.get_width()) / maxf(1.0, float(tex.get_height())) if tex != null else 0.80
			var bsz := Vector2(BULB_H * aspect, BULB_H)
			var bulb_center := top_pt + Vector2(0.0, bsz.y * 0.62)
			# Soft additive colored halo behind/around the glass filament
			var g := TextureRect.new()
			g.texture = glow_tex
			g.material = glow_mat
			g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			g.stretch_mode = TextureRect.STRETCH_SCALE
			var gsz := Vector2(bsz.y * 2.15, bsz.y * 2.15)
			g.size = gsz
			g.pivot_offset = gsz / 2.0
			g.position = bulb_center - gsz / 2.0
			g.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(g)
			_glows.append(g)
			# Painted glass bulb hanging downward from the wire
			var b := TextureRect.new()
			b.texture = tex
			b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			b.stretch_mode = TextureRect.STRETCH_SCALE
			b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			b.size = bsz
			b.pivot_offset = Vector2(bsz.x / 2.0, 2.0)
			b.position = Vector2(top_pt.x - bsz.x / 2.0, top_pt.y - 2.0)
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(b)
			_bulbs.append(b)
		_update_twinkle()

	func _process(d: float) -> void:
		_t += d
		_update_twinkle()

	func _update_twinkle() -> void:
		for i in mini(_bulbs.size(), 6):
			var ph: float = float(_phases[i])
			var sp: float = float(_speeds[i])
			var wave: float = 0.65 * sin(_t * sp + ph) + 0.35 * sin(_t * sp * 1.73 + ph * 2.1)
			var k: float = clampf(0.55 + 0.45 * wave, 0.12, 1.0)
			var col: Color = BULB_COLORS[i]
			var b: TextureRect = _bulbs[i] as TextureRect
			if b != null:
				var br := lerpf(0.76, 1.18, k)
				b.self_modulate = Color(br, br, br, 1.0).lerp(Color(col.r * 1.25, col.g * 1.25, col.b * 1.25, 1.0), 0.18 * k)
			var g: TextureRect = _glows[i] as TextureRect
			if g != null:
				g.modulate = Color(col.r, col.g, col.b, lerpf(0.22, 0.72, k))
				g.scale = Vector2.ONE * lerpf(0.86, 1.15, k)

	func _draw() -> void:
		if _wire_pts.size() >= 2:
			draw_polyline(_wire_pts, Color(0.05, 0.04, 0.04, 0.94), 2.4, true)
			var hi := PackedVector2Array()
			for p in _wire_pts:
				hi.append(p + Vector2(0.0, -0.7))
			draw_polyline(hi, Color(0.24, 0.20, 0.18, 0.35), 1.0, true)
		for p: Vector2 in _pin_pts:
			draw_circle(p, 2.8, Color(0.06, 0.05, 0.04, 0.95))
			draw_circle(p + Vector2(0.0, -0.6), 1.2, Color(0.72, 0.56, 0.28, 0.8))


## Gentle levitating float & sway wrapper for each fanned spell card in Theme "Dec 9 arc".
class ArcFloat extends Control:
	var base_pos := Vector2.ZERO
	var base_rot := 0.0
	var phase := 0.0
	var speed := 1.6
	var bob_y := 6.5
	var drift_x := 2.2
	var sway_rad := deg_to_rad(1.35)
	var card: SpellCard
	var _t := 0.0
	var _weight := 1.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		_t += d
		var calm: bool = card != null and is_instance_valid(card) and (card._hover or card.aiming or card.state == "broken")
		_weight = lerpf(_weight, 0.0 if calm else 1.0, clampf(d * 8.0, 0.0, 1.0))
		var dy: float = sin(_t * speed + phase) * bob_y * _weight
		var dx: float = cos(_t * speed * 0.53 + phase * 1.3) * drift_x * _weight
		var dr: float = sin(_t * speed * 0.72 + phase + 1.05) * sway_rad * _weight
		position = base_pos + Vector2(dx, dy)
		rotation = base_rot + dr


## Translucent glass display lids covering the 5 square artifact cases on Dec 9 arc (drawn over ArtifactBar, ignoring mouse).
class ArtifactGlassLids extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(1920.0, 1080.0)
		z_index = 4

	func _draw() -> void:
		for i in 5:
			var box := Rect2(
				Vector2(DecHud.D9A_ART_SLOT_X0 + float(i) * DecHud.D9A_ART_SLOT_STEP, DecHud.D9A_ART_SLOT_Y),
				DecHud.D9A_ART_SLOT_SIZE
			)
			# Inner glass pane nestled cleanly inside the carved wooden square bezel
			var g := box.grow(-4.5)
			var r := 5.0
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.84, 0.94, 1.0, 0.085)
			sb.border_color = Color(0.92, 0.97, 1.0, 0.34)
			sb.set_border_width_all(1)
			sb.set_corner_radius_all(int(r))
			sb.anti_aliasing = true
			draw_style_box(sb, g)
			# Soft dark inner lip shadow at the bottom edge of the glass lid
			draw_line(
				Vector2(g.position.x + r, g.end.y - 1.0),
				Vector2(g.end.x - r, g.end.y - 1.0),
				Color(0.05, 0.08, 0.12, 0.28), 1.6, true
			)
			# Crisp specular highlight along top & left bevel of the glass lid
			draw_line(
				Vector2(g.position.x + r, g.position.y + 1.0),
				Vector2(g.end.x - r, g.position.y + 1.0),
				Color(1.0, 1.0, 1.0, 0.44), 1.4, true
			)
			draw_line(
				Vector2(g.position.x + 1.0, g.position.y + r),
				Vector2(g.position.x + 1.0, g.end.y - r),
				Color(0.96, 0.99, 1.0, 0.28), 1.2, true
			)
			# Diagonal glass sheen bands clipped neatly inside the glass pane
			var clip := PackedVector2Array([
				g.position + Vector2(1.5, 1.5),
				Vector2(g.end.x - 1.5, g.position.y + 1.5),
				g.end - Vector2(1.5, 1.5),
				Vector2(g.position.x + 1.5, g.end.y - 1.5),
			])
			_draw_sheen_band(clip, g, 0.16, 0.44, Color(1.0, 1.0, 1.0, 0.17))
			_draw_sheen_band(clip, g, 0.50, 0.60, Color(1.0, 1.0, 1.0, 0.24))
			_draw_sheen_band(clip, g, 0.78, 0.86, Color(0.88, 0.96, 1.0, 0.09))
			# Tiny brass lid hinge / clasp dot at top center of the frame
			var hinge := Vector2(g.get_center().x, g.position.y + 0.5)
			draw_rect(Rect2(hinge - Vector2(5.5, 1.8), Vector2(11.0, 3.2)), Color(0.68, 0.50, 0.24, 0.88))
			draw_line(hinge - Vector2(4.5, 1.2), hinge + Vector2(4.5, -1.2), Color(1.0, 0.92, 0.65, 0.75), 1.0, true)

	func _draw_sheen_band(clip: PackedVector2Array, g: Rect2, u0: float, u1: float, col: Color) -> void:
		var w := g.size.x
		var band := PackedVector2Array([
			Vector2(g.position.x + w * u0, g.position.y - 4.0),
			Vector2(g.position.x + w * u1, g.position.y - 4.0),
			Vector2(g.position.x + w * (u1 - 0.55), g.end.y + 4.0),
			Vector2(g.position.x + w * (u0 - 0.55), g.end.y + 4.0),
		])
		for part in Geometry2D.intersect_polygons(band, clip):
			if part.size() >= 3 and not Geometry2D.triangulate_polygon(part).is_empty():
				draw_colored_polygon(part, col)
