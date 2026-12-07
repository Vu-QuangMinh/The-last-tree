class_name ScoreTally
extends Control
## The arcade score screen after a minigame (Farmer's Farm, Fisher's Fish; the user 2026-12-06): on a cream board, one
## row a kind of catch comes in at a time, its count ticking up (tick, tick, tick, a little higher each time), then what
## the row is worth pops in with a ting; the rows add up into the total, which counts up; then the total drains into
## coins, a ting a coin, and the coins land with a jingle. A click hurries it to the end; once it is all counted, a click
## (or Enter / Space) goes on.
##   await ScoreTally.play(parent, "The Catch", [{label, icon, count, each}], "points", coins)

signal done

const W := 860.0
const ROW_H := 74.0
const TICK_MAX := 1.0  # s at most for a row's count to tick up
const INK := Color(0.17, 0.11, 0.07)

var title := ""
var rows: Array = []  # {label, icon (texture name or ""), count, each}
var unit := "points"
var coins := 0
var _hurry := false
var _finished := false
var _board: PanelContainer
var _list: VBoxContainer
var _total_l: Label
var _coin_l: Label
var _hint: Label


## Shows the tally over `parent` and returns once the player clicks past it.
static func play(parent: Node, p_title: String, p_rows: Array, p_unit: String, p_coins: int) -> void:
	var t := ScoreTally.new()
	t.title = p_title
	t.rows = p_rows
	t.unit = p_unit
	t.coins = p_coins
	parent.add_child(t)
	await t.done
	t.queue_free()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiTheme.get_theme()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_board = PanelContainer.new()
	var sb: StyleBox = UiTheme.dialogue_board([60, 40, 60, 40])
	if sb == null:
		var flat := StyleBoxFlat.new()
		flat.bg_color = Color(0.93, 0.87, 0.74)
		flat.set_corner_radius_all(18)
		flat.set_content_margin_all(40)
		sb = flat
	_board.add_theme_stylebox_override("panel", sb)
	_board.custom_minimum_size = Vector2(W, 0)
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_board)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(col)
	var head := _text(title, 48, UiTheme.BOARD_NAME)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(head)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_list)
	for r in rows:
		_list.add_child(_row(r))
	var line := ColorRect.new()
	line.color = Color(INK, 0.45)
	line.custom_minimum_size = Vector2(0, 3)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(line)
	var total_row := HBoxContainer.new()
	total_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tl := _text("Total", 40, INK)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	total_row.add_child(tl)
	_total_l = _text("0 %s" % unit, 40, INK)
	total_row.add_child(_total_l)
	col.add_child(total_row)
	var coin_row := HBoxContainer.new()
	coin_row.alignment = BoxContainer.ALIGNMENT_CENTER
	coin_row.add_theme_constant_override("separation", 14)
	coin_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic: Texture2D = UiSkin.tex("icon_amber")
	if ic != null:
		var pic_r := TextureRect.new()
		pic_r.texture = ic
		pic_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic_r.custom_minimum_size = Vector2(64, 64)
		pic_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coin_row.add_child(pic_r)
	_coin_l = _text("0 coins", 56, Color(0.6, 0.38, 0.05))
	coin_row.add_child(_coin_l)
	coin_row.modulate.a = 0.0
	col.add_child(coin_row)
	_hint = _text("Click to continue", 26, Color(INK, 0.7))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.modulate.a = 0.0
	col.add_child(_hint)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	_place.call_deferred()
	_run.call_deferred(coin_row)


func _place() -> void:
	_board.reset_size()
	_board.position = (Vector2(1920, 1080) - _board.size) / 2.0


func _text(s: String, px: int, c: Color) -> Label:
	var l := UiTheme.label(s, px, c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## One row: its picture, its name, "count × each", what it is worth (the last two fill in as it is counted).
func _row(r: Dictionary) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.custom_minimum_size = Vector2(0, ROW_H)
	h.add_theme_constant_override("separation", 16)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pic: Texture2D = UiSkin.tex(String(r.get("icon", ""))) if String(r.get("icon", "")) != "" else null
	var pic_r := TextureRect.new()
	pic_r.texture = pic
	pic_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic_r.custom_minimum_size = Vector2(110, ROW_H)
	pic_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(pic_r)
	var name_l := _text(String(r.label), 34, INK)
	name_l.custom_minimum_size = Vector2(250, 0)
	h.add_child(name_l)
	var times := _text("", 34, INK)
	times.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(times)
	var worth := _text("", 34, INK)
	worth.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	worth.custom_minimum_size = Vector2(160, 0)
	h.add_child(worth)
	h.modulate.a = 0.0
	h.set_meta("times", times)
	h.set_meta("worth", worth)
	return h


func _wait(s: float) -> void:
	if _hurry or not is_inside_tree():
		return
	await get_tree().create_timer(s).timeout


func _pop(c: Control, big := 1.25) -> void:
	c.pivot_offset = c.size / 2.0
	c.scale = Vector2(big, big)
	create_tween().tween_property(c, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _run(coin_row: Control) -> void:
	await _wait(0.35)
	var total := 0
	for i in rows.size():
		var r: Dictionary = rows[i]
		var h: HBoxContainer = _list.get_child(i)
		var times: Label = h.get_meta("times")
		var worth: Label = h.get_meta("worth")
		var each := int(r.each)
		var n := int(r.count)
		create_tween().tween_property(h, "modulate:a", 1.0, 0.15)
		await _wait(0.15)
		var step := minf(0.07, TICK_MAX / maxf(1.0, float(n)))
		for k in range(0, n + 1):
			times.text = "%d  ×  %s%d" % [k, "−" if each < 0 else "", absi(each)]
			if k > 0 and not _hurry:
				Audio.play("ui_click", -10.0, 1.0 + minf(0.8, k * 0.03))
			await _wait(step)
		var value := n * each
		worth.text = ("−%d" % absi(value)) if value < 0 else "%d" % value
		if each < 0:
			worth.add_theme_color_override("font_color", Color(0.65, 0.12, 0.08))
		_pop(worth)
		if not _hurry:
			Audio.play("elem_pickup", -4.0, 1.2 + i * 0.12)
		await _wait(0.3)
		# the row's worth flies into the total, counting up
		var from := total
		total += value
		var steps := mini(20, absi(value))
		for k in range(1, steps + 1):
			_total_l.text = "%d %s" % [from + roundi(value * k / float(steps)), unit]
			await _wait(0.025)
		_total_l.text = "%d %s" % [total, unit]
		_pop(_total_l, 1.15)
		await _wait(0.25)
	_total_l.text = "%d %s" % [total, unit]
	# the total drains into coins, a ting a coin
	await _wait(0.3)
	create_tween().tween_property(coin_row, "modulate:a", 1.0, 0.2)
	await _wait(0.2)
	var nc := absi(coins)
	var sign_c := -1 if coins < 0 else 1
	for k in range(1, nc + 1):
		_coin_l.text = "%s%d coin%s" % ["−" if sign_c < 0 else "", k, "" if k == 1 else "s"]
		_total_l.text = "%d %s" % [roundi(total * (1.0 - k / float(nc))), unit]
		_pop(_coin_l, 1.12)
		if not _hurry:
			Audio.play("elem_pickup", -2.0, 1.5 + minf(0.6, k * 0.05))
		await _wait(minf(0.18, 1.6 / float(nc)))
	_coin_l.text = "%s%d coin%s" % ["−" if coins < 0 else "", nc, "" if nc == 1 else "s"]
	if nc > 0:
		_total_l.text = "0 %s" % unit
	_pop(_coin_l, 1.4)
	Audio.play("sfx_coin_bag_spill" if coins > 0 else "ui_click", -2.0)
	# (hurried: every row as it ends up)
	for i in rows.size():
		var h2: HBoxContainer = _list.get_child(i)
		h2.modulate.a = 1.0
	coin_row.modulate.a = 1.0
	_finished = true
	create_tween().tween_property(_hint, "modulate:a", 1.0, 0.3)


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		_click()
		accept_event()


func _unhandled_key_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_click()
		get_viewport().set_input_as_handled()


func _click() -> void:
	if _finished:
		_finished = false
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.2)
		tw.tween_callback(done.emit)
	else:
		_hurry = true
