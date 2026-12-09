class_name TestModeScreen
extends Control
## Test mode: pick enemies (1 to 5, from every act), spells, artifacts, bottles and tickets, then fight. After the fight
## you come back here with the same picks. Each category has its own tab inside Fight so the picker grid (especially
## All Spells) gets generous room and big readable cards.

signal fight_requested(enemy_ids: Array, spells: Array, artifacts: Array, bottles: Array, tickets: Array)
signal event_requested(event_id: String)  # the Events tab: straight into that "?" event
signal custom_requested(test_id: String)  # the Custom tab: one of the hand-made test scenes
signal run_test_requested  # the Run test tab: a whole run where any fight ahead on the map can be jumped to
signal back

const MAX_ENEMIES := 5
const MAX_SPELLS := 8
const MAX_ARTIFACTS := 10
const MAX_BOTTLES := 5  # (3 slots, 5 with the Bandolier)
const MAX_TICKETS := Tickets.SLOTS  # (2 slots on the TicketBar)

const KIND_ENEMIES := 0
const KIND_SPELLS := 1
const KIND_ARTIFACTS := 2
const KIND_BOTTLES := 3
const KIND_TICKETS := 4
const KINDS := ["Enemies", "Spells", "Artifacts", "Bottles", "Tickets"]

const TILE := Vector2(132, 112)  # an artifact / bottle tile in the rows
const TICKET_TILE := Vector2(212, 126)  # a ticket tile (TicketView + name + use scope)
const ENEMY_SLOT := Vector2(224, 68)  # a picked enemy chip in the active row
const THUMB := 156  # an enemy thumbnail in the All Enemies grid
const ACTIVE_ZOOM := 0.78  # active spell slots (8 cards + random slot fit cleanly on one row)
const LIST_ZOOM := 1.04  # All Spells picker cards: large, clear, fills 11 full columns cleanly

const TIER_ORDER := {"common": 0, "rare": 1, "legendary": 2}
const SAVE_PATH := "user://test_mode.json"
const DRAG_START := 10.0
## The 8 spells a fresh Test mode starts with: the hardest hitters (and one big defence) that can be cast every turn (no Fleeting spell like Annihilate / World's End, no cooldown), so a test fight is about the enemy, not the loadout.
const STRONGEST := ["supernova", "solar_flare", "meteor", "hurricane", "tidal_wave", "deluge", "steam_titan", "elemental_fury"]
const SORTS := ["Rarity", "Type", "Length"]
const SPELL_FILTERS := [["all", "All"], ["damage", "Damage"], ["defense", "Defense"], ["utility", "Utility"]]
const RARITY_ORDER := {"common": 0, "rare": 1, "legendary": 2}
const KIND_ORDER := {"damage": 0, "defense": 1, "utility": 2}
const TICKET_SCOPE_LABELS := {
	"any": ["Anywhere", Color(0.62, 0.88, 0.62)],
	"fight": ["In fight", Color(1.0, 0.82, 0.45)],
	"rehearsal": ["Fight / Shop", Color(0.75, 0.85, 1.0)],
	"out": ["Out of fight", Color(0.65, 0.65, 0.68)],
	"pay": ["Shop / Event", Color(0.65, 0.65, 0.68)],
}

## What you picked last time (kept by Main between fights).
var state := {}

var _db: SpellDB
var _enemy_groups_cache: Array = []
var _enemy_tabs_wrap: HFlowContainer
var _enemy_tab_buttons: Array = []
var _active_row: HBoxContainer  # active picks of the current kind tab
var _active_zone: PanelContainer
var _list_scroll: ScrollContainer
var _list: HFlowContainer  # catalog grid of the current kind tab
var _random_box: HBoxContainer  # Random spell button + rolled card slot, beside the active spell row
var _random_slot: PanelContainer
var _random_id := ""
var _fight_btn: Button
var _summary_lbl: Label
var _active_head: Label
var _active_hint: Label
var _reset_btn: Button
var _clear_btn: Button
var _list_head: Label
var _kind_buttons: Array = []
var _spell_only: Array = []  # spell filters, sorter, search: only on the Spells tab
var _ticket_only: Array = []  # ticket scope filter: only on the Tickets tab
var _spell_filter := "all"
var _spell_filter_btns: Array = []
var _spell_search := ""
var _search_edit: LineEdit
var _ticket_fight_only := false
var _ticket_filter_btns: Array = []
var _press := {}  # {id, at, from: "list" / "random" / "active", card, idx}
var _float: Control
var _grab := Vector2.ZERO


class _TicketTile extends PanelContainer:
	func _make_custom_tooltip(for_text: String) -> Object:
		return Keywords.make_tooltip(for_text) if for_text != "" else null


func setup(p_state: Dictionary) -> void:
	state = p_state
	if state.is_empty():
		_load_state()


## 2026-11-11: every button of this screen is 30% narrower and 30% taller than before (a button that sizes itself to its words can't get narrower than them: it only gets taller).
const BTN_W := 0.7
const BTN_H := 1.3


func _shape(b: Button, sz := Vector2.ZERO) -> Button:
	var s := sz if sz != Vector2.ZERO else b.get_combined_minimum_size()
	b.custom_minimum_size = Vector2(s.x * BTN_W if sz != Vector2.ZERO else s.x, s.y * BTN_H)
	return b


func _load_state() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var d: Variant = JSON.parse_string(f.get_as_text())
	if not (d is Dictionary):
		return
	var dd: Dictionary = d
	for k in ["spells", "artifacts", "bottles", "tickets", "enemies", "random"]:
		if dd.has(k):
			state[k] = dd[k]
	for k in ["sort", "kind", "tab", "enemy_tab"]:
		if dd.has(k):
			state[k] = int(dd[k])
	# whatever was removed from the game since is dropped
	if state.has("spells"):
		state.spells = (state.spells as Array).filter(func(id): return not GameData.db.get_spell(String(id)).is_empty())
	if state.has("artifacts"):
		state.artifacts = (state.artifacts as Array).filter(func(id): return not Artifacts.get_def(String(id)).is_empty())
	if state.has("bottles"):
		state.bottles = (state.bottles as Array).filter(func(id): return not Bottles.get_def(String(id)).is_empty())
	if state.has("tickets"):
		state.tickets = (state.tickets as Array).filter(func(id): return not Tickets.get_def(String(id)).is_empty()).slice(0, MAX_TICKETS)
	if state.has("enemies"):
		state.enemies = (state.enemies as Array).filter(func(id): return EnemyDefs.E.has(String(id)))
	if String(state.get("random", "")) != "" and GameData.db.get_spell(String(state.random)).is_empty():
		state.random = ""


func _save_state() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(state))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.get_theme()
	_db = GameData.db
	if not state.has("spells"):
		state.spells = _default_spells()
	if not state.has("enemies"):
		state.enemies = []
	if not state.has("artifacts"):
		state.artifacts = []
	if not state.has("bottles"):
		state.bottles = []
	if not state.has("tickets"):
		state.tickets = []
	state.kind = clampi(int(state.get("kind", KIND_SPELLS)), 0, KINDS.size() - 1)
	if not state.has("sort"):
		state.sort = 0
	_random_id = String(state.get("random", ""))
	_enemy_groups_cache = _enemy_groups()
	state.enemy_tab = clampi(int(state.get("enemy_tab", 0)), 0, maxi(0, _enemy_groups_cache.size() - 1))

	var bd := Backdrop.new()
	bd.act = 1
	add_child(bd)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.58)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	# top-left screen tabs: Fight, Events, Custom, Run test
	var tabs := HBoxContainer.new()
	tabs.position = Vector2(30, 14)
	tabs.add_theme_constant_override("separation", 10)
	add_child(tabs)

	# --- Fight tab root: generous two-tier layout (compact Active bar on top, big catalog below)
	var root := VBoxContainer.new()
	root.position = Vector2(30, 76)
	root.size = Vector2(1860, 986)
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	# 1) Sub-tab bar: Enemies / Spells / Artifacts / Bottles / Tickets + compact enemy summary on the right
	var subbar := HBoxContainer.new()
	subbar.add_theme_constant_override("separation", 10)
	root.add_child(subbar)
	for k in KINDS.size():
		var kk: int = k
		var kb := UiTheme.button(KINDS[kk], func(): _set_kind(kk), 19)
		kb.toggle_mode = true
		kb.custom_minimum_size = Vector2(174, 44)
		subbar.add_child(kb)
		_kind_buttons.append(kb)
	var sub_spacer := Control.new()
	sub_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	subbar.add_child(sub_spacer)
	_summary_lbl = UiTheme.label("", 16, UiTheme.MUTED)
	_summary_lbl.remove_meta("hg")
	_summary_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	subbar.add_child(_summary_lbl)

	# 2) Active loadout zone (only the active picks for the open category; Random spell sits right next to Active spells)
	_active_zone = _zone(Color(1.0, 0.8, 0.35))
	root.add_child(_active_zone)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 6)
	_active_zone.add_child(av)
	var ah := HBoxContainer.new()
	ah.add_theme_constant_override("separation", 12)
	av.add_child(ah)
	_active_head = UiTheme.heading("", 21, UiTheme.ACCENT)
	ah.add_child(_active_head)
	_active_hint = UiTheme.label("", 15, UiTheme.MUTED)
	_active_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ah.add_child(_active_hint)
	var ah_spacer := Control.new()
	ah_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ah.add_child(ah_spacer)
	_reset_btn = UiTheme.button("Reset default", _reset_spells, 15)
	_reset_btn.custom_minimum_size = Vector2(130, 32)
	ah.add_child(_reset_btn)
	_clear_btn = UiTheme.button("Clear", _clear_current, 15)
	_clear_btn.custom_minimum_size = Vector2(88, 32)
	ah.add_child(_clear_btn)

	var abody := HBoxContainer.new()
	abody.add_theme_constant_override("separation", 16)
	av.add_child(abody)
	_active_row = HBoxContainer.new()
	_active_row.add_theme_constant_override("separation", 8)
	_active_row.custom_minimum_size = Vector2(0, SpellCard.H * ACTIVE_ZOOM)
	abody.add_child(_active_row)

	# Random spell picker sits on the right side of the Active Spells row so it takes 0 vertical space from All Spells
	_random_box = HBoxContainer.new()
	_random_box.add_theme_constant_override("separation", 12)
	abody.add_child(_random_box)
	var sep := ColorRect.new()
	sep.color = Color(1.0, 0.85, 0.5, 0.25)
	sep.custom_minimum_size = Vector2(2, SpellCard.H * ACTIVE_ZOOM)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_random_box.add_child(sep)
	var rctrl := VBoxContainer.new()
	rctrl.alignment = BoxContainer.ALIGNMENT_CENTER
	rctrl.add_theme_constant_override("separation", 8)
	_random_box.add_child(rctrl)
	var roll := UiTheme.button("🎲 Random\nspell", _roll_random, 17)
	roll.custom_minimum_size = Vector2(132, 62)
	rctrl.add_child(roll)
	var rhint := UiTheme.label("click or drag\ninto row", 13, UiTheme.MUTED)
	rhint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rctrl.add_child(rhint)
	_random_slot = PanelContainer.new()
	_random_slot.custom_minimum_size = Vector2(SpellCard.W, SpellCard.H) * ACTIVE_ZOOM
	_random_slot.add_theme_stylebox_override("panel", _slot_box())
	_random_box.add_child(_random_slot)

	# 3) Catalog zone (All Enemies / All Spells / All Artifacts / All Bottles / All Tickets) — expands to fill the rest of the screen
	var lz := _zone(Color(0.6, 0.72, 0.6))
	lz.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(lz)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	lz.add_child(lv)
	var lh := HBoxContainer.new()
	lh.add_theme_constant_override("separation", 12)
	lv.add_child(lh)
	_list_head = UiTheme.heading("", 22, Color(0.85, 0.92, 0.8))
	lh.add_child(_list_head)

	# Spell-only toolbar: quick type filter + sort + search
	var f_sep := Control.new()
	f_sep.custom_minimum_size = Vector2(8, 0)
	lh.add_child(f_sep)
	_spell_only.append(f_sep)
	for pair in SPELL_FILTERS:
		var fid: String = pair[0]
		var flbl: String = pair[1]
		var fb := UiTheme.button(flbl, func(): _set_spell_filter(fid), 15)
		fb.toggle_mode = true
		fb.custom_minimum_size = Vector2(86, 34)
		fb.set_meta("filter_id", fid)
		lh.add_child(fb)
		_spell_filter_btns.append(fb)
		_spell_only.append(fb)
	var lh_spacer := Control.new()
	lh_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lh.add_child(lh_spacer)
	var sort_lbl := UiTheme.label("Sort:", 16, UiTheme.MUTED)
	sort_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lh.add_child(sort_lbl)
	_spell_only.append(sort_lbl)
	var sort := OptionButton.new()
	for k in SORTS.size():
		sort.add_item(SORTS[k], k)
	sort.selected = int(state.sort)
	sort.custom_minimum_size = Vector2(124, 34)
	sort.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sort.item_selected.connect(func(k: int):
		state.sort = k
		_save_state()
		_build_list())
	lh.add_child(sort)
	_spell_only.append(sort)
	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "Search spell..."
	_search_edit.clear_button_enabled = true
	_search_edit.custom_minimum_size = Vector2(240, 34)
	_search_edit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_search_edit.text_changed.connect(func(txt: String):
		_spell_search = txt.strip_edges().to_lower()
		_build_list())
	lh.add_child(_search_edit)
	_spell_only.append(_search_edit)

	# Ticket-only toolbar: All vs Usable in fight
	for tf in [[false, "All tickets"], [true, "Usable in fight"]]:
		var only_fight: bool = tf[0]
		var tlbl: String = tf[1]
		var tb := UiTheme.button(tlbl, func(): _set_ticket_filter(only_fight), 15)
		tb.toggle_mode = true
		tb.custom_minimum_size = Vector2(146, 34)
		tb.set_meta("fight_only", only_fight)
		lh.add_child(tb)
		_ticket_filter_btns.append(tb)
		_ticket_only.append(tb)

	# Enemy group tabs (only visible on Enemies tab)
	_enemy_tabs_wrap = HFlowContainer.new()
	_enemy_tabs_wrap.add_theme_constant_override("h_separation", 8)
	_enemy_tabs_wrap.add_theme_constant_override("v_separation", 6)
	lv.add_child(_enemy_tabs_wrap)
	for g in _enemy_groups_cache.size():
		var gi: int = g
		var etb := UiTheme.button(String(_enemy_groups_cache[gi][0]), func():
			state.enemy_tab = gi
			_save_state()
			_build_list(), 15)
		etb.toggle_mode = true
		etb.custom_minimum_size = Vector2(0, 34)
		_enemy_tabs_wrap.add_child(etb)
		_enemy_tab_buttons.append(etb)

	# Spacious scrollable catalog grid
	_list_scroll = ScrollContainer.new()
	_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(_list_scroll)
	_list = HFlowContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.custom_minimum_size = Vector2(1800, 0)
	_list.add_theme_constant_override("h_separation", 10)
	_list.add_theme_constant_override("v_separation", 12)
	_list_scroll.add_child(_list)

	# --- Main menu and Fight!: top right, level with the tabs
	var rbar := HBoxContainer.new()
	rbar.add_theme_constant_override("separation", 16)
	rbar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	rbar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	rbar.offset_right = -30.0
	rbar.offset_top = 14.0
	add_child(rbar)
	rbar.add_child(_shape(UiTheme.button("Main menu", func(): back.emit(), 20), Vector2(200, 48)))
	_fight_btn = UiTheme.button("Fight!", func():
		fight_requested.emit(
			(state.enemies as Array).duplicate(),
			(state.spells as Array).duplicate(),
			(state.artifacts as Array).duplicate(),
			(state.bottles as Array).duplicate(),
			(state.tickets as Array).duplicate()), 24)
	_shape(_fight_btn, Vector2(200, 48))
	rbar.add_child(_fight_btn)

	_apply_kind()
	_refresh()
	_build_list()
	var pages: Array = [root, _events_page(), _custom_page(), _run_test_page()]
	for k in TABS.size():
		var kk: int = k
		var b := UiTheme.button(TABS[kk], func(): _show_tab(kk), 22)
		_shape(b, Vector2(200, 48))
		b.toggle_mode = true
		tabs.add_child(b)
		_tab_buttons.append(b)
	_pages = pages
	_show_tab(clampi(int(state.get("tab", 0)), 0, TABS.size() - 1))


const TABS := ["Fight", "Events", "Custom", "Run test"]
var _pages: Array = []
var _tab_buttons: Array = []


func _show_tab(k: int) -> void:
	state.tab = k
	_save_state()
	for i in _pages.size():
		_pages[i].visible = i == k
		_tab_buttons[i].set_pressed_no_signal(i == k)
		_tab_buttons[i].modulate = Color.WHITE if i == k else Color(0.6, 0.6, 0.6)
	_fight_btn.visible = k == 0


## Events: every "?" event, one button each. You go straight into it (a throwaway run: 999 coins, full HP), and come back here.
func _events_page() -> Control:
	var v := VBoxContainer.new()
	v.position = Vector2(30, 76)
	v.size = Vector2(1860, 986)
	v.add_theme_constant_override("separation", 12)
	add_child(v)
	v.add_child(UiTheme.heading("Events", 28, UiTheme.ACCENT))
	v.add_child(UiTheme.label("Go straight into a \"?\" event. You get a throwaway run (999 coins, full HP) and come back here afterwards.", 18, UiTheme.MUTED))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	flow.custom_minimum_size = Vector2(1840, 0)
	v.add_child(flow)
	for ev in MapEvents.ALL:
		var id: String = ev.id
		var b := UiTheme.button(ev.title, func(): event_requested.emit(id), 20)
		_shape(b, Vector2(420, 56))
		b.tooltip_text = ev.text
		flow.add_child(b)
	var mb := UiTheme.button("The Merchant", func(): event_requested.emit("merchant"), 20)
	_shape(mb, Vector2(420, 56))
	mb.tooltip_text = "The merchant's shop and his quests."
	flow.add_child(mb)
	return v


## Run test: a whole run, as in a normal game, but on the map you can click any fight ahead (a mini boss, the boss),
## not just the next room. The fights on the way count as won, with their rewards (RunSkip).
func _run_test_page() -> Control:
	var v := VBoxContainer.new()
	v.position = Vector2(30, 76)
	v.size = Vector2(1860, 986)
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	v.add_child(UiTheme.heading("Run test", 28, UiTheme.ACCENT))
	var words := UiTheme.label("A whole run, as in a normal game: you pick a keepsake and go. On the map you can click ANY fight ahead of you " +
		"(a normal fight, a mini boss or the boss), not just the next room. The run walks there along the paths as if you had won every fight on " +
		"the way, and you get what they give: coins, a card or a marble (one of the three offered, at random), a mini boss's artifact, the tickets " +
		"they drop. \"?\" rooms, campfires and the shop on the way are walked past; a treasure room gives an artifact. You take no damage on the way.\n\n" +
		"Nothing is saved or recorded: your own saved run is left alone.", 20, UiTheme.MUTED)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size = Vector2(1400, 0)
	v.add_child(words)
	var b := UiTheme.button("Start a run test", func(): run_test_requested.emit(), 24)
	_shape(b, Vector2(360, 64))
	v.add_child(b)
	return v


## Custom: hand-made test scenes (more to come).
const CUSTOM := [  # [id, label, what it shows]
	["armadillo_fight", "Anxious Armadillo: the fight", "The whole fight (20 Essence, +2 Thorns a turn, he never attacks), then his ending."],
	["armadillo_end", "Anxious Armadillo: the ending only", "He starts with 1 Essence (Fire): chant one F and his ending plays."],
	["card_fx", "Card animations", "Three enemies that never die and every card in a list: click a card to watch its animation (nothing is cast)."],
]


func _custom_page() -> Control:
	var v := VBoxContainer.new()
	v.position = Vector2(30, 76)
	v.size = Vector2(1860, 986)
	v.add_theme_constant_override("separation", 12)
	add_child(v)
	v.add_child(UiTheme.heading("Custom", 28, UiTheme.ACCENT))
	if CUSTOM.is_empty():
		v.add_child(UiTheme.label("Nothing here yet.", 20, UiTheme.MUTED))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	flow.custom_minimum_size = Vector2(1840, 0)
	v.add_child(flow)
	for c in CUSTOM:
		var id: String = c[0]
		var b := UiTheme.button(c[1], func(): custom_requested.emit(id), 20)
		_shape(b, Vector2(420, 56))
		b.tooltip_text = c[2]
		flow.add_child(b)
	return v


func _zone(edge: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.02, 0.58)
	sb.border_color = Color(edge, 0.55)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	return p


func _slot_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.22)
	sb.border_color = Color(1.0, 0.85, 0.5, 0.35)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	return sb


## [label, ids] for every act's normal enemies, mini bosses, bosses, the ones kept in reserve, and the pieces / summons.
func _enemy_groups() -> Array:
	var out := []
	for act in [1, 2, 3]:
		var in_fights := EnemyDefs.fight_ids(act)
		var linked := EnemyDefs.linked_members()
		out.append(["Act %d" % act, EnemyDefs.E.keys().filter(func(k): return EnemyDefs.E[k].act == act and not EnemyDefs.E[k].get("elite", false) and not EnemyDefs.E[k].get("boss", false) and (not EnemyDefs.E[k].get("member", false) or k in in_fights) and not (k in linked))
			+ EnemyDefs.LINKED.keys().filter(func(k): return int(EnemyDefs.LINKED[k].act) == act)])
		out.append(["Act %d Mini Bosses" % act, EnemyDefs.E.keys().filter(func(k): return EnemyDefs.E[k].act == act and EnemyDefs.E[k].get("elite", false) and not EnemyDefs.E[k].get("member", false))
			+ EnemyDefs.ELITE_GROUPS.keys().filter(func(k): return EnemyDefs.ELITE_GROUPS[k].act == act)])
		out.append(["Act %d Bosses" % act, EnemyDefs.E.keys().filter(func(k): return EnemyDefs.E[k].act == act and EnemyDefs.E[k].get("boss", false) and not EnemyDefs.E[k].get("member", false))])
	out.append(["In reserve", EnemyDefs.E.keys().filter(func(k): return EnemyDefs.E[k].act == 0)])
	var shown := {}
	for g in out:
		for id in g[1]:
			for x in EnemyDefs.ids_of(String(id)):
				shown[x] = true
	out.append(["Pieces & summons", EnemyDefs.E.keys().filter(func(k): return not shown.has(k))])
	for g in out:
		g[1] = (g[1] as Array).filter(func(id): return not EnemyDefs.is_hidden(String(id)))
	return out.filter(func(g): return not (g[1] as Array).is_empty())


func _enemy_tex(id: String) -> Texture2D:
	var first: String = String(EnemyDefs.LINKED[id].get("thumb", EnemyDefs.ids_of(id)[0])) if EnemyDefs.LINKED.has(id) else String(EnemyDefs.ids_of(id)[0])
	var act := int(EnemyDefs.E[first].get("act", 1)) if EnemyDefs.E.has(first) else 1
	var tex := Creature._puppet_tex(String(Creature.PUPPET_FILES.get(first, first)), act)
	if tex == null:
		tex = Creature._puppet_tex(first + "_white", act)
	return tex


func _enemy_thumb(id: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(THUMB, THUMB)
	b.clip_contents = true
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = EnemyDefs.name_of(id)
	b.pressed.connect(func(): _add_enemy(id))
	var tex := _enemy_tex(id)
	if tex != null:
		var trect := TextureRect.new()
		trect.texture = tex
		trect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		trect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		trect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		trect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(trect)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.65)
	shade.anchor_top = 1.0
	shade.anchor_right = 1.0
	shade.anchor_bottom = 1.0
	shade.offset_top = -36
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(shade)
	var lbl := UiTheme.label(EnemyDefs.name_of(id), 14, Color.WHITE)
	lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(lbl)
	return b


func _enemy_chip(id: String, idx: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = ENEMY_SLOT
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = "Click to remove " + String(EnemyDefs.E[id].name)
	b.pressed.connect(func():
		(state.enemies as Array).remove_at(idx)
		Audio.play("ui_click", -6.0)
		_refresh())
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var tex := _enemy_tex(id)
	if tex != null:
		var trect := TextureRect.new()
		trect.texture = tex
		trect.custom_minimum_size = Vector2(52, 52)
		trect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		trect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		trect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(trect)
	var lbl := UiTheme.label(String(EnemyDefs.E[id].name), 15, Color(1.0, 0.92, 0.88))
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(lbl)
	var x := UiTheme.label("✕", 16, Color(1.0, 0.55, 0.5))
	x.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(x)
	return b


func _add_enemy(id: String) -> void:
	var ids := EnemyDefs.ids_of(id)
	var cur: Array = state.enemies
	if cur.size() + ids.size() > MAX_ENEMIES:
		Events.toast.emit("Up to 5 enemies.", UiTheme.DANGER)
		return
	cur.append_array(ids)
	Audio.play("elem_pickup")
	_refresh()


func _default_spells() -> Array:
	var picked: Array = STRONGEST.filter(func(id): return not _db.get_spell(String(id)).is_empty()).slice(0, MAX_SPELLS)
	if picked.is_empty():
		for s in _db.starters():
			if picked.size() < MAX_SPELLS:
				picked.append(String(s.id))
		for s in _db.all_spells:
			var sid := String(s.id)
			if picked.size() < MAX_SPELLS and not (sid in picked):
				picked.append(sid)
	return picked


func _reset_spells() -> void:
	state.spells = _default_spells()
	Audio.play("loadout_swap")
	_refresh()


func _clear_current() -> void:
	var picks := _picks()
	if picks.is_empty():
		return
	picks.clear()
	Audio.play("ui_click", -4.0)
	_refresh()


func _refresh() -> void:
	var k := int(state.kind)
	# Update sub-tab button labels with live pick counts
	var counts: Array = [
		[(state.enemies as Array).size(), MAX_ENEMIES],
		[(state.spells as Array).size(), MAX_SPELLS],
		[(state.artifacts as Array).size(), MAX_ARTIFACTS],
		[(state.bottles as Array).size(), MAX_BOTTLES],
		[(state.tickets as Array).size(), MAX_TICKETS],
	]
	for i in _kind_buttons.size():
		var btn: Button = _kind_buttons[i]
		btn.text = "%s (%d/%d)" % [KINDS[i], int(counts[i][0]), int(counts[i][1])]
		btn.set_pressed_no_signal(i == k)
		btn.modulate = Color.WHITE if i == k else Color(0.68, 0.68, 0.68)

	# Compact enemy summary on the right of the sub-tab bar
	var es: Array = state.enemies
	if es.is_empty():
		_summary_lbl.text = "No enemies selected (pick at least 1 to Fight!)"
		_summary_lbl.add_theme_color_override("font_color", Color(1.0, 0.62, 0.55))
	else:
		var names: Array = es.map(func(id): return String(EnemyDefs.E[String(id)].name))
		_summary_lbl.text = "Vs: " + ", ".join(names)
		_summary_lbl.add_theme_color_override("font_color", Color(0.95, 0.88, 0.72))

	# Active row for the open kind tab
	for c in _active_row.get_children():
		c.queue_free()
	var picks := _picks()
	if k == KIND_ENEMIES:
		for i in picks.size():
			_active_row.add_child(_enemy_chip(String(picks[i]), i))
	else:
		for i in picks.size():
			_active_row.add_child(_item(String(picks[i]), "active", i))
	for _s in maxi(0, _max() - picks.size()):
		var empty := Panel.new()
		empty.custom_minimum_size = _slot_size()
		empty.add_theme_stylebox_override("panel", _slot_box())
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_active_row.add_child(empty)

	# Random spell slot (visible only on Spells tab)
	for c in _random_slot.get_children():
		c.queue_free()
	if _random_id != "" and k == KIND_SPELLS:
		_random_slot.add_child(_card(_random_id, "random", -1, ACTIVE_ZOOM))

	_clear_btn.disabled = picks.is_empty()
	_fight_btn.disabled = (state.enemies as Array).is_empty() or (state.spells as Array).is_empty()
	_sync_list_marks()
	_save_state()


## Update selected highlight on existing catalog nodes without rebuilding (keeps scroll position intact).
func _sync_list_marks() -> void:
	var k := int(state.kind)
	if k == KIND_ENEMIES:
		return
	var picks := _picks()
	for c in _list.get_children():
		if not c.has_meta("item_id"):
			continue
		var id := String(c.get_meta("item_id"))
		var picked := id in picks
		if c is SpellCard:
			(c as SpellCard).selected = picked
		elif c is PanelContainer:
			var sb: StyleBoxFlat = c.get_theme_stylebox("panel") as StyleBoxFlat
			if sb != null:
				var base_col: Color = c.get_meta("base_col") if c.has_meta("base_col") else Color.WHITE
				sb.border_color = Color(1.0, 0.85, 0.4) if picked else Color(base_col, 0.5)
				sb.set_border_width_all(3 if picked else 2)


func _build_list() -> void:
	for c in _list.get_children():
		c.queue_free()
	var k := int(state.kind)
	if k == KIND_ENEMIES:
		var open: int = clampi(int(state.enemy_tab), 0, maxi(0, _enemy_groups_cache.size() - 1))
		for i in _enemy_tab_buttons.size():
			_enemy_tab_buttons[i].set_pressed_no_signal(i == open)
			_enemy_tab_buttons[i].modulate = Color.WHITE if i == open else Color(0.65, 0.65, 0.65)
		if open < _enemy_groups_cache.size():
			var ids: Array = _enemy_groups_cache[open][1]
			_list_head.text = "All enemies — %s (%d)" % [String(_enemy_groups_cache[open][0]), ids.size()]
			for id in ids:
				_list.add_child(_enemy_thumb(String(id)))
		return
	if k == KIND_ARTIFACTS:
		var arts: Array = Artifacts.ALL.filter(func(a): return a.get("pool", "") != "none")
		arts.sort_custom(func(a, b):
			var ka: int = TIER_ORDER.get(a.get("tier", "common"), 9)
			var kb: int = TIER_ORDER.get(b.get("tier", "common"), 9)
			return ka < kb or (ka == kb and String(a.name) < String(b.name)))
		_list_head.text = "All artifacts (%d)" % arts.size()
		for a in arts:
			_list.add_child(_item(String(a.id), "list", -1))
		_sync_list_marks()
		return
	if k == KIND_BOTTLES:
		_list_head.text = "All bottles (%d)" % Bottles.ALL.size()
		for b in Bottles.ALL:
			_list.add_child(_item(String(b.id), "list", -1))
		_sync_list_marks()
		return
	if k == KIND_TICKETS:
		var tks: Array = Tickets.ALL.duplicate()
		if _ticket_fight_only:
			tks = tks.filter(func(t): return Tickets.usable_in(String(t.id), "fight"))
		tks.sort_custom(func(a, b):
			var ua := 0 if Tickets.usable_in(String(a.id), "fight") else 1
			var ub := 0 if Tickets.usable_in(String(b.id), "fight") else 1
			if ua != ub:
				return ua < ub
			var ra := 1 if String(a.get("rarity", "common")) == "rare" else 0
			var rb := 1 if String(b.get("rarity", "common")) == "rare" else 0
			return ra < rb or (ra == rb and String(a.name) < String(b.name)))
		_list_head.text = "All tickets (%d)" % tks.size()
		for t in tks:
			_list.add_child(_ticket_tile(String(t.id), "list", -1))
		_sync_list_marks()
		return
	# Spells
	var spells: Array = _db.all_spells.duplicate()
	if _spell_filter != "all":
		spells = spells.filter(func(s): return String(s.get("kind", "")) == _spell_filter)
	if _spell_search != "":
		spells = spells.filter(func(s):
			return _spell_search in String(s.get("name", "")).to_lower() or _spell_search in String(s.get("desc", "")).to_lower())
	var key := func(s: Dictionary) -> int:
		match int(state.sort):
			0:
				return int(RARITY_ORDER.get(s.rarity, 9))
			1:
				return int(KIND_ORDER.get(s.kind, 9))
			_:
				return String(s.pattern).length()
	spells.sort_custom(func(a, b):
		var ka: int = key.call(a)
		var kb: int = key.call(b)
		return ka < kb or (ka == kb and String(a.name) < String(b.name)))
	_list_head.text = "All spells (%d)" % spells.size()
	for s in spells:
		_list.add_child(_card(String(s.id), "list", -1, LIST_ZOOM))
	_sync_list_marks()


func _set_spell_filter(fid: String) -> void:
	_spell_filter = fid
	for b in _spell_filter_btns:
		var btn: Button = b
		var on := String(btn.get_meta("filter_id")) == fid
		btn.set_pressed_no_signal(on)
		btn.modulate = Color.WHITE if on else Color(0.65, 0.65, 0.65)
	_build_list()


func _set_ticket_filter(only_fight: bool) -> void:
	_ticket_fight_only = only_fight
	for b in _ticket_filter_btns:
		var btn: Button = b
		var on := bool(btn.get_meta("fight_only")) == only_fight
		btn.set_pressed_no_signal(on)
		btn.modulate = Color.WHITE if on else Color(0.65, 0.65, 0.65)
	_build_list()


## The picks of the open kind tab (the live array in state).
func _picks() -> Array:
	return [state.enemies, state.spells, state.artifacts, state.bottles, state.tickets][int(state.kind)]


func _max() -> int:
	return [MAX_ENEMIES, MAX_SPELLS, MAX_ARTIFACTS, MAX_BOTTLES, MAX_TICKETS][int(state.kind)]


func _slot_size() -> Vector2:
	match int(state.kind):
		KIND_ENEMIES:
			return ENEMY_SLOT
		KIND_SPELLS:
			return Vector2(SpellCard.W, SpellCard.H) * ACTIVE_ZOOM
		KIND_TICKETS:
			return TICKET_TILE
		_:
			return TILE


func _allows_duplicates() -> bool:
	var k := int(state.kind)
	return k == KIND_BOTTLES or k == KIND_TICKETS


func _set_kind(k: int) -> void:
	state.kind = k
	_press = {}
	_save_state()
	_apply_kind()
	_refresh()
	_build_list()
	_list_scroll.scroll_vertical = 0


## Titles, hints, zone colours and toolbars for the open kind tab.
func _apply_kind() -> void:
	var k := int(state.kind)
	var noun: String = KINDS[k].to_lower()
	_active_head.text = "Selected enemies" if k == KIND_ENEMIES else ("Active " + noun)
	if k == KIND_ENEMIES:
		_active_hint.text = "click an enemy below to add (up to %d) · click a selected one to remove" % MAX_ENEMIES
	elif _allows_duplicates():
		_active_hint.text = "click or drag %s in · click or drag out to remove · up to %d (duplicates allowed)" % [noun, _max()]
	else:
		_active_hint.text = "click or drag %s in · click or drag out to remove · drop on one to swap · up to %d" % [noun, _max()]
	var active_sb: StyleBoxFlat = _active_zone.get_theme_stylebox("panel") as StyleBoxFlat
	if active_sb != null:
		var edge := Color(0.95, 0.52, 0.45) if k == KIND_ENEMIES else (Color(0.96, 0.65, 0.25) if k == KIND_TICKETS else Color(1.0, 0.8, 0.35))
		active_sb.border_color = Color(edge, 0.6)
	_active_row.custom_minimum_size = Vector2(0, _slot_size().y)
	_random_box.visible = k == KIND_SPELLS
	_reset_btn.visible = k == KIND_SPELLS
	_enemy_tabs_wrap.visible = k == KIND_ENEMIES
	for c in _spell_only:
		(c as Control).visible = k == KIND_SPELLS
	for c in _ticket_only:
		(c as Control).visible = k == KIND_TICKETS
	for b in _spell_filter_btns:
		var btn: Button = b
		var on := String(btn.get_meta("filter_id")) == _spell_filter
		btn.set_pressed_no_signal(on)
		btn.modulate = Color.WHITE if on else Color(0.65, 0.65, 0.65)
	for b in _ticket_filter_btns:
		var btn: Button = b
		var on := bool(btn.get_meta("fight_only")) == _ticket_fight_only
		btn.set_pressed_no_signal(on)
		btn.modulate = Color.WHITE if on else Color(0.65, 0.65, 0.65)


func _item(id: String, from: String, idx: int) -> Control:
	match int(state.kind):
		KIND_SPELLS:
			return _card(id, from, idx, ACTIVE_ZOOM if from != "list" else LIST_ZOOM)
		KIND_TICKETS:
			return _ticket_tile(id, from, idx)
		_:
			return _tile(id, from, idx)


## A ticket as a clean carnival tile: TicketView artwork, rarity-coloured name, and where it works.
func _ticket_tile(id: String, from: String, idx: int) -> Control:
	var d := Tickets.get_def(id)
	var rare := Tickets.is_rare(id)
	var col := Color("#5ec46a") if rare else Color(0.96, 0.94, 0.88)
	var use_key := String(d.get("use", "any"))
	var scope: Array = TICKET_SCOPE_LABELS.get(use_key, ["Anywhere", UiTheme.MUTED])
	var usable_fight := Tickets.usable_in(id, "fight")

	var p := _TicketTile.new()
	p.custom_minimum_size = TICKET_TILE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.06, 0.92)
	sb.border_color = Color(1.0, 0.85, 0.4) if from == "active" else Color(col, 0.5)
	sb.set_border_width_all(3 if from == "active" else 2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", sb)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)

	var pic_wrap := CenterContainer.new()
	pic_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pic_wrap)
	var tv := TicketView.make(id, 52.0)
	tv.dim = not usable_fight and from == "list"
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.ready.connect(func():
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.mouse_default_cursor_shape = Control.CURSOR_ARROW)
	pic_wrap.add_child(tv)

	var lbl := UiTheme.label(String(d.get("name", id)), 15, col)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(lbl)

	var slbl := UiTheme.label(String(scope[0]), 12, scope[1])
	slbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(slbl)

	p.tooltip_text = Tickets.tooltip(id)
	p.set_meta("item_id", id)
	p.set_meta("slot_idx", idx)
	p.set_meta("base_col", col)
	p.mouse_default_cursor_shape = Control.CURSOR_DRAG
	p.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and not is_instance_valid(_float):
			_press = {"id": id, "at": ev.global_position, "from": from, "card": p, "idx": idx})
	return p


## An artifact or a bottle as a small tile: its picture with the name under it (hover for what it does).
func _tile(id: String, from: String, idx: int) -> Control:
	var is_art := int(state.kind) == KIND_ARTIFACTS
	var d: Dictionary = Artifacts.get_def(id) if is_art else Bottles.get_def(id)
	var col := Color.WHITE
	if is_art:
		col = ArtifactCard.CURSED_COL if d.get("aspect", "") == "Cursed" else ArtifactCard.TIER_COL.get(d.get("tier", "common"), Color.WHITE)
	else:
		col = d.get("color", Color.WHITE)
	var p := PanelContainer.new()
	p.custom_minimum_size = TILE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.07, 0.9)
	sb.border_color = Color(1.0, 0.85, 0.4) if from == "active" else Color(col, 0.5)
	sb.set_border_width_all(3 if from == "active" else 2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(6)
	p.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	var pic: Control
	if is_art:
		pic = UiSkin.artifact_icon(id, 56)
		if pic == null:
			pic = UiTheme.label(String(d.get("icon", "◆")), 40, Color.WHITE)
			pic.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		pic = BottleChip.make(id, -1, false, 56)
		pic.ready.connect(func(): pic.mouse_filter = Control.MOUSE_FILTER_IGNORE)
	pic.custom_minimum_size = Vector2(56 if not is_art else 0, 56)
	v.add_child(pic)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if pic is TextureRect:
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var lbl := UiTheme.label(String(d.get("name", id)), 14, col)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(lbl)
	p.tooltip_text = "%s\n%s" % [String(d.get("name", id)), String(d.get("desc", ""))]
	p.set_meta("item_id", id)
	p.set_meta("slot_idx", idx)
	p.set_meta("base_col", col)
	p.mouse_default_cursor_shape = Control.CURSOR_DRAG
	p.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and not is_instance_valid(_float):
			_press = {"id": id, "at": ev.global_position, "from": from, "card": p, "idx": idx})
	return p


func _card(id: String, from: String, idx: int, zoom_val: float) -> SpellCard:
	var card := SpellCard.make(_db.get_spell(id))
	card.zoom = zoom_val
	card.selected = from == "active" or id in (state.spells as Array)
	card.set_meta("item_id", id)
	card.set_meta("slot_idx", idx)
	card.mouse_default_cursor_shape = Control.CURSOR_DRAG
	card.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and not is_instance_valid(_float):
			_press = {"id": id, "at": ev.global_position, "from": from, "card": card, "idx": idx})
	return card


func _roll_random() -> void:
	var all: Array = _db.all_spells
	var pick := String(all[randi() % all.size()].id)
	while all.size() > 1 and pick == _random_id:
		pick = String(all[randi() % all.size()].id)
	_random_id = pick
	state.random = pick
	Audio.play("elem_pickup")
	_refresh()


# ------------------------------------------------------------------ dragging (and clicking)

func _input(ev: InputEvent) -> void:
	if _press.is_empty():
		return
	if ev is InputEventMouseMotion:
		if is_instance_valid(_float):
			_float.position = ev.global_position - _grab - global_position
			_float.rotation = clampf(ev.relative.x * 0.01, -0.25, 0.25)
		elif ev.global_position.distance_to(_press.at) > DRAG_START:
			_begin_drag(ev.global_position)
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
		var p := _press
		_press = {}
		if is_instance_valid(_float):
			_drop(p, ev.global_position)
		else:
			_click(p)
		get_viewport().set_input_as_handled()


func _begin_drag(pointer: Vector2) -> void:
	var src: Control = _press.card
	if not is_instance_valid(src):
		return
	if src is SpellCard:
		(src as SpellCard).drop_zoom()
	_grab = pointer - src.global_position
	src.modulate.a = 0.35
	var k := int(state.kind)
	if k == KIND_SPELLS:
		var sc := SpellCard.make(_db.get_spell(String(_press.id)))
		sc.is_zoom_copy = true
		_float = sc
	elif k == KIND_TICKETS:
		_float = _ticket_tile(String(_press.id), "list", -1)
	else:
		_float = _tile(String(_press.id), "list", -1)
	_float.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float.scale = Vector2(0.88, 0.88)
	_float.z_index = 50
	add_child(_float)
	_float.position = pointer - _grab - global_position
	Audio.play("elem_pickup")


## A quick click: add from catalog / random into the active row, or toggle / remove an active item.
func _click(p: Dictionary) -> void:
	var picks := _picks()
	var id := String(p.id)
	if p.from == "active":
		var idx := int(p.get("idx", -1))
		if idx >= 0 and idx < picks.size():
			picks.remove_at(idx)
		else:
			picks.erase(id)
		Audio.play("ui_click", -6.0)
	else:
		if not _allows_duplicates() and id in picks:
			if p.from == "list":
				picks.erase(id)
				Audio.play("ui_click", -6.0)
				_refresh()
			return
		if picks.size() >= _max():
			Events.toast.emit("Your active row is full.", UiTheme.DANGER)
			return
		picks.append(id)
		Audio.play("elem_pickup")
	_refresh()


func _drop(p: Dictionary, at: Vector2) -> void:
	_float.queue_free()
	_float = null
	var picks := _picks()
	var id := String(p.id)
	var over_active := _active_zone.get_global_rect().has_point(at)
	var onto_idx := -1
	for c in _active_row.get_children():
		if c.has_meta("slot_idx") and int(c.get_meta("slot_idx")) >= 0 and c.get_global_rect().has_point(at):
			onto_idx = int(c.get_meta("slot_idx"))
			break
	if p.from == "active":
		var from_idx := int(p.get("idx", picks.find(id)))
		if from_idx < 0 or from_idx >= picks.size():
			_refresh()
			return
		if not over_active:
			picks.remove_at(from_idx)
		elif onto_idx >= 0 and onto_idx < picks.size() and onto_idx != from_idx:
			var tmp: Variant = picks[from_idx]
			picks[from_idx] = picks[onto_idx]
			picks[onto_idx] = tmp
	elif over_active:
		var dup_blocked := (not _allows_duplicates()) and (id in picks)
		if onto_idx >= 0 and onto_idx < picks.size():
			if not dup_blocked or String(picks[onto_idx]) == id:
				picks[onto_idx] = id
		elif dup_blocked:
			pass
		elif picks.size() < _max():
			picks.append(id)
		else:
			Events.toast.emit("Your active row is full. Drop it on a slot to swap.", UiTheme.DANGER)
	Audio.play("loadout_swap")
	_refresh()
