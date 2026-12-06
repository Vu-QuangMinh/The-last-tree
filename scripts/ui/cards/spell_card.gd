class_name SpellCard
extends PanelContainer
## A spell: name, pattern orbs, rules text. Shows ×N when the current chant would fire it,
## and Silenced / Locked / Used states during a fight.

signal clicked(card: SpellCard)

const W := 250.0
## Category colours: Offensive red, Defensive blue, Utility gold.
const KIND_COLORS := {"damage": Color(0.74, 0.22, 0.18), "defense": Color(0.2, 0.42, 0.72), "utility": Color(0.78, 0.58, 0.12)}
## A fused spell's name banner: the plum of the purple wax seal (its frame keeps its category colour).
const FUSED_COLOR := Color(0.365, 0.216, 0.325)
const POWER_COLOR := Color(0.07, 0.065, 0.075)  # a Power's name banner: obsidian black, with gold letters and a gold edge (2026-11-12)
const POWER_GOLD := Color(1.0, 0.8, 0.32)
const PARCHMENT := Color(0.93, 0.87, 0.72)
const RARITY_COLORS := {"common": Color(0.35, 0.3, 0.25), "rare": Color(0.1, 0.35, 0.75), "legendary": Color(0.75, 0.45, 0.0), "unique": Color(0.55, 0.1, 0.55)}
const INK := Color(0.1, 0.08, 0.06)
const H := 196.0
## Portrait (the carnival console, 2026-11-30): a playing card's shape (about 2.5 : 3.5), the frame drawn in code (parchment, a dark wooden edge, a thin
## inner line) and the name on a flat banner; everything else is laid out as on the landscape card.
const PW := 180.0
const PH := 252.0
var portrait := false

var spell: Dictionary
var fires := 0  # preview: how many times the current chant would charge it
var charges := 0  # charged after the chant: click to cast (it wobbles, it's alive)
var aiming := false  # its targeting arrow is out
var base_scale := 1.0  # drawn larger on reward screens, smaller in a crowded spell row
var _hover := false
var _t := 0.0
var state := ""  # "", "silenced", "locked", "used"
var state_text := ""
var lock_pattern := ""
var _base_tip := ""  # (its tooltip without the Ignited line)
var cracks := 0  # Hammer Hand hits taken (1: a few cracks, 2: cracked all over)
var ignite_dmg := 5  # what casting it burns you for (Ignite stacks): the number in its flame badge
var ignited := false  # a flame badge at the top right: casting it burns you (the Ember Sprite)
var selected := false
var compact := false
## Drawn this many times bigger: fonts, orbs and margins are all laid out at the larger size (not stretched),
## so the text stays sharp. Used for reward cards and the hover magnifier.
var zoom := 1.0

var _count: Label
var _rules: RichTextLabel
var durability_left := -1  # in a fight: the Durability it has left (-1: not shown / no Durability)
var durability_max := -1  # in a fight: its full Durability (the "3" of "2/3")
var _name_l: Label
var _pat: HBoxContainer
var _tag_l: Label
## Sizes picked by _fit_text, in unzoomed units. The hover copy reuses them (fit_from) so it is an exact
## enlargement of the card, wrapping its text the same way.
var fit_name_fs := 0
var fit_fs := 0
var fit_orb := 0.0
var fit_from := false
var _state: Label
var _lock_row: HBoxContainer
var _state_col: VBoxContainer  # painted themes: the state's picture (padlock, lips, tick) with the lock's pattern under it
var _state_pic: Control
var _state_img: TextureRect
var _state_num: Label
var _box: StyleBoxFlat
var _art: StyleBoxTexture  # Puppet theme: the brown wooden card frame (UI art "spell_card_frame"); null = the flat parchment box above
var _shade: ColorRect
var _orbit: OrbitSpark  # pending: the chant you're building will wake this spell
var _flame: CardBadge  # Ignite
var _curse_marks: _CurseMarks
var _cracks: CrackOverlay
var _edge: _Edge
var _tilt := 0.0  # the lean toward the mouse added to its rotation (taken off again before it changes)


func _z(x: float) -> float:
	return x * zoom


## The card's own width and height (unzoomed): landscape, or portrait.
func _w() -> float:
	return PW if portrait else W


func _h() -> float:
	return PH if portrait else H


func _zi(x: float) -> int:
	return int(round(x * zoom))


static func make(p_spell: Dictionary, p_compact := false) -> SpellCard:
	var c := SpellCard.new()
	c.spell = p_spell
	c.compact = p_compact
	return c


func _ready() -> void:
	custom_minimum_size = Vector2(_w(), 120.0 if compact else _h()) * zoom
	# the magnified copy must never catch the mouse, or the real card loses its hover and its clicks
	mouse_filter = Control.MOUSE_FILTER_IGNORE if is_zoom_copy else Control.MOUSE_FILTER_STOP
	if not is_zoom_copy:
		mouse_entered.connect(_on_hover.bind(true))
		mouse_exited.connect(_on_hover.bind(false))
	var kc: Color = KIND_COLORS[spell.kind]
	var name_col: Color = POWER_COLOR if spell.get("power", false) else (FUSED_COLOR if spell.get("fused", false) else kc)  # (a Power: the obsidian banner)
	_box = StyleBoxFlat.new()
	_box.bg_color = PARCHMENT
	_box.set_corner_radius_all(_zi(10))
	_box.content_margin_left = _z(6)
	_box.content_margin_right = _z(6)
	_box.content_margin_top = _z(7)
	_box.content_margin_bottom = _z(5)
	_box.shadow_color = Color(0, 0, 0, 0.45)
	_box.shadow_size = _zi(4)
	if portrait:  # (drawn in code: the parchment with a dark wooden edge)
		_box.bg_color = Color(0.945, 0.89, 0.76)
		_box.border_color = Color(0.36, 0.23, 0.12)
		_box.set_border_width_all(_zi(3))
		_box.set_corner_radius_all(_zi(9))
		_box.content_margin_left = _z(9)
		_box.content_margin_right = _z(9)
		_box.content_margin_top = _z(11)
		_box.content_margin_bottom = _z(8)
	add_theme_stylebox_override("panel", _box)
	_art = null if portrait else _frame_art()
	if _art != null:
		add_theme_stylebox_override("panel", _art)
		_box.content_margin_left = _art.content_margin_left  # (the code below that lays things out reads the margins from _box)
		_box.content_margin_top = _art.content_margin_top
		_box.content_margin_right = _art.content_margin_right
		_box.content_margin_bottom = _art.content_margin_bottom
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", _zi(SEP))
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	# name: centred in a thin box coloured by what the spell does
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	var nb := PanelContainer.new()
	var plaque: ScaledBox = null if portrait else _name_plaque()  # (2026-11-11: the user's painted red / blue / yellow plaque; a fused spell keeps the flat plum banner)
	var nbs := StyleBoxFlat.new()
	nbs.bg_color = name_col
	nbs.border_color = Color(1, 0.85, 0.3) if spell.get("upgraded", false) else name_col.darkened(0.45)
	nbs.set_border_width_all(_zi(2 if spell.get("upgraded", false) else 1))
	if spell.get("power", false):
		nbs.border_color = POWER_GOLD
		nbs.set_border_width_all(_zi(2))
	nbs.set_corner_radius_all(_zi(4))
	nbs.content_margin_left = _z(8)
	nbs.content_margin_right = _z(8)
	nbs.content_margin_top = _z(1)
	nbs.content_margin_bottom = _z(1)
	if plaque != null:
		plaque.content_margin_left = _z(8)
		plaque.content_margin_right = _z(8)
		plaque.content_margin_top = _z(1)
		plaque.content_margin_bottom = _z(1)
		nb.add_theme_stylebox_override("panel", plaque)
	else:
		nb.add_theme_stylebox_override("panel", nbs)
	nb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	nb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_l := UiTheme.label(spell.name, _zi(22), POWER_GOLD if spell.get("power", false) else Color.WHITE)
	_name_l = name_l
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.add_theme_constant_override("outline_size", _zi(4))
	name_l.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0) if spell.get("power", false) else name_col.darkened(0.6))
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nb.add_child(name_l)
	top.add_child(nb)
	_count = UiTheme.label("", _zi(28), Color(0.75, 0.45, 0.0))
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_count.add_theme_constant_override("outline_size", _zi(5))
	_count.add_theme_color_override("font_outline_color", Color(1, 0.95, 0.75))
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# pinned to the card's top-right corner (a plain Label would be centred in the card)
	_count.size_flags_horizontal = Control.SIZE_SHRINK_END
	_count.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	add_child(_count)
	# pattern
	var pat := HBoxContainer.new()
	pat.alignment = BoxContainer.ALIGNMENT_CENTER
	pat.add_theme_constant_override("separation", _zi(3))
	pat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# long (fused) patterns get smaller orbs so they fit the card's width. Sealed Essence (upgrades) are still
	# shown, under a purple wax seal.
	var full: String = spell.get("full_pattern", spell.pattern)
	var seals: Array = spell.get("seals", [])
	var alts: Array = spell.get("patterns", [])  # a fused anti-spell: one row per pattern (either one breaks it)
	var count := full.length()
	if alts.size() > 1:
		count = 0
		for a in alts:
			count = maxi(count, String(a).length())
	var orb := minf(40.0 if alts.size() <= 1 else 32.0, (_rw() - 3.0 * (count - 1)) / maxf(1.0, count))
	if alts.size() > 1:
		var rows := VBoxContainer.new()
		rows.add_theme_constant_override("separation", _zi(3))
		rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for a in alts:
			var row := HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", _zi(3))
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for ch in String(a):
				row.add_child(ElementIcon.make(ch, _z(orb)))
			rows.add_child(row)
		pat.add_child(rows)
	else:
		for i in full.length():
			var ic := ElementIcon.make(full[i], _z(orb))
			ic.sealed = i in seals
			ic.highlight = i in spell.get("lit", [])  # (the Invoker's words freed it: it glows, and needn't be chanted)
			pat.add_child(ic)
	v.add_child(pat)
	_pat = pat
	if not compact:
		var d := RichTextLabel.new()
		d.bbcode_enabled = true
		d.fit_content = true
		d.scroll_active = false
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(_z(_rw()), 0)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		d.add_theme_color_override("default_color", INK)
		# plain sentences; the size is picked once the rest of the card is built (see _fit_text)
		d.text = "[center]" + Keywords.colorize(SpellText.card_text(spell), true, false, _zi(23)) + "[/center]"
		_rules = d
		# the rules sit in the middle of the space left, so the card has no empty gap
		var mid := CenterContainer.new()
		mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
		mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mid.add_child(d)
		v.add_child(mid)
	var tags := []  # (no rarity, type, Power, Fused or Anti-spell words: the corners, the banner and the dark holo card show those)
	if spell.get("ephemeral", false):
		tags.append("EPHEMERAL")
	var tag_l := UiTheme.label(" · ".join(tags), _zi(13), RARITY_COLORS.common)
	tag_l.visible = not tags.is_empty()
	# many tags (an inverted conjured spell: ANTI-SPELL · EPHEMERAL) would widen the card: the line shrinks to fit
	var tag_font := tag_l.get_theme_font("font")
	var tag_fs := _zi(13)
	while tag_fs > _zi(8) and tag_font.get_string_size(tag_l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_fs).x > _z(_rw()):
		tag_fs -= 1
	tag_l.add_theme_font_size_override("font_size", tag_fs)
	tag_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tag_l)
	_tag_l = tag_l
	_fit_text()
	# the tooltip: only what its keywords mean (nothing at all when it has none worth explaining)
	var more_keys := []
	if spell.get("fused", false):
		more_keys.append("fused")
	if not seals.is_empty():
		more_keys.append("sealed")
	var more := [Keywords.ANY_ESSENCE] if "?" in full else []
	if spell.get("burden", "") != "":
		more.append("Cursed: the Tangled Grimoire makes it need %d more Essence than it used to." % String(spell.burden).length())
	tooltip_text = Keywords.keyword_lines(SpellText.describe(spell), more_keys, more)
	_base_tip = tooltip_text
	# overlays
	if spell.get("anti", false):
		_add_holo()
	if spell.get("ephemeral", false):
		_static_mat = _add_overlay(_static_shader())
		_static_mat.set_shader_parameter("seed", randf() * 10.0)
	if spell.rarity in ["rare", "legendary"]:
		var corners := RarityCorners.new()
		corners.rarity = spell.rarity
		corners.zoom = zoom
		add_child(corners)
	_shade = ColorRect.new()
	_shade.color = Color(0.02, 0.02, 0.04, 0.78)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	_orbit = OrbitSpark.new()
	_orbit.zoom = zoom
	_orbit.margins = [_box.content_margin_left, _box.content_margin_top, _box.content_margin_right, _box.content_margin_bottom]
	_orbit.visible = false
	add_child(_orbit)
	_flame = CardBadge.new()
	_flame.kind = "ignite"
	_flame.zoom = zoom
	_flame.margins = _orbit.margins
	_flame.visible = false
	add_child(_flame)
	_curse_marks = _CurseMarks.new()  # the red burning sigils of its curses, top right (RunState.curse)
	_curse_marks.zoom = zoom
	_curse_marks.margins = _orbit.margins
	_curse_marks.kinds = spell.get("curses", []).duplicate()
	add_child(_curse_marks)
	_cracks = CrackOverlay.new()
	_cracks.zoom = zoom
	_cracks.margins = _orbit.margins
	_cracks.visible = false
	add_child(_cracks)
	_edge = _Edge.new()  # (the hard bright edge of a card held or aimed: the user 2026-12-02)
	_edge.zoom = zoom
	_edge.margins = _orbit.margins
	add_child(_edge)
	_state = UiTheme.label("", _zi(20), Color.WHITE)
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_state.add_theme_constant_override("outline_size", _zi(6))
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
	_state_num = UiTheme.label("", _zi(28), Color.WHITE)  # (how many turns are left)
	_state_num.add_theme_constant_override("outline_size", _zi(7))
	_state_num.add_theme_color_override("font_outline_color", Color(0.15, 0.06, 0.12))
	_state_num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_state_num.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_state_num.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_state_num.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_state_pic.add_child(_state_num)
	_state_col.add_child(_state_pic)
	_state_col.add_child(_lock_row)
	add_child(_state_col)
	refresh()


## Every card is the same height. The name shrinks to fit its box, and the rules text takes the biggest size
## (21 down to 11) that fits the space the name, orbs and tags leave, so a wordy card (a fused one) is never
## cut off and a short one doesn't sit in a big empty gap.
const RULES_W := 234.0


## The width of the rules text: narrower when the wooden frame (Puppet) takes more of the card's edge than the flat box does.
## The Puppet card frame as a 9-slice sized to this card. The picture is big (the artist's own 1491 x 998 file, a thin frame about FRAME_SRC px wide);
## a 9-slice draws its corners at their picture size, so it is first shrunk to the card (W x H, times the zoom), and the margins follow.
const FRAME_SRC := 64.0  # px of the frame's width in the artist's picture (at its full size)
static var _frame_cache := {}  # zoom -> [texture, margin]


## The painted plaque behind the spell's name: red (damage), blue (defense) or yellow (utility), made of the user's pictures (Card/card_plaque_*.png, cropped, never scaled). A golden tint when the spell is upgraded.
## Null (the flat banner) for a fused spell or when the picture is missing.
func _name_plaque() -> ScaledBox:
	if spell.get("fused", false) or spell.get("power", false):
		return null  # (a fused spell: the plum banner; a Power: the obsidian one)
	var kind := String(spell.kind)
	var t := UiSkin.tex("card_plaque_" + kind) if kind in ["damage", "defense", "utility"] else null
	if t == null:
		return null
	var b := ScaledBox.make([t], 0.22, [0, 0, 0, 0])
	if spell.get("upgraded", false):
		b.modulate_color = Color(1.3, 1.15, 0.8)
	return b


func _frame_art() -> StyleBoxTexture:
	var t: Texture2D = UiSkin.tex("spell_card_frame")
	if t == null:
		return null
	var m := 44.0 * zoom  # (an old small picture, drawn 1:1)
	if t.get_width() > 2.0 * W:
		var key := snappedf(zoom, 0.05)
		if not _frame_cache.has(key):
			var img := t.get_image()
			if img.is_compressed():
				img.decompress()
			var k := W * zoom / float(img.get_width())
			img.resize(maxi(8, roundi(W * zoom)), maxi(8, roundi(H * zoom)), Image.INTERPOLATE_LANCZOS)
			_frame_cache[key] = [ImageTexture.create_from_image(img), ceilf(FRAME_SRC * k) + 1.0]
		t = _frame_cache[key][0]
		m = _frame_cache[key][1]
	var b := StyleBoxTexture.new()
	b.texture = t
	b.texture_margin_left = m
	b.texture_margin_top = m
	b.texture_margin_right = m
	b.texture_margin_bottom = m
	b.content_margin_left = _z(14)
	b.content_margin_top = _z(14)
	b.content_margin_right = _z(14)
	b.content_margin_bottom = _z(12)
	return b


func _rw() -> float:
	if portrait:
		return PW - 22.0
	return RULES_W - (_art_pad_x() if _art != null else 0.0)


## How much more room the wooden frame takes, over the flat box's 6/7/6/5 margins (unzoomed units).
func _art_pad_x() -> float:
	return 28.0 - 12.0


func _art_pad_y() -> float:
	return 26.0 - 12.0
const SEP := 5.0


func _fit_text() -> void:
	# the name: fits the card's width, leaving a little room in the corners for the ×N counter
	var font := _name_l.get_theme_font("font")
	var name_fs := 22
	while name_fs > 15 and font.get_string_size(spell.name, HORIZONTAL_ALIGNMENT_LEFT, -1, _zi(name_fs)).x > _z(_w() - 12 - 16 - (16 if portrait else 2 * 20) - (_art_pad_x() if _art != null else 0.0)):
		name_fs -= 1
	_name_l.add_theme_font_size_override("font_size", _zi(name_fs))
	if _rules == null:
		return
	# the rules: the height left once the card's frame, name, orbs and tag line are counted
	var used := _z(7 + 5 + (_art_pad_y() if _art != null else 0.0)) + _name_l.get_combined_minimum_size().y + _z(2) + _pat.get_combined_minimum_size().y \
		+ (_tag_l.get_combined_minimum_size().y + _z(SEP) if _tag_l.visible else 0.0) + _z(SEP) * 2
	var room := _z(_h()) - used
	# measured on the real text box (coloured keywords and line spacing included), at the card's text width
	_rules.size = Vector2(_z(_rw()), 0)
	var fs := 21
	var need := 0.0
	while true:
		_rules.add_theme_font_size_override("normal_font_size", _zi(fs))
		_rules.add_theme_font_size_override("bold_font_size", _zi(fs))
		need = _rules.get_content_height()
		if need <= room or fs <= 11:
			break
		fs -= 1
	# still too much (a fusion of two wordy spells): shrink the orbs to make room for the text
	if need > room:
		for o in _orb_nodes():
			var px: float = maxf(_z(22), o.custom_minimum_size.x - (need - room))
			o.custom_minimum_size = Vector2(px, px)


## Hovering a card shows a magnified copy of it on a layer above everything else, so it's never clipped by a
## scroll area or hidden behind other cards. The copy ignores the mouse, so the real card keeps its hover.
static var _layer: CanvasLayer
static var hover_off := false  # a steal spell is being aimed: the cards are small and stay small, nothing magnifies
var _zoom: SpellCard
var is_zoom_copy := false


## Take the magnified copy away at once (a steal begins while the mouse is over a card).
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
	return shown * 1.2 if shown >= 1.0 else 1.12


## The magnified copy (not yet in the tree): laid out at the big size, so it's crisp.
func _new_zoom(target: float, zsize: Vector2) -> SpellCard:
	var z := SpellCard.make(spell, compact)
	z.is_zoom_copy = true
	z.portrait = portrait
	z.zoom = target
	z.fit_from = true  # same text and orb sizes as this card, so it wraps exactly the same
	z.fit_name_fs = fit_name_fs
	z.fit_fs = fit_fs
	z.fit_orb = fit_orb
	# its layer is outside every screen, so it must be given the game's theme (font) itself, or it falls back
	# to Godot's default font: heavier, wider, and the text wraps differently from the real card
	z.theme = UiTheme.get_theme()
	z.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# same shape as the real card (it may have been stretched by its row), just bigger
	z.custom_minimum_size = zsize
	return z


## Builds a magnified copy once, unseen, and frees it: the first copy of a size has to make its frame picture and its letters (a frame's worth of
## time), so a screen that knows how big its cards will be does this while they are still arriving, not on the player's first hover.
func warm_hover() -> void:
	if is_zoom_copy or not is_inside_tree():
		return
	_ensure_layer()
	var target := _hover_target(get_global_transform().get_scale().x * zoom)
	var z := _new_zoom(target, size / zoom * target)
	# (not z.modulate: the card's own refresh() sets that back to white, and it flashed in the corner. A holder that is almost, but not quite, clear is
	# still drawn, which is the point, and cannot be seen)
	var holder := Control.new()
	holder.modulate.a = 0.01
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(holder)
	holder.add_child(z)
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(holder):
		holder.queue_free()


var _hold_until := 0  # msec: a click (the shop) keeps the magnified copy up until then, even if the mouse has left


## Shows the magnified copy and keeps it for `seconds`, whatever the mouse does (the shop: a click on a card).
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
		return  # (held big after a click)
	# only let go when the mouse has really left the card (not when something flickers on top of it)
	if not on and is_visible_in_tree() and Rect2(Vector2.ZERO, size).has_point(get_global_transform().affine_inverse() * get_global_mouse_position()):  # (in its own, scaled, space: a card inside a zoomed cart)
		return
	_hover = on
	if is_instance_valid(_zoom):
		_zoom.queue_free()
		_zoom = null
		refresh()  # shows the real card again
	if not on or not is_inside_tree():
		return
	_ensure_layer()
	# how big the real card looks now, and how big the copy should be
	var real_scale := get_global_transform().get_scale().x
	var shown := real_scale * zoom
	var target := _hover_target(shown)
	var zsize := size / zoom * target
	var z := _new_zoom(target, zsize)
	_layer.add_child(z)
	_zoom = z
	_sync_zoom()
	_ignore_mouse(z)
	z.size = zsize
	# sits where the real card is and grows upwards from its bottom edge (a quick pop, then crisp at scale 1)
	var bottom_mid := global_position + Vector2(size.x * real_scale / 2.0, size.y * real_scale)
	z.pivot_offset = Vector2(zsize.x / 2.0, zsize.y)
	z.position = bottom_mid - Vector2(zsize.x / 2.0, zsize.y)
	if z.position.y < 8.0:
		z.position.y = 8.0
	z.scale = Vector2.ONE * (shown / target)
	z.create_tween().tween_property(z, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	modulate.a = 0.0


func _sync_zoom() -> void:
	var z := _zoom
	z.fires = fires
	z.charges = charges
	z.state = state
	z.state_text = state_text
	z.lock_pattern = lock_pattern
	z.ignited = ignited
	z.ignite_dmg = ignite_dmg
	z.cracks = cracks
	z.selected = selected
	z.refresh()


static func _ignore_mouse(n: Node) -> void:
	if n is Control:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children(true):  # include internal ones, like a text box's hidden scrollbar
		_ignore_mouse(c)


func _exit_tree() -> void:
	if is_instance_valid(_zoom):
		_zoom.queue_free()


## Anti-spells look like a photo negative with a holographic sheen.
static var _holo_shader: Shader


func _add_holo() -> void:
	if _holo_shader == null:
		_holo_shader = load("res://assets/Global/Card/Shaders/anti_holo.gdshader")
	_add_overlay(_holo_shader)
	# the pattern orbs stay above the negative, in their true colours: the player must see which Essence breaks it
	for o in _pat.get_children():
		o.z_index = 1


## Ephemeral (conjured) cards look like a TV with bad reception: a little see-through, faint rolling scanlines, and a
## glitch every second or two (see ephemeral_static.gdshader).
const EPHEMERAL_ALPHA := 0.95  # (barely see-through: it must stay easy to read)
static var _static_shader_res: Shader
var _static_mat: ShaderMaterial


static func _static_shader() -> Shader:
	if _static_shader_res == null:
		_static_shader_res = load("res://assets/Global/Card/Shaders/ephemeral_static.gdshader")
	return _static_shader_res


## Conjuring: static floods the card (0 = clear, 1 = all static).
func static_up(dur := 0.3, to := 0.9) -> void:
	if _static_mat == null:
		_static_mat = _add_overlay(_static_shader())
	var tw := create_tween()
	tw.tween_method(func(v: float): _static_mat.set_shader_parameter("fizzle", v), 0.0, to, dur)
	await tw.finished


## Splitting out of (or merging back into) another card: it starts as static at `from_global` (on top of the card it
## comes from), slides into its own place and the static settles. A normal card loses its static overlay afterwards;
## an Ephemeral one keeps its bad reception.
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


## Merging back: static floods it while it slides to `to_global`, where the cards meet.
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


## The card goes like an old TV switching off: static floods it, it collapses into a bright horizontal line, the line
## shrinks to a dot and the dot fades. (The caller removes the card afterwards.)
func fizzle_out() -> void:
	if _static_mat == null:
		_static_mat = _add_overlay(_static_shader())
	is_zoom_copy = true  # no more hover magnifier
	# settle it first: an awake card's wobble would fight the switch-off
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


## An anti-spell your chant will break (FightAnim._light_anti): a faint veil over the whole card and a faint red X.
func set_doomed(on: bool) -> void:
	if on == (_doom != null and _doom.on):
		return
	if _doom == null:
		_doom = _DoomMark.new()
		_doom.z_index = 3  # (over the negative and the orbs)
		_doom.zoom = zoom
		add_child(_doom)
		_doom.position = -Vector2(_box.content_margin_left, _box.content_margin_top)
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


## A full-card shader overlay (the anti-spell negative, the Ephemeral static). It sits in a plain holder (a
## PanelContainer would squeeze it inside its margins) and is stretched over the whole card, corners included.
func _add_overlay(shader: Shader) -> ShaderMaterial:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	# a fresh copy of the screen right before this card's overlay: otherwise every anti-spell card after the first
	# would read a copy taken before it was drawn
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT  # (not RECT: its rect missed the card when the card is moved or scaled, and the negative read black -> all white, 2026-12-04)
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
		holo.position = -Vector2(_box.content_margin_left, _box.content_margin_top)
		holo.size = size
		m.set_shader_parameter("size", size)
		m.set_shader_parameter("radius", float(_zi(10)))
	resized.connect(fit)
	fit.call_deferred()
	return m


func _process(d: float) -> void:
	if _hover and not (is_visible_in_tree() and get_global_rect().has_point(get_global_mouse_position())):
		_on_hover(false)
	if charges > 0 and state == "" and z_index == 0:
		# alive: a little tilt left and right, a slow breathing glow (shrunk cards pivot at their corner so they
		# stay inside their slot)
		pivot_offset = size / 2.0 if absf(base_scale - 1.0) < 0.001 else Vector2.ZERO  # (a card drawn bigger in its slot, the carnival row, also keeps its corner)
		_t += d
		rotation = sin(_t * 6.0) * (0.02 if not aiming else 0.0) + _tilt  # (the lean, _lean, rides on top)
		var s := (1.06 if aiming else 1.0 + 0.02 * sin(_t * 3.0)) * base_scale
		scale = Vector2(s, s)
		self_modulate = Color(1, 1, 1).lerp(Color(1.18, 1.12, 0.9), 0.5 + 0.5 * sin(_t * 4.0))
		var glow := 0.5 + 0.5 * sin(_t * 4.0)
		_box.shadow_color = Color(1.0, 0.82, 0.2, 0.55 + 0.35 * glow)
		_box.shadow_size = _zi(10 + 8 * glow)
	elif _t != 0.0:
		rotation = _tilt
		scale = Vector2(base_scale, base_scale)
		self_modulate = Color.WHITE
		pivot_offset = Vector2.ZERO
		_t = 0.0
		_box.shadow_color = Color(0, 0, 0, 0.45)
		_box.shadow_size = _zi(4)
	_lean(d)


## A card held up (the magnified copy under the mouse) or aimed (its arrow out) gets a hard bright edge and leans toward the mouse, as if
## lifted off the table (the user 2026-12-02, after the Canrholt trailer). Its own rotation (the alive wobble) is kept: the lean is added.
func _lean(d: float) -> void:
	var held := (is_zoom_copy or aiming or (_hover and not is_instance_valid(_zoom))) and is_visible_in_tree() and state == ""  # (a card with no magnified copy, the fight's: it is held where it lies)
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
		_edge.on = move_toward(_edge.on, 1.0 if held else 0.0, d * 8.0)


## The pattern orbs still needed (not sealed), left to right: the ones a matching chant lights up.
func live_orbs() -> Array:
	if _pat == null:
		return []
	return _orb_nodes().filter(func(o): return not o.sealed)


## Every orb of the pattern, left to right (a fused anti-spell's two rows: the first row, then the second).
func _orb_nodes() -> Array:
	if _pat == null:
		return []
	var out := []
	for o in _pat.get_children():
		if o is ElementIcon:
			out.append(o)
		elif o is VBoxContainer:
			for row in o.get_children():
				out.append_array(row.get_children().filter(func(c): return c is ElementIcon))
	return out


func _make_custom_tooltip(for_text: String) -> Object:
	if for_text.strip_edges() == "":
		return null  # no text (e.g. its tooltip is pinned): no hover tooltip at all
	return Keywords.make_tooltip(for_text + Keywords.colorize(get_meta("fuse_tip", "")))


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(self)


## The card's rules text as it should read now.
func _rules_bbcode() -> String:
	var sp := spell.duplicate()
	sp.durability_left = durability_left
	if durability_max > 0:
		sp.durability_max = durability_max
	return "[center]" + Keywords.colorize(SpellText.card_text(sp), true, false, _zi(23)) + "[/center]"


var _pulsing := false
var _pulse_tw: Tween
var _pulse_to := ""  # (the text a number pop ends on: the next pop starts from it, not from a half-swollen frame)
static var _re_num: RegEx


## Something raised a number on this card (a boost line landed, MarbleBridge; the user 2026-11-22): only that number
## reacts: it swells to twice its size and lights up in the line's colour, turns into its new value at the peak, and
## settles back. The rest of the card stays as it is.
func pulse_numbers(col: Color) -> void:
	if _rules == null:
		refresh()
		return
	var old_bb := _pulse_to if _pulsing and _pulse_to != "" else _rules.text
	if _pulse_tw != null and _pulse_tw.is_valid():
		_pulse_tw.kill()
		_pulsing = false
	var new_bb := _rules_bbcode()
	if old_bb == new_bb:
		return
	if _re_num == null:
		_re_num = RegEx.create_from_string("\\[b\\](\\d+)\\[/b\\]")
	var om := _re_num.search_all(old_bb)
	var nm := _re_num.search_all(new_bb)
	var changed := []
	if om.size() == nm.size():
		for k in om.size():
			if om[k].get_string(1) != nm[k].get_string(1):
				changed.append(k)
	if changed.is_empty():
		_rules.text = new_bb
		_fit_text()
		return
	var fs := _rules.get_theme_font_size("bold_font_size")
	if fs <= 0:
		fs = _zi(23)
	var lit := col.lightened(0.35)
	_pulsing = true
	_pulse_to = new_bb
	var step := func(v: float) -> void:
		# 0 -> 0.4: the old number swells to 2x and lights up; 0.4 -> 1: the new number shrinks back to normal
		var grow := v / 0.4 if v < 0.4 else 1.0 - (v - 0.4) / 0.6
		var bb := old_bb if v < 0.4 else new_bb
		var ms := om if v < 0.4 else nm
		var px := int(round(fs * (1.0 + clampf(grow, 0.0, 1.0))))
		var shade := Color(lit, 1.0).lerp(Color(1, 1, 1), 0.25 * clampf(grow, 0.0, 1.0))
		var out := bb
		for idx in range(changed.size() - 1, -1, -1):
			var mt: RegExMatch = ms[changed[idx]]
			var piece := "[font_size=%d][outline_size=%d][outline_color=#1a0d05][color=#%s][b]%s[/b][/color][/outline_color][/outline_size][/font_size]" % [
				px, maxi(2, int(px * 0.18)), shade.to_html(false), mt.get_string(1)]
			out = out.substr(0, mt.get_start()) + piece + out.substr(mt.get_end())
		_rules.text = out
	var tw := create_tween()
	_pulse_tw = tw
	tw.tween_method(step, 0.0, 0.4, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.08)
	tw.tween_method(step, 0.4, 1.0, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		_pulsing = false
		_rules.text = new_bb
		_fit_text())


func refresh() -> void:
	if _count == null:
		return
	if _rules != null and not _pulsing and (durability_left >= 0 or spell.get("live_text", false)):  # (live_text: its words carry a number that changes in the fight, MarbleBridge)
		# Durability left changes during a fight: redraw the rules when it does
		var sp := spell.duplicate()
		sp.durability_left = durability_left
		if durability_max > 0:
			sp.durability_max = durability_max
		var t := "[center]" + Keywords.colorize(SpellText.card_text(sp), true, false, _zi(23)) + "[/center]"
		if t != _rules.text:
			_rules.text = t
			_fit_text()
	_count.text = ""  # (no ×N: a spell no longer fires more than once for a long chant)
	# the frame is the spell's function colour; gold when the chant matches it or it's alive
	var border: Color = KIND_COLORS[spell.kind].darkened(0.15)
	var bw := 3
	if fires > 0 and state == "":
		border = Color(1, 0.78, 0.2)
		bw = 4
	if charges > 0:
		border = Color(1, 0.85, 0.25)
		bw = 5
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if charges > 0 else Control.CURSOR_ARROW
	_box.border_color = border
	_box.set_border_width_all(_zi(bw))
	var glow := Color(1.4, 1.2, 0.7) if charges > 0 else (Color(1.25, 1.1, 0.78) if fires > 0 and state == "" else Color.WHITE)
	if _art != null:  # the wooden frame glows golden when the chant would wake the spell, brighter once it is charged
		_art.modulate_color = glow
	var split = get_meta("split_node") if has_meta("split_node") else null  # (Puppet: a Hammer-cracked card is a picture cut into planks over it)
	if is_instance_valid(split):
		split.modulate = glow  # (the planks light up gold too, or a cracked card would never look awake)
	modulate = Color(1, 1, 1, 0.45) if state == "used" else (Color(0.55, 0.55, 0.55, 0.8) if state == "spent" else Color.WHITE)
	if state == "broken":
		modulate = Color(0.5, 0.5, 0.52, 0.9)  # (broken: greyed out further than a spent one, under its cracks)
	if spell.get("ephemeral", false):
		modulate.a *= EPHEMERAL_ALPHA  # a little see-through: it isn't quite here
	if is_instance_valid(_zoom):
		modulate.a = 0.0  # its magnified copy is showing instead
		_sync_zoom()
	_state.text = state_text
	for ch in _lock_row.get_children():
		ch.queue_free()
	if state == "locked":
		_state.text = "LOCKED\n\n"
		for ch in lock_pattern:
			_lock_row.add_child(ElementIcon.make(ch, _z(28)))
	_state.visible = state != ""
	# painted themes: silenced / locked / used are a picture (the PDF's Card Overlay art), not words
	var pic_name: String = {"silenced": "card_overlay_silenced", "locked": "card_overlay_locked", "used": "card_overlay_used"}.get(state, "")
	var pic: Texture2D = UiSkin.tex(pic_name) if pic_name != "" else null
	_state_pic.visible = pic != null
	_state_num.text = ""
	if pic != null:
		var h := _z(70.0 if state == "locked" else 84.0)
		_state_pic.custom_minimum_size = Vector2(pic.get_width(), pic.get_height()) * h / pic.get_height()
		_state_img.texture = pic
		_state.text = ""
		_state.visible = false
		if state == "silenced":
			_state_num.text = state_text.get_slice("\n", 1).get_slice(" ", 0)
	_shade.visible = state in ["silenced", "locked", "cooldown"]  # (a broken card is greyed and cracked instead)
	if spell.get("anti", false) and _pat != null:
		for o in _pat.get_children():
			o.z_index = 0 if _shade.visible else 1  # (an anti-spell's orbs sit above its negative, but not above a silence)
	_flame.visible = ignited and state != "used"
	_flame.number = ignite_dmg if ignited else 0
	if not has_meta("tip_pinned"):
		var adds := []
		if ignited:
			adds.append("[color=#ff9a4a][b]Ignited[/b]: casting it burns you for %d HP.[/color]" % ignite_dmg)
		tooltip_text = "\n".join(([_base_tip] if _base_tip != "" else []) + adds)
	_cracks.set_level(0 if UiSkin.is_puppet() else cracks, String(spell.get("id", "")))  # (Puppet: the card is cut into planks instead: CardSplit)
	if spell.get("anti", false):
		# an anti-spell is always active: its spark keeps circling, unless the chant breaks it (state "broken")
		_orbit.color = Color(1.0, 0.55, 0.95)
		_orbit.visible = state == ""
	else:
		_orbit.visible = fires > 0 and charges == 0 and state == ""


## Rare and Legendary cards: ONE metal corner plate (Card/rarity_corner_rare.png / _legendary.png) in the top-left corner, tucked into the wooden part of the card (inset = the frame's content margins), not over the iron rim. Common cards have none.
class RarityCorners extends Control:
	const SIDE := 35.2  # (80% of the old 44)
	const SHIFT := Vector2(-5.0, -5.0)  # (5 px up and 5 px left of where it was)
	var rarity := "rare"
	var zoom := 1.0
	var inset := Vector2.ZERO

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _ready() -> void:
		var t := UiSkin.tex("rarity_corner_" + rarity)
		if t == null:
			return
		var s := SIDE * zoom
		var r := TextureRect.new()
		r.texture = t
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_SCALE
		r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.position = inset + SHIFT * zoom
		r.size = Vector2(s, s)
		add_child(r)


## The red burning sigils of the curses on this spell, in a row from the top right corner inwards (one per curse).
## The edge of a held card: a hard bright line round its frame, a thin dark line outside it so it reads on anything.
class _Edge extends Control:
	var margins := [6.0, 7.0, 6.0, 5.0]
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


class _CurseMarks extends Control:
	var kinds: Array = []
	var margins := [6.0, 7.0, 6.0, 5.0]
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
