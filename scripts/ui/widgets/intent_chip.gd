class_name IntentChip
extends PanelContainer
## An enemy intent as symbols: a coloured chip per move part (icon + number). Words live in the tooltip.

const RED := Color(0.85, 0.22, 0.2)
const BLUE := Color(0.25, 0.5, 0.85)
const GREEN := Color(0.25, 0.65, 0.35)
const PURPLE := Color(0.55, 0.3, 0.8)
const GREY := Color(0.45, 0.47, 0.52)

## Puppet Stage: the bubble stands right of its enemy and points left at it (the Fire Dragon's head, at the right end of the stage).
var point_left := false


func _draw() -> void:
	if not _hb.is_empty():  # Puppet Stage: a cap, a stretchy middle, a cap with the pointer (it points right, at its enemy)
		if point_left:
			draw_set_transform(Vector2(size.x, 0.0), 0.0, Vector2(-1.0, 1.0))  # (mirrored: the pointer on the left)
		var l: Texture2D = _hb["left"]
		var r: Texture2D = _hb["right"]
		var m: Texture2D = _hb["mid"]
		draw_texture_rect(l, Rect2(0, 0, l.get_width(), size.y), false)
		draw_texture_rect(r, Rect2(size.x - r.get_width(), 0, r.get_width(), size.y), false)
		draw_texture_rect(m, Rect2(l.get_width(), 0, size.x - l.get_width() - r.get_width(), size.y), false)
		return
	if _bubble.is_empty():
		return
	var w := size.x
	var cl: Texture2D = _bubble["cap_l"]
	var cr: Texture2D = _bubble["cap_r"]
	var tail: Texture2D = _bubble["tail"]
	var tail_x := (w - tail.get_width()) / 2.0
	draw_texture_rect(cl, Rect2(0, 0, cl.get_width(), cl.get_height()), false)
	draw_texture_rect(cr, Rect2(w - cr.get_width(), 0, cr.get_width(), cr.get_height()), false)
	draw_texture_rect(tail, Rect2(tail_x, 0, tail.get_width(), tail.get_height()), false)
	var sl: Texture2D = _bubble["stretch_l"]
	var sr: Texture2D = _bubble["stretch_r"]
	if tail_x > cl.get_width():
		draw_texture_rect(sl, Rect2(cl.get_width(), 0, tail_x - cl.get_width(), sl.get_height()), false)
	var rx := tail_x + tail.get_width()
	if w - cr.get_width() > rx:
		draw_texture_rect(sr, Rect2(rx, 0, w - cr.get_width() - rx, sr.get_height()), false)


## kind -> [glyph, colour]
const LOOK := {
	"attack": ["⚔", RED], "armor": ["🛡", GREY], "mend": ["❤", GREEN], "shuffle": ["🔀", BLUE],
	"silence": ["🔇", PURPLE], "lock": ["🔒", PURPLE], "steal": ["✋", PURPLE],
	"blind": ["🙈", PURPLE], "burn": ["🔥", PURPLE], "freeze": ["❄", PURPLE], 
	"empower": ["💪", BLUE], "summon": ["👤+", BLUE], "toll": ["⛓", PURPLE],
	"summon_clock": ["⏰", PURPLE], "guard": ["🛡", GREY], "resurrect": ["💀", PURPLE], "recharge": ["💫", BLUE], "dormant": ["💤", BLUE], "grounded": ["💫", BLUE], "take_off": ["🪽", BLUE], "glow": ["💡", PURPLE], "brittle": ["🧊", PURPLE], "regrow": ["🌿", GREEN], "sing": ["🎵", BLUE], "ignite_spell": ["🔥", PURPLE], "invert_spells": ["☯", PURPLE], "charge": ["⏳", RED], "fireball": ["☄", RED], "fireball_blast": ["💥", RED], "invoke": ["✨", BLUE], "hammer_spell": ["🔨", PURPLE], "stunned": ["💫", GREY], "stun": ["💫", PURPLE], "grow_thorns": ["🌵", GREEN], "revive": ["🪽", Color(0.85, 0.75, 0.4)], "cleanse_self": ["✨", GREEN], "drain_essence": ["⚡", PURPLE], "steal_spell": ["🕸", PURPLE], "play": ["🎹", BLUE], "vulnerable": ["🎯", PURPLE], "deflect": ["🗡", BLUE], "bottle": ["🍶", GREEN],
	# the new fight's moves (MarbleBridge, 2026-11-22)
	"block": ["🛡", BLUE], "heal": ["❤", GREEN], "power": ["💪", BLUE], "foe_dodge": ["💨", BLUE], "thorns": ["🌵", GREEN],
	"thorns_team": ["🌵", GREEN], "weak": ["🥀", PURPLE], "expose": ["🎯", PURPLE], "regen": ["🌿", GREEN], "mirror": ["🪞", BLUE], "ethereal": ["👻", BLUE],
	"charging": ["⏳", RED], "hammer": ["🔨", PURPLE], "cleanse": ["✨", GREEN], "slime_pick": ["🟢", BLUE],
}


## kind -> [name, explanation]
const INFO := {
	"attack": ["Attack", "Deals this much damage to you (per hit). Shield blocks it, and Evasion dodges it."],
	"armor": ["Armour", "Armours one of its Essence: it still counts for matching, but isn't removed this turn."],
	"mend": ["Mend", "Regrows Essence at the right end of its row."],
	"shuffle": ["Shuffle", "Moves its first Essence to the end."],
	"silence": ["Silence", "One of your spells can't fire for a few turns."],
	"hammer_spell": ["Hammer", "Hits the spell you've cast most this fight, and sticks to it: 3 hits break it for the fight (a spell with Durability loses 1 Durability per hit instead)."],
	"grow_thorns": ["Thorns", "It curls up tighter. Each time your Release hits it, you take its Thorns as damage."],
	"stunned": ["Knocked out", "It skips its action, and comes back whole at the start of your next turn."],
	"revive": ["Resurrecting", "It's down: it has no Essence and can't be targeted. It gets back up, whole, when the hourglass runs out."],
	"invoke": ["Invoke", "He casts the spell that glows, and every one your chant contained. Then the first Essence of each of his spells becomes Any: they get easier to set off."],
	"cleanse_self": ["Cleanse", "Removes every debuff on it."],
	"drain_essence": ["Drain", "Takes Essence out of your bag."],
	"deflect": ["Deflect", "His sword held sideways: this turn your Release can't touch him or his Retainer. Each Essence bounces off his blade. Your spells still work."],
	"bottle": ["Bottle", "Cleanses the Samurai, and he is Impervious for a turn: no status can be put on him."],
	"block": ["Shield", "It gains Shield: your damage goes into the Shield first. It is gone at the start of its next turn."],
	"heal": ["Heal", "It heals."],
	"power": ["Might", "It gains Might: +1 damage per hit for each."],
	"foe_dodge": ["Dodge", "It gains Dodge: your next hit on it misses."],
	"thorns": ["Thorns", "It gains Thorns: each card that damages it hurts you this much."],
	"thorns_team": ["Thorns", "Every enemy gains Thorns."],
	"weak": ["Weaken", "You are Weakened: you deal 50% less."],
	"expose": ["Expose", "You are Exposed: each attack hit on you deals this much more. It drops by 1 each turn."],
	"regen": ["Regenerate", "It heals at the start of its next turns."],
	"vulnerable": ["Vulnerable", "You take 50% more damage."],
	"play": ["Playing", "He never attacks. He plays his piece, in real time; if he gets to the end of it, you die."],
	"steal_spell": ["Steal a spell", "Takes one of your spells at random and wraps it in a cocoon. Break the cocoon to get it back."],
	"invert_spells": ["Inversion", "Some of your spells flip: a spell becomes an anti-spell, an anti-spell a spell."],
	"charge": ["Charging", ""],
	"fireball": ["Fireball", "A fireball hovers by the wyvern for a turn, then flies into your HP bar and explodes."],
	"fireball_blast": ["Explosion", "The hovering fireball explodes."],
	"ignite_spell": ["Ignite", "Sets one of your spells on fire for your next turn: casting it burns you for 5 HP."],
	"lock": ["Lock", "Locks one of your spells. Chant the lock's symbols, unbroken, to break it."],
	"steal": ["Steal", "Takes Essence from your bag and adds it to its own."],
	"burn": ["Burn", "At the start of your turn you lose that much HP, then your Burn goes down by 1."],
	"blind": ["Blind", "What comes out of the slot machine shows only \"?\": you can't see which Essence you are getting."],
	"freeze": ["Freeze", "Freezes some of your Essence: they can't be used next turn."],
	
	"stun": ["Stun", "Your next turn is skipped entirely (you still get your Essence)."],
	"grounded": ["Stunned", "It fell out of the air: it skips its action."],
	"take_off": ["Take off", "It flies back up into the air: your chant can't hit it while it flies, and any Essence it loses brings it down again."],
	"summon_clock": ["Alarm", "When the clock runs out, it calls a Sentinel."],
	"guard": ["Guard", "It shields the Necromancer behind it: he can't be touched while it stands."],
	"resurrect": ["Raise the dead", "The skeleton gets up again, with 3 Essence."],
	"recharge": ["Recharging", "It stuns itself for a turn, then starts over."],
	"dormant": ["Dormant", "It does nothing until it is down to 12 Essence, or for 3 turns."],
	"glow": ["Shining brighter", "Its clock runs down. At 0 it stuns you, then starts over."],
	"empower": ["Might", "Its attacks deal more damage from now on."],
	"summon": ["Summon", "Calls more enemies into the fight."],
	"toll": ["Burden", "Your next chant holds at most 5 Essence: the slots after them are stone."],
	
	
	"brittle": ["Brittle", "The Shield you gain is 50% smaller for a few turns."],
	"regrow": ["Regrow", ""],
	"sing": ["Sing", ""],
}


static func make(e: EnemyState, move := {}) -> IntentChip:
	var c := IntentChip.new()
	c.build(e, move)
	return c


## New theme: the painted icon of each intent kind (assets/New/Icon/Intent/intent_<kind>.png). Burn / Unknown are painted too,
## but no enemy intent uses them (burn is a status).
const ART := {"attack": "intent_attack", "armor": "intent_armor", "freeze": "intent_freeze", "steal": "intent_steal", "summon": "intent_summon",
	"burn": "intent_burn", "vulnerable": "status_vulnerable", "blind": "intent_blind", "mend": "intent_mend", "shuffle": "intent_shuffle",
	"silence": "intent_silence", "lock": "intent_lock", "empower": "intent_empower", "toll": "intent_burden",
	"hammer_spell": "intent_hammer_spell",
	"invert_spells": "intent_invert_spells", "invoke": "intent_invoke", "stunned": "intent_stunned", "stun": "intent_stunned", "sing": "intent_sing", "ignite_spell": "intent_ignite_spell", "charge": "intent_charge", "revive": "intent_revive",
	"summon_clock": "intent_summon", "guard": "intent_armor", "resurrect": "intent_summon", "recharge": "intent_recharge", "dormant": "intent_dormant", "grounded": "intent_stunned", "glow": "intent_glow", "grow_thorns": "intent_grow_thorns", "hold": "intent_hold", "cleanse_self": "intent_cleanse_self", "drain_essence": "intent_drain_essence", "brittle": "intent_brittle", "regrow": "intent_regrow",
	"play": "intent_play", "deflect": "intent_deflect", "bottle": "intent_bottle", "steal_spell": "intent_steal_spell", "fireball": "intent_fireball", "fireball_blast": "intent_fireball_blast",
	# the new fight's moves (2026-11-22): the painted art there is for them
	"weak": "status_weak", "expose": "status_expose", "block": "intent_armor", "power": "intent_empower", "heal": "intent_mend",
	"foe_dodge": "status_aegis", "thorns": "status_thorns", "thorns_team": "status_thorns", "regen": "intent_regrow",
	"ethereal": "status_ethereal", "charging": "intent_charge", "hammer": "intent_hammer_spell", "cleanse": "intent_cleanse_self",
	"take_off": "intent_take_off", "mirror": "intent_mirror", "slime_pick": "intent_slime_pick"}


## New theme: the bubble is five fixed-ratio pieces: two end caps, the arrow in the middle, and a stretchy piece on each
## side of the arrow (those two grow with the content).
var _bubble := {}
var _hb := {}  # Puppet Stage: the three pieces of the horizontal bubble
static var _body_h := -1.0  # how tall the cap pieces really are (the pieces share a canvas as tall as the arrow's)


static func _bubble_parts() -> Dictionary:
	var parts := {}
	for k in ["cap_l", "stretch_l", "tail", "stretch_r", "cap_r"]:
		var t := UiSkin.tex("intent_bubble_" + k)
		if t == null:
			return {}
		parts[k] = t
	if _body_h < 0.0:
		var cap_im: Image = parts["cap_l"].get_image()
		if cap_im.is_compressed():
			cap_im.decompress()
		_body_h = cap_im.get_used_rect().size.y
	return parts


## Puppet Stage: the horizontal bubble's pieces (empty in the other themes).
static func _hbubble_parts() -> Dictionary:
	if not UiSkin.is_puppet():
		return {}
	var parts := {}
	for k in ["left", "mid", "right"]:
		var t := UiSkin.tex("intent_bubble_h_" + k)
		if t == null:
			return {}
		parts[k] = t
	return parts


## move: show this move instead of the enemy's own intent (a Bramble Matron wall's).
func build(e: EnemyState, move := {}) -> void:
	_bubble = _bubble_parts()
	_hb = _hbubble_parts()
	var bubble: StyleBox = null
	if not _hb.is_empty():
		_bubble = {}
		var hl: Texture2D = _hb["left"]
		var hr: Texture2D = _hb["right"]
		var hs := StyleBoxEmpty.new()
		point_left = e.def.get("bubble_right", false)
		hs.content_margin_left = hl.get_width() + 4.0
		hs.content_margin_right = hr.get_width() + 2.0  # (the right piece holds the pointer: the content ends before it)
		if point_left:
			hs.content_margin_left = hr.get_width() + 2.0
			hs.content_margin_right = hl.get_width() + 4.0
		hs.content_margin_top = 0.0
		hs.content_margin_bottom = 0.0
		bubble = hs
		custom_minimum_size = Vector2(hl.get_width() + hr.get_width() + 24.0, minf(hl.get_height(), 54.0))  # (only as tall as its content needs)
	elif not _bubble.is_empty():
		var empty := StyleBoxEmpty.new()
		var tail: Texture2D = _bubble["tail"]
		empty.content_margin_left = _bubble["cap_l"].get_width() + 4.0
		empty.content_margin_right = _bubble["cap_r"].get_width() + 4.0
		empty.content_margin_top = 4.0
		empty.content_margin_bottom = tail.get_height() - _body_h + 4.0  # the arrow hangs below the body
		bubble = empty
		custom_minimum_size = Vector2(_bubble["cap_l"].get_width() + _bubble["cap_r"].get_width() + tail.get_width() + 8.0, tail.get_height())
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.05, 0.92)
	sb.set_corner_radius_all(12)
	sb.set_border_width_all(2)
	sb.border_color = Color(1, 1, 1, 0.15)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	add_theme_stylebox_override("panel", bubble if bubble != null else sb)
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not _hb.is_empty():
		row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(row)
	if e.stun_turns > 0:
		row.add_child(_part("💫", "", Color(1.0, 0.85, 0.3), "stunned"))
		row.add_child(_word("skips", Color(1.0, 0.9, 0.6)))
		tooltip_text = "[b][font_size=25]Stunned[/font_size][/b]
" + UiSkin.inline("intent_stunned", "💫", 24) + " " + Keywords.colorize("Stunned: it skips its next action.")
		return
	var m: Dictionary = move if not move.is_empty() else e.intent
	var lines := ["[b][font_size=25]%s intends to…[/font_size][/b]" % (e.name if move.is_empty() else "Her wall")]
	while not m.is_empty():
		_add_move(row, m, e)
		var look: Array = LOOK.get(m.kind, ["?", GREY])
		var info: Array = INFO.get(m.kind, [m.kind.capitalize(), ""])
		var what := EnemyDefs.describe_move(_single(m), e.dmg_bonus) if m.kind != "attack" else _attack_words(m, e)
		if e.has_meta("hp") and m.kind != "attack":
			what = StageFight.intent_text(_single(m))  # (the new fight's moves: their own words)
		if m.kind == "charge":
			what = "Deal %d damage when the hourglass hits 0" % charge_damage(e)
		var line := "%s [color=#%s][b]%s[/b][/color]: %s" % [UiSkin.inline(ART.get(m.kind, ""), look[0], 24), (look[1] as Color).lightened(0.35).to_html(false), info[0], Keywords.colorize(what)]
		if String(info[1]) != "":
			line += "\n[color=#b8c2b8]%s[/color]" % info[1]
		lines.append(line)
		m = m.get("also", {})
	tooltip_text = "\n".join(lines)


## One move without its "also" part (for describing each part on its own).
static func _single(m: Dictionary) -> Dictionary:
	var c := m.duplicate()
	c.erase("also")
	return c


func _make_custom_tooltip(for_text: String) -> Object:
	if for_text.strip_edges() == "":
		return null  # no text (e.g. its tooltip is pinned): no hover tooltip at all
	return Keywords.make_tooltip(for_text)


## The hit a charging enemy will land (its charge so far, plus Power).
static func charge_damage(e: EnemyState) -> int:
	return attack_damage({"n": maxi(0, e.charge_dmg)}, e)


static func attack_damage(m: Dictionary, e: EnemyState) -> int:
	return int(floorf((m.n + e.dmg_bonus) * e.damage_mult()))


func _attack_words(m: Dictionary, e: EnemyState) -> String:
	var hits: int = m.get("hits", 1)
	return "Attack for %d%s" % [attack_damage(m, e), (" × %d hits" % hits) if hits > 1 else ""]


func _add_move(row: HBoxContainer, m: Dictionary, e: EnemyState) -> void:
	var look: Array = LOOK.get(m.kind, ["?", GREY])
	var num := ""
	match m.kind:
		"attack":
			var hits: int = m.get("hits", 1)
			num = str(attack_damage(m, e)) + (("×%d" % hits) if hits > 1 else "")
		"mend":
			# a red heart with a green up-arrow, then how many (only when more than one), then which Essence
			# (a random one shows the wildcard bead). No "+".
			var mend_art: Control = UiSkin.icon("intent_mend", 34) if UiSkin.is_puppet() else null  # (Puppet: its carved wooden Mend)
			row.add_child(mend_art if mend_art != null else MendIcon.make(34))  # a red heart with a green up-arrow (the user's design: no "+")
			if m.n > 1:
				var digits := UiSkin.number(str(m.n), 34, false, 0.7)
				row.add_child((digits as Control) if digits != null else _word(str(m.n), Color.WHITE))
			row.add_child(ElementIcon.make("?" if m.el == "random" else m.el, 26))
			return
		"burn", "glow", "summon_clock", "freeze", "steal", "summon", "invert_spells":
			num = str(m.n)
		"grow_thorns":
			num = "+%d" % int(m.n)
		"fireball":
			num = str(attack_damage(m, e))
		"fireball_blast":
			num = str(attack_damage({"n": e.fireball}, e))
		"invoke":
			row.add_child(_part(look[0], "", look[1], m.kind))
			if m.has("word"):
				var w := _word(EnemyDefs.INVOKER_WORDS[m.word], Color(0.12, 0.08, 0.05))  # (dark on the pale bubble)
				w.add_theme_font_size_override("font_size", 20)
				w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				row.add_child(w)
				var ic := ElementIcon.make(m.word, 26)
				ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				row.add_child(ic)
			return
		"revive":
			var rev: Control = UiSkin.icon("intent_revive", 38) if UiSkin.is_puppet() else null  # (Puppet: the hand that stands up again; else the drawn wings)
			row.add_child(rev if rev != null else WingsIcon.make())  # then the turns left in an hourglass
			row.add_child(Hourglass.make(int(m.left), e))
			return
		"charge":
			row.add_child(Hourglass.make(int(m.left), e))  # turns left, inside an hourglass that flips each turn
			# then the hit it will land (it changes as you cast spells while it charges)
			row.add_child(_part("⚔", str(charge_damage(e)), RED, "attack"))
			return
		"empower":
			num = "+%d" % m.n
		"lock":
			num = str(m.len)
		"blind":
			num = "" if m.get("fight", false) else str(int(m.get("turns", 1)))
		"silence", "brittle":
			num = str(m.turns)
		"vulnerable":
			num = str(m.n)
		"block", "heal", "power", "foe_dodge", "thorns", "thorns_team", "weak", "expose", "regen":  # (the new fight's moves, 2026-11-22)
			num = str(int(m.get("n", 1)))
		"toll":
			num = str(PlayerState.TOLL_CAP)
	row.add_child(_part(look[0], num, look[1], m.kind))


func _part(glyph: String, num: String, col: Color, kind := "") -> Control:
	if kind == "attack":
		# New theme: an attack is the crossed swords then the number in painted digits: "5" (or "3×2" for 3 damage, twice)
		var digits := UiSkin.number(num, 34, false, 0.7)
		if digits != null:
			var sword := UiSkin.icon("intent_attack", 38)
			if sword == null:
				return digits
			var row := HBoxContainer.new()  # crossed swords, then the damage
			row.add_theme_constant_override("separation", 3)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sword.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(sword)
			row.add_child(digits)
			return row
	if kind == "bottle" and UiSkin.is_puppet():
		var bp := Creature.enemy_path("samurai_bottle.png", 2)  # (the Retainer's own bottle, small)
		if bp != "":
			var bottle := TextureRect.new()
			bottle.texture = load(bp)
			bottle.custom_minimum_size = Vector2(26.0, 33.0)
			bottle.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			bottle.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			bottle.mouse_filter = Control.MOUSE_FILTER_IGNORE
			return bottle
	var art := UiSkin.icon(ART.get(kind, ""), 30)
	if art != null:
		# New theme: the painted icon straight on the bubble, number beside it
		var hrow := HBoxContainer.new()
		hrow.add_theme_constant_override("separation", 2)
		hrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hrow.add_child(art)
		if num != "":
			var painted := UiSkin.number(num, 28, false, 0.7)  # the painted digits, like the attack's
			if painted != null:
				painted.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				hrow.add_child(painted)
			else:
				var n := UiTheme.label(num, 22, Color.WHITE)
				n.add_theme_constant_override("outline_size", 6)
				n.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.08))
				n.mouse_filter = Control.MOUSE_FILTER_IGNORE
				hrow.add_child(n)
		return hrow
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = col.darkened(0.25)
	sb.set_corner_radius_all(9)
	sb.content_margin_left = 6
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	var pill_art := UiSkin.frame("pill", 18, [10, 2, 12, 2], col.lerp(Color.WHITE, 0.45))
	p.add_theme_stylebox_override("panel", (pill_art as StyleBox) if pill_art != null else sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	var g := UiTheme.label(glyph, 20, Color.WHITE)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(g)
	if num != "":
		var n := UiTheme.label(num, 22, Color.WHITE)
		n.add_theme_constant_override("outline_size", 4)
		n.add_theme_color_override("font_outline_color", Color.BLACK)
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(n)
	return p


func _word(t: String, col: Color) -> Label:
	var l := UiTheme.label(t, 16, col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
