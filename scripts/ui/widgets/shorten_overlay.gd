class_name ShortenOverlay
extends Control
## Shorten (2026-12-05): a card upgraded by Shorten shows its chant pattern as big orbs; you pick one, it is overloaded
## with energy (OrbBurst: it shakes, cracks, light pours out) and bursts. The card needs one marble less for good.
## `ShortenOverlay.ask(parent, run, id)`: await it; it is done when you press Continue.

signal done

var run: RunState
var card_id := ""
var _card_holder := Control.new()
var _words: Label
var _orbs: Array = []
var _cont: Button
var _picked := false

const ORB_R := 66.0


static func ask(parent: Node, p_run: RunState, id: String) -> void:
	var o := ShortenOverlay.new()
	o.run = p_run
	o.card_id = id
	parent.add_child(o)
	await o.done


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 60
	theme = UiTheme.get_theme()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.8)
	dim.size = Vector2(1920, 1080)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var sp := run.spell(card_id)
	var t := UiTheme.heading("Shorten %s" % String(MarbleCards.card(card_id).get("name", "")), 46, Color(1, 0.9, 0.55))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.position = Vector2(0, 60)
	t.size = Vector2(1920, 60)
	add_child(t)
	_words = UiTheme.label("Pick one orb of its chant. It cracks apart and is gone for good: the spell needs one marble less.", 24, Color(0.95, 0.9, 0.8))
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.position = Vector2(0, 128)
	_words.size = Vector2(1920, 40)
	add_child(_words)
	_card_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card_holder)
	_show_card(sp, false)
	# the orbs: the pattern as it is now (a wax-sealed orb is shown, but can't be picked: it is already not needed)
	var pat := String(sp.get("full_pattern", sp.get("pattern", "")))
	var sealed: Array = sp.get("seals", [])
	var gap := ORB_R * 2.9
	var x0 := 960.0 - gap * (pat.length() - 1) / 2.0
	for i in pat.length():
		var o := OrbBurst.make(String(pat[i]), ORB_R)
		add_child(o)
		o.position = Vector2(x0 + gap * i, 800.0) - o.custom_minimum_size / 2.0
		if i in sealed:
			o.hot = false
			o.modulate = Color(0.5, 0.5, 0.5, 0.7)
		var k := i
		o.pressed.connect(func(): _pick(k))
		_orbs.append(o)
	_cont = UiTheme.button("Continue", _finish, 24)
	_cont.position = Vector2(960 - 110, 960)
	_cont.custom_minimum_size = Vector2(220, 56)
	_cont.visible = false
	add_child(_cont)


func _show_card(sp: Dictionary, pop: bool) -> void:
	for c in _card_holder.get_children():
		c.queue_free()
	var k := 1.15
	var card := SpellCard.make(sp)
	card.size = Vector2(SpellCard.W, SpellCard.H)
	card.hover_off = true
	card.pivot_offset = card.size / 2.0
	card.position = Vector2(960, 420) - card.size / 2.0
	card.scale = Vector2(k, k)
	_card_holder.add_child(card)
	SpellCard._ignore_mouse.call_deferred(card)
	if pop:
		card.scale = Vector2(k, k) * 0.6
		var tw := card.create_tween()
		tw.tween_property(card, "scale", Vector2(k, k), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _pick(k: int) -> void:
	if _picked:
		return
	_picked = true
	Audio.play("ui_click", -6.0)
	for i in _orbs.size():
		var o: OrbBurst = _orbs[i]
		o.hot = false
		if i != k:
			o.create_tween().tween_property(o, "modulate", Color(0.45, 0.45, 0.5, 0.8), 0.3)
	var ob: OrbBurst = _orbs[k]
	ob.burst.connect(func():
		run.shorten(card_id, k)
		_show_card(run.spell(card_id), true)
		var n := String(run.spell(card_id).get("pattern", "")).length()
		_words.text = "%s now needs %d marble%s." % [String(MarbleCards.card(card_id).get("name", "")), n, "" if n == 1 else "s"])
	ob.finished.connect(func():
		# the orbs left close the gap, as the card's pattern did
		var left := _orbs.filter(func(x): return x != ob)
		var gap := ORB_R * 2.9
		var x0 := 960.0 - gap * (left.size() - 1) / 2.0
		for i in left.size():
			var o: OrbBurst = left[i]
			o.create_tween().tween_property(o, "position:x", x0 + gap * i - o.size.x / 2.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_cont.visible = true)
	ob.blow(self)


func _finish() -> void:
	done.emit()
	queue_free()
