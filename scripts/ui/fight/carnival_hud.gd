class_name CarnivalHud
extends RefCounted
## The carnival console (theme "carnival", 2026-11-30): the New UI HUD's code with other numbers (apply) and its back drawn in code (draw_back): a dark
## wooden console under the stage's edge with a brass trim and strings of coloured lights along it (Lights); every group of the HUD sits in its own sunk
## panel. The pictures it needs are CarnivalArt's.
##
## The layout (the user, 2026-12-06: the sketch of 2026-12-01 flipped, the cards bigger): the Essence on the left, the cards on the right. The slot machine stands
## above the console's left end, on the stage's apron: its Essence drop down a chute into the Bag row's left end and roll right. Menu and the Act line are up
## in the screen's top-right corner.
##          +---------+
##          | machine |
##   +------+--+------+------------------------+---------------------------------------------+
##   | chute | Pass   Chant row (6)   Chant    |                                             |
##   |       | Bag row  ---------------------> |  Cards (flat, in a row, up over the         |
##   +-------+---------------+-----------------+  stage's front edge)                        |
##   | Tickets               | Status          |                                             |
##   | Artifacts             | HP              |                                             |
##   +-----------------------+-----------------+---------------------------------------------+

const TOP := 780.0  # the console's top edge (screen px)
const WOOD_TOP := Color(0.27, 0.15, 0.08)
const WOOD_BOTTOM := Color(0.1, 0.05, 0.025)
const BRASS := Color(0.88, 0.68, 0.3)
const BRASS_HI := Color(1.0, 0.9, 0.6)
const BRASS_LO := Color(0.45, 0.3, 0.1)
## The sunk panels (screen px), one for each group. (The Bag row's tray and the chute are drawn from the Bag strip, see draw_back.)
const P_CARDS := Rect2(670.0, 788.0, 1242.0, 288.0)  # (the cards stand in it and reach up over the console's top edge: CARD_TOP)
const CARD_TOP := 716.0
const P_ROW := Rect2(70.0, 786.0, 592.0, 62.0)
const P_TICKETS := Rect2(8.0, 920.0, 318.0, 74.0)
const P_ARTS := Rect2(8.0, 998.0, 318.0, 78.0)
const P_HP := Rect2(332.0, 920.0, 330.0, 156.0)
const GROOVE := Rect2(180.0, 791.0, 330.0, 52.0)  # the Chant row's cups sit in it
const CHUTE := Rect2(10.0, 774.0, 56.0, 140.0)  # the glass chute from the machine down to the Bag row's left end
## The hooks of the light strings (screen px: along the console's top trim, on the stage's apron, nothing over the stage) and how far a wire sags between two.
const HOOKS := [Vector2(240, 772), Vector2(480, 772), Vector2(720, 772), Vector2(960, 770), Vector2(1200, 772), Vector2(1440, 772),
	Vector2(1680, 772), Vector2(1920, 768)]
const SAG := 10.0
const BULBS := [Color(1.0, 0.25, 0.22), Color(1.0, 0.72, 0.2), Color(0.35, 0.95, 0.4), Color(0.35, 0.6, 1.0), Color(1.0, 0.45, 0.8), Color(1.0, 0.93, 0.78)]


## The carnival numbers for the HUD (NewUiLayout.use(true) calls it after setting the New UI ones).
static func apply() -> void:
	var L = NewUiLayout
	# the Bag row along the left half of the console (its middle at y 882); the Essence come down the chute at its left end and roll right
	L.BAG_AT = Vector2(14.0, 837.0)
	L.FEED_LEFT = true
	L.MOUTH_X = 24.0  # (the chute's middle, x 38 on the screen)
	L.REST_START = 56.0
	L.REST_END = 642.0  # (about eleven Essence side by side before they squeeze together)
	L.TUBE_PICS = false
	# the machine above the console's left end, its cabinet from (12, 651) to (182, 776); the Essence leave it at its bottom, inside the chute
	L.MACHINE_SCALE = 1.0
	L.MACHINE_POS = Vector2(-917.6, 34.8)
	L.DROP_Y = -81.0
	# the Chant row above the Bag row: Clear / Pass on its left (Clear while it holds any Essence, Pass when empty), six cups, Chant on its right
	L.CHANT_AT = Vector2(151.9, -64.7)  # (the Chant strip at (165.9, 772.3): six cups from x 186 to 504, their middle at y 817)
	L.RING_PX = 48.0
	L.RING_STEP = 54.0
	L.BTN_PASS = Rect2(-87.9, 22.7, 96.0, 44.0)  # (the separate Clear button is hidden, FightHud)
	L.BTN_CLEAR = L.BTN_PASS
	L.BTN_CHANT = Rect2(350.1, 19.7, 136.0, 50.0)
	# the statuses in up to two rows over the HP (more rows grow upwards from DEBUFF_AT); the HP medallion and a short tube
	L.DEBUFF_AT = Vector2(344.0, 958.0)
	L.DEBUFF_STEP = 30.0
	L.DEBUFF_PX = 26.0
	L.DEBUFF_COLS = 10
	L.DEBUFF_ROW = 31.0
	L.HP_BAR = Rect2(418.0, 1004.0, 236.0, 46.0)
	L.HP_FILL = Rect2(10.0, 6.0, 206.0, 34.0)
	L.HP_CAP = Rect2(-72.0, -10.0, 66.0, 66.0)  # (the round medallion with the heart and the HP number, left of the tube)
	# the tickets over the artifacts (TicketBar is centred on these five cells)
	L.BOTTLE_AT = Vector2(37.0, 928.0)
	L.BOTTLE_CELL = Vector2(52.0, 58.0)
	L.ART_AT = Vector2(12.0, 1000.0)
	L.ART_CELL = Vector2(62.0, 74.0)
	L.ART_COLS = 5
	L.ART_PX = 48.0
	# Menu and the Act line: the screen's top-right corner (FightHud keeps them there while the HUD sinks)
	L.MENU_BTN = Rect2(1838.0, 10.0, 72.0, 36.0)
	L.ACT_TEXT = Rect2(1560.0, 13.0, 268.0, 30.0)
	# the cards: a flat row on the right (FightHud._build_fan)
	L.SPELL_CENTER_X = P_CARDS.get_center().x
	L.SPELL_BOTTOM = 1068.0


## The slot machine's cabinet on the screen (its reels show the Essence of the next draw). (The machine's own px: the cabinet stands at (915.6, -220.8) from
## MACHINE_POS, 170 x 125, see PuppetSlotMachine.BODY.)
static func machine_body() -> Rect2:
	var k: float = NewUiLayout.MACHINE_SCALE
	return Rect2(NewUiLayout.BAG_AT + NewUiLayout.MACHINE_POS + Vector2(915.6, -220.8) * k, Vector2(170.0, 125.0) * k)


static func _hook(p: Vector2) -> Vector2:
	return p


## The console under everything of the HUD (screen px; `ci` is NewUiLayout.Back, at the screen's origin).
static func draw_back(ci: Control, debuffs: int, _menu_state := 0) -> void:  # (the Menu has its own plate up in the corner: FightHud._style_nu_menu)
	# the wooden body, darker downwards, a few grain lines
	ci.draw_polygon(PackedVector2Array([Vector2(0, TOP), Vector2(1920, TOP), Vector2(1920, 1080), Vector2(0, 1080)]),
		PackedColorArray([WOOD_TOP, WOOD_TOP, WOOD_BOTTOM, WOOD_BOTTOM]))
	for k in 9:
		var y := 800.0 + k * 31.0
		ci.draw_line(Vector2(0, y), Vector2(1920, y + 4.0 * sin(k * 1.7)), Color(0, 0, 0, 0.1), 1.0)
	# the brass trim along the top edge
	ci.draw_rect(Rect2(0, TOP - 4.0, 1920, 9.0), BRASS_LO)
	ci.draw_rect(Rect2(0, TOP - 2.0, 1920, 5.0), BRASS)
	ci.draw_rect(Rect2(0, TOP - 2.0, 1920, 1.5), Color(BRASS_HI, 0.7))
	# each group in its own sunk panel
	for pr in [P_CARDS, P_ROW, P_TICKETS, P_HP, P_ARTS]:
		_round_box(ci, pr, 12.0, Color(0, 0, 0, 0.24))
		_round_outline(ci, pr, 12.0, Color(BRASS, 0.24))
	# the Active row's cups sit in a darker groove
	_round_box(ci, GROOVE.grow(3.0), 28.0, BRASS_LO)
	_round_box(ci, GROOVE, 25.0, Color(0.05, 0.025, 0.015))
	# the chute from the machine's cabinet down into the Bag row's left end, and the Bag row's tray, from there to the row's right end
	var tray := Rect2(NewUiLayout.BAG_AT + Vector2(-4.0, 14.0), Vector2(NewUiLayout.REST_END + 16.0, 62.0))
	_round_box(ci, CHUTE.grow(3.0), 26.0, BRASS_LO)
	_round_box(ci, tray.grow(3.0), 26.0, BRASS_LO)
	_round_box(ci, CHUTE, 24.0, Color(0.06, 0.03, 0.02, 0.95))
	_round_box(ci, tray, 24.0, Color(0.06, 0.03, 0.02, 0.95))
	ci.draw_rect(Rect2(CHUTE.position.x + 9.0, CHUTE.position.y + 6.0, 3.0, CHUTE.size.y - 40.0), Color(1.0, 0.9, 0.7, 0.12))  # (a glint down the chute's side)
	# the artifact slots: faint outlines only
	for i in NewUiLayout.ART_COLS:
		var at := NewUiLayout.art_slot(i)
		var cell := Rect2(at + (NewUiLayout.ART_CELL - Vector2.ONE * (NewUiLayout.ART_PX + 6.0)) / 2.0, Vector2.ONE * (NewUiLayout.ART_PX + 6.0))
		_round_outline(ci, cell, 9.0, Color(BRASS, 0.3))
	# the status rings (one for each status)
	var rows := maxi(1, ceili(debuffs / float(NewUiLayout.DEBUFF_COLS)))
	for k in debuffs:
		var at := NewUiLayout.debuff_slot(k, rows)
		ci.draw_arc(at + Vector2.ONE * NewUiLayout.DEBUFF_PX / 2.0, NewUiLayout.DEBUFF_PX / 2.0, 0.0, TAU, 32, Color(BRASS, 0.6), 1.5, true)


static func _round_pts(r: Rect2, rad: float) -> PackedVector2Array:
	rad = minf(rad, minf(r.size.x, r.size.y) / 2.0)
	var out := PackedVector2Array()
	var cs := [Vector2(r.end.x - rad, r.position.y + rad), Vector2(r.end.x - rad, r.end.y - rad), Vector2(r.position.x + rad, r.end.y - rad), Vector2(r.position.x + rad, r.position.y + rad)]
	for i in 4:
		for k in 7:
			var a := -PI / 2.0 + (i + k / 6.0) * PI / 2.0
			out.append(cs[i] + Vector2(cos(a), sin(a)) * rad)
	return out


static func _round_box(ci: Control, r: Rect2, rad: float, col: Color) -> void:
	ci.draw_colored_polygon(_round_pts(r, rad), col)


static func _round_outline(ci: Control, r: Rect2, rad: float, col: Color) -> void:
	var pts := _round_pts(r, rad)
	pts.append(pts[0])
	ci.draw_polyline(pts, col, 1.5, true)


## The strings of coloured bulbs along the console's top: drawn on the whole screen, under the cards; they twinkle.
class Lights extends Control:
	var _t := 0.0
	var _wires: Array = []  # [points of the wire, [[bulb place, colour index], ...]] for each span between two hooks

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(1920.0, 1080.0)
		var ci := 0
		for i in CarnivalHud.HOOKS.size() - 1:
			var a := CarnivalHud._hook(CarnivalHud.HOOKS[i])
			var b := CarnivalHud._hook(CarnivalHud.HOOKS[i + 1])
			var pts := PackedVector2Array()
			for k in 17:
				var u := k / 16.0
				pts.append(a.lerp(b, u) + Vector2(0, CarnivalHud.SAG * 4.0 * u * (1.0 - u)))
			var bulbs := []
			for k in [3, 8, 13]:  # (three bulbs hang on each span)
				bulbs.append([pts[k], ci % CarnivalHud.BULBS.size()])
				ci += 1
			_wires.append([pts, bulbs])

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _draw() -> void:
		# the strings: a dark wire, a brass cap and a glowing bulb hanging under it
		for i in _wires.size():
			var w: Array = _wires[i]
			draw_polyline(w[0], Color(0.08, 0.06, 0.04), 2.0, true)
			for j in w[1].size():
				var b: Array = w[1][j]
				var at: Vector2 = b[0]
				var col: Color = CarnivalHud.BULBS[b[1]]
				var tw := 0.75 + 0.25 * sin(_t * (1.3 + 0.37 * ((i * 3 + j) % 5)) + (i * 3 + j) * 1.9)  # (each bulb breathes at its own pace)
				draw_circle(at + Vector2(0, 13), 17.0, Color(col, 0.16 * tw))
				draw_circle(at + Vector2(0, 13), 10.0, Color(col, 0.22 * tw))
				draw_rect(Rect2(at + Vector2(-3.5, 0), Vector2(7, 6)), CarnivalHud.BRASS_LO)
				var bulb := PackedVector2Array()
				for k in 13:
					var a := PI * k / 12.0
					bulb.append(at + Vector2(0, 12) + Vector2(cos(a) * 5.5, sin(a) * 8.0))
				bulb.append(at + Vector2(-2.5, 6))
				bulb.append(at + Vector2(2.5, 6))
				draw_colored_polygon(bulb, Color(col.r * tw + (1.0 - tw) * 0.3, col.g * tw + (1.0 - tw) * 0.3, col.b * tw + (1.0 - tw) * 0.3))
				draw_circle(at + Vector2(-1.8, 11), 1.6, Color(1, 1, 1, 0.75 * tw))
