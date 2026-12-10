class_name SpellCard
extends PanelContainer
## A spell card rendered in 5:8 portrait using the SpellCardStudio layered design
## (624x1000 canonical space scaled to W x H * zoom): baked art+bg diorama window,
## velvet description backing, live left/right glass tube VFX (CardTubeVfx),
## Wood/Iron/Brass rarity frame with 1..5 top orb sockets, carved wooden title plate
## (+ / ++ upgrade badges), live 4-slot stat badges with wooden numbers, clean rules text,
## and all combat overlays (Chant glow, Wax Seals, Hammer CardSplit, Ignite, Curses, Anti/Ephemeral).

signal clicked(card: SpellCard)

const W := 150.0
const H := 240.0
const PW := 150.0
const PH := 240.0
const STUDIO_W := 624.0
const STUDIO_H := 1000.0

## Category colours: Offensive red, Defensive blue, Utility gold.
const KIND_COLORS := {"damage": Color(0.74, 0.22, 0.18), "defense": Color(0.2, 0.42, 0.72), "utility": Color(0.78, 0.58, 0.12)}
const FUSED_COLOR := Color(0.365, 0.216, 0.325)
const POWER_COLOR := Color(0.07, 0.065, 0.075)
const POWER_GOLD := Color(1.0, 0.8, 0.32)
const PARCHMENT := Color(0.93, 0.87, 0.72)
const RARITY_COLORS := {"common": Color(0.35, 0.3, 0.25), "rare": Color(0.1, 0.35, 0.75), "legendary": Color(0.75, 0.45, 0.0), "unique": Color(0.55, 0.1, 0.55)}
const INK := Color(0.1, 0.08, 0.06)

var portrait := false
var spell: Dictionary
var fires := 0  # preview: how many times the current chant would charge it
var charges := 0  # charged after the chant: click to cast (it wobbles, it's alive)
var aiming := false  # its targeting arrow is out
var base_scale := 1.0  # drawn larger on reward screens, smaller in a crowded spell row
var _hover := false
var _t := 0.0
var state := ""  # "", "silenced", "locked", "used", "spent", "broken", "cooldown"
var state_text := ""
var lock_pattern := ""
var _base_tip := ""
var cracks := 0
var ignite_dmg := 5
var ignited := false
var selected := false
var compact := false
var zoom := 1.0
var durability_left := -1
var durability_max := -1
var charge_count := 0
var charge_at := 0
var tube_fill_override := -1.0  # >= 0: preview override (VfxTestScreen)
var no_lean := false  # static preview cards (VfxTestScreen): no hover lean or bright yellow edge

var fit_name_fs := 0
var fit_fs := 0
var fit_orb := 0.0
var fit_from := false

var _canvas: Control
var _art_tex: TextureRect
var _art_fallback: _ArtFallback
var _desc_bg: TextureRect
var _tube_left: CardTubeVfx
var _tube_right: CardTubeVfx
var _frame_tex: TextureRect
var _title_bar: _TitleBar
var _stat_layer: Control
var _stat_badges: Dictionary = {}  # slot key -> _StatBadge
var _last_slot_vals: Dictionary = {}  # slot key -> String
var _count: Label
var _rules_holder: Control
var _rules: RichTextLabel
var _name_l: Label
var _pat: HBoxContainer
var _pat_wrap: Control
var _tag_l: Label

var _state: Label
var _lock_row: HBoxContainer
var _state_col: VBoxContainer
var _state_pic: Control
var _state_img: TextureRect
var _state_num: Label
var _box: StyleBoxFlat
var _shade: ColorRect
var _orbit: OrbitSpark
var _flame: CardBadge
var _curse_marks: _CurseMarks
var _cracks: CrackOverlay
var _edge: _Edge
var _gray_overlay: CardVfxOverlays.GrayscaleOverlay
var _dur_rift: CardVfxOverlays.DurabilityRift
var _charge_holder: Control
var _charge_border: CardVfxOverlays.ChargeBorder
var _ready_holder: Control
var _ready_border: CardVfxOverlays.ReadyBorder
var _charge_blink_t := 0.0
var _tilt := 0.0
static var _re_charge_at: RegEx

var _view: Dictionary = {}
var _last_live_text := ""
var _last_title_name := ""
var _last_frame_key := ""
var _last_pat_key := ""


func _z(x: float) -> float:
	return x * zoom


func _w() -> float:
	return PW if portrait else W


func _h() -> float:
	return PH if portrait else H


func _zi(x: float) -> int:
	return int(round(x * zoom))


func _k() -> float:
	return (_w() * zoom) / STUDIO_W


static func make(p_spell: Dictionary, p_compact := false) -> SpellCard:
	var c := SpellCard.new()
	c.spell = p_spell
	c.compact = p_compact
	return c


func _ready() -> void:
	var card_sz := Vector2(_w(), 120.0 if compact else _h()) * zoom
	custom_minimum_size = card_sz
	mouse_filter = Control.MOUSE_FILTER_IGNORE if is_zoom_copy else Control.MOUSE_FILTER_STOP
	if not is_zoom_copy:
		mouse_entered.connect(_on_hover.bind(true))
		mouse_exited.connect(_on_hover.bind(false))

	_box = StyleBoxFlat.new()
	_box.draw_center = false
	_box.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_box.content_margin_left = 0.0
	_box.content_margin_right = 0.0
	_box.content_margin_top = 0.0
	_box.content_margin_bottom = 0.0
	add_theme_stylebox_override("panel", _box)

	_view = StudioCardData.resolve(spell, durability_left, durability_max)
	var k: float = _k()

	# 0. READY-TO-ACTIVE GILDED VOID BORDER (rendered strictly behind the card face, peeking 5-7 px outside the rim)
	_ready_holder = Control.new()
	_ready_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ready_holder.clip_contents = false
	_ready_holder.custom_minimum_size = card_sz
	_ready_holder.size = card_sz
	add_child(_ready_holder)

	_ready_border = CardVfxOverlays.ReadyBorder.new()
	_ready_holder.add_child(_ready_border)

	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.custom_minimum_size = card_sz
	_canvas.size = card_sz
	add_child(_canvas)

	# 1. ART WINDOW (baked Studio diorama BG+Art, or fused diagonal split / procedural fallback)
	var art_r: Rect2 = _view["art_win"]
	var art_pos := art_r.position * k
	var art_sz := art_r.size * k
	if String(_view.get("enemy_id", "")) != "":
		_art_tex = _enemy_art(String(_view["enemy_id"]), String(_view["category"]))
		_art_tex.position = art_pos
		_art_tex.size = art_sz
		_canvas.add_child(_art_tex)
	elif bool(_view["has_art"]):
		_art_tex = TextureRect.new()
		_art_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_art_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_art_tex.stretch_mode = TextureRect.STRETCH_SCALE
		_art_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_art_tex.texture = StudioCardData.art_tex(String(_view["base_id"]))
		_art_tex.position = art_pos
		_art_tex.size = art_sz
		_canvas.add_child(_art_tex)
	else:
		_art_fallback = _ArtFallback.new()
		_art_fallback.spell = spell
		_art_fallback.category = String(_view["category"])
		_art_fallback.position = art_pos
		_art_fallback.size = art_sz
		_canvas.add_child(_art_fallback)

	# 2. CENTER DESCRIPTION VELVET BACKGROUND
	var desc_r: Rect2 = _view["desc_center"]
	_desc_bg = TextureRect.new()
	_desc_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desc_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_desc_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_desc_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_desc_bg.texture = StudioCardData.desc_bg_tex(String(_view["category"]), String(_view.get("enemy_id", "")) != "")
	_desc_bg.position = desc_r.position * k
	_desc_bg.size = desc_r.size * k
	_canvas.add_child(_desc_bg)

	# 3. LEFT & RIGHT GLASS TUBE VFX (sits directly behind card_frame_v2 semi-transparent blown glass)
	var tl_r: Rect2 = _view["tube_left"]
	_tube_left = CardTubeVfx.new()
	_tube_left.position = tl_r.position * k
	_tube_left.size = tl_r.size * k
	_canvas.add_child(_tube_left)

	var tr_r: Rect2 = _view["tube_right"]
	_tube_right = CardTubeVfx.new()
	_tube_right.position = tr_r.position * k
	_tube_right.size = tr_r.size * k
	_canvas.add_child(_tube_right)

	# 4. WOOD / IRON / BRASS FRAME OVERLAY (1..5 top orb sockets + translucent glass tubes + wood dividers)
	_frame_tex = TextureRect.new()
	_frame_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_frame_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_frame_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_frame_tex.position = Vector2.ZERO
	_frame_tex.size = card_sz
	_apply_frame_texture()
	_canvas.add_child(_frame_tex)

	# 5. TOP SOCKET ORBS (_pat keeps ElementIcon children for live_orbs() / wax seals / Chant highlight)
	_pat_wrap = Control.new()
	_pat_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pat_wrap.position = Vector2.ZERO
	_pat_wrap.size = card_sz
	_canvas.add_child(_pat_wrap)
	_build_pattern_orbs(k)

	# 6. CARVED WOODEN TITLE PLATE (+ / ++ upgrade badges, or wooden letter sprites for fused/renamed/fallback)
	_title_bar = _TitleBar.new()
	_title_bar.position = Vector2.ZERO
	_title_bar.size = card_sz
	_title_bar.scale_k = k
	_title_bar.setup(_view)
	_last_title_name = String(spell.get("name", ""))
	_canvas.add_child(_title_bar)

	# Hidden compatibility labels
	_name_l = UiTheme.label(String(spell.get("name", "")), _zi(14), Color.WHITE)
	_name_l.visible = false
	_canvas.add_child(_name_l)

	_count = UiTheme.label("", _zi(22), Color(0.75, 0.45, 0.0))
	_count.visible = false
	_canvas.add_child(_count)

	_tag_l = UiTheme.label("", _zi(10), Color.WHITE)
	_tag_l.visible = false
	_canvas.add_child(_tag_l)

	# 7. DYNAMIC 4-SLOT STAT BADGES + CLEAN RULES TEXT
	_stat_layer = Control.new()
	_stat_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stat_layer.position = Vector2.ZERO
	_stat_layer.size = card_sz
	_canvas.add_child(_stat_layer)

	if not compact:
		_rules_holder = Control.new()
		_rules_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_rules_holder.clip_contents = true
		_canvas.add_child(_rules_holder)

		_rules = RichTextLabel.new()
		_rules.bbcode_enabled = true
		_rules.fit_content = true
		_rules.scroll_active = false
		_rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_rules.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bf: Font = StudioCardData.font_bold()
		if bf != null:
			_rules.add_theme_font_override("normal_font", bf)
			_rules.add_theme_font_override("bold_font", bf)
		_rules.add_theme_color_override("default_color", Color("#F6F1E6"))
		_rules.add_theme_constant_override("outline_size", 6)
		_rules.add_theme_color_override("font_outline_color", Color("#14100d"))
		_rules.add_theme_constant_override("line_separation", -2)
		_rules_holder.add_child(_rules)

	_rebuild_stats_and_rules(false)

	# Tooltip: keyword explanations only
	var full_pat: String = String(spell.get("full_pattern", spell.get("pattern", "")))
	var seals_arr: Array = spell.get("seals", [])
	var more_keys: Array = []
	if spell.get("fused", false):
		more_keys.append("fused")
	if not seals_arr.is_empty():
		more_keys.append("sealed")
	var more: Array = [Keywords.ANY_ESSENCE] if "?" in full_pat else []
	if String(spell.get("burden", "")) != "":
		more.append("Cursed: the Tangled Grimoire makes it need %d more Essence than it used to." % String(spell.burden).length())
	tooltip_text = Keywords.keyword_lines(SpellText.describe(spell), more_keys, more)
	_base_tip = tooltip_text

	# 8. COMBAT OVERLAYS (Grayscale on 0 Durability, Astral Rift Cracks, Emerald Stream Charge Border, Anti/Ephemeral, Shade, Orbit, Ignite, Curses, Cracks, Edge, State)
	_gray_overlay = CardVfxOverlays.GrayscaleOverlay.new()
	_gray_overlay.custom_minimum_size = card_sz
	_gray_overlay.size = card_sz
	add_child(_gray_overlay)

	_dur_rift = CardVfxOverlays.DurabilityRift.new()
	_dur_rift.custom_minimum_size = card_sz
	_dur_rift.size = card_sz
	add_child(_dur_rift)

	_charge_holder = Control.new()
	_charge_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_charge_holder.clip_contents = false
	_charge_holder.custom_minimum_size = card_sz
	_charge_holder.size = card_sz
	add_child(_charge_holder)

	_charge_border = CardVfxOverlays.ChargeBorder.new()
	_charge_holder.add_child(_charge_border)

	if spell.get("anti", false) and String(_view.get("enemy_id", "")) == "":  # (no enemy picture yet: the old negative look)
		_add_holo()
	if spell.get("ephemeral", false):
		_static_mat = _add_overlay(_static_shader())
		_static_mat.set_shader_parameter("seed", randf() * 10.0)

	_shade = ColorRect.new()
	_shade.color = Color(0.02, 0.02, 0.04, 0.78)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)

	var zero_margins := [0.0, 0.0, 0.0, 0.0]
	_orbit = OrbitSpark.new()
	_orbit.zoom = zoom
	_orbit.margins = zero_margins
	_orbit.visible = false
	add_child(_orbit)

	_flame = CardBadge.new()
	_flame.kind = "ignite"
	_flame.zoom = zoom
	_flame.margins = zero_margins
	_flame.visible = false
	add_child(_flame)

	_curse_marks = _CurseMarks.new()
	_curse_marks.zoom = zoom
	_curse_marks.margins = zero_margins
	_curse_marks.kinds = spell.get("curses", []).duplicate()
	add_child(_curse_marks)

	_cracks = CrackOverlay.new()
	_cracks.zoom = zoom
	_cracks.margins = zero_margins
	_cracks.visible = false
	add_child(_cracks)

	_edge = _Edge.new()
	_edge.zoom = zoom
	_edge.margins = zero_margins
	add_child(_edge)

	_state = UiTheme.label("", _zi(18), Color.WHITE)
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_state.add_theme_constant_override("outline_size", _zi(5))
	_state.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(_state)

	_lock_row = HBoxContainer.new()
	_lock_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_lock_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_state_col = VBoxContainer.new()
	_state_col.alignment = BoxContainer.ALIGNMENT_CENTER
	_state_col.add_theme_constant_override("separation", _zi(2))
	_state_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_state_pic = Control.new()
	_state_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_state_pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_state_pic.visible = false
	_state_img = TextureRect.new()
	_state_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_state_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_state_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_state_img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_state_pic.add_child(_state_img)
	_state_num = UiTheme.label("", _zi(24), Color.WHITE)
	_state_num.add_theme_constant_override("outline_size", _zi(6))
	_state_num.add_theme_color_override("font_outline_color", Color(0.15, 0.06, 0.12))
	_state_num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_state_num.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_state_num.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_state_num.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_state_pic.add_child(_state_num)
	_state_col.add_child(_state_pic)
	_state_col.add_child(_lock_row)
	add_child(_state_col)

	_sync_tubes(true)
	refresh()


## The gloomy backdrop with the enemy's emblem on it, placed as SpellCardStudio draws it.
func _enemy_art(id: String, category: String) -> TextureRect:
	var bg := _fit_rect(StudioCardData.enemy_bg_tex(category), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	bg.clip_contents = true
	var win: Rect2 = _view["art_win"]
	var cfg: Vector3 = StudioCardData.enemy_art_cfg(id)
	var side: float = minf(win.size.x, win.size.y) * 0.88 * cfg.z
	var centre := Vector2(cfg.x + float(_view.get("shift_x", 0.0)), cfg.y)
	var art := _fit_rect(StudioCardData.enemy_art_tex(id), TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	art.size = Vector2(side, side) * _k()
	art.position = (centre - win.position) * _k() - art.size * 0.5
	bg.add_child(art)
	return bg


func _fit_rect(tex: Texture2D, mode: TextureRect.StretchMode) -> TextureRect:
	var r := TextureRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = mode
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.texture = tex
	return r


func _apply_frame_texture() -> void:
	var fam: String = String(_view.get("family", "wood"))
	var sock: int = int(_view.get("sockets", 1))
	var key := "%s_%d" % [fam, sock]
	if key == _last_frame_key and _frame_tex.texture != null:
		return
	_last_frame_key = key
	_frame_tex.texture = StudioCardData.frame_tex(fam, sock, String(_view.get("enemy_id", "")) != "")
	var k: float = _k()
	var art_r: Rect2 = _view.get("art_win", Rect2(22.0, 24.0, 580.0, 689.0))
	if is_instance_valid(_art_tex):
		_art_tex.position = art_r.position * k
		_art_tex.size = art_r.size * k
	if is_instance_valid(_art_fallback):
		_art_fallback.position = art_r.position * k
		_art_fallback.size = art_r.size * k
	var desc_r: Rect2 = _view.get("desc_center", Rect2(27.0, 780.0, 570.0, 194.0))
	if is_instance_valid(_desc_bg):
		_desc_bg.position = desc_r.position * k
		_desc_bg.size = desc_r.size * k


func _build_pattern_orbs(k: float) -> void:
	if _pat != null and is_instance_valid(_pat):
		_pat.queue_free()
		_pat = null
	var ocfg: Dictionary = _view.get("orbs", {})
	var cx: float = float(ocfg.get("x", STUDIO_W * 0.5)) * k
	var cy: float = float(ocfg.get("y", 89.0)) * k
	var orb_px: float = float(ocfg.get("size", 92.0)) * k
	var gap_px: float = float(ocfg.get("gap", 5.0)) * k

	var full: String = String(spell.get("full_pattern", spell.get("pattern", "")))
	var seals_arr: Array = spell.get("seals", [])
	var alts: Array = spell.get("patterns", [])
	_last_pat_key = "%s|%d" % [full, alts.size()]

	var pat := HBoxContainer.new()
	pat.alignment = BoxContainer.ALIGNMENT_CENTER
	pat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pat_wrap.add_child(pat)  # (before it is sized: outside the tree it ignores its separation and comes out too wide)
	_pat = pat

	if alts.size() > 1:
		var max_cnt: int = 1
		for a in alts:
			max_cnt = maxi(max_cnt, String(a).length())
		var row_orb: float = minf(orb_px * 0.72, (460.0 * k - 4.0 * k * (max_cnt - 1)) / maxf(1.0, float(max_cnt)))
		var rows := VBoxContainer.new()
		rows.add_theme_constant_override("separation", maxi(1, roundi(3.0 * k)))
		rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for a in alts:
			var row := HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", maxi(1, roundi(4.0 * k)))
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for ch in String(a):
				var ic := ElementIcon.make(ch, row_orb)
				ic.plain = true
				row.add_child(ic)
			rows.add_child(row)
		pat.add_child(rows)
		var total_w: float = float(max_cnt) * row_orb + maxf(0.0, float(max_cnt - 1)) * 4.0 * k
		var total_h: float = float(alts.size()) * row_orb + float(alts.size() - 1) * 3.0 * k
		pat.position = Vector2(cx - total_w * 0.5, cy - total_h * 0.5 + 8.0 * k)
		pat.size = Vector2(total_w, total_h)
	else:
		var n: int = full.length()
		if n > 5:
			var max_span: float = 470.0 * k
			var ratio: float = max_span / maxf(1.0, float(n) * orb_px + float(n - 1) * gap_px)
			orb_px *= ratio
			gap_px *= ratio
		var step: int = roundi(orb_px + gap_px)
		orb_px = roundf(orb_px)  # (a container lays out in whole pixels: this keeps each orb on its socket)
		var sep: int = step - int(orb_px)
		pat.add_theme_constant_override("separation", sep)
		var lit_arr: Array = spell.get("lit", [])
		for i in n:
			var ic := ElementIcon.make(full[i], orb_px)
			ic.plain = true
			ic.sealed = i in seals_arr
			ic.highlight = i in lit_arr
			pat.add_child(ic)
		var total_w: float = float(n) * orb_px + maxf(0.0, float(n - 1)) * float(sep)
		pat.position = Vector2(cx - total_w * 0.5, cy - orb_px * 0.5)
		pat.size = Vector2(maxf(orb_px, total_w), orb_px)


func _sync_tubes(instant := false) -> void:
	if not is_instance_valid(_tube_left) or not is_instance_valid(_tube_right):
		return
	var base_id: String = String(_view.get("base_id", ""))
	var cat: String = String(_view.get("category", "Utility"))
	var has_dur: bool = bool(_view.get("has_dur", false))
	var has_chg: bool = bool(_view.get("has_chg", false))
	var is_awake: bool = (charges > 0 or fires > 0) and state == ""

	_tube_left.configure(base_id, cat, has_dur, has_chg, is_awake, "left", zoom)
	_tube_right.configure(base_id, cat, has_dur, has_chg, is_awake, "right", zoom)

	var l_fill: float = 1.0
	if tube_fill_override >= 0.0:
		l_fill = clampf(tube_fill_override, 0.0, 1.0)
	elif durability_left >= 0 and durability_max > 0:
		l_fill = clampf(float(durability_left) / float(durability_max), 0.0, 1.0)
	elif state == "broken":
		l_fill = 0.0
	_tube_left.set_fill(l_fill, instant)

	var r_fill: float = clampf(tube_fill_override, 0.0, 1.0) if tube_fill_override >= 0.0 else 1.0
	_tube_right.set_fill(r_fill, instant)

	var show_t: bool = bool(_view.get("show_tubes", false)) or tube_fill_override >= 0.0
	_tube_left.visible = show_t
	_tube_right.visible = show_t


func refresh_tube_vfx() -> void:
	if is_instance_valid(_tube_left):
		_tube_left.refresh_params()
	if is_instance_valid(_tube_right):
		_tube_right.refresh_params()
	if is_instance_valid(_dur_rift):
		_dur_rift.refresh_params()
	if is_instance_valid(_charge_border):
		_charge_border.refresh_params()
	if is_instance_valid(_ready_border):
		_ready_border.refresh_params()
	_sync_tubes(false)
	_sync_card_vfx()


func _effective_charge_at() -> int:
	if charge_at >= 2:
		return charge_at
	var txt: String = String(_view.get("live_text", spell.get("desc", "")))
	if not txt.contains("Charge"):
		return 0
	if _re_charge_at == null:
		_re_charge_at = RegEx.create_from_string("At (\\d+) Charges?")
	var m: RegExMatch = _re_charge_at.search(txt)
	if m != null:
		return int(m.get_string(1))
	return 0


func is_max_charge() -> bool:
	if state == "broken" or (durability_max > 0 and durability_left == 0):
		return false
	var eff_at: int = _effective_charge_at()
	if eff_at < 2:
		return false
	return charge_count >= maxi(1, eff_at - 1)


func _sync_card_vfx() -> void:
	var dur_depleted: bool = durability_max > 0 and durability_left == 0
	var ftex: Texture2D = _frame_tex.texture if is_instance_valid(_frame_tex) else null
	var card_sz := Vector2(_w(), 120.0 if compact else _h()) * zoom
	if is_instance_valid(_gray_overlay):
		_gray_overlay.visible = dur_depleted
		if dur_depleted:
			_gray_overlay.set_card_mask(ftex, _view)
	if is_instance_valid(_dur_rift):
		_dur_rift.set_card_mask(ftex, _view)
		_dur_rift.configure(durability_left, durability_max, String(spell.get("id", spell.get("name", ""))), zoom)
	if is_instance_valid(_charge_border):
		var eff_at: int = _effective_charge_at()
		var chg_disabled: bool = dur_depleted or state == "broken"
		_charge_border.configure(charge_count, eff_at, chg_disabled, card_sz, zoom)
	if is_instance_valid(_ready_border):
		var is_ready: bool = charges > 0 and state == ""
		_ready_border.configure(is_ready, card_sz, zoom)


## Hot-reload live card metadata, art, layout, and rules text after SpellCardStudio syncs.
func reload_from_studio() -> void:
	if _canvas == null or not is_instance_valid(_canvas):
		return
	var is_fused: bool = bool(spell.get("fused", false)) or spell.has("parts")
	var is_anti: bool = bool(spell.get("anti", false))
	var base_id: String = StudioCardData.base_id_of(String(spell.get("id", "")), String(spell.get("name", "")))
	if not is_fused and not is_anti and MarbleCards.has(base_id):
		var lv: int = clampi(int(spell.get("level", 0)), 0, 2)
		var fresh: Dictionary = MarbleCards.as_spell(base_id, lv)
		spell["name"] = fresh["name"]
		spell["rarity"] = fresh["rarity"]
		spell["kind"] = fresh["kind"]
		spell["power"] = fresh["power"]
		spell["targeted"] = fresh["targeted"]
		if String(spell.get("burden", "")) == "" and not bool(spell.get("shortened", false)):
			var old_pat: String = String(spell.get("full_pattern", spell.get("pattern", "")))
			if not old_pat.contains("?"):
				spell["pattern"] = fresh["pattern"]
				spell["full_pattern"] = fresh["pattern"]
		if not aiming:
			var new_desc: String = String(fresh.get("desc", ""))
			if durability_left >= 0:
				new_desc = MarbleCards.with_durability(new_desc, durability_left)
			spell["desc"] = new_desc

	_view = StudioCardData.resolve(spell, durability_left, durability_max)
	var k: float = _k()
	var art_r: Rect2 = _view.get("art_win", Rect2(22.0, 24.0, 580.0, 689.0))
	if String(_view.get("enemy_id", "")) != "":
		pass
	elif bool(_view.get("has_art", false)):
		if is_instance_valid(_art_fallback):
			_art_fallback.visible = false
		if not is_instance_valid(_art_tex):
			_art_tex = TextureRect.new()
			_art_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_art_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_art_tex.stretch_mode = TextureRect.STRETCH_SCALE
			_art_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			_canvas.add_child(_art_tex)
			_canvas.move_child(_art_tex, 0)
		_art_tex.visible = true
		_art_tex.texture = StudioCardData.art_tex(String(_view["base_id"]))
		_art_tex.position = art_r.position * k
		_art_tex.size = art_r.size * k
	elif is_instance_valid(_art_fallback):
		_art_fallback.category = String(_view.get("category", "Utility"))
		_art_fallback.position = art_r.position * k
		_art_fallback.size = art_r.size * k
		_art_fallback.visible = true
		_art_fallback.queue_redraw()
		if is_instance_valid(_art_tex):
			_art_tex.visible = false

	if is_instance_valid(_desc_bg):
		_desc_bg.texture = StudioCardData.desc_bg_tex(String(_view.get("category", "Utility")), String(_view.get("enemy_id", "")) != "")
	_last_frame_key = ""
	_apply_frame_texture()
	if is_instance_valid(_pat_wrap):
		_build_pattern_orbs(k)
	_last_title_name = String(spell.get("name", ""))
	if is_instance_valid(_name_l):
		_name_l.text = _last_title_name
	if is_instance_valid(_title_bar):
		_title_bar.setup(_view)
	_rebuild_stats_and_rules(false)
	_sync_tubes(false)
	_sync_card_vfx()
	_base_tip = Keywords.keyword_lines(SpellText.describe(spell))
	if not has_meta("tip_pinned"):
		tooltip_text = _base_tip
	if is_instance_valid(_zoom):
		_zoom.spell = spell.duplicate(true)
		_zoom.reload_from_studio()


func _rebuild_stats_and_rules(record_changes: bool) -> Array[String]:
	var changed_slots: Array[String] = []
	var k: float = _k()
	var slots: Array = _view.get("slots", [])

	var active_keys: Dictionary = {}
	var has_top := false
	var has_bot := false
	for item in slots:
		if not (item is Dictionary):
			continue
		var sd: Dictionary = item
		var skey: String = String(sd.get("slot", ""))
		active_keys[skey] = true
		if String(sd.get("group", "")) == "combat":
			has_top = true
		else:
			has_bot = true
		var val_str: String = String(sd.get("value", ""))
		var prev_val: String = String(_last_slot_vals.get(skey, ""))
		if record_changes and prev_val != "" and prev_val != val_str:
			changed_slots.append(skey)
		_last_slot_vals[skey] = val_str

		var badge: _StatBadge = _stat_badges.get(skey, null)
		if badge == null or not is_instance_valid(badge):
			badge = _StatBadge.new()
			_stat_layer.add_child(badge)
			_stat_badges[skey] = badge
		badge.apply_spec(sd, k)

	for existing_key in _stat_badges.keys():
		if not active_keys.has(existing_key):
			var old_b: _StatBadge = _stat_badges[existing_key]
			if is_instance_valid(old_b):
				old_b.queue_free()
			_stat_badges.erase(existing_key)
			_last_slot_vals.erase(existing_key)

	var only_text: bool = bool(_view.get("only_text", false))
	_stat_layer.visible = not only_text

	if _rules != null and is_instance_valid(_rules_holder):
		if only_text:
			var live_rules: String = String(_view.get("live_text", "")).strip_edges()
			if live_rules == "":
				_rules_holder.visible = false
				_rules.text = ""
			else:
				_rules_holder.visible = true
				var dbox: Rect2 = _view.get("desc_box", Rect2(56.0, 799.0, 512.0, 158.0))
				_rules_holder.position = dbox.position * k
				_rules_holder.size = dbox.size
				_rules_holder.scale = Vector2(k, k)
				var bb_ot: String = "[center]" + StudioCardData.format_rules_bbcode(live_rules, bool(_view.get("desc_uppercase", true)), true) + "[/center]"
				_rules.text = bb_ot
				_fit_rules_text(dbox.size.x, dbox.size.y, float(_view.get("desc_fs", 24.0)), float(_view.get("desc_min_fs", 15.0)))
		else:
			var clean_text: String = String(_view.get("clean_text", "")).strip_edges()
			if clean_text == "":
				_rules_holder.visible = false
				_rules.text = ""
			else:
				_rules_holder.visible = true
				var y0: float = 785.0
				var y1: float = 955.0
				var start_fs: float = 30.0
				if has_top and has_bot:
					y0 = 785.0
					y1 = 885.0
					start_fs = 23.0
				elif has_top:
					y0 = 785.0
					y1 = 890.0
					start_fs = 26.0
				elif has_bot:
					y0 = 785.0
					y1 = 885.0
					start_fs = 26.0
				var box_w_c: float = 512.0
				var box_h_c: float = y1 - y0
				_rules_holder.position = Vector2((STUDIO_W * 0.5 - box_w_c * 0.5) * k, y0 * k)
				_rules_holder.size = Vector2(box_w_c, box_h_c)
				_rules_holder.scale = Vector2(k, k)
				var bb: String = "[center]" + Keywords.colorize(clean_text, false, false, maxi(14, roundi(start_fs))) + "[/center]"
				_rules.text = bb
				_fit_rules_text(box_w_c, box_h_c, start_fs, 14.0)

	_last_live_text = String(_view.get("live_text", ""))
	return changed_slots


func _fit_rules_text(box_w: float, box_h: float, max_px: float, min_px: float) -> void:
	if _rules == null:
		return
	var fs: int = maxi(int(round(min_px)), int(round(max_px)))
	var min_i: int = maxi(6, int(round(min_px)))
	_rules.size = Vector2(box_w, 0.0)
	var need: float = 0.0
	while true:
		_rules.add_theme_font_size_override("normal_font_size", fs)
		_rules.add_theme_font_size_override("bold_font_size", fs)
		need = float(_rules.get_content_height())
		if need <= box_h or fs <= min_i:
			break
		fs -= 1
	_rules.size = Vector2(box_w, minf(box_h, maxf(need, float(fs) + 4.0)))
	_rules.position = Vector2(0.0, maxf(0.0, (box_h - _rules.size.y) * 0.5))


## Hovering a card shows a magnified copy of it on a layer above everything else.
static var _layer: CanvasLayer
static var hover_off := false
var _zoom: SpellCard
var is_zoom_copy := false
var _flash_tw: Tween
var _pop_scale := 1.0
var _pop_tw: Tween


func visual_card() -> SpellCard:
	return _zoom if is_instance_valid(_zoom) else self


func _base_modulate() -> Color:
	var dur_depleted: bool = durability_max > 0 and durability_left == 0
	var base := Color(0.45, 0.45, 0.48, 1.0) if state == "used" else (Color(0.52, 0.52, 0.54, 1.0) if state == "spent" else Color.WHITE)
	if state == "broken" and not dur_depleted:
		base = Color(0.5, 0.5, 0.52, 1.0)
	if spell.get("ephemeral", false):
		base.a *= EPHEMERAL_ALPHA
	return base


func _apply_flash_tint(tint: Color) -> void:
	var base := _base_modulate()
	var rgb := Color(base.r * tint.r, base.g * tint.g, base.b * tint.b, base.a)
	if is_instance_valid(_zoom):
		modulate = Color(rgb.r, rgb.g, rgb.b, 0.0)
		_zoom.modulate = rgb
	else:
		modulate = rgb


## Flash the card without ever overriding the hidden base card's alpha while its hover zoom copy is shown.
func flash(col: Color, in_sec := 0.12, out_sec := 0.4, loops := 1) -> void:
	if _flash_tw != null and _flash_tw.is_valid():
		_flash_tw.kill()
	_flash_tw = create_tween()
	if loops > 1:
		_flash_tw.set_loops(loops)
	_flash_tw.tween_method(_apply_flash_tint, Color.WHITE, col, in_sec)
	_flash_tw.tween_method(_apply_flash_tint, col, Color.WHITE, out_sec)


func pop_cast() -> void:
	if _pop_tw != null and _pop_tw.is_valid():
		_pop_tw.kill()
	pivot_offset = size / 2.0
	_pop_scale = 1.0
	_pop_tw = create_tween()
	_pop_tw.tween_method(_set_pop_scale, 1.0, 1.14, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pop_tw.tween_method(_set_pop_scale, 1.14, 1.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_pop_scale(v: float) -> void:
	_pop_scale = v
	if charges <= 0 or state != "" or z_index != 0:
		scale = Vector2(base_scale * _pop_scale, base_scale * _pop_scale)


func drop_zoom() -> void:
	_hover = false
	if is_instance_valid(_zoom):
		_zoom.queue_free()
		_zoom = null
		refresh()


func _ensure_layer() -> void:
	if _layer == null or not is_instance_valid(_layer):
		_layer = CanvasLayer.new()
		_layer.layer = 25
		get_tree().root.add_child(_layer)


## How big the magnified copy is, for a card that looks `shown` times its design size.
static func _hover_target(shown: float) -> float:
	return maxf(shown * 1.25, 1.55)


func _new_zoom(target: float, zsize: Vector2) -> SpellCard:
	var z := SpellCard.make(spell, compact)
	z.is_zoom_copy = true
	z.portrait = portrait
	z.zoom = target
	z.durability_left = durability_left
	z.durability_max = durability_max
	z.charge_count = charge_count
	z.charge_at = charge_at
	z.tube_fill_override = tube_fill_override
	z.theme = UiTheme.get_theme()
	z.mouse_filter = Control.MOUSE_FILTER_IGNORE
	z.custom_minimum_size = zsize
	return z


func warm_hover() -> void:
	if is_zoom_copy or not is_inside_tree():
		return
	_ensure_layer()
	var target: float = _hover_target(get_global_transform().get_scale().x * zoom)
	var z := _new_zoom(target, size / zoom * target)
	var holder := Control.new()
	holder.modulate.a = 0.01
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(holder)
	holder.add_child(z)
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(holder):
		holder.queue_free()


var _hold_until := 0


func hold_zoom(seconds: float) -> void:
	if is_zoom_copy or not is_inside_tree():
		return
	_hold_until = Time.get_ticks_msec() + int(seconds * 1000.0)
	if not _hover:
		_on_hover(true)
	get_tree().create_timer(seconds + 0.05).timeout.connect(func():
		if is_instance_valid(self) and _hover and Time.get_ticks_msec() >= _hold_until:
			_on_hover(false))


func _on_hover(on: bool) -> void:
	if is_zoom_copy or on == _hover:
		return
	if hover_off and on:
		return
	if not on and Time.get_ticks_msec() < _hold_until:
		return
	if not on and is_visible_in_tree() and Rect2(Vector2.ZERO, size).has_point(get_global_transform().affine_inverse() * get_global_mouse_position()):
		return
	_hover = on
	if is_instance_valid(_zoom):
		_zoom.queue_free()
		_zoom = null
		refresh()
	if not on or not is_inside_tree():
		return
	_ensure_layer()
	var real_scale: float = get_global_transform().get_scale().x
	var shown: float = real_scale * zoom
	var target: float = _hover_target(shown)
	var zsize: Vector2 = size / zoom * target
	var z := _new_zoom(target, zsize)
	_layer.add_child(z)
	_zoom = z
	_sync_zoom()
	_ignore_mouse(z)
	z.size = zsize
	var bottom_mid: Vector2 = get_global_transform() * Vector2(size.x / 2.0, size.y)
	z.pivot_offset = Vector2(zsize.x / 2.0, zsize.y)
	z.position = bottom_mid - Vector2(zsize.x / 2.0, zsize.y)
	if z.position.y + zsize.y > 1072.0:
		z.position.y = 1072.0 - zsize.y
	if z.position.y < 8.0:
		z.position.y = 8.0
	if z.position.x < 8.0:
		z.position.x = 8.0
	if z.position.x + zsize.x > 1912.0:
		z.position.x = 1912.0 - zsize.x
	z.scale = Vector2.ONE * (shown / target)
	z.create_tween().tween_property(z, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	modulate.a = 0.0


func _sync_zoom() -> void:
	var z := _zoom
	z.fires = fires
	z.charges = charges
	z.aiming = aiming
	z.state = state
	z.state_text = state_text
	z.lock_pattern = lock_pattern
	z.ignited = ignited
	z.ignite_dmg = ignite_dmg
	z.cracks = cracks
	z.selected = selected
	z.durability_left = durability_left
	z.durability_max = durability_max
	z.charge_count = charge_count
	z.charge_at = charge_at
	z.tube_fill_override = tube_fill_override
	z.refresh()


static func _ignore_mouse(n: Node) -> void:
	if n is Control:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children(true):
		_ignore_mouse(c)


func _exit_tree() -> void:
	if is_instance_valid(_zoom):
		_zoom.queue_free()


static var _holo_shader: Shader


func _add_holo() -> void:
	if _holo_shader == null:
		_holo_shader = load("res://assets/Global/Card/Shaders/anti_holo.gdshader")
	_add_overlay(_holo_shader)
	for o in _orb_nodes():
		(o as Control).z_index = 1


const EPHEMERAL_ALPHA := 0.95
static var _static_shader_res: Shader
var _static_mat: ShaderMaterial


static func _static_shader() -> Shader:
	if _static_shader_res == null:
		_static_shader_res = load("res://assets/Global/Card/Shaders/ephemeral_static.gdshader")
	return _static_shader_res


func static_up(dur := 0.3, to := 0.9) -> void:
	if _static_mat == null:
		_static_mat = _add_overlay(_static_shader())
	var tw := create_tween()
	tw.tween_method(func(v: float): _static_mat.set_shader_parameter("fizzle", v), 0.0, to, dur)
	await tw.finished


func static_in(from_global: Vector2, dur := 0.45) -> void:
	if _static_mat == null:
		_static_mat = _add_overlay(_static_shader())
	var mat := _static_mat
	mat.set_shader_parameter("fizzle", 1.0)
	var home := position
	position = home + (from_global - global_position)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "position", home, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float): mat.set_shader_parameter("fizzle", v), 1.0, 0.0, dur).set_delay(dur * 0.35)
	await tw.finished
	if not spell.get("ephemeral", false) and mat.has_meta("holder"):
		var h: Node = mat.get_meta("holder")
		if is_instance_valid(h):
			h.queue_free()
		_static_mat = null


func static_out_to(to_global: Vector2, dur := 0.35) -> void:
	if _static_mat == null:
		_static_mat = _add_overlay(_static_shader())
	var mat := _static_mat
	charges = 0
	fires = 0
	_orbit.visible = false
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "position", position + (to_global - global_position), dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_method(func(v: float): mat.set_shader_parameter("fizzle", v), 0.0, 1.0, dur * 0.7)
	await tw.finished


func fizzle_out() -> void:
	if _static_mat == null:
		_static_mat = _add_overlay(_static_shader())
	is_zoom_copy = true
	charges = 0
	fires = 0
	_t = 0.0
	rotation = 0.0
	scale = Vector2(base_scale, base_scale)
	self_modulate = Color.WHITE
	_orbit.visible = false
	if is_instance_valid(_zoom):
		_zoom.queue_free()
		modulate.a = EPHEMERAL_ALPHA
	pivot_offset = size / 2.0
	var s0 := scale
	var tw := create_tween()
	tw.tween_method(func(v: float): _static_mat.set_shader_parameter("fizzle", v), 0.0, 1.0, 0.32)
	tw.tween_property(self, "scale", Vector2(s0.x * 1.06, s0.y * 0.03), 0.13).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "self_modulate", Color(3, 3, 3), 0.13)
	tw.tween_property(self, "scale", Vector2(s0.x * 0.02, s0.y * 0.03), 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "modulate:a", 0.0, 0.12)
	await tw.finished


var _doom: _DoomMark


func set_doomed(on: bool) -> void:
	if on == (_doom != null and _doom.on):
		return
	if _doom == null:
		_doom = _DoomMark.new()
		_doom.z_index = 3
		_doom.zoom = zoom
		add_child(_doom)
		_doom.position = Vector2.ZERO
		_doom.size = size
		resized.connect(func(): if is_instance_valid(_doom): _doom.size = size)
	_doom.on = on
	var tw := _doom.create_tween()
	tw.tween_property(_doom, "modulate:a", 1.0 if on else 0.0, 0.18)
	if on:
		_doom.scale = Vector2(1.08, 1.08)
		_doom.pivot_offset = size / 2.0
		tw.parallel().tween_property(_doom, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Audio.play("ui_click", -8.0)


class _DoomMark extends Control:
	var on := false
	var zoom := 1.0
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		modulate.a = 0.0

	func _process(d: float) -> void:
		if on:
			_t += d
			queue_redraw()

	var _sb: StyleBoxFlat

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if _sb == null:
			_sb = StyleBoxFlat.new()
			_sb.bg_color = Color(0.1, 0.02, 0.04, 0.3)
		_sb.set_corner_radius_all(int(10 * zoom))
		draw_style_box(_sb, r)
		var pulse := 0.5 + 0.5 * sin(_t * 5.0)
		var m := minf(size.x, size.y) * 0.16
		var a := Vector2(size.x / 2.0 - (size.y / 2.0 - m), m)
		var b := Vector2(size.x / 2.0 + (size.y / 2.0 - m), size.y - m)
		var c := Vector2(b.x, a.y)
		var e := Vector2(a.x, b.y)
		var w := 14.0 * zoom
		for seg in [[a, b], [c, e]]:
			draw_line(seg[0], seg[1], Color(1.0, 0.15, 0.12, 0.1 + 0.05 * pulse), w * 1.9, true)
			draw_line(seg[0], seg[1], Color(1.0, 0.2, 0.16, 0.3 + 0.08 * pulse), w, true)


func _add_overlay(shader: Shader) -> ShaderMaterial:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT  # (RECT left the overlay reading an empty buffer: a blank card)
	holder.add_child(copy)
	var holo := ColorRect.new()
	holo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = shader
	holo.material = m
	holder.add_child(holo)
	m.set_meta("holder", holder)
	var fit := func() -> void:
		if not is_instance_valid(holo):
			return
		holo.position = Vector2.ZERO
		holo.size = size
		m.set_shader_parameter("size", size)
		m.set_shader_parameter("radius", float(_zi(10)))
	resized.connect(fit)
	fit.call_deferred()
	return m


func _process(d: float) -> void:
	if _hover and not (is_visible_in_tree() and get_global_rect().has_point(get_global_mouse_position())):
		_on_hover(false)
	if is_instance_valid(_zoom) and modulate.a != 0.0:
		modulate.a = 0.0
	var max_chg: bool = is_max_charge()
	if charges > 0 and state == "" and z_index == 0:
		pivot_offset = size / 2.0 if base_scale >= 0.999 else Vector2.ZERO
		_t += d
		rotation = sin(_t * 6.0) * (0.02 if not aiming else 0.0) + _tilt
		var s := (1.06 if aiming else 1.0 + 0.02 * sin(_t * 3.0)) * base_scale * _pop_scale
		scale = Vector2(s, s)
		self_modulate = Color(1, 1, 1).lerp(Color(1.18, 1.12, 0.9), 0.5 + 0.5 * sin(_t * 4.0))
		if not max_chg:
			_box.shadow_color = Color(0, 0, 0, 0.52)
			_box.shadow_size = _zi(5)
	elif _t != 0.0:
		rotation = _tilt
		scale = Vector2(base_scale * _pop_scale, base_scale * _pop_scale)
		self_modulate = Color.WHITE
		pivot_offset = Vector2.ZERO
		_t = 0.0
		if not max_chg:
			_box.shadow_color = Color(0, 0, 0, 0.52)
			_box.shadow_size = _zi(5)
	if max_chg:
		_charge_blink_t += d
		var ob: float = 0.5 + 0.5 * sin(_charge_blink_t * 6.5)
		if is_instance_valid(_canvas):
			_canvas.modulate = Color.WHITE.lerp(Color(1.48, 0.72, 0.20), 0.25 + 0.65 * ob)
		_box.shadow_color = Color(1.0, 0.48, 0.08, 0.45 + 0.42 * ob)
		_box.shadow_size = _zi(9.0 + 9.0 * ob)
	elif _charge_blink_t != 0.0:
		_charge_blink_t = 0.0
		if is_instance_valid(_canvas):
			_canvas.modulate = Color.WHITE
		if _t == 0.0:
			_box.shadow_color = Color(0, 0, 0, 0.52)
			_box.shadow_size = _zi(5)
	_lean(d)


func _lean(d: float) -> void:
	if no_lean:
		if _edge != null:
			_edge.on = 0.0
		return
	var held := (is_zoom_copy or aiming or (_hover and not is_instance_valid(_zoom))) and is_visible_in_tree() and state == ""
	var want := 0.0
	if held:
		var m := get_global_mouse_position()
		if aiming:
			var c := get_global_rect().get_center()
			want = clampf((m.x - c.x) / 600.0, -1.0, 1.0) * 0.09
		else:
			var local := get_global_transform().affine_inverse() * m
			want = clampf((local.x / maxf(1.0, size.x) - 0.5) * 2.0, -1.0, 1.0) * 0.06
	var now := lerpf(_tilt, want, 1.0 - exp(-d * 12.0))
	rotation += now - _tilt
	_tilt = now
	if _edge != null:
		_edge.on = 0.0


func live_orbs() -> Array:
	if _pat == null:
		return []
	return _orb_nodes().filter(func(o): return not o.sealed)


func _orb_nodes() -> Array:
	if _pat == null:
		return []
	var out: Array = []
	for o in _pat.get_children():
		if o is ElementIcon:
			out.append(o)
		elif o is VBoxContainer:
			for row in o.get_children():
				out.append_array(row.get_children().filter(func(c): return c is ElementIcon))
	return out


func _make_custom_tooltip(for_text: String) -> Object:
	if for_text.strip_edges() == "":
		return null
	return Keywords.make_tooltip(for_text + Keywords.colorize(get_meta("fuse_tip", "")))


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(self)


## Something raised a number on this card (boost line from carved marble): pop the changed wooden stat badge(s).
func pulse_numbers(col: Color) -> void:
	if _stat_layer == null:
		refresh()
		return
	var prev_clean: String = String(_view.get("clean_text", ""))
	var prev_live: String = String(_view.get("live_text", ""))
	_view = StudioCardData.resolve(spell, durability_left, durability_max)
	var changed_slots: Array[String] = _rebuild_stats_and_rules(true)
	if not bool(_view.get("only_text", false)):
		for skey in changed_slots:
			var b: _StatBadge = _stat_badges.get(skey, null)
			if b != null and is_instance_valid(b):
				b.pop_flash(col)
	var rules_changed: bool = (prev_live != String(_view.get("live_text", ""))) if bool(_view.get("only_text", false)) else (prev_clean != String(_view.get("clean_text", "")))
	if _rules != null and _rules_holder != null and _rules_holder.visible and (rules_changed or not changed_slots.is_empty()):
		_rules.pivot_offset = _rules.size * 0.5
		var tw := _rules.create_tween()
		tw.tween_property(_rules, "modulate", col.lightened(0.45), 0.12)
		tw.parallel().tween_property(_rules, "scale", Vector2(1.12, 1.12), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_rules, "modulate", Color.WHITE, 0.28)
		tw.parallel().tween_property(_rules, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_SINE)
	if is_instance_valid(_zoom):
		_sync_zoom()


func refresh() -> void:
	if _count == null:
		return
	var cur_name: String = String(spell.get("name", ""))
	var sp_check: Dictionary = spell.duplicate()
	if durability_left >= 0:
		sp_check["durability_left"] = durability_left
	if durability_max > 0:
		sp_check["durability_max"] = durability_max
	var cur_live: String = SpellText.card_text(sp_check)
	var cur_full_pat: String = String(spell.get("full_pattern", spell.get("pattern", "")))
	var cur_alts: Array = spell.get("patterns", [])
	var cur_pat_key: String = "%s|%d" % [cur_full_pat, cur_alts.size()]

	if cur_live != _last_live_text or cur_name != _last_title_name or cur_pat_key != _last_pat_key:
		_view = StudioCardData.resolve(spell, durability_left, durability_max)
		_apply_frame_texture()
		if cur_pat_key != _last_pat_key and is_instance_valid(_pat_wrap):
			_build_pattern_orbs(_k())
		_rebuild_stats_and_rules(false)
		if cur_name != _last_title_name and is_instance_valid(_title_bar):
			_last_title_name = cur_name
			_name_l.text = cur_name
			_title_bar.setup(_view)

	_sync_tubes(false)
	_sync_card_vfx()

	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if charges > 0 else Control.CURSOR_ARROW
	var glow := Color(1.32, 1.16, 0.78) if charges > 0 else (Color(1.18, 1.08, 0.85) if fires > 0 and state == "" else Color.WHITE)
	if is_instance_valid(_frame_tex):
		_frame_tex.modulate = glow
	var split = get_meta("split_node") if has_meta("split_node") else null
	if is_instance_valid(split):
		split.modulate = glow

	modulate = _base_modulate()
	if is_instance_valid(_zoom):
		modulate.a = 0.0
		_sync_zoom()

	_state.text = state_text
	for ch in _lock_row.get_children():
		ch.queue_free()
	if state == "locked":
		_state.text = "LOCKED\n\n"
		for ch in lock_pattern:
			_lock_row.add_child(ElementIcon.make(ch, _z(26)))
	_state.visible = state != ""

	var pic_name: String = String({"silenced": "card_overlay_silenced", "locked": "card_overlay_locked", "used": "card_overlay_used"}.get(state, ""))
	var pic: Texture2D = UiSkin.tex(pic_name) if pic_name != "" else null
	_state_pic.visible = pic != null
	_state_num.text = ""
	if pic != null:
		var h := _z(64.0 if state == "locked" else 76.0)
		_state_pic.custom_minimum_size = Vector2(pic.get_width(), pic.get_height()) * h / float(maxi(1, pic.get_height()))
		_state_img.texture = pic
		_state.text = ""
		_state.visible = false
		if state == "silenced":
			_state_num.text = state_text.get_slice("\n", 1).get_slice(" ", 0)
	_shade.visible = state in ["silenced", "locked", "cooldown"]

	if spell.get("anti", false) and _pat != null:
		for o in _orb_nodes():
			(o as Control).z_index = 0 if _shade.visible else 1

	_flame.visible = ignited and state != "used"
	_flame.number = ignite_dmg if ignited else 0
	if not has_meta("tip_pinned"):
		var adds: Array = []
		if ignited:
			adds.append("[color=#ff9a4a][b]Ignited[/b]: casting it burns you for %d HP.[/color]" % ignite_dmg)
		tooltip_text = "\n".join(([_base_tip] if _base_tip != "" else []) + adds)
	_cracks.set_level(0 if UiSkin.is_puppet() else cracks, String(spell.get("id", "")))
	if spell.get("anti", false):
		_orbit.color = Color(1.0, 0.55, 0.95)
		_orbit.visible = state == ""
	else:
		_orbit.visible = fires > 0 and charges == 0 and state == ""


## Fallback art window for fused cards (diagonal split of both component arts) or spells without baked art.
class _ArtFallback extends Control:
	var spell: Dictionary = {}
	var category: String = "Utility"

	const PALETTES := {
		"F": [Color("#3b150e"), Color("#7a2c16"), Color("#c95b2b")],
		"W": [Color("#0e2438"), Color("#1b4b6e"), Color("#3c88b5")],
		"A": [Color("#162c29"), Color("#285850"), Color("#5aa897")],
		"MIX": [Color("#1d1c2f"), Color("#383154"), Color("#6e5c94")],
	}

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		# Fused card with two MarbleCards parts: diagonal split of both dioramas
		if spell.has("parts") and spell["parts"] is Array and (spell["parts"] as Array).size() >= 2:
			var parts: Array = spell["parts"]
			var t0: Texture2D = StudioCardData.art_tex(StudioCardData.base_id_of(String(parts[0][0])))
			var t1: Texture2D = StudioCardData.art_tex(StudioCardData.base_id_of(String(parts[1][0])))
			if t0 != null and t1 != null:
				draw_texture_rect(t0, r, false)
				var poly := PackedVector2Array([Vector2(size.x * 0.62, 0.0), Vector2(size.x, 0.0), size, Vector2(size.x * 0.38, size.y)])
				var uvs := PackedVector2Array([Vector2(0.62, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.38, 1.0)])
				draw_polygon(poly, PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]), uvs, t1)
				draw_line(Vector2(size.x * 0.62, 0.0), Vector2(size.x * 0.38, size.y), Color(0.95, 0.82, 0.45, 0.85), maxf(2.0, size.x * 0.015), true)
				return

		var pat: String = String(spell.get("full_pattern", spell.get("pattern", ""))).to_upper()
		var key := "MIX"
		if pat != "":
			var first_ch: String = pat[0]
			var all_same := true
			for ch in pat:
				if ch != first_ch:
					all_same = false
					break
			if all_same and PALETTES.has(first_ch):
				key = first_ch
		var pal: Array = PALETTES[key]
		draw_rect(r, pal[0])
		var mid := size * 0.5
		for step in range(5, 0, -1):
			var frac: float = float(step) / 5.0
			var col: Color = (pal[1] as Color).lerp(pal[2] as Color, 1.0 - frac)
			draw_circle(mid, minf(size.x, size.y) * 0.68 * frac, Color(col, 0.32))
		var rad := minf(size.x, size.y) * 0.24
		draw_arc(mid, rad, 0.0, TAU, 40, Color(0.96, 0.9, 0.78, 0.3), maxf(1.5, size.x * 0.012), true)
		draw_arc(mid, rad * 0.76, 0.0, TAU, 40, Color(0.96, 0.9, 0.78, 0.22), maxf(1.2, size.x * 0.009), true)
		var f: Font = StudioCardData.font_extrabold()
		if f == null:
			f = get_theme_default_font()
		var lbl: String = "ANTI" if bool(spell.get("anti", false)) else category.to_upper()
		var fs: int = maxi(9, roundi(rad * 0.36))
		var tw: float = f.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, mid + Vector2(-tw * 0.5, float(fs) * 0.34), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.96, 0.9, 0.78, 0.42))


## Carved wooden title plate (+ / ++ upgrade badges) or dynamically assembled wooden letter sprites.
class _TitleBar extends Control:
	var scale_k: float = 0.24
	var _use_plate: bool = false
	var _plate_tex: Texture2D
	var _display_name: String = ""
	var _upgrade_lv: int = 0
	var _center: Vector2 = Vector2(312.0, 745.0)
	var _max_w: float = 516.0
	var _fs: float = 32.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func setup(view: Dictionary) -> void:
		_use_plate = bool(view.get("use_title_plate", false))
		_plate_tex = StudioCardData.title_tex(String(view.get("base_id", ""))) if _use_plate else null
		_display_name = String(view.get("display_name", "")).strip_edges().to_upper()
		_upgrade_lv = int(view.get("upgrade_lv", 0))
		_center = view.get("name_pos", Vector2(312.0, 745.0))
		_max_w = float(view.get("name_max_w", 516.0))
		_fs = float(view.get("name_fs", 32.0))
		queue_redraw()

	func _draw() -> void:
		var k: float = scale_k
		var nx: float = _center.x * k
		var ny: float = _center.y * k
		var max_w: float = _max_w * k
		var target_h: float = _fs * 1.12 * k
		var plus_tex: Texture2D = StudioCardData.number_tex("+") if _upgrade_lv > 0 else null
		var plus_h: float = target_h * 0.76
		var plus_w: float = (plus_h * float(plus_tex.get_width()) / float(maxi(1, plus_tex.get_height()))) if plus_tex != null else 0.0
		var plus_gap: float = 3.0 * k
		var plus_total_w: float = (float(_upgrade_lv) * plus_w + float(_upgrade_lv) * plus_gap) if plus_tex != null and _upgrade_lv > 0 else 0.0
		var shadow_off := Vector2(0.0, maxf(1.0, 2.0 * k))

		if _plate_tex != null:
			var dh: float = target_h
			var dw: float = dh * float(_plate_tex.get_width()) / float(maxi(1, _plate_tex.get_height()))
			var total_w: float = dw + plus_total_w
			if total_w > max_w and total_w > 0.0:
				var shrink: float = max_w / total_w
				dw *= shrink
				dh *= shrink
				plus_w *= shrink
				plus_h *= shrink
				plus_gap *= shrink
				plus_total_w *= shrink
				total_w = max_w
			var x0: float = nx - total_w * 0.5
			var plate_r := Rect2(x0, ny - dh * 0.5, dw, dh)
			draw_texture_rect(_plate_tex, Rect2(plate_r.position + shadow_off, plate_r.size), false, Color(0.0, 0.0, 0.0, 0.65))
			draw_texture_rect(_plate_tex, plate_r, false, Color.WHITE)
			if plus_tex != null and _upgrade_lv > 0:
				var px: float = x0 + dw + plus_gap
				var plus_tint := Color(1.0, 0.90, 0.52)
				for _i in _upgrade_lv:
					var pr := Rect2(px, ny - plus_h * 0.5, plus_w, plus_h)
					draw_texture_rect(plus_tex, Rect2(pr.position + shadow_off, pr.size), false, Color(0.0, 0.0, 0.0, 0.72))
					draw_texture_rect(plus_tex, pr, false, plus_tint)
					px += plus_w + plus_gap
			return

		# Dynamic wooden letter assembly for Fused / Ghost of the Well / Anti-spells / renamed cards
		if _display_name == "":
			return
		var full_txt: String = _display_name
		var f: Font = StudioCardData.font_extrabold()
		if f == null:
			f = get_theme_default_font()
		var letter_gap: float = -2.0 * k
		var space_w: float = target_h * 0.36
		var items: Array[Dictionary] = []
		var cur_w: float = 0.0
		var prev_glyph := false
		for i in full_txt.length():
			var ch: String = full_txt[i]
			if ch == " ":
				items.append({"kind": "space", "w": space_w})
				cur_w += space_w
				prev_glyph = false
				continue
			if prev_glyph:
				cur_w += letter_gap
			var lt: Texture2D = StudioCardData.letter_tex(ch)
			if lt != null:
				var gw: float = target_h * float(lt.get_width()) / float(maxi(1, lt.get_height()))
				items.append({"kind": "tex", "tex": lt, "w": gw, "h": target_h, "col": Color.WHITE})
				cur_w += gw
			else:
				var fs_i: int = maxi(8, roundi(target_h * 0.88))
				var cw: float = f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_i).x
				items.append({"kind": "txt", "ch": ch, "w": cw, "h": target_h, "fs": fs_i})
				cur_w += cw
			prev_glyph = true

		var tot_w: float = cur_w + plus_total_w
		var sc: float = 1.0
		if tot_w > max_w and tot_w > 0.0:
			sc = max_w / tot_w
			tot_w = max_w
		var cx_draw: float = nx - tot_w * 0.5
		prev_glyph = false
		for it in items:
			var kind: String = String(it["kind"])
			if kind == "space":
				cx_draw += float(it["w"]) * sc
				prev_glyph = false
				continue
			if prev_glyph:
				cx_draw += letter_gap * sc
			var iw: float = float(it["w"]) * sc
			var ih: float = float(it["h"]) * sc
			if kind == "tex":
				var tex: Texture2D = it["tex"]
				var dr := Rect2(cx_draw, ny - ih * 0.5, iw, ih)
				draw_texture_rect(tex, Rect2(dr.position + shadow_off, dr.size), false, Color(0.0, 0.0, 0.0, 0.65))
				draw_texture_rect(tex, dr, false, Color.WHITE)
			else:
				var ch_s: String = String(it["ch"])
				var fs_d: int = maxi(7, roundi(float(it["fs"]) * sc))
				var pos_t := Vector2(cx_draw, ny + float(fs_d) * 0.34)
				draw_string_outline(f, pos_t, ch_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_d, maxi(2, roundi(3.0 * k)), Color("#14100d"))
				draw_string(f, pos_t, ch_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_d, Color.WHITE)
			cx_draw += iw
			prev_glyph = true

		if plus_tex != null and _upgrade_lv > 0:
			var pw_s: float = plus_w * sc
			var ph_s: float = plus_h * sc
			var pg_s: float = plus_gap * sc
			cx_draw += pg_s
			var plus_tint2 := Color(1.0, 0.90, 0.52)
			for _i in _upgrade_lv:
				var pr2 := Rect2(cx_draw, ny - ph_s * 0.5, pw_s, ph_s)
				draw_texture_rect(plus_tex, Rect2(pr2.position + shadow_off, pr2.size), false, Color(0.0, 0.0, 0.0, 0.72))
				draw_texture_rect(plus_tex, pr2, false, plus_tint2)
				cx_draw += pw_s + pg_s


## One stat badge (slot1..slot4): Puppet Craft icon + carved wooden number sprites, with pulse_numbers animation.
class _StatBadge extends Control:
	var _icon_tex: Texture2D
	var _val_str: String = ""
	var _icon_sz: float = 14.0
	var _font_sz: float = 12.0
	var _gap: float = 1.5
	var _digit_gap: float = -0.5
	var _mod_dir: int = 0
	var _k: float = 0.24
	var _flash_col: Color = Color.WHITE
	var _pop_tw: Tween

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func apply_spec(sd: Dictionary, k: float) -> void:
		_k = k
		_icon_tex = StudioCardData.icon_tex(String(sd.get("icon", "")))
		_val_str = String(sd.get("value", ""))
		_icon_sz = float(sd.get("iconSize", 62.0)) * k
		_font_sz = float(sd.get("fontSize", 52.0)) * k
		_gap = float(sd.get("gap", 6.0)) * k
		_digit_gap = -2.0 * k
		_mod_dir = int(sd.get("mod", 0))

		var measured_w: float = _measure_val_w()
		var has_ic: bool = _icon_tex != null
		var has_tx: bool = _val_str != ""
		var total_w: float = (_icon_sz if has_ic else 0.0) + (_gap if (has_ic and has_tx) else 0.0) + measured_w
		var max_h: float = maxf(_icon_sz, _font_sz)
		var left_x: float = float(sd.get("x", 202.0)) * k
		var cy: float = float(sd.get("y", 728.0)) * k
		position = Vector2(left_x, cy - max_h * 0.5)
		size = Vector2(maxf(8.0, total_w), maxf(8.0, max_h))
		pivot_offset = size * 0.5
		queue_redraw()

	func pop_flash(col: Color) -> void:
		if _pop_tw != null and _pop_tw.is_valid():
			_pop_tw.kill()
		pivot_offset = size * 0.5
		_flash_col = col.lightened(0.45)
		scale = Vector2.ONE
		_pop_tw = create_tween()
		_pop_tw.tween_property(self, "scale", Vector2(1.58, 1.58), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_pop_tw.tween_interval(0.08)
		_pop_tw.tween_property(self, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_pop_tw.parallel().tween_method(func(v: float):
			_flash_col = col.lightened(0.45).lerp(Color.WHITE, v)
			queue_redraw(), 0.0, 1.0, 0.36)
		queue_redraw()

	func _measure_val_w() -> float:
		if _val_str == "":
			return 0.0
		if _val_str == "INF":
			return _font_sz * 0.95
		var target_h: float = _font_sz * 0.88
		var w: float = 0.0
		for i in _val_str.length():
			var ch: String = _val_str[i]
			var nt: Texture2D = StudioCardData.number_tex(ch)
			var is_sign: bool = ch in ["+", "-", "x", "X", "×"]
			var gh: float = target_h * (0.68 if is_sign else 1.0)
			if nt != null:
				w += gh * float(nt.get_width()) / float(maxi(1, nt.get_height()))
			else:
				w += gh * 0.65
			if i > 0:
				w += _digit_gap
		return maxf(0.0, w)

	func _draw() -> void:
		var cy: float = size.y * 0.5
		var shadow_off := Vector2(0.0, maxf(1.0, 2.0 * _k))
		var cur_x: float = 0.0
		if _icon_tex != null:
			var iw: float = float(_icon_tex.get_width())
			var ih: float = float(_icon_tex.get_height())
			var sc: float = minf(_icon_sz / maxf(1.0, iw), _icon_sz / maxf(1.0, ih))
			var dw: float = iw * sc
			var dh: float = ih * sc
			var ir := Rect2(cur_x + (_icon_sz - dw) * 0.5, cy - dh * 0.5, dw, dh)
			draw_texture_rect(_icon_tex, Rect2(ir.position + shadow_off, ir.size), false, Color(0.0, 0.0, 0.0, 0.65))
			draw_texture_rect(_icon_tex, ir, false, Color.WHITE)
			cur_x += _icon_sz + _gap

		if _val_str == "":
			return

		var base_tint := Color.WHITE
		if _mod_dir > 0:
			base_tint = Color(0.76, 1.0, 0.72)
		elif _mod_dir < 0:
			base_tint = Color(1.0, 0.64, 0.56)
		var tint: Color = base_tint * _flash_col

		if _val_str == "INF":
			var f: Font = StudioCardData.font_extrabold()
			if f == null:
				f = get_theme_default_font()
			var fs_inf: int = maxi(10, roundi(_font_sz * 0.95))
			var p_inf := Vector2(cur_x, cy + float(fs_inf) * 0.32)
			draw_string_outline(f, p_inf, "∞", HORIZONTAL_ALIGNMENT_LEFT, -1, fs_inf, maxi(2, roundi(3.5 * _k)), Color("#14100d"))
			draw_string(f, p_inf, "∞", HORIZONTAL_ALIGNMENT_LEFT, -1, fs_inf, tint)
			return

		var target_h: float = _font_sz * 0.88
		for i in _val_str.length():
			var ch: String = _val_str[i]
			var nt: Texture2D = StudioCardData.number_tex(ch)
			var is_sign: bool = ch in ["+", "-", "x", "X", "×"]
			var gh: float = target_h * (0.68 if is_sign else 1.0)
			if nt != null:
				var gw: float = gh * float(nt.get_width()) / float(maxi(1, nt.get_height()))
				var nr := Rect2(cur_x, cy - gh * 0.5, gw, gh)
				draw_texture_rect(nt, Rect2(nr.position + shadow_off, nr.size), false, Color(0.0, 0.0, 0.0, 0.68))
				draw_texture_rect(nt, nr, false, tint)
				cur_x += gw + _digit_gap
			else:
				var f2: Font = StudioCardData.font_extrabold()
				if f2 == null:
					f2 = get_theme_default_font()
				var fs_c: int = maxi(8, roundi(gh))
				var pos_c := Vector2(cur_x, cy + float(fs_c) * 0.34)
				draw_string_outline(f2, pos_c, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_c, maxi(2, roundi(3.0 * _k)), Color("#14100d"))
				draw_string(f2, pos_c, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_c, tint)
				cur_x += f2.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_c).x + _digit_gap


## The edge of a held card: a hard bright line round its frame, a thin dark line outside it so it reads on anything.
class _Edge extends Control:
	var margins := [0.0, 0.0, 0.0, 0.0]
	var zoom := 1.0
	var on := 0.0:
		set(v):
			if v != on:
				on = v
				visible = on > 0.0
				queue_redraw()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	var _sb: StyleBoxFlat

	func _draw() -> void:
		var frame := Rect2(Vector2(-margins[0], -margins[1]), size + Vector2(margins[0] + margins[2], margins[1] + margins[3]))
		if _sb == null:
			_sb = StyleBoxFlat.new()
			_sb.draw_center = false
		_sb.set_corner_radius_all(int(10 * zoom))
		_sb.border_color = Color(0.05, 0.03, 0.02, 0.8 * on)
		_sb.set_border_width_all(int(ceil(7.0 * zoom)))
		draw_style_box(_sb, frame.grow(4.0 * zoom))
		_sb.border_color = Color(1.0, 0.94, 0.62, on)
		_sb.set_border_width_all(int(ceil(3.5 * zoom)))
		draw_style_box(_sb, frame.grow(2.0 * zoom))


## The red burning sigils of the curses on this spell, in a row from the top right corner inwards (one per curse).
class _CurseMarks extends Control:
	var kinds: Array = []
	var margins := [0.0, 0.0, 0.0, 0.0]
	var zoom := 1.0
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		if kinds.is_empty() or not is_visible_in_tree():
			return
		_t += d
		queue_redraw()

	func _draw() -> void:
		var frame := Rect2(Vector2(-margins[0], -margins[1]), size + Vector2(margins[0] + margins[2], margins[1] + margins[3]))
		var rr := 13.0 * zoom
		for k in kinds.size():
			var c := frame.position + Vector2(frame.size.x - rr * 1.4 - k * rr * 2.4, rr * 1.4)
			CurseSigil.draw_sigil(self, String(kinds[k]), c, rr, _t + k)
