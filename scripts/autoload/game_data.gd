extends Node
## Static game data: the spell database + Dev-mode live hot-reload from SpellCardStudio.

var db: SpellDB

var _watch_enabled: bool = false
var _poll_acc: float = 0.0
var _last_studio_mt: int = 0
var _last_balance_mt: int = 0


func _init() -> void:
	db = SpellDB.from_marbles()  # (the new cards, 2026-11-21; data/spells.json: the old 200 spells, tests only)


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_args()
	var is_tool_or_headless: bool = ("-s" in args or "--script" in args or "--headless" in args or DisplayServer.get_name() == "headless")
	_watch_enabled = (not is_tool_or_headless) and (not OS.has_feature("standalone"))
	_last_studio_mt = _mtime_of(StudioCardData.DATA_PATH)
	_last_balance_mt = _mtime_of(MarbleCards.BALANCE_PATH)
	set_process(_watch_enabled)
	set_process_unhandled_key_input(_watch_enabled)


func _mtime_of(res_path: String) -> int:
	if not FileAccess.file_exists(res_path):
		return 0
	return FileAccess.get_modified_time(res_path)


func _process(delta: float) -> void:
	if not _watch_enabled:
		return
	_poll_acc += delta
	if _poll_acc < 1.0:
		return
	_poll_acc = 0.0
	var s_mt: int = _mtime_of(StudioCardData.DATA_PATH)
	var b_mt: int = _mtime_of(MarbleCards.BALANCE_PATH)
	if s_mt != _last_studio_mt or b_mt != _last_balance_mt:
		_last_studio_mt = s_mt
		_last_balance_mt = b_mt
		reload_from_studio(true)


func _unhandled_key_input(ev: InputEvent) -> void:
	if not _watch_enabled:
		return
	if ev is InputEventKey and ev.pressed and not ev.echo and (ev as InputEventKey).keycode == KEY_F8:
		if UiSkin.dev_keys():
			_last_studio_mt = _mtime_of(StudioCardData.DATA_PATH)
			_last_balance_mt = _mtime_of(MarbleCards.BALANCE_PATH)
			reload_from_studio(true)


## Reloads MarbleCards balance overrides, StudioCardData visuals, SpellDB, and all live SpellCard widgets.
func reload_from_studio(show_toast: bool = false) -> void:
	MarbleCards.reload()
	StudioCardData.reload(true)
	db = SpellDB.from_marbles()
	var tree: SceneTree = get_tree()
	if tree != null and tree.root != null:
		_refresh_live_cards_recursive(tree.root)
		if show_toast and tree.root.has_node("Events"):
			Events.toast.emit("Synced cards from Spell Card Studio", Color(0.55, 1.0, 0.72))


func _refresh_live_cards_recursive(node: Node) -> void:
	if node is SpellCard:
		(node as SpellCard).reload_from_studio()
	for ch in node.get_children():
		_refresh_live_cards_recursive(ch)


func spell_color(pattern: String) -> Color:
	if pattern.is_empty():
		return Color(1.0, 0.85, 0.4)
	var c := Color(0, 0, 0, 0)
	for ch in pattern:
		c += Elements.COLORS.get(ch, Color(0.6, 0.6, 0.6))
	c /= pattern.length()
	c.a = 1.0
	return c
