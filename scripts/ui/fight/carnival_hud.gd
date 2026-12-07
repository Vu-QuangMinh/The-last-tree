class_name CarnivalHud
extends RefCounted
## The carnival console (theme "carnival", 2026-11-30): the New UI HUD's code with other numbers (apply) and its back drawn in code (draw_back): a dark
## wooden console under the stage's edge with a brass trim and strings of coloured lights along it (Lights); every group of the HUD sits in its own sunk
## panel. The pictures it needs are CarnivalArt's.
##
## The layout is the user's sketch (2026-12-01), squeezed into the console's 300 px:
##   +-----------------------------+-------------------------------+----------+
##   |                             | Clear/Pass   Active row  Chant | Slot     |
##   |  Cards (flat, in a row)     |            Bag row            | machine  |
##   |                             +---------+---------------------+----------+
##   |                             | Tickets | Status / HP                    |
##   |                             +---------+------------------+-------------+
##   |                             | Artifacts                  | Menu, Act   |
##   +-----------------------------+----------------------------+-------------+

const TOP := 780.0  # the console's top edge (screen px)
const WOOD_TOP := Color(0.27, 0.15, 0.08)
const WOOD_BOTTOM := Color(0.1, 0.05, 0.025)
const BRASS := Color(0.88, 0.68, 0.3)
const BRASS_HI := Color(1.0, 0.9, 0.6)
const BRASS_LO := Color(0.45, 0.3, 0.1)
## The sunk panels (screen px), one for each group of the sketch. (The Bag row's tray is drawn from the Bag strip, see draw_back.)
const P_CARDS := Rect2(8.0, 788.0, 937.0, 288.0)
const P_ROW := Rect2(951.0, 786.0, 722.0, 62.0)
const P_MACHINE := Rect2(1677.0, 786.0, 237.0, 129.0)
const P_TICKETS := Rect2(951.0, 921.0, 272.0, 89.0)
const P_HP := Rect2(1227.0, 921.0, 687.0, 89.0)
const P_ARTS := Rect2(951.0, 1015.0, 652.0, 61.0)
const P_MENU := Rect2(1609.0, 1015.0, 305.0, 61.0)
## The hooks of the light strings (screen px: along the console's top trim, on the stage's apron, nothing over the stage) and how far a wire sags between two.
const HOOKS := [Vector2(0, 768), Vector2(240, 772), Vector2(480, 772), Vector2(720, 772), Vector2(960, 770), Vector2(1200, 772), Vector2(1440, 772),
	Vector2(1680, 772), Vector2(1920, 768)]
const SAG := 10.0
const BULBS := [Color(1.0, 0.25, 0.22), Color(1.0, 0.72, 0.2), Color(0.35, 0.95, 0.4), Color(0.35, 0.6, 1.0), Color(1.0, 0.45, 0.8), Color(1.0, 0.93, 0.78)]


## The carnival numbers for the HUD (NewUiLayout.use(true) calls it after setting the New UI ones).
static func apply() -> void:
	var L = NewUiLayout
	# the Bag row: from the left of the right half to the slot machine's mouth; the machine on its right end, its port level with the row (y 882)
	L.BAG_AT = Vector2(955.0, 837.0)
	L.MOUTH_X = 715.0
	L.REST_END = 703.0  # (about eleven Essence side by side before they squeeze together)
	L.TUBE_AT = Vector2(723.0, -4.0)  # (the tube hides behind the cabinet: the Essence come straight out of its side)
	L.TUBE_CLAMP_AT = Vector2(708.0, -4.0)
	L.MACHINE_SCALE = 1.0
	L.MACHINE_POS = Vector2(-180.6, 167.9)  # (its cabinet from x 1690, its lever inside the screen; see machine_body)
	# the Active row (the Chant cups) above the Bag row: Clear / Pass on its left (Clear while it holds any Essence, Pass when empty), Chant on its right
	L.CHANT_AT = Vector2(83.9, -64.7)  # (the Chant strip at (1038.9, 772.3): ten cups from x 1060 to 1556, their middle at y 817)
	L.RING_PX = 46.0
	L.RING_STEP = 50.0
	L.BTN_PASS = Rect2(-75.9, 22.7, 86.0, 44.0)  # (the separate Clear button is hidden, FightHud)
	L.BTN_CLEAR = L.BTN_PASS
	L.BTN_CHANT = Rect2(527.1, 19.7, 100.0, 50.0)
	# the statuses in a row on top of the HP; the HP medallion and a long tube
	L.DEBUFF_AT = Vector2(1300.0, 923.0)
	L.DEBUFF_STEP = 33.0
	L.DEBUFF_PX = 30.0
	L.DEBUFF_COLS = 18
	L.HP_BAR = Rect2(1304.0, 956.0, 598.0, 46.0)
	L.HP_FILL = Rect2(16.0, 4.0, 561.0, 38.0)
	L.HP_CAP = Rect2(-72.0, -10.0, 66.0, 66.0)  # (the round medallion with the heart and the HP number, left of the tube)
	# the tickets left of the HP (TicketBar is centred on these five cells)
	L.BOTTLE_AT = Vector2(957.0, 936.0)
	L.BOTTLE_CELL = Vector2(52.0, 58.0)
	# the artifacts along the bottom, Menu and the Act line beside them
	L.ART_AT = Vector2(957.0, 1016.0)
	L.ART_CELL = Vector2(64.0, 59.0)
	L.ART_COLS = 10
	L.ART_PX = 50.0
	L.MENU_BTN = Rect2(1618.0, 1028.0, 72.0, 36.0)
	L.ACT_TEXT = Rect2(1698.0, 1031.0, 212.0, 30.0)
	# the cards: a flat row on the left half (FightHud._build_fan)
	L.SPELL_CENTER_X = 476.0
	L.SPELL_BOTTOM = 1066.0


## The old storage jar (Jar below; not used since the sketch of 2026-12-01 put the Bag row back): its inside, where an Essence came in from the tube.
const JAR := Rect2(1462.0, 850.0, 216.0, 208.0)
const JAR_R := 60.0
const JAR_HOME := Vector2(1650.0, 880.0)


static func jar_home_local() -> Vector2:
	return JAR_HOME - NewUiLayout.BAG_AT - Vector2.ONE * FightScreen.BAG_PX / 2.0


## The slot machine's cabinet on the screen (its reels show the Essence of the next draw). (The machine's own px: the cabinet stands at (915.6, -220.8) from
## MACHINE_POS, 170 x 125, see PuppetSlotMachine.BODY.)
static func machine_body() -> Rect2:
	var k: float = NewUiLayout.MACHINE_SCALE
	return Rect2(NewUiLayout.BAG_AT + NewUiLayout.MACHINE_POS + Vector2(915.6, -220.8) * k, Vector2(170.0, 125.0) * k)


static func _hook(p: Vector2) -> Vector2:
	return p


static var _sunk_box: StyleBoxTexture
static var _tray_box: StyleBoxTexture


## The console under everything of the HUD (screen px; `ci` is NewUiLayout.Back, at the screen's origin).
static func draw_back(ci: Control, debuffs: int, menu_state := 0) -> void:
	# the wooden body and brass top trim
	var plank := UiSkin.tex("carnival_console_plank")
	if plank != null:
		ci.draw_texture_rect(plank, Rect2(0.0, TOP - 4.0, 1920.0, 1084.0 - TOP), false)
	else:
		ci.draw_polygon(PackedVector2Array([Vector2(0, TOP), Vector2(1920, TOP), Vector2(1920, 1080), Vector2(0, 1080)]),
			PackedColorArray([WOOD_TOP, WOOD_TOP, WOOD_BOTTOM, WOOD_BOTTOM]))
		for k in 9:
			var y := 800.0 + k * 31.0
			ci.draw_line(Vector2(0, y), Vector2(1920, y + 4.0 * sin(k * 1.7)), Color(0, 0, 0, 0.1), 1.0)
		ci.draw_rect(Rect2(0, TOP - 4.0, 1920, 9.0), BRASS_LO)
		ci.draw_rect(Rect2(0, TOP - 2.0, 1920, 5.0), BRASS)
		ci.draw_rect(Rect2(0, TOP - 2.0, 1920, 1.5), Color(BRASS_HI, 0.7))
	# each group in its own sunk panel
	var sunk_tex := UiSkin.tex("carnival_sunk_panel")
	if sunk_tex != null:
		if _sunk_box == null or _sunk_box.texture != sunk_tex:
			_sunk_box = UiSkin.box("carnival_sunk_panel", [28, 24, 28, 24])
			_sunk_box.modulate_color = Color(1, 1, 1, 0.92)
		for pr in [P_CARDS, P_ROW, P_MACHINE, P_TICKETS, P_HP, P_ARTS, P_MENU]:
			ci.draw_style_box(_sunk_box, pr)
	else:
		for pr in [P_CARDS, P_ROW, P_MACHINE, P_TICKETS, P_HP, P_ARTS, P_MENU]:
			_round_box(ci, pr, 12.0, Color(0, 0, 0, 0.24))
			_round_outline(ci, pr, 12.0, Color(BRASS, 0.24))
	# the Active row's cups sit in a darker groove; the Bag row's tray runs to the machine's mouth
	var groove := Rect2(1050.0, 792.0, 516.0, 50.0)
	var tray := Rect2(NewUiLayout.BAG_AT + Vector2(-4.0, 14.0), Vector2(NewUiLayout.MOUTH_X + 12.0, 62.0))
	var tray_tex := UiSkin.tex("carnival_bag_tray")
	if tray_tex != null:
		if _tray_box == null or _tray_box.texture != tray_tex:
			_tray_box = UiSkin.box("carnival_bag_tray", [40, 0, 40, 0])
		ci.draw_style_box(_tray_box, groove.grow(3.0))
		ci.draw_style_box(_tray_box, tray)
	else:
		_round_box(ci, groove.grow(3.0), 28.0, BRASS_LO)
		_round_box(ci, groove, 25.0, Color(0.05, 0.025, 0.015))
		_round_box(ci, tray, 24.0, Color(0.06, 0.03, 0.02, 0.9))
		_round_outline(ci, tray, 24.0, Color(BRASS, 0.45))
	# the HP tube's recessed dark back sits directly under NewUiLayout.Bar
	var hp_lo := UiSkin.tex("nu_hp_lower")
	if hp_lo != null:
		ci.draw_texture_rect(hp_lo, NewUiLayout.HP_BAR, false)
	# the artifact slots: faint outlines only
	for i in NewUiLayout.ART_COLS:
		var at := NewUiLayout.art_slot(i)
		var cell := Rect2(at + (NewUiLayout.ART_CELL - Vector2.ONE * (NewUiLayout.ART_PX + 6.0)) / 2.0, Vector2.ONE * (NewUiLayout.ART_PX + 6.0))
		_round_outline(ci, cell, 9.0, Color(BRASS, 0.3))
	# the Menu plate (lighter under the mouse, darker pressed)
	var mr: Rect2 = NewUiLayout.MENU_BTN
	var menu_tex := UiSkin.tex("carnival_btn_wood")
	if menu_tex != null:
		var mod: Color = [Color.WHITE, Color(1.18, 1.15, 1.08), Color(0.72, 0.7, 0.68)][menu_state]
		ci.draw_texture_rect(menu_tex, mr.grow(2.0), false, mod)
	else:
		var lit: float = [1.0, 1.3, 0.6][menu_state]
		_round_box(ci, mr.grow(2.0), 8.0, BRASS_LO)
		_round_box(ci, mr, 7.0, Color(0.2 * lit, 0.11 * lit, 0.06 * lit))
	# the status rings (one for each status)
	var rows := maxi(1, ceili(debuffs / float(NewUiLayout.DEBUFF_COLS)))
	var ring_tex := UiSkin.tex("carnival_debuff_ring")
	for k in debuffs:
		var at := NewUiLayout.debuff_slot(k, rows)
		if ring_tex != null:
			ci.draw_texture_rect(ring_tex, Rect2(at, Vector2.ONE * NewUiLayout.DEBUFF_PX), false)
		else:
			ci.draw_arc(at + Vector2.ONE * NewUiLayout.DEBUFF_PX / 2.0, NewUiLayout.DEBUFF_PX / 2.0, 0.0, TAU, 32, Color(BRASS, 0.6), 1.5, true)


static func _brass_bar(ci: Control, r: Rect2) -> void:
	var n := 6
	for k in n:  # (a cylinder: light in the left third, dark at both edges)
		var u := (k + 0.5) / n
		var c := BRASS_LO.lerp(BRASS_HI, clampf(1.0 - absf(u - 0.35) * 2.2, 0.0, 1.0))
		ci.draw_rect(Rect2(r.position.x + r.size.x * k / n, r.position.y, r.size.x / n + 0.5, r.size.y), c)
	ci.draw_rect(Rect2(r.position.x + r.size.x * 0.3, r.position.y + 14.0, 2.0, r.size.y - 20.0), Color(0, 0, 0, 0.25))  # (its flute)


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


## The storage jar: this turn's Essence are real marbles in it. Each frame they fall, bounce a little, roll (they turn as they go) and stack on each other
## and on the glass; take one out and the ones above it drop. It works on the icons of the Bag (FightScreen._bag_icons) once they are in the jar: not
## while one rolls out of the tube, flies or is hidden. It also draws the jar's front (the glass's shine and rim) over them. Put it in the Bag strip, after
## the stock row (strip px).
class Jar extends Control:
	const GRAVITY := 2300.0
	const BOUNCE := 0.25  # (how much of its speed a marble keeps when it hits another or the glass)
	var scr: FightScreen

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		if scr == null or not is_instance_valid(scr):
			return
		var r := FightScreen.BAG_PX / 2.0
		var balls: Array = []
		for ic in scr._bag_icons.values():
			if not is_instance_valid(ic) or ic.is_queued_for_deletion() or ic.has_meta("rolling") or ic.modulate.a < 0.5 or not ic.visible:
				continue
			if scr._flying.has(ic.get_meta("uid", -1)):
				continue
			balls.append(ic)
		var inner: Rect2 = Rect2(CarnivalHud.JAR.position - NewUiLayout.BAG_AT, CarnivalHud.JAR.size)
		var steps := 3
		var dt := minf(d, 1.0 / 30.0) / steps
		var cs: Array = []
		var vs: Array = []
		for ic: Control in balls:
			cs.append(ic.position + Vector2(r, r))
			vs.append(ic.get_meta("jv", Vector2(-160.0, 0.0)))  # (one just out of the tube still rolls left a little)
		for _st in steps:
			for i in cs.size():
				vs[i] += Vector2(0.0, GRAVITY * dt)
				cs[i] += vs[i] * dt
			for _it in 4:
				for i in cs.size():
					for j in range(i + 1, cs.size()):
						var dv: Vector2 = cs[j] - cs[i]
						var dist := dv.length()
						if dist >= 2.0 * r:
							continue
						var n := dv / dist if dist > 0.01 else Vector2(randf() - 0.5, -1.0).normalized()
						var push := (2.0 * r - dist) / 2.0
						cs[i] -= n * push
						cs[j] += n * push
						var vn: float = (vs[j] - vs[i]).dot(n)
						if vn < 0.0:
							var imp := -(1.0 + BOUNCE) * vn / 2.0
							vs[i] -= n * imp
							vs[j] += n * imp
				for i in cs.size():
					var c: Vector2 = cs[i]
					var v: Vector2 = vs[i]
					if c.x < inner.position.x + r:
						c.x = inner.position.x + r
						v.x = absf(v.x) * BOUNCE
					if c.x > inner.end.x - r:
						c.x = inner.end.x - r
						v.x = -absf(v.x) * BOUNCE
					if c.y > inner.end.y - r:
						c.y = inner.end.y - r
						v.y = -absf(v.y) * BOUNCE
						v.x *= 0.96  # (it rolls on the bottom and slows down)
					for side in [-1.0, 1.0]:  # the round bottom corners
						var cc := Vector2(inner.position.x + CarnivalHud.JAR_R if side < 0.0 else inner.end.x - CarnivalHud.JAR_R, inner.end.y - CarnivalHud.JAR_R)
						if (c.x - cc.x) * side > 0.0 and c.y > cc.y:
							var off := c - cc
							var lim := CarnivalHud.JAR_R - r
							if off.length() > lim:
								var nn := off.normalized()
								c = cc + nn * lim
								var out := v.dot(nn)
								if out > 0.0:
									v -= nn * out * (1.0 + BOUNCE)
					cs[i] = c
					vs[i] = v
		for i in balls.size():
			var ic: Control = balls[i]
			var v: Vector2 = vs[i]
			if v.length() < 6.0:
				v = Vector2.ZERO
			v *= 0.995
			var c: Vector2 = cs[i]
			ic.rotation += (c.x - (ic.position.x + r)) / r  # (it turns by how far it rolled)
			ic.position = c - Vector2(r, r)
			ic.set_meta("jv", v)
		queue_redraw()

	func _draw() -> void:
		var inner: Rect2 = Rect2(CarnivalHud.JAR.position - NewUiLayout.BAG_AT, CarnivalHud.JAR.size)
		var glass := CarnivalHud._round_pts(inner.grow_individual(4.0, 0.0, 4.0, 4.0), CarnivalHud.JAR_R + 4.0)
		var rim := PackedVector2Array()
		for q in glass:
			if q.y > inner.position.y + 1.0:
				rim.append(q)
		draw_polyline(rim, Color(0.75, 0.88, 1.0, 0.45), 3.0, true)
		draw_rect(Rect2(inner.position + Vector2(10.0, 12.0), Vector2(7.0, inner.size.y - CarnivalHud.JAR_R - 10.0)), Color(1, 1, 1, 0.16))  # (the glass's shine)
		draw_rect(Rect2(inner.position + Vector2(22.0, 16.0), Vector2(3.0, inner.size.y * 0.35)), Color(1, 1, 1, 0.1))
		var lip := Rect2(inner.position + Vector2(-12.0, -8.0), Vector2(inner.size.x + 24.0, 10.0))  # (the brass rim of its mouth)
		CarnivalHud._round_box(self, lip.grow(1.5), 5.0, CarnivalHud.BRASS_LO)
		CarnivalHud._round_box(self, lip, 4.0, CarnivalHud.BRASS)
		draw_rect(Rect2(lip.position + Vector2(4, 1), Vector2(lip.size.x - 8, 2)), Color(CarnivalHud.BRASS_HI, 0.8))
