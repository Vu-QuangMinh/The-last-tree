class_name EventLayoutEditor
extends RefCounted
## F6 prop layout editor for EventStage (extracted from event_stage.gd).

const HANDLE := 16.0
const SAVED_PATH := "res://data/event_layout_overrides.json"

var stg: EventStage
var active := false
var sel := -1
var undo: Array = []
var drag := ""
var drag_from := Vector2.ZERO
var drag_start := {}
var box: Control


func _init(p_stg: EventStage) -> void:
	stg = p_stg


static func saved_layout() -> Dictionary:
	if not FileAccess.file_exists(SAVED_PATH):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVED_PATH))
	return d if d is Dictionary else {}


func handle_key(e: InputEvent) -> bool:
	if not stg.edit_allowed or not (e is InputEventKey) or not e.pressed:
		return false
	if e.is_action_pressed("dev_layout_edit"):
		toggle()
		return true
	if not active:
		return false
	if e.keycode == KEY_Z and e.ctrl_pressed:
		_undo()
	elif sel >= 0 and e.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		var step := 10.0 if e.shift_pressed else 1.0
		var d := Vector2(float(e.keycode == KEY_RIGHT) - float(e.keycode == KEY_LEFT), float(e.keycode == KEY_DOWN) - float(e.keycode == KEY_UP)) * step
		_push()
		_place(sel, (stg._props[sel].node as Control).position + d, (stg._props[sel].node as Control).size)
	elif sel >= 0 and e.keycode in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT]:
		_push()
		_scale(sel, 1.05 if e.keycode in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD] else 1.0 / 1.05)
	else:
		return false
	return true


func toggle() -> void:
	active = not active
	stg._hide_tag()
	if active:
		for r: Dictionary in stg._props:
			var n: TextureRect = r.node
			n.rotation = 0.0
			n.scale = Vector2.ONE
			n.modulate = Color(r.lit, r.lit, r.lit)
			if r.bob:
				n.position.y = float(r.home.y)
		box = Control.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		box.z_index = 4000
		box.draw.connect(_draw)
		stg.add_child(box)
		stg.mouse_default_cursor_shape = Control.CURSOR_ARROW
		print("EDITOR on: click a prop; drag / arrows (Shift = 10 px) move; corners or + - scale; Ctrl+Z undo; F6 off prints the layout values")
	else:
		var lines: PackedStringArray = []
		for r: Dictionary in stg._props:
			var n: TextureRect = r.node
			r["home"] = n.position
			var h := n.size.y
			lines.append('{"img": "%s", "x": %.3f, "h": %.1f, "dy": %.1f}' % [n.texture.resource_path.get_file().get_basename(), (n.position.x + n.size.x / 2.0) / 1920.0, h, n.position.y - (stg._feet - h)])
		print("EDITOR off, props of %s:\n%s" % [stg.ev.get("id", ""), "\n".join(lines)])
		DisplayServer.clipboard_set("\n".join(lines))
		save()
		sel = -1
		drag = ""
		if is_instance_valid(box):
			box.queue_free()
		box = null


func save() -> void:
	var id := String(stg.ev.get("id", ""))
	if int(EventStage.LAYOUTS.get(id, {}).get("forest", 0)) > 0:
		return
	var all := saved_layout()
	var mine: Dictionary = all.get(id, {})
	for r: Dictionary in stg._props:
		if r.fly or int(r.ei) < 0:
			continue
		var n: TextureRect = r.node
		mine[str(int(r.ei))] = {"x": snappedf((n.position.x + n.size.x / 2.0) / 1920.0, 0.0001), "h": snappedf(n.size.y, 0.1), "dy": snappedf(n.position.y - (stg._feet - n.size.y), 0.1)}
	all[id] = mine
	var f := FileAccess.open(SAVED_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(all, "\t"))
		f.close()
		print("EDITOR: saved the layout of %s to %s" % [id, SAVED_PATH])


func exit_tree() -> void:
	if active:
		save()


func _snapshot() -> Array:
	return stg._props.map(func(r: Dictionary) -> Dictionary: return {"pos": (r.node as Control).position, "size": (r.node as Control).size})


func _push() -> void:
	undo.append(_snapshot())
	if undo.size() > 200:
		undo.pop_front()


func _undo() -> void:
	if undo.is_empty():
		return
	var snap: Array = undo.pop_back()
	for k in mini(snap.size(), stg._props.size()):
		_place(k, snap[k].pos, snap[k].size)


func _place(k: int, pos: Vector2, sz: Vector2) -> void:
	var r: Dictionary = stg._props[k]
	var n: TextureRect = r.node
	n.size = sz
	n.pivot_offset = Vector2(sz.x / 2.0, sz.y)
	n.position = pos
	r["home"] = pos
	if box != null:
		box.queue_redraw()


func _scale(k: int, f: float) -> void:
	var n: TextureRect = stg._props[k].node
	var c := n.position + n.size / 2.0
	var ns := n.size * clampf(f, 0.05, 20.0)
	_place(k, c - ns / 2.0, ns)


func _draw() -> void:
	if sel < 0 or sel >= stg._props.size():
		return
	var n: Control = stg._props[sel].node
	var rc := Rect2(n.position, n.size)
	box.draw_rect(rc, Color(1, 0.9, 0.3), false, 2.0)
	for c: Vector2 in _corners(rc):
		box.draw_rect(Rect2(c - Vector2(HANDLE, HANDLE) / 2.0, Vector2(HANDLE, HANDLE)), Color(1, 0.9, 0.3))
		box.draw_rect(Rect2(c - Vector2(HANDLE, HANDLE) / 2.0, Vector2(HANDLE, HANDLE)), Color(0.1, 0.1, 0.1), false, 2.0)


static func _corners(rc: Rect2) -> Array:
	return [rc.position, Vector2(rc.end.x, rc.position.y), rc.end, Vector2(rc.position.x, rc.end.y)]


func handle_mouse(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			if sel >= 0:
				var n: Control = stg._props[sel].node
				for c: Vector2 in _corners(Rect2(n.position, n.size)):
					if (e.position - c).length() <= HANDLE:
						_push()
						drag = "scale"
						drag_from = e.position
						drag_start = {"pos": n.position, "size": n.size}
						return
			var k := stg._prop_at(e.position, true)
			sel = k
			if k >= 0:
				_push()
				var n2: Control = stg._props[k].node
				drag = "move"
				drag_from = e.position
				drag_start = {"pos": n2.position, "size": n2.size}
			if box != null:
				box.queue_redraw()
		else:
			drag = ""
	elif e is InputEventMouseMotion and drag != "" and sel >= 0:
		var st: Dictionary = drag_start
		if drag == "move":
			_place(sel, st.pos + (e.position - drag_from), st.size)
		else:
			var c: Vector2 = st.pos + st.size / 2.0
			var d0 := maxf(1.0, (drag_from - c).length())
			var f := clampf((e.position - c).length() / d0, 0.05, 20.0)
			var ns: Vector2 = st.size * f
			_place(sel, c - ns / 2.0, ns)
