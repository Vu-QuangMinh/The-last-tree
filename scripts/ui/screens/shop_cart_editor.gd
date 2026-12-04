class_name ShopCartEditor
extends RefCounted
## F6 zoomed-cart item scale editor for ShopScreen (extracted from shop_screen.gd).

var scr: ShopScreen
var editing := false
var sel := ""
var undo: Array = []
var label: Label
var pending := false


func _init(p_scr: ShopScreen) -> void:
	scr = p_scr


func load_layout() -> void:
	if not FileAccess.file_exists(ShopScreen.CART_LAYOUT_PATH):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(ShopScreen.CART_LAYOUT_PATH))
	if d is Dictionary and d.get("mult") is Dictionary:
		for k: String in scr._mult:
			if d["mult"].has(k):
				scr._mult[k] = clampf(float(d["mult"][k]), 0.3, 3.0)


func save_layout() -> void:
	var f := FileAccess.open(ShopScreen.CART_LAYOUT_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"mult": scr._mult}, "\t"))
		f.close()


static func cat(kind: String) -> String:
	return {"spell": "card", "bottle": "bottle", "upgrade": "wax", "heal": "soup", "artifact": "artifact"}.get(kind, "")


func toggle() -> void:
	if not editing and not scr._zoomed:
		return
	editing = not editing
	if editing:
		sel = ""
		undo.clear()
		if label == null:
			label = UiTheme.label("", 22, Color(1.0, 0.93, 0.6))
			label.add_theme_constant_override("outline_size", 6)
			label.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02))
			label.position = Vector2(330.0, 12.0)
			label.z_as_relative = false
			label.z_index = 300
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			scr.add_child(label)
		label.visible = true
	else:
		save_layout()
		if label != null:
			label.visible = false
		Events.toast.emit("Cart sizes saved", UiTheme.ACCENT)
	_update_text()


func _update_text() -> void:
	if label == null:
		return
	var s := "click an item to choose its kind" if sel == "" else "%s x%.2f  (wheel / + - : size, Shift: fine, Ctrl+Z: undo)" % [sel, float(scr._mult[sel])]
	label.text = "F6 EDIT  -  " + s + "  -  F6 again: save"


func handle_input(ev: InputEvent) -> bool:
	if ev is InputEventMouseButton and ev.pressed:
		var mp: Vector2 = ev.position
		if ev.button_index == MOUSE_BUTTON_LEFT:
			for b in scr._boxes:
				if not is_instance_valid(b) or not b.visible:
					continue
				var tag: Control = b.get_meta("btn", null)
				var hit: bool = tag != null and is_instance_valid(tag) and ShopScreen._under(tag, mp)
				for k in scr._item_parts(b):
					if ShopScreen._under(k, mp):
						hit = true
				if hit:
					sel = cat(String(b.get_meta("kind", "")))
					_update_text()
					return true
			return false
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if sel != "":
				_resize((0.01 if ev.shift_pressed else 0.05) * (1.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0))
			return true
		return false
	if ev is InputEventKey and ev.pressed:
		var step := 0.01 if ev.shift_pressed else 0.05
		if ev.keycode == KEY_EQUAL or ev.keycode == KEY_KP_ADD:
			if sel != "":
				_resize(step)
			return true
		if ev.keycode == KEY_MINUS or ev.keycode == KEY_KP_SUBTRACT:
			if sel != "":
				_resize(-step)
			return true
		if ev.keycode == KEY_Z and ev.ctrl_pressed:
			if not undo.is_empty():
				scr._mult = undo.pop_back()
				_apply()
				_update_text()
			return true
	return false


func _resize(d: float) -> void:
	undo.append(scr._mult.duplicate())
	scr._mult[sel] = clampf(float(scr._mult[sel]) + d, 0.3, 3.0)
	_apply()
	_update_text()


func _apply() -> void:
	for b in scr._boxes:
		if is_instance_valid(b) and String(b.get_meta("kind", "")) == "spell":
			b.scale = Vector2.ONE * float(scr._mult["card"])
	if not pending:
		pending = true
		(func():
			pending = false
			scr._refresh()).call_deferred()


func tick() -> void:
	for b in scr._boxes:
		if not is_instance_valid(b):
			continue
		var lit: bool = editing and sel != "" and cat(String(b.get_meta("kind", ""))) == sel
		for k in scr._item_parts(b):
			k.modulate = Color(1.35, 1.3, 1.0) if lit else Color.WHITE
