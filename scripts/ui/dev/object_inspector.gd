class_name ObjectInspector
extends CanvasLayer
## F9: Object inspector. Pauses the game tree, lets you click any visible UI Control or 2D object,
## move it with arrow keys (Shift = 10 px, Alt = 0.5 px) or left-drag, resize it around its centre
## with the mouse scroll wheel (+ / - also supported; Shift = fine 1%), cycle overlapping hits by
## clicking the same spot or pressing Tab, step to Parent (P), undo (Ctrl+Z), reset (R), and copy
## live screen/local coordinates (C).

const PANEL_W := 410.0
const STEP_NORMAL := 1.0
const STEP_FAST := 10.0
const STEP_FINE := 0.5
const ZOOM_NORMAL := 1.05
const ZOOM_FINE := 1.01
const HANDLE_SZ := 8.0

static var _open: ObjectInspector

var _was_paused := false
var _catcher: _Catcher
var _win: PanelContainer
var _title_l: Label
var _info_l: Label
var _hint_l: Label
var _status_l: Label
var _banner: Label
var _hover: CanvasItem
var _sel: CanvasItem
var _last_click_pos := Vector2(-9999.0, -9999.0)
var _last_hits: Array[CanvasItem] = []
var _last_hit_idx := 0
var _panel_drag := false
var _obj_press := false
var _obj_dragging := false
var _obj_press_pos := Vector2.ZERO
var _undo: Array[Dictionary] = []
var _originals: Dictionary = {}  # instance_id -> Dictionary snapshot


static func is_open() -> bool:
	return is_instance_valid(_open)


static func current() -> ObjectInspector:
	return _open if is_instance_valid(_open) else null


## F9: open the object inspector (or close it when open).
static func toggle(host: Node) -> void:
	if is_instance_valid(_open):
		_open.close()
		return
	if is_instance_valid(TextInspector._open):
		TextInspector._open.cancel()
	_open = ObjectInspector.new()
	host.get_tree().root.add_child(_open)


func _ready() -> void:
	layer = 121  # (above TextInspector 120, under WoodCursor 128)
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_meta("hg_skip", true)
	_was_paused = get_tree().paused
	get_tree().paused = true
	_catcher = _Catcher.new()
	_catcher.inspector = self
	_catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_catcher)
	_banner = UiTheme.label("Object Inspector (PAUSED)  ·  Click: chọn  ·  ↑↓←→: di chuyển  ·  Scroll: resize  ·  F9 / Esc: đóng", 18, Color(1.0, 0.93, 0.6))
	_banner.set_meta("hg_skip", true)
	_banner.position = Vector2(0.0, 8.0)
	_banner.size = Vector2(1920.0, 28.0)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_constant_override("outline_size", 6)
	_banner.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.92))
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner)
	_build_panel()


func _exit_tree() -> void:
	if _open == self:
		_open = null


func close() -> void:
	var tree := get_tree()
	if tree != null:
		tree.paused = _was_paused
	queue_free()


func _build_panel() -> void:
	_win = PanelContainer.new()
	_win.set_meta("hg_skip", true)
	_win.theme = UiTheme.get_theme()
	_win.add_theme_stylebox_override("panel", UiTheme.panel_box(0.95, 12))
	_win.custom_minimum_size = Vector2(PANEL_W, 0.0)
	_win.position = Vector2(1920.0 - PANEL_W - 24.0, 56.0)
	add_child(_win)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_win.add_child(v)
	var bar := Label.new()
	bar.text = "Object Inspector [F9]  (kéo để di chuyển)"
	bar.add_theme_font_size_override("font_size", 17)
	bar.add_theme_color_override("font_color", UiTheme.ACCENT)
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	bar.mouse_default_cursor_shape = Control.CURSOR_MOVE
	bar.gui_input.connect(_bar_input)
	v.add_child(bar)
	_title_l = Label.new()
	_title_l.text = "Chưa chọn object nào."
	_title_l.add_theme_font_size_override("font_size", 15)
	_title_l.add_theme_color_override("font_color", Color(1.0, 0.88, 0.55))
	_title_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_l.custom_minimum_size = Vector2(PANEL_W - 28.0, 0.0)
	v.add_child(_title_l)
	_info_l = Label.new()
	_info_l.text = "Click vào bất kỳ object nào trên màn hình."
	_info_l.add_theme_font_size_override("font_size", 14)
	_info_l.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92))
	_info_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_l.custom_minimum_size = Vector2(PANEL_W - 28.0, 0.0)
	v.add_child(_info_l)
	_hint_l = Label.new()
	_hint_l.text = "↑↓←→: 1px (Shift: 10px, Alt: 0.5px) · Scroll / +-: resize (Shift: 1%)\nClick lại / Tab: đổi lớp dưới · P: chọn cha · Ctrl+Z: hoàn tác · R: reset"
	_hint_l.add_theme_font_size_override("font_size", 12)
	_hint_l.add_theme_color_override("font_color", UiTheme.MUTED)
	_hint_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_l.custom_minimum_size = Vector2(PANEL_W - 28.0, 0.0)
	v.add_child(_hint_l)
	_status_l = Label.new()
	_status_l.text = ""
	_status_l.add_theme_font_size_override("font_size", 13)
	_status_l.add_theme_color_override("font_color", Color(0.65, 1.0, 0.72))
	_status_l.visible = false
	v.add_child(_status_l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(_mini_btn("Parent", select_parent))
	row.add_child(_mini_btn("Undo", undo_last))
	row.add_child(_mini_btn("Reset", reset_selected))
	row.add_child(_mini_btn("Copy", copy_info))
	row.add_child(_mini_btn("Close", close))
	v.add_child(row)


func _mini_btn(label_text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = label_text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	b.custom_minimum_size = Vector2(68.0, 30.0)
	b.pressed.connect(cb)
	return b


func _bar_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_panel_drag = mb.pressed
	elif ev is InputEventMouseMotion and _panel_drag:
		var mm: InputEventMouseMotion = ev as InputEventMouseMotion
		_win.position += mm.relative
		_win.position.x = clampf(_win.position.x, 0.0, 1920.0 - 80.0)
		_win.position.y = clampf(_win.position.y, 0.0, 1080.0 - 40.0)


func _input(ev: InputEvent) -> void:
	if ev is InputEventKey:
		var k: InputEventKey = ev as InputEventKey
		if not k.pressed:
			return
		if not k.echo and (k.is_action_pressed("dev_object_inspector") or k.keycode == KEY_ESCAPE):
			close()
			get_viewport().set_input_as_handled()
			return
		if k.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
			if is_instance_valid(_sel):
				var step: float = STEP_FAST if k.shift_pressed else (STEP_FINE if k.alt_pressed else STEP_NORMAL)
				var dx: float = float(int(k.keycode == KEY_RIGHT) - int(k.keycode == KEY_LEFT)) * step
				var dy: float = float(int(k.keycode == KEY_DOWN) - int(k.keycode == KEY_UP)) * step
				nudge_selected(Vector2(dx, dy))
			get_viewport().set_input_as_handled()
			return
		if k.keycode in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT]:
			if is_instance_valid(_sel):
				var base_f: float = ZOOM_FINE if k.shift_pressed else ZOOM_NORMAL
				var up: bool = k.keycode in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD]
				resize_selected(base_f if up else (1.0 / base_f))
			get_viewport().set_input_as_handled()
			return
		if not k.echo and k.keycode == KEY_Z and k.ctrl_pressed:
			undo_last()
			get_viewport().set_input_as_handled()
			return
		if not k.echo and k.keycode == KEY_R:
			if k.shift_pressed:
				reset_all()
			else:
				reset_selected()
			get_viewport().set_input_as_handled()
			return
		if not k.echo and k.keycode == KEY_P:
			select_parent()
			get_viewport().set_input_as_handled()
			return
		if not k.echo and k.keycode == KEY_C:
			copy_info()
			get_viewport().set_input_as_handled()
			return
		if not k.echo and k.keycode == KEY_TAB:
			_cycle_hit()
			get_viewport().set_input_as_handled()
			return
	elif ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			if not _win.get_global_rect().has_point(mb.position):
				if is_instance_valid(_sel):
					var base_w: float = ZOOM_FINE if mb.shift_pressed else ZOOM_NORMAL
					resize_selected(base_w if mb.button_index == MOUSE_BUTTON_WHEEL_UP else (1.0 / base_w))
				get_viewport().set_input_as_handled()
				return
		elif mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			if _obj_press:
				_obj_press = false
				_obj_dragging = false
				get_viewport().set_input_as_handled()
				return
	elif ev is InputEventMouseMotion:
		var mm: InputEventMouseMotion = ev as InputEventMouseMotion
		if _obj_press and is_instance_valid(_sel):
			if not _obj_dragging and mm.position.distance_to(_obj_press_pos) > 4.0:
				_obj_dragging = true
				_push_undo(_sel)
			if _obj_dragging:
				_move_by_screen(_sel, mm.relative)
				_refresh_panel()
				_catcher.queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if not _win.get_global_rect().has_point(mm.position):
			var hs: Array[CanvasItem] = _hits_at(mm.position)
			var top_h: CanvasItem = hs[0] if not hs.is_empty() else null
			if top_h != _hover:
				_hover = top_h
				_catcher.queue_redraw()
		elif _hover != null:
			_hover = null
			_catcher.queue_redraw()


func _on_catcher_press(pos: Vector2) -> void:
	var hits: Array[CanvasItem] = _hits_at(pos)
	if hits.is_empty():
		_sel = null
		_last_hits.clear()
		_refresh_panel()
		_catcher.queue_redraw()
		return
	var same_spot: bool = pos.distance_to(_last_click_pos) <= 6.0 and not _last_hits.is_empty()
	if same_spot and _sel != null and hits.has(_sel):
		_last_hits = hits
		_last_hit_idx = (hits.find(_sel) + 1) % hits.size()
		select_node(hits[_last_hit_idx])
	else:
		_last_click_pos = pos
		_last_hits = hits
		_last_hit_idx = 0
		select_node(hits[0])
	_obj_press = is_instance_valid(_sel)
	_obj_dragging = false
	_obj_press_pos = pos


func _cycle_hit() -> void:
	if _last_hits.is_empty():
		return
	var alive: Array[CanvasItem] = []
	for h in _last_hits:
		if is_instance_valid(h):
			alive.append(h)
	_last_hits = alive
	if _last_hits.is_empty():
		return
	_last_hit_idx = (_last_hit_idx + 1) % _last_hits.size()
	select_node(_last_hits[_last_hit_idx])


func select_node(ci: CanvasItem) -> void:
	_sel = ci
	if is_instance_valid(ci):
		_remember_original(ci)
	_refresh_panel()
	if is_instance_valid(_catcher):
		_catcher.queue_redraw()


func select_parent() -> void:
	if not is_instance_valid(_sel):
		return
	var p: Node = _sel.get_parent()
	while p != null:
		if p is CanvasItem and not (p is Window):
			select_node(p as CanvasItem)
			return
		p = p.get_parent()


func nudge_selected(delta_screen: Vector2) -> void:
	if not is_instance_valid(_sel):
		return
	_push_undo(_sel)
	_move_by_screen(_sel, delta_screen)
	_refresh_panel()
	if is_instance_valid(_catcher):
		_catcher.queue_redraw()


func resize_selected(factor: float) -> void:
	if not is_instance_valid(_sel) or factor <= 0.0:
		return
	_push_undo(_sel)
	var before_c: Vector2 = _screen_rect(_sel).get_center()
	if _uses_size_resize(_sel):
		var ctrl: Control = _sel as Control
		var new_sz: Vector2 = (ctrl.size * factor).clamp(Vector2(4.0, 4.0), Vector2(4096.0, 4096.0))
		ctrl.size = new_sz
		if ctrl.custom_minimum_size != Vector2.ZERO:
			ctrl.custom_minimum_size = new_sz
	elif _sel is Control:
		var ctrl2: Control = _sel as Control
		ctrl2.scale = (ctrl2.scale * factor).clamp(Vector2(0.05, 0.05), Vector2(20.0, 20.0))
	elif _sel is Node2D:
		var n2: Node2D = _sel as Node2D
		n2.scale = (n2.scale * factor).clamp(Vector2(0.05, 0.05), Vector2(20.0, 20.0))
	var after_c: Vector2 = _screen_rect(_sel).get_center()
	_move_by_screen(_sel, before_c - after_c)
	_refresh_panel()
	if is_instance_valid(_catcher):
		_catcher.queue_redraw()


func undo_last() -> void:
	if _undo.is_empty():
		return
	var snap: Dictionary = _undo.pop_back()
	_apply_snapshot(snap)
	_refresh_panel()
	if is_instance_valid(_catcher):
		_catcher.queue_redraw()


func reset_selected() -> void:
	if not is_instance_valid(_sel):
		return
	var iid: int = _sel.get_instance_id()
	if not _originals.has(iid):
		return
	_push_undo(_sel)
	_apply_snapshot(_originals[iid] as Dictionary)
	_refresh_panel()
	if is_instance_valid(_catcher):
		_catcher.queue_redraw()


func reset_all() -> void:
	for k in _originals.keys():
		_apply_snapshot(_originals[k] as Dictionary)
	_undo.clear()
	_refresh_panel()
	if is_instance_valid(_catcher):
		_catcher.queue_redraw()


func copy_info() -> void:
	if not is_instance_valid(_sel):
		return
	var txt: String = _format_copy(_sel)
	DisplayServer.clipboard_set(txt)
	print("[ObjectInspector] ", txt)
	_status_l.text = "Đã copy tọa độ & kích thước vào Clipboard!"
	_status_l.visible = true


static func _uses_size_resize(ci: CanvasItem) -> bool:
	if not (ci is Control):
		return false
	var ctrl: Control = ci as Control
	if ctrl.get_child_count() > 0:
		return false
	return ctrl is TextureRect or ctrl is NinePatchRect or ctrl is ColorRect or ctrl is Panel


func _snapshot(ci: CanvasItem) -> Dictionary:
	if ci is Control:
		var c: Control = ci as Control
		return {"node": ci, "kind": "control", "pos": c.position, "sz": c.size, "min_sz": c.custom_minimum_size, "sc": c.scale}
	var n2: Node2D = ci as Node2D
	return {"node": ci, "kind": "node2d", "pos": n2.position, "sc": n2.scale}


func _remember_original(ci: CanvasItem) -> void:
	var iid: int = ci.get_instance_id()
	if not _originals.has(iid):
		_originals[iid] = _snapshot(ci)


func _push_undo(ci: CanvasItem) -> void:
	_remember_original(ci)
	_undo.append(_snapshot(ci))
	if _undo.size() > 300:
		_undo.pop_front()


func _apply_snapshot(snap: Dictionary) -> void:
	var raw_node: Variant = snap.get("node", null)
	if not is_instance_valid(raw_node):
		return
	var ci: CanvasItem = raw_node as CanvasItem
	if String(snap.get("kind", "")) == "control" and ci is Control:
		var c: Control = ci as Control
		c.size = snap["sz"] as Vector2
		c.custom_minimum_size = snap["min_sz"] as Vector2
		c.scale = snap["sc"] as Vector2
		c.position = snap["pos"] as Vector2
	elif ci is Node2D:
		var n2: Node2D = ci as Node2D
		n2.scale = snap["sc"] as Vector2
		n2.position = snap["pos"] as Vector2


static func _move_by_screen(ci: CanvasItem, delta_screen: Vector2) -> void:
	var par: Node = ci.get_parent()
	var pxform: Transform2D = (par as CanvasItem).get_global_transform_with_canvas() if par is CanvasItem else ci.get_canvas_transform()
	var local_delta: Vector2 = pxform.affine_inverse().basis_xform(delta_screen)
	if ci is Control:
		(ci as Control).position += local_delta
	elif ci is Node2D:
		(ci as Node2D).position += local_delta


static func _xform_rect(xf: Transform2D, r: Rect2) -> Rect2:
	var p0: Vector2 = xf * r.position
	var p1: Vector2 = xf * Vector2(r.end.x, r.position.y)
	var p2: Vector2 = xf * r.end
	var p3: Vector2 = xf * Vector2(r.position.x, r.end.y)
	var min_x: float = minf(minf(p0.x, p1.x), minf(p2.x, p3.x))
	var min_y: float = minf(minf(p0.y, p1.y), minf(p2.y, p3.y))
	var max_x: float = maxf(maxf(p0.x, p1.x), maxf(p2.x, p3.x))
	var max_y: float = maxf(maxf(p0.y, p1.y), maxf(p2.y, p3.y))
	return Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))


static func _screen_rect(ci: CanvasItem) -> Rect2:
	if not is_instance_valid(ci):
		return Rect2()
	if ci is Control:
		var c: Control = ci as Control
		return _xform_rect(c.get_global_transform_with_canvas(), Rect2(Vector2.ZERO, c.size))
	if ci is Sprite2D:
		var sp: Sprite2D = ci as Sprite2D
		if sp.texture == null:
			return Rect2()
		return _xform_rect(sp.get_global_transform_with_canvas(), sp.get_rect())
	if ci is Polygon2D:
		var poly: Polygon2D = ci as Polygon2D
		var pts: PackedVector2Array = poly.polygon
		if pts.size() < 3:
			return Rect2()
		var lo: Vector2 = pts[0]
		var hi: Vector2 = pts[0]
		for q in pts:
			lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
			hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
		return _xform_rect(poly.get_global_transform_with_canvas(), Rect2(lo, hi - lo))
	return Rect2()


func _hits_at(pos: Vector2) -> Array[CanvasItem]:
	var entries: Array[Dictionary] = []
	var order_ref: Array[int] = [0]
	_collect(get_tree().root, 0, pos, entries, order_ref)
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var la: int = int(a["layer"])
		var lb: int = int(b["layer"])
		if la != lb:
			return la > lb
		var za: int = int(a["z"])
		var zb: int = int(b["z"])
		if za != zb:
			return za > zb
		var aa: float = float(a["area"])
		var ab: float = float(b["area"])
		if not is_equal_approx(aa, ab):
			return aa < ab
		return int(a["order"]) > int(b["order"]))
	var out: Array[CanvasItem] = []
	for e in entries:
		out.append(e["node"] as CanvasItem)
	return out


func _collect(node: Node, cur_layer: int, pos: Vector2, out: Array[Dictionary], order_ref: Array[int]) -> void:
	if node == self or node is TextInspector or node is WoodCursor or node is FpsCounter or node is Toasts:
		return
	var next_layer: int = cur_layer
	if node is CanvasLayer:
		var cl: CanvasLayer = node as CanvasLayer
		if not cl.visible or cl.layer >= 120:
			return
		next_layer = cl.layer
	elif node is CanvasItem:
		var ci: CanvasItem = node as CanvasItem
		if not ci.visible:
			return
		if _pickable_at(ci, pos):
			var r: Rect2 = _screen_rect(ci)
			order_ref[0] += 1
			out.append({
				"node": ci,
				"layer": next_layer,
				"z": _abs_z(ci),
				"area": r.get_area(),
				"order": order_ref[0],
			})
	for child in node.get_children():
		_collect(child, next_layer, pos, out, order_ref)


func _pickable_at(ci: CanvasItem, pos: Vector2) -> bool:
	if not ci.is_visible_in_tree():
		return false
	var r: Rect2 = _screen_rect(ci)
	if r.size.x < 4.0 or r.size.y < 4.0 or not r.has_point(pos):
		return false
	if ci is Control:
		var c: Control = ci as Control
		if r.size.x >= 1880.0 and r.size.y >= 1040.0:
			return false
		if c is TextureRect:
			return (c as TextureRect).texture != null
		if c is NinePatchRect:
			return (c as NinePatchRect).texture != null
		if c is BaseButton or c is Label or c is RichTextLabel or c is ColorRect or c is Panel or c is PanelContainer:
			return true
		if c is HpBar or c is ElementIcon or c is MarbleView or c is TicketView or c is SpellCard or c is ArtifactCard or c is EnemyView or c is Creature:
			return true
		return c.get_script() != null and not (c is Container)
	if ci is Sprite2D:
		var sp: Sprite2D = ci as Sprite2D
		if sp.texture == null:
			return false
		var lp: Vector2 = sp.get_global_transform_with_canvas().affine_inverse() * pos
		var sr: Rect2 = sp.get_rect()
		if not sr.has_point(lp):
			return false
		var img: Image = sp.texture.get_image()
		if img != null and not img.is_compressed():
			var uv: Vector2 = (lp - sr.position) / Vector2(maxf(1.0, sr.size.x), maxf(1.0, sr.size.y))
			var px: int = clampi(int(uv.x * float(img.get_width())), 0, img.get_width() - 1)
			var py: int = clampi(int(uv.y * float(img.get_height())), 0, img.get_height() - 1)
			if img.get_pixel(px, py).a < 0.08:
				return false
		return true
	if ci is Polygon2D:
		return (ci as Polygon2D).polygon.size() >= 3
	return false


static func _abs_z(ci: CanvasItem) -> int:
	var z := 0
	var n: Node = ci
	while n is CanvasItem:
		var item: CanvasItem = n as CanvasItem
		z += item.z_index
		if not item.z_as_relative:
			break
		n = n.get_parent()
	return z


static func _tex_tag(ci: CanvasItem) -> String:
	var t: Texture2D = null
	if ci is TextureRect:
		t = (ci as TextureRect).texture
	elif ci is NinePatchRect:
		t = (ci as NinePatchRect).texture
	elif ci is Sprite2D:
		t = (ci as Sprite2D).texture
	if t != null and t.resource_path != "":
		return " [%s]" % t.resource_path.get_file()
	return ""


static func _node_label(ci: CanvasItem) -> String:
	var cls: String = ci.get_class()
	var scr: Script = ci.get_script() as Script
	if scr != null and scr.resource_path != "":
		cls = scr.resource_path.get_file().get_basename()
	return "%s (%s)%s" % [String(ci.name), cls, _tex_tag(ci)]


func _format_copy(ci: CanvasItem) -> String:
	var sr: Rect2 = _screen_rect(ci)
	if ci is Control:
		var c: Control = ci as Control
		return "%s | Screen Rect2(%.2f, %.2f, %.2f, %.2f) | pos=(%.2f, %.2f) size=(%.2f, %.2f) scale=(%.3f, %.3f)" % [
			_node_label(ci), sr.position.x, sr.position.y, sr.size.x, sr.size.y,
			c.position.x, c.position.y, c.size.x, c.size.y, c.scale.x, c.scale.y]
	var n2: Node2D = ci as Node2D
	return "%s | Screen Rect2(%.2f, %.2f, %.2f, %.2f) | pos=(%.2f, %.2f) scale=(%.3f, %.3f)" % [
		_node_label(ci), sr.position.x, sr.position.y, sr.size.x, sr.size.y,
		n2.position.x, n2.position.y, n2.scale.x, n2.scale.y]


func _refresh_panel() -> void:
	if not is_instance_valid(_title_l):
		return
	_status_l.visible = false
	if not is_instance_valid(_sel):
		_title_l.text = "Chưa chọn object nào."
		_info_l.text = "Click vào bất kỳ object nào trên màn hình."
		return
	var layer_note := ""
	if _last_hits.size() > 1 and _last_hits.has(_sel):
		layer_note = "  [%d/%d]" % [_last_hits.find(_sel) + 1, _last_hits.size()]
	_title_l.text = _node_label(_sel) + layer_note
	var sr: Rect2 = _screen_rect(_sel)
	if _sel is Control:
		var c: Control = _sel as Control
		var mode: String = "size" if _uses_size_resize(_sel) else "scale"
		_info_l.text = "Screen: Rect2(%.1f, %.1f, %.1f, %.1f)\nLocal pos: (%.1f, %.1f)  |  Size: (%.1f, %.1f)\nScale: (%.3f, %.3f)  |  Resize: %s" % [
			sr.position.x, sr.position.y, sr.size.x, sr.size.y,
			c.position.x, c.position.y, c.size.x, c.size.y,
			c.scale.x, c.scale.y, mode]
	elif _sel is Node2D:
		var n2: Node2D = _sel as Node2D
		_info_l.text = "Screen: Rect2(%.1f, %.1f, %.1f, %.1f)\nLocal pos: (%.1f, %.1f)  |  Scale: (%.3f, %.3f)" % [
			sr.position.x, sr.position.y, sr.size.x, sr.size.y,
			n2.position.x, n2.position.y, n2.scale.x, n2.scale.y]


class _Catcher extends Control:
	var inspector: ObjectInspector

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				inspector._on_catcher_press(mb.position)
				accept_event()

	func _draw() -> void:
		if is_instance_valid(inspector._hover) and inspector._hover != inspector._sel and inspector._hover.is_visible_in_tree():
			var hr: Rect2 = ObjectInspector._screen_rect(inspector._hover)
			if hr.has_area():
				draw_rect(hr.grow(1.5), Color(1.0, 0.92, 0.35, 0.85), false, 1.5)
		if is_instance_valid(inspector._sel) and inspector._sel.is_visible_in_tree():
			var sr: Rect2 = ObjectInspector._screen_rect(inspector._sel)
			if sr.has_area():
				draw_rect(sr.grow(2.0), Color(1.0, 0.45, 0.12, 1.0), false, 2.5)
				var hs := Vector2(ObjectInspector.HANDLE_SZ, ObjectInspector.HANDLE_SZ)
				var corners: Array[Vector2] = [sr.position, Vector2(sr.end.x, sr.position.y), sr.end, Vector2(sr.position.x, sr.end.y)]
				for pt in corners:
					draw_rect(Rect2(pt - hs * 0.5, hs), Color(1.0, 0.88, 0.3))
					draw_rect(Rect2(pt - hs * 0.5, hs), Color(0.1, 0.08, 0.05), false, 1.5)
				var mid: Vector2 = sr.get_center()
				draw_line(mid - Vector2(6.0, 0.0), mid + Vector2(6.0, 0.0), Color(1.0, 0.85, 0.3, 0.9), 1.5)
				draw_line(mid - Vector2(0.0, 6.0), mid + Vector2(0.0, 6.0), Color(1.0, 0.85, 0.3, 0.9), 1.5)
