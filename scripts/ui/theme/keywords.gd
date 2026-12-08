class_name Keywords
extends RefCounted
## Colours meaningful words and numbers in rules text (BBCode), and explains them in tooltips.

## keyword -> [colour on dark UI, colour on parchment, explanation]
const K := {
	"annihilate": [Color(1.0, 0.35, 0.5), Color(0.7, 0.05, 0.25), "Annihilate: pick Fire, Water or Air. All of it is removed from the enemies, Armour or not."],
	"conjure": [Color(0.75, 0.9, 1.0), Color(0.15, 0.4, 0.65), "Conjure N: the spell splits into N random Ephemeral spells. When they're gone, it comes back."],
	"might": [Color(1.0, 0.72, 0.4), Color(0.6, 0.3, 0.0), "Might: each point adds 1 to every hit you deal and 1 to the Shield your cards give, for the rest of the fight."],
	"ephemeral": [Color(0.85, 0.95, 1.0), Color(0.3, 0.45, 0.65), "Ephemeral: once you cast it, it is gone from your run."],
	"anti-spell": [Color(0.95, 0.5, 0.85), Color(0.55, 0.1, 0.45), "Anti-spell: fires on every chant, unless the chant contains its pattern. Also fires when you pass."],
	"refund": [Color(0.95, 0.85, 0.5), Color(0.55, 0.4, 0.0), "Refund: chant Essence that goes back to your bag after the Release. Refund N on a spell: you pick N Essence of your chant."],
	"exhaust": [Color(0.85, 0.75, 1.0), Color(0.4, 0.25, 0.6), "Exhaust: once cast, it's gone from your spellbook for the rest of the run."],
	"durability": [Color(0.8, 0.85, 1.0), Color(0.3, 0.35, 0.6), "Durability N: each cast uses 1. At 0 the spell is gone for the rest of the fight."],
	"trigger": [Color(0.7, 0.9, 1.0), Color(0.15, 0.4, 0.65), "Trigger: a card does what it does, without its marbles, and without using its Durability."],
	"extension": [Color(0.95, 0.85, 0.5), Color(0.55, 0.4, 0.0), "Extension: after you Chant, a spell that changes the chant (Infuse, Duplicate, Self-Rearrange, Self-Repaint, Instant Steal…) can make new patterns. The spells they wake come alive at once; none go back to sleep."],
	"curse": [Color(1.0, 0.45, 0.4), Color(0.7, 0.1, 0.08), "Curse: the price of a cursed artifact, for as long as you keep it."],
	"remove": [Color(1.0, 0.45, 0.4), Color(0.72, 0.12, 0.08), "Remove: knock Essence off an enemy. No Essence left: it's defeated."],
	"left damage": [Color(1.0, 0.45, 0.4), Color(0.72, 0.12, 0.08), "Left damage: each point knocks off the Essence at the LEFT end of the enemy's row."],
	"random damage": [Color(1.0, 0.45, 0.4), Color(0.72, 0.12, 0.08), "Random damage: each point knocks off an Essence at a random spot of the enemy's row."],
	"right damage": [Color(1.0, 0.45, 0.4), Color(0.72, 0.12, 0.08), "Right damage: each point knocks off the Essence at the RIGHT end of the enemy's row."],
	"leftmost": [Color(0.45, 0.88, 0.85), Color(0.0, 0.45, 0.45), "Leftmost: the left end of an enemy's row."],
	"rightmost": [Color(0.45, 0.88, 0.85), Color(0.0, 0.45, 0.45), "Rightmost: the right end of an enemy's row."],
	"damage": [Color(1.0, 0.45, 0.4), Color(0.72, 0.12, 0.08), "Damage: each point knocks 1 Essence off an enemy, or 1 HP off you."],
	"essence": [Color(0.95, 0.75, 1.0), Color(0.5, 0.2, 0.6), "Essence: Fire, Water and Air. You chant yours; an enemy's row of Essence is its life."],
	"release": [Color(1.0, 0.85, 0.45), Color(0.6, 0.4, 0.0), "Release: the chant hits every enemy, left to right. Each loses the longest start of its row found in the chant."],
	"released": [Color(1.0, 0.85, 0.45), Color(0.6, 0.4, 0.0), "Release: the chant hits every enemy, left to right. Each loses the longest start of its row found in the chant."],
	"steal": [Color(0.45, 0.85, 1.0), Color(0.05, 0.4, 0.65), "Steal: take Essence off an enemy into your bag. An enemy that Steals takes from your bag."],
	"stolen": [Color(0.45, 0.85, 1.0), Color(0.05, 0.4, 0.65), "Steal: take Essence off an enemy into your bag. An enemy that Steals takes from your bag."],
	"fused": [Color(1.0, 0.7, 0.9), Color(0.6, 0.15, 0.45), "Fused: made from two spells at a campfire. Can't be fused again."],
	"fuse": [Color(1.0, 0.7, 0.9), Color(0.6, 0.15, 0.45), "Fuse: at a campfire, melt two spells into one that does both."],
	"snipe": [Color(1.0, 0.4, 0.35), Color(0.7, 0.1, 0.08), "Snipe N: deal N damage, to Essence of your choice on any enemy. Walls don't stop it."],
	"targeted": [Color(1.0, 0.75, 0.3), Color(0.7, 0.35, 0.0), "Targeted: you pick which Essence to hit."],
	"infuse": [Color(0.95, 0.85, 0.5), Color(0.55, 0.4, 0.0), "Infuse: put Essence anywhere in this turn's chant. It can cause an Extension."],
	"rearrange": [Color(0.95, 0.85, 0.5), Color(0.55, 0.4, 0.0), "Rearrange N: grab any enemy's Essence and drag it to another spot, in its own row or onto another enemy (N times). Taking an enemy's last Essence defeats it."],
	"self-replace": [Color(0.95, 0.85, 0.5), Color(0.55, 0.4, 0.0), "Self-replace: once it is cast, this card swaps places with a card of your choice from your backpack."],
	"self-rearrange": [Color(0.95, 0.85, 0.5), Color(0.55, 0.4, 0.0), "Self-Rearrange N: grab an Essence of this turn's chant and drag it to another spot (N times). It can cause an Extension."],
	"duplicate": [Color(0.95, 0.85, 0.5), Color(0.55, 0.4, 0.0), "Duplicate N: copy an Essence of this turn's chant N times, beside it."],
	"execute": [Color(1.0, 0.35, 0.35), Color(0.65, 0.05, 0.05), "Execute at N HP or less: after the damage, an enemy left with N HP or less dies."],
	"burn": [Color(1.0, 0.55, 0.2), Color(0.78, 0.3, 0.0), "Burn N: N of the enemy's Essence, picked at random, catch fire. At the start of its turn the burning ones are lost, then Burn ends. You, Burn N: you take N damage at the start of your turn (your Shield takes it first), then it drops by 1."],
	"shield": [Color(0.55, 0.8, 1.0), Color(0.1, 0.35, 0.7), "Shield: blocks attack damage until your next turn."],
	"evasion": [Color(1.0, 0.9, 0.5), Color(0.6, 0.45, 0.0), "Evasion: dodge one whole hit (each point dodges one)."],
	"thorns": [Color(0.75, 0.85, 0.4), Color(0.35, 0.45, 0.05), "Thorns: each time an enemy hits you, it loses that many leftmost Essence (Left damage)."],
	"heal": [Color(0.45, 1.0, 0.55), Color(0.1, 0.5, 0.15), "Heal: restore HP, up to your max."],
	"weaken": [Color(0.82, 0.55, 1.0), Color(0.5, 0.15, 0.65), "Weaken N: the enemy deals 50% less for N turns."],
	"weakened": [Color(0.82, 0.55, 1.0), Color(0.5, 0.15, 0.65), "Weakened N: you deal 50% less for N turns."],
	"expose": [Color(0.82, 0.55, 1.0), Color(0.5, 0.15, 0.65), "Expose N: the next N hits on you deal 1 more damage each."],
	"freeze": [Color(0.6, 0.9, 1.0), Color(0.1, 0.45, 0.6), "Frozen: Frozen Essence of yours can't be used this turn."],
	"frozen": [Color(0.6, 0.9, 1.0), Color(0.1, 0.45, 0.6), "Frozen: Frozen Essence of yours can't be used this turn."],
	"repaint": [Color(1.0, 0.45, 0.55), Color(0.7, 0.1, 0.25), "Repaint N: paint N enemy Essence of your choice (on any enemies) into the Essence shown, for good. The tri-colour orb is Any Essence: any chanted Essence hits it."],
	"wild rearrange": [Color(0.95, 0.85, 0.5), Color(0.55, 0.4, 0.0), "Wild Rearrange N: drag an Essence to another spot, either in an enemy's row or in this turn's chant (N times). Chant moves can cause an Extension."],
	"wild repaint": [Color(0.95, 0.85, 0.5), Color(0.55, 0.4, 0.0), "Wild Repaint N: paint N Essence into the Essence shown, each one either an enemy's or one of this turn's chant. The tri-colour orb is Any Essence. Chant paints can cause an Extension."],
	"instant steal": [Color(0.45, 0.85, 1.0), Color(0.05, 0.4, 0.65), "Instant Steal N: steal N enemy Essence and add them to your chant instantly. Can cause an Extension."],
	"self-repaint": [Color(0.95, 0.85, 0.5), Color(0.55, 0.4, 0.0), "Self-Repaint N: paint N Essence of this turn's chant into the Essence shown. The tri-colour orb is Any Essence: it fits every spot of a pattern and hits any enemy Essence. It can cause an Extension."],
	"ethereal": [Color(0.8, 0.8, 1.0), Color(0.35, 0.35, 0.65), "Ethereal: attacks can't touch it this turn (an Ethereal enemy: your chant can't)."],
	"armour": [Color(0.8, 0.82, 0.9), Color(0.35, 0.35, 0.42), "Armour: still counts for matching, but isn't removed this turn."],
	"armoured": [Color(0.8, 0.82, 0.9), Color(0.35, 0.35, 0.42), "Armour: still counts for matching, but isn't removed this turn."],
	"amplify": [Color(1.0, 0.7, 0.4), Color(0.7, 0.35, 0.05), "Amplify N: enemies your Release hits also lose N rightmost Essence."],
	"overload": [Color(1.0, 0.5, 0.5), Color(0.65, 0.15, 0.15), "Overload N: N fewer Essence next turn."],
	"conjured": [Color(0.85, 0.95, 1.0), Color(0.3, 0.45, 0.6), "Conjured: temporary Essence. It fades at the end of the turn."],
	"power": [Color(1.0, 0.8, 0.4), Color(0.65, 0.4, 0.0), "Power: cast once; lasts the whole fight."],
	"vulnerable": [Color(0.82, 0.55, 1.0), Color(0.5, 0.15, 0.65), "Vulnerable N: you take 50% more damage. Drops by 1 each turn."],
	"lasting": [Color(0.6, 0.85, 1.0), Color(0.1, 0.4, 0.7), "Lasting Shield: like Shield, but it stays until it's broken."],
	"cooldown": [Color(0.7, 0.85, 1.0), Color(0.2, 0.35, 0.6), "Cooldown N: can't be cast for N turns after you cast it."],
	"brittle": [Color(0.6, 0.8, 1.0), Color(0.15, 0.35, 0.6), "Brittle N: your Shield is 50% smaller for N turns."],
	"blind": [Color(0.7, 0.7, 0.75), Color(0.3, 0.3, 0.35), "Blind: what comes out of the slot machine shows only ?. You can't see which Essence you are getting."],
	"silence": [Color(0.85, 0.55, 1.0), Color(0.45, 0.15, 0.6), "Silenced: the spell can't fire for a few turns."],
	"burden": [Color(0.75, 0.72, 0.68), Color(0.35, 0.32, 0.3), "Burden: your next chant holds at most 5 Essence. The slots after them are stone."],
	"stunned": [Color(1.0, 0.85, 0.3), Color(0.6, 0.45, 0.0), "Stunned: the whole turn is skipped (yours: you still get your Essence; an enemy's: it does nothing)."],
	"stun": [Color(1.0, 0.85, 0.3), Color(0.6, 0.45, 0.0), "Stun N: the enemy skips its next N turns (bosses too)."],
	"ignited": [Color(1.0, 0.55, 0.2), Color(0.75, 0.3, 0.0), "Ignited: casting it burns you for 5 HP, 5 more each time it is lit again. The number on the card shows how much."],
	"lock": [Color(1.0, 0.8, 0.4), Color(0.6, 0.4, 0.0), "Lock: the spell can't fire until your chant contains the lock's symbols."],
	"cleanse": [Color(0.6, 1.0, 0.9), Color(0.05, 0.5, 0.45), "Cleanse: remove your debuffs."],
	"cure": [Color(0.6, 1.0, 0.9), Color(0.05, 0.5, 0.45), "Cure: remove that debuff."],
	"mend": [Color(0.45, 1.0, 0.55), Color(0.1, 0.5, 0.15), "Mend: the enemy regrows Essence at the right end."],
	"sealed": [Color(0.85, 0.55, 1.0), Color(0.45, 0.15, 0.6), "Sealed: a wax seal covers 1 Essence of the pattern: it isn't needed any more."],
	"bottle": [Color(0.6, 0.95, 1.0), Color(0.1, 0.45, 0.6), "Bottle: a one-use item. Click it on your turn. You carry up to 3."],
	"purge": [Color(1.0, 0.6, 0.4), Color(0.7, 0.25, 0.05), "Purge: remove up to that many Essence of one kind from an enemy."],
	"fire": [Elements.COLORS["F"], Color(0.8, 0.25, 0.0), ""],
	"water": [Elements.COLORS["W"], Color(0.05, 0.35, 0.8), ""],
	"wind": [Elements.COLORS["A"], Color(0.05, 0.5, 0.35), ""],
	"air": [Elements.COLORS["A"], Color(0.05, 0.5, 0.35), ""],
	"random": [Color(0.95, 0.75, 1.0), Color(0.5, 0.2, 0.6), ""],  # ("Random": the any-Essence orb; "random": plain)
}
## The tri-colour "?" orb in a pattern. (Not a keyword: "any Essence" in rules text means something else.)
const ANY_ESSENCE := "Any Essence: the tri-colour orb. Fire, Water or Air fits that spot."
const NUMBER_DARK := Color(1.0, 0.88, 0.4)
const NUMBER_LIGHT := Color(0.55, 0.3, 0.0)

const LETTER_KEY := {"F": "fire", "W": "water", "A": "air"}
const ELEMENT_WORDS := {"Fire": "F", "Water": "W", "Air": "A", "Wind": "A", "Random": "?"}
const ELEMENT_ART := {"F": "essence_fire", "W": "essence_water", "A": "essence_wind", "?": "essence_any"}
const ELEMENT_ART_PLAIN := {"F": "essence_fire_plain", "W": "essence_water_plain", "A": "essence_wind_plain", "?": "essence_any"}


## An element's bead picture for rich text ("" when there's none, or outside the running game: the UI skin needs the
## game's settings, which the headless tests don't load, so it's looked up only at run time).
static func _element_pic(el: String, px: int) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or not tree.root.has_node("SaveManager"):
		return ""
	var skin := load("res://scripts/ui/theme/ui_skin.gd")
	var plain_name: String = String(ELEMENT_ART_PLAIN.get(el, ""))
	if plain_name != "" and skin.tex(plain_name) != null:
		return skin.inline(plain_name, "", px)
	return skin.inline(ELEMENT_ART[el], "", px)


## Does a capitalised word follow (so the element name is part of a name, like "Fire Ball")?
static func _starts_a_name(text: String, at: int) -> bool:
	return at + 1 < text.length() and text[at] == " " and text[at + 1] == text[at + 1].to_upper() and text[at + 1] != text[at + 1].to_lower()

static var _re: RegEx


static func _regex() -> RegEx:
	if _re == null:
		_re = RegEx.new()
		var words := K.keys()
		words.sort_custom(func(a, b): return a.length() > b.length())
		# keywords (any case) · element letters F / W / A standing alone (a capital A followed by a lowercase
		# word is the English "A", unless it follows another element letter, as in "F W A is") · numbers
		_re.compile("(?i)\\b(" + "|".join(words) + ")s?\\b|(?-i:\\b([FW])\\b|\\b(A)\\b(?! [a-z])|(?<=[FWA] |[FWA], |[FWA] and )(A)\\b)|[+\\-×]?\\b\\d+%?")
	return _re


## BBCode with keywords, element letters (F W A) and numbers coloured. on_parchment picks the darker palette.
## links: keywords become [url] links, so a KeywordText can show each one's explanation on hover.
## Element names written out (Fire, Water, Air) are shown as their bead pictures instead, icon_px tall; a name that
## starts a longer name (Fire Ball, Water Wall) stays a word.
static func colorize(text: String, on_parchment := false, links := false, icon_px := 22) -> String:
	var out := ""
	var last := 0
	for m in _regex().search_all(text):
		out += _escape(text.substr(last, m.get_start() - last))
		var word := m.get_string()
		var key := m.get_string(1).to_lower()
		var letter := m.get_string(2) + m.get_string(3) + m.get_string(4)
		if word in ELEMENT_WORDS and not _starts_a_name(text, m.get_end()):
			var pic := _element_pic(ELEMENT_WORDS[word], icon_px)
			if pic != "":
				out += pic
				last = m.get_end()
				continue
		if key == "random" and word != "Random":
			out += _escape(word)  # ("a random enemy": just a word)
			last = m.get_end()
			continue
		if letter != "":
			key = LETTER_KEY[letter]
		var col: Color
		if key != "" and K.has(key):
			col = K[key][1] if on_parchment else K[key][0]
		else:
			col = NUMBER_LIGHT if on_parchment else NUMBER_DARK
			var tint := _number_key(text, m.get_start(), m.get_end())  # (a number takes its keyword's colour: 5 damage red, 8 Shield blue, heals 6 green, 3 Expose purple; the user 2026-11-29)
			if tint != "":
				col = K[tint][1] if on_parchment else K[tint][0]
		var piece := "[color=#%s][b]%s[/b][/color]" % [col.to_html(false), _escape(word)]
		if links and letter == "" and key != "" and K.has(key) and K[key][2] != "":
			piece = "[url=%s]%s[/url]" % [key, piece]
		out += piece
		last = m.get_end()
	return out + _escape(text.substr(last))


## The keywords whose number is coloured like them, and the word that gives it: the word right after the number
## ("5 damage", "3 Expose"), else the word right before it ("heals 6", "Burn 3").
const NUMBER_TINT := ["damage", "shield", "heal", "burn", "expose", "vulnerable", "weaken", "weakened", "thorns", "lasting"]
static var _re_after: RegEx
static var _re_before: RegEx


static func _number_key(text: String, from: int, to: int) -> String:
	if _re_after == null:
		_re_after = RegEx.create_from_string("^ ([A-Za-z]+)")
		_re_before = RegEx.create_from_string("([A-Za-z]+) $")
	var a := _re_after.search(text.substr(to, 20))
	if a != null:
		var w := _tint_word(a.get_string(1))
		if w != "":
			return w
	var b := _re_before.search(text.substr(maxi(0, from - 20), mini(from, 20)))
	if b != null:
		return _tint_word(b.get_string(1))
	return ""


static func _tint_word(w: String) -> String:
	var k := w.to_lower()
	if k in NUMBER_TINT:
		return k
	if k.ends_with("s") and k.substr(0, k.length() - 1) in NUMBER_TINT:
		return k.substr(0, k.length() - 1)
	return ""


## A keyword's own tooltip: its name as the title, then what it means.
## The colour of an effect's word on the dark stage (its keyword's; a few words of their own).
static func word_color(word: String) -> Color:
	var w := word.to_lower()
	var own := {"stunned": "freeze", "dodge": "evasion", "regen": "heal", "regrow": "heal", "revive": "heal", "block": "shield",
		"armor": "armour", "guard": "shield", "exposed": "expose", "ignite": "burn", "cursed": "curse"}
	w = String(own.get(w, w))
	if K.has(w):
		return K[w][0]
	if w in ["confused", "locked", "silenced", "mirror", "summon"]:
		return Color(0.82, 0.55, 1.0)
	if w in ["charge", "charging"]:
		return Color(1.0, 0.75, 0.35)
	return Color(1.0, 0.95, 0.85)


static func keyword_tip(key: String) -> String:
	if not K.has(key) or K[key][2] == "":
		return ""
	var parts: PackedStringArray = String(K[key][2]).split(":", true, 1)
	return "[b][font_size=25][color=#%s]%s[/color][/font_size][/b]\n%s" % [K[key][0].to_html(false), _escape(parts[0]), colorize(parts[1].strip_edges() if parts.size() > 1 else parts[0])]


## Explanations for the keywords that appear in the text (each once).
static func glossary(text: String) -> Array:
	var seen := {}
	var out := []
	for m in _regex().search_all(text):
		var key := m.get_string(1).to_lower()
		if key == "" or not K.has(key) or key in PLAIN:  # (Heal, Shield, Essence...: everyone knows them)
			continue
		var expl: String = K[key][2]
		if expl == "" or seen.has(expl):
			continue
		seen[expl] = true
		out.append(expl)
	return out


## Words everyone knows (Heal, Shield, Damage, the Essence...): a card's tooltip doesn't explain them.
const PLAIN := ["damage", "heal", "shield", "essence", "release", "released", "fire", "water", "wind", "air", "random"]


## A spell card's tooltip: only what its keywords mean, one line each ("" when none needs explaining). `more_keys`: keywords
## the card shows without writing them (Fused, Sealed...); `more`: other explanations ("Word: what it means").
static func keyword_lines(text: String, more_keys := [], more := []) -> String:
	var keys: Array = []
	for m in _regex().search_all(text):
		keys.append(m.get_string(1).to_lower())
	keys.append_array(more_keys)
	var seen := {}
	var expl: Array = []
	for key in keys:
		if key == "" or key in PLAIN or not K.has(key) or K[key][2] == "":
			continue
		if not seen.has(K[key][2]):
			seen[K[key][2]] = true
			expl.append(K[key][2])
	for e in more:
		if not seen.has(e):
			seen[e] = true
			expl.append(e)
	var lines: Array = []
	for g in expl:
		var parts: PackedStringArray = String(g).split(":", true, 1)
		lines.append(colorize(parts[0]) + "[color=#d8ddd2]:" + _escape(parts[1] if parts.size() > 1 else "") + "[/color]")
	return "\n".join(lines)


## A tooltip body: title, coloured rules text, then what its keywords mean. `title_col`: the title's colour (an artifact's
## rarity), else the default.
static func tooltip(title: String, body: String, extra := "", icon := "", more_gloss := [], title_col := Color(0, 0, 0, 0)) -> String:
	var t := _escape(title)
	if title_col.a > 0.0:
		t = "[color=#%s]%s[/color]" % [title_col.to_html(false), t]
	var s := "[b][font_size=25]%s%s[/font_size][/b]\n%s" % [(icon + " ") if icon != "" else "", t, colorize(body)]
	if extra != "":
		s += "\n" + extra
	# (a keyword whose explanation IS the body, like a status badge's, isn't explained a second time)
	var gl := (glossary(body) + more_gloss).filter(func(g): return g.strip_edges() != body.strip_edges())
	if not gl.is_empty():
		s += "\n[color=#8c9a8c]────────────[/color]"
		for g in gl:
			var parts: PackedStringArray = g.split(":", true, 1)
			s += "\n" + colorize(parts[0]) + "[color=#b8c2b8]:" + _escape(parts[1]) + "[/color]"
	return s


## The custom tooltip control: BBCode rendered in a fixed-width rich label.
static func make_tooltip(bbcode: String) -> Control:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.custom_minimum_size = Vector2(560, 0)
	r.add_theme_font_size_override("normal_font_size", 21)
	r.add_theme_font_size_override("bold_font_size", 21)
	r.add_theme_color_override("default_color", Color(0.9, 0.92, 0.86))
	r.text = bbcode
	# the tooltip's window is placed before its text has wrapped to its full height, so it can hang off the screen:
	# each time it changes size, push the window back inside the screen
	r.resized.connect(func(): _keep_on_screen.call_deferred(r))
	return r


## How wide a tooltip's words are (px), from its longest line (measured with the game's font), kept between `lo` and `hi`: a short text gets a narrow box.
static func natural_width(bbcode: String, lo := 200.0, hi := 560.0) -> float:
	var font := UiTheme.get_theme().default_font
	var rx := RegEx.new()
	rx.compile("\\[[^\\]]*\\]")
	var best := 0.0
	for line in bbcode.split("\n"):
		var plain := rx.sub(String(line), "", true)
		var size := 25 if "font_size=25" in line else 21
		var w := font.get_string_size(plain, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 30.0 * String(line).count("[img")
		if "[b]" in line:
			w *= 1.06
		best = maxf(best, w)
	return clampf(best + 8.0, lo, hi)


## Moves the window holding `c` (a tooltip) back inside the visible screen, if any of it sticks out.
static func _keep_on_screen(c: Control) -> void:
	if not is_instance_valid(c) or not c.is_inside_tree():
		return
	var w := c.get_window()
	if w == null or w == c.get_tree().root:
		return
	var screen := c.get_tree().root.get_visible_rect().size
	var pos := Vector2(w.position)
	var sz := Vector2(w.size)
	pos.x = clampf(pos.x, 0.0, maxf(0.0, screen.x - sz.x))
	pos.y = clampf(pos.y, 0.0, maxf(0.0, screen.y - sz.y))
	if Vector2i(pos) != w.position:
		w.position = Vector2i(pos)


const ICON_PATH := {"{F}": "res://assets/Global/Icon/Element/el_fire.png", "{W}": "res://assets/Global/Icon/Element/el_water.png", "{A}": "res://assets/Global/Icon/Element/el_wind.png", "{?}": "res://assets/Global/Icon/Element/el_any.png"}


## Colour the text, then swap {F} {W} {A} {?} tokens for element orb images.
static func with_icons(text: String, on_parchment := false, px := 18) -> String:
	var out := colorize(text, on_parchment)
	for tok in ICON_PATH:
		out = out.replace(tok, "[img=%dx%d]%s[/img]" % [px, px, ICON_PATH[tok]])
	return out


static func _escape(s: String) -> String:
	return s.replace("[", "[lb]")
