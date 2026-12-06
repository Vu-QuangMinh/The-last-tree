class_name EventCampFuse
extends RefCounted
## Abandoned Camp in-stage spell fusion UI for EventStage (extracted from event_stage.gd).

const SLOT_ZOOM := 0.84
const PREVIEW_ZOOM := 0.84
const ROW_Y := 400.0
const RIM := 10.5

var stg: EventStage
var ids: Array = []
var btns: HBoxContainer
var fuse_btn: Button
var zoom := 0.62
var dim: ColorRect
var text := ""
var busy := false
var slots: Array = ["", ""]
var row: Array = []
var slot_box: Array = []
var prev: SpellCard
var prev_at := Vector2.ZERO


func _init(p_stg: EventStage) -> void:
	stg = p_stg


func start(p_text: String) -> void:
	stg._busy = true
	stg._hide_tag()
	for n in stg._choice_ui:
		if is_instance_valid(n) and n != stg._btn_row:
			n.queue_free()
	stg._choice_ui.clear()
	text = p_text
	ids = stg.run_ref.fusable()
	slots = ["", ""]
	row.clear()
	zoom = clampf(1880.0 / (maxf(1.0, float(ids.size())) * (SpellCard.W + 8.0)), 0.3, 0.8)
	dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.0)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stg.add_child(dim)
	if is_instance_valid(stg._box):
		stg.move_child(dim, stg._box.get_index())
	dim.create_tween().tween_property(dim, "color:a", 0.55, 0.3)
	if stg._hint_body != null:
		stg._hint_body.text = Keywords.colorize("Click or drag two spells into the two boards. The pattern of the first one goes first. The new spell shows beside them.", UiTheme.has_dialogue_board())
		stg._hint_body.visible = true
		stg._fit_box.call_deferred()
	var sw := SpellCard.W * SLOT_ZOOM + RIM * 2.0
	var sh := SpellCard.H * SLOT_ZOOM + RIM * 2.0
	var cx := 960.0
	var top := 130.0
	prev_at = Vector2(cx + sw + 70.0, top + RIM)
	slot_box.clear()
	for k in 2:
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(sw, sh)
		p.size = Vector2(sw, sh)
		p.add_theme_stylebox_override("panel", EventStage.board_box(int(RIM), int(RIM)))
		p.position = Vector2(cx - sw - 10.0 + float(k) * (sw + 20.0), top)
		p.z_index = 6
		p.set_drag_forwarding(Callable(), func(_at, d): return d is Dictionary and d.has("fuse"), func(_at, d): _drop(k, d))
		stg.add_child(p)
		slot_box.append(p)
	btns = HBoxContainer.new()
	btns.add_theme_constant_override("separation", 24)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.anchor_left = 0.0
	btns.anchor_right = 0.0
	btns.offset_left = 20.0
	btns.offset_right = 1900.0
	btns.offset_top = ROW_Y + SpellCard.H * zoom + 20.0
	var back := UiTheme.button("Back", _back, 22)
	back.custom_minimum_size = Vector2(0, 52)
	btns.add_child(back)
	fuse_btn = UiTheme.button("Fuse", _go, 22)
	fuse_btn.custom_minimum_size = Vector2(0, 52)
	fuse_btn.disabled = true
	btns.add_child(fuse_btn)
	stg.add_child(btns)
	_refresh()


func _fits(id: String, ignore_slot := -1) -> bool:
	for k in 2:
		if k != ignore_slot and slots[k] != "" and slots[k] != id and not stg.run_ref.can_fuse_pair(String(slots[k]), id):
			return false
	return true


func _click(id: String) -> void:
	if busy:
		return
	var k := 0 if slots[0] == "" else (1 if slots[1] == "" else -1)
	if k < 0 or not _fits(id):
		Audio.play("ui_click", -10.0, 0.7)
		return
	slots[k] = id
	Audio.play("ui_click", -4.0)
	_refresh()


func _unslot(k: int) -> void:
	if busy:
		return
	slots[k] = ""
	Audio.play("ui_click", -4.0)
	_refresh()


func _drop(k: int, d: Variant) -> void:
	if busy:
		return
	var id: String = d.fuse
	var from: int = d.from
	if from == k or not _fits(id, from if from >= 0 else k):
		return
	var old: String = slots[k]
	if from >= 0:
		slots[from] = old
	slots[k] = id
	Audio.play("ui_click", -4.0)
	_refresh()


func _begin_drag(card: SpellCard, id: String, from: int) -> Variant:
	var pv := Control.new()
	var c := SpellCard.make(stg.run_ref.spell(id))
	c.zoom = 0.7
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.position = -Vector2(SpellCard.W, SpellCard.H) * 0.35
	pv.add_child(c)
	card.set_drag_preview(pv)
	return {"fuse": id, "from": from}


func _refresh() -> void:
	for c in row:
		if is_instance_valid(c):
			(c as Control).queue_free()
	row.clear()
	var shown: Array = ids.filter(func(id: String) -> bool: return not (id in slots) and _fits(id))
	var cw := SpellCard.W * zoom
	var gap := 8.0
	var x0 := 960.0 - (float(shown.size()) * (cw + gap) - gap) / 2.0
	for i in shown.size():
		var id: String = shown[i]
		var card := SpellCard.make(stg.run_ref.spell(id))
		card.zoom = zoom
		card.set_anchors_preset(Control.PRESET_TOP_LEFT)
		card.position = Vector2(x0 + float(i) * (cw + gap), ROW_Y)
		card.clicked.connect(func(_c): _click(id))
		card.set_drag_forwarding(func(_at): return _begin_drag(card, id, -1), Callable(), Callable())
		stg.add_child(card)
		row.append(card)
	for k in 2:
		var box: PanelContainer = slot_box[k]
		for c in box.get_children():
			c.queue_free()
		var sid: String = slots[k]
		if sid == "":
			var hint := UiTheme.label("1st" if k == 0 else "2nd", 22, Color(1, 0.8, 0.75, 0.7))
			hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.add_child(hint)
		else:
			var sc := SpellCard.make(stg.run_ref.spell(sid))
			sc.zoom = SLOT_ZOOM
			var slot := k
			sc.clicked.connect(func(_c): _unslot(slot))
			sc.set_drag_forwarding(func(_at): return _begin_drag(sc, sid, slot), Callable(), Callable())
			box.add_child(sc)
	var both: bool = slots[0] != "" and slots[1] != ""
	fuse_btn.disabled = not both
	if is_instance_valid(prev):
		prev.queue_free()
	prev = null
	if both:
		prev = SpellCard.make(stg.run_ref.fuse_preview(String(slots[0]), String(slots[1])))
		prev.zoom = PREVIEW_ZOOM
		prev.set_anchors_preset(Control.PRESET_TOP_LEFT)
		prev.position = prev_at
		prev.z_index = 6
		stg.add_child(prev)


func _clear() -> void:
	for c in row:
		if is_instance_valid(c):
			(c as Control).queue_free()
	row.clear()
	for c in slot_box:
		if is_instance_valid(c):
			(c as Control).queue_free()
	slot_box.clear()
	for c in [prev, btns, dim]:
		if is_instance_valid(c):
			(c as Control).queue_free()


func _back() -> void:
	if busy:
		return
	_clear()
	stg.fuse_cancelled.emit()


func _go() -> void:
	var ia: String = slots[0]
	var ib: String = slots[1]
	if busy or ia == "" or ib == "":
		return
	busy = true
	var a := stg.run_ref.spell(ia)
	var b := stg.run_ref.spell(ib)
	var from_a: Vector2 = (slot_box[0] as Control).global_position
	var from_b: Vector2 = (slot_box[1] as Control).global_position
	var preview := stg.run_ref.fuse_preview(ia, ib)
	stg.run_ref.fuse_commit(preview, ia, ib)
	_clear()
	var pit := stg._prop_role("pit")
	var at := Vector2(960, 400)
	if not pit.is_empty():
		var pn: Control = pit.node
		at = pn.position + Vector2(pn.size.x * 0.5, pn.size.y * 0.38)
	var fs := FuseScreen.new()
	fs.embedded = true
	fs.run = stg.run_ref
	stg.add_child(fs)
	await fs._play_fusion(a, b, from_a, from_b, preview, at)
	fs.queue_free()
	busy = false
	stg.show_result(text, "", false, preview)
