class_name BearRollScene
extends Control
## "They See Me Rolling" (an Act 1 event) and the Rolling Bear's revenge (any act, 3 events after you stepped aside),
## played on the Puppet Stage with the bear's own puppet: the story box at the front of the stage tells it, and what
## the bear says is told in it too (no speech bubbles: the user 2026-12-06).
##   meet:    he rolls across the stage from left to right, again and again (off the right edge, back in from the left:
##            the user 2026-12-06). "Try to stop them": the next time he reaches the middle he rams into you, jerks to a
##            stop and lies there upside down ("Thank you, stranger..."), then pays his 5 coins. "Get out of the way": he
##            rolls on, off the stage to the right, wailing.
##   revenge: he rolls in from the right and slams into the middle of the stage (into you), rights himself, says his
##            line, and the fight starts.
## `chosen` is emitted with "stop", "away" or "fight" once its little scene is over and Continue / Fight! is pressed.

signal chosen(what: String)
signal hurt  # the bear rams you: the 5 HP are lost now
signal paid  # he cracks open: the 50 Leaves are yours

const BEAR_PX := 300.0
const ROLL_SPEED := 900.0  # px a second while he rolls across
const MEET_SPEED := ROLL_SPEED * 0.6 * 1.3  # (the meeting's endless roll: 30% faster than it was, the user 2026-12-06)
var mode := "meet"
var act := 1
var on_stage := false
var _feet := 607.0
var _bear: TextureRect
var _story: RichTextLabel
var _buttons: HBoxContainer
var _box: PanelContainer  # the story box at the front of the stage
var _tags: Array = []
var _x := 960.0
var _spin := 0.0  # radians of roll
var _rolling := false  # (meet: back and forth on his own while you decide)
var _stopping := false  # (meet: "Try to stop them": he is stopped the next time he reaches the middle)
var _leaving := false  # (meet: "Get out of the way": he rolls on off the right edge, and does not come back)
var _tag: Control
var _hover := ""  # "bear" or ""
var _locked := false  # a choice is made
var _roll_snd: AudioStreamPlayer
var _coins: Array = []  # {node, v (Vector2), age}


func _ready() -> void:
	Audio.stop_music()  # (no tune: just the rolling)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.get_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var host := get_parent()
	if on_stage and host != null and host.has_method("get_stage") and host.get_stage() != null:
		_feet = host.get_stage().floor_center_y()  # (he stands where a fight's enemies stand)
	if not on_stage:
		var bd := Backdrop.new()
		bd.act = act
		add_child(bd)
	_bear = TextureRect.new()
	_bear.texture = Creature._puppet_tex("enraged_bear" if mode == "revenge" else "rolling_bear", 1)  # (the revenge: the red bear of the fight)
	_bear.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bear.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_bear.size = Vector2(BEAR_PX, BEAR_PX)
	_bear.pivot_offset = _bear.size / 2.0
	_bear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bear)
	# the story box at the front of the stage, like every event's: twice the size, the choices in it
	var hp := EventStage.hint_panel("They See Me Rolling" if mode == "meet" else "The Bear Comes Back", "", EventStage.BOX_PX, 0.0, EventStage.BOX_TEXT_W)
	_box = hp.panel
	add_child(_box)
	_story = hp.body
	_buttons = HBoxContainer.new()
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 30)
	_buttons.top_level = true  # (outside the frame, under it)
	_box.add_child(_buttons)
	_box.modulate.a = 0.0
	create_tween().tween_property(_box, "modulate:a", 1.0, 0.4)
	# like every event: the scene and its opening words first, and a button to begin
	if mode == "revenge":
		_x = 1920.0 + BEAR_PX
		_place()
		_story.text = "You hear something coming. It is fast. Too fast!"
		_offer([["Brace yourself!", func():
			_offer([])
			_revenge()]])
	else:
		_story.text = "You see a rolling bear rolling across the field. They are known for rolling around, but not at this speed, and definitely not for this long. His desperate screams for help all but confirm your suspicion."
		_x = -BEAR_PX / 2.0
		_bear.visible = false
		_locked = true  # (nothing takes a click before it begins)
		_offer([["Watch them roll", _meet_begin]])



## "Watch them roll": he comes rolling in from the left, and the box offers to stop him or to let him by (a click on
## the bear stops him too).
func _meet_begin() -> void:
	_bear.visible = true
	_x = -BEAR_PX / 2.0
	_locked = false
	_rolling = true
	_offer([["Try to stop them", _stop], ["Get out of the way", _away]])


func _gui_input(e: InputEvent) -> void:
	if _locked or mode != "meet":
		return
	if e is InputEventMouseMotion:
		var at: Vector2 = e.position
		var now := ""
		if at.distance_to(Vector2(_x, _feet - BEAR_PX / 2.0)) < BEAR_PX * 0.5:
			now = "bear"
		_set_hover(now)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if _hover == "bear":
			_set_hover("")
			_stop()


func _set_hover(now: String) -> void:
	if now == _hover:
		return
	_hover = now
	if is_instance_valid(_tag):
		_tag.queue_free()
	_tag = null
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if now != "" else Control.CURSOR_ARROW
	create_tween().tween_property(_bear, "modulate", Color(1.22, 1.16, 1.0) if now == "bear" else Color.WHITE, 0.1)
	if now == "":
		return
	Audio.play("ui_hover", -8.0)


func _process(d: float) -> void:
	if _rolling and (_roll_snd == null or not is_instance_valid(_roll_snd)):
		_roll_snd = Audio.play_held("rolling", -6.0)  # (the sound ends, he is still rolling: again)
	if is_instance_valid(_tag):
		var top := Vector2(_x, _feet - BEAR_PX - 20.0)
		_tag.position = Vector2(clampf(top.x - _tag.size.x / 2.0, 10.0, 1910.0 - _tag.size.x), maxf(top.y - _tag.size.y, 120.0))
	_fit_box()
	_move_coins(d)
	if _rolling:
		var was := _x
		_x += MEET_SPEED * d
		_spin += MEET_SPEED * d / (BEAR_PX * 0.45)
		if _stopping and was < 960.0 and _x >= 960.0:  # (stopped: right in the middle, where you stand)
			_x = 960.0
			_rolling = false
			_stopping = false
			_rammed()
		elif _x - BEAR_PX / 2.0 > 1920.0:  # (all of him is off the right edge)
			if _leaving:
				_rolling = false
				_leaving = false
				_gone()
			else:
				_x = -BEAR_PX / 2.0  # (and back in from the left, just out of sight)
	_place()


func _place() -> void:
	_bear.position = Vector2(_x - BEAR_PX / 2.0, _feet - BEAR_PX)
	_bear.rotation = _spin


func _offer(choices: Array) -> void:
	for c in _buttons.get_children():
		_buttons.remove_child(c)
		c.queue_free()
	for c in choices:
		var b := EventStage.dialogue_button(c[0], c[1])
		b.custom_minimum_size = Vector2(0, 48)  # (as wide as its words)
		_buttons.add_child(b)


## The box hangs from the top of the front wall; the buttons stand under it, outside the frame.
func _fit_box() -> void:
	EventStage.place_box(_box, _buttons)


## A result is told: the stage dims (not the box), the words, and the button that answers it.
func _result(text: String, ok: String, what: String) -> void:
	for tg in _tags:
		if is_instance_valid(tg):
			tg.queue_free()
	_tags.clear()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.0)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	move_child(dim, _box.get_index())
	dim.create_tween().tween_property(dim, "color:a", 0.55, 0.35)
	_story.text = text
	_offer([[ok, func(): chosen.emit(what)]])


func _shake(n: float) -> void:
	var host := get_parent()
	if host != null and host.has_method("_shake"):
		host._shake(n)


## "Try to stop them": he rams into you in the middle of the stage, jerks to a stop and lies there upside down.
func _stop() -> void:
	_offer([])
	for tg in _tags:
		if is_instance_valid(tg):
			tg.queue_free()
	_tags.clear()
	_locked = true
	_set_hover("")
	_stopping = true  # (he rolls on: _process stops him when he next reaches the middle, then _rammed)


func _rammed() -> void:
	Audio.stop_held(_roll_snd, 0.1)
	Audio.play("sfx_player_hit")
	Audio.play("wooden_ball_colide", 0.0, 0.8)
	_shake(18.0)
	hurt.emit()
	_spin = PI  # (the jerk: he stops dead, upside down)
	var jerk := create_tween()
	jerk.tween_property(self, "_x", 990.0, 0.06)
	jerk.tween_property(self, "_x", 950.0, 0.08)
	jerk.tween_property(self, "_x", 960.0, 0.1)
	_story.text = "They ram straight into you, and something in your chest goes crack: you lose 5 HP."
	await get_tree().create_timer(1.2).timeout
	await _bubble("Thank you, stranger!", 1.4)
	await _bubble("Here, for your trouble.", 1.4)
	# he slowly wiggles himself back upright (rocking, falling back a little each time), then pays out
	var up := create_tween()
	for v in [PI * 0.72, PI * 0.9, PI * 0.45, PI * 0.6, PI * 0.2, PI * 0.3, 0.0]:
		up.tween_property(self, "_spin", v, 0.38).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await up.finished
	_spray_coins(Vector2(_x, _feet - BEAR_PX * 0.5), 5)  # (his 5 coins, no more: the user 2026-12-06)
	Audio.play("sfx_coin_bag_spill", 0.0)
	paid.emit()
	await get_tree().create_timer(2.2).timeout
	_result("He slowly wiggles himself back upright, and presses 5 coins into your hand. Your ribs are less grateful.", "Thanks... I think?", "stop")


## `n` coins thrown up out of `at`: they fall, bounce on the floor, lie there a moment and fade.
func _spray_coins(at: Vector2, n: int) -> void:
	var tex: Texture2D = UiSkin.tex("icon_amber")
	if tex == null:
		return
	Audio.play("sfx_card_hit", -4.0, 1.4)
	for i in n:
		var c := TextureRect.new()
		c.texture = tex
		c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		c.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		c.size = Vector2(38, 38)
		c.pivot_offset = c.size / 2.0
		c.position = at - c.size / 2.0
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.z_index = 5
		add_child(c)
		var ang := randf_range(-PI * 0.9, -PI * 0.1)
		_coins.append({"node": c, "v": Vector2.from_angle(ang) * randf_range(450.0, 1100.0), "age": 0.0, "floor": _feet + randf_range(-10.0, 50.0), "spin": randf_range(-8.0, 8.0)})


func _move_coins(d: float) -> void:
	for k in range(_coins.size() - 1, -1, -1):
		var c: Dictionary = _coins[k]
		var n: TextureRect = c.node
		c.age = float(c.age) + d
		var v: Vector2 = c.v
		v.y += 2300.0 * d
		n.position += v * d
		n.rotation += float(c.spin) * d
		if n.position.y + n.size.y / 2.0 > float(c.floor) and v.y > 0.0:
			v.y *= -0.45
			v.x *= 0.8
			n.position.y = float(c.floor) - n.size.y / 2.0
		c.v = v
		if float(c.age) > 2.6:
			n.modulate.a = clampf(1.0 - (float(c.age) - 2.6) / 0.5, 0.0, 1.0)
		if float(c.age) > 3.1:
			n.queue_free()
			_coins.remove_at(k)


## "Get out of the way": he rolls on, off the stage to the left, wailing.
func _away() -> void:
	Audio.play("getout")
	_offer([])
	for tg in _tags:
		if is_instance_valid(tg):
			tg.queue_free()
	_tags.clear()
	_locked = true
	_set_hover("")
	_story.text = "You step aside, and let them roll on by."
	_leaving = true  # (he rolls on, off the right edge: _process, then _gone)
	_bubble("Why didn't you help me? Whyyyyyy...", 2.6)


func _gone() -> void:
	Audio.stop_held(_roll_snd, 0.3)
	await get_tree().create_timer(0.8).timeout
	_result("His cry fades as he rolls further and further away.", "Bye, rolling guy!", "away")


## The revenge: in from the right, a slam into the middle (into you), up on his feet, his line, then the fight.
func _revenge() -> void:
	_x = 1920.0 + BEAR_PX
	_place()
	await get_tree().create_timer(0.4).timeout
	var dist: float = _x - 960.0
	var tw := create_tween()
	tw.set_parallel()
	tw.tween_property(self, "_x", 960.0, dist / (ROLL_SPEED * 1.3)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "_spin", -dist / (BEAR_PX * 0.45), dist / (ROLL_SPEED * 1.3)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	# the slam: he hits you as if you were a wall, right in the middle of the stage
	Audio.play("sfx_player_hit", 2.0)
	Audio.play("wooden_ball_colide", 2.0, 0.6)
	_shake(28.0)
	var hit := create_tween()
	hit.tween_property(self, "_x", 1010.0, 0.08).set_ease(Tween.EASE_OUT)
	hit.tween_property(self, "_x", 960.0, 0.25).set_trans(Tween.TRANS_BOUNCE)
	_story.text = "A ball of fur and muscle slams into you!"
	await get_tree().create_timer(0.9).timeout
	# he rights himself up
	var up := create_tween()
	up.tween_property(self, "_spin", roundf(_spin / TAU) * TAU, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await up.finished
	await _bubble("Behold, heartless stranger!", 1.6)
	await _bubble("I have come for revenge!", 1.6)
	_result("You are still seeing stars: you will be Stunned for the first turn.", "Bring it on, furball!", "fight")


## What the bear says: a line of its own in the story box, under what was told (his voice says it); the next line
## waits until it is said.
func _bubble(text: String, hold: float) -> void:
	_story.text += "\n\n\"%s\"" % text
	Audio.play("ui_click", -6.0, 0.8)
	EventStage.speak(text)  # (his voice)
	hold = maxf(hold, EventStage.voice_length(text) + 0.25)
	await get_tree().create_timer(hold).timeout
