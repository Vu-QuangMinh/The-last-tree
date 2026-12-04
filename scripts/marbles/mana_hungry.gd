class_name ManaHungry
extends RefCounted
## TEST "mana hungry_1" (the user, 2026-11-29). To revert: set MarblesFight.mana_hungry_1 = false (one line); every
## change of this test is behind it. See docs/test_mana_hungry_1.md.
##
## - Enemies deal 20% less damage per hit (at least 1) and have 20% more HP.
## - (2026-11-29, first version: every enemy move was an anti-spell; the user then kept them for the big moves only.
##   length_of / NO_CARD are from it, unused now.)
## - Significant enemies (elites, bosses, and the hard pool's own enemies) also charge one big move: a pattern of 3
##   marbles (4 for bosses and mini bosses, the user 2026-12-03), as an anti-spell card as big as yours on top of its head, its intention spelled out, going off after 2-3
##   of their turns (the card counts down). Chant it before then and it is cancelled (the same marbles still wake your
##   own cards); it
##   starts again after BIG_REST of their turns. While it charges the enemy does nothing else.

const DMG_MULT := 0.8
const HP_MULT := 1.2
const BIG_REST := 2  # (enemy turns between one big move and the next charging)
const LETTERS := ["F", "W", "A"]

## The user's own set (2026-11-29), numbers exactly as they show (no DMG_MULT / HP_MULT on these): "hp" its HP,
## "moves" its moves in order, "big" its big move: "turns" of charging, "len" marbles in its pattern. An enemy not here
## keeps its moves (with the -20% / +20%) and, if significant, gets BIG's or a Crushing Blow.
const SLIMES := ["purple_slime", "green_slime", "yellow_slime"]
const ENEMY := {
	"purple_slime": {"moves": [{"kind": "attack", "n": 3, "hits": 1}],
		"big": {"name": "Gloom Ooze", "turns": 2, "len": 3, "do": {"kind": "weak", "n": 3}}},
	"green_slime": {"moves": [{"kind": "attack", "n": 3, "hits": 1}],
		"big": {"name": "Soothing Gel", "turns": 2, "len": 3, "do": {"kind": "heal", "n": 6, "who": ""}}},
	"yellow_slime": {"moves": [{"kind": "attack", "n": 3, "hits": 1}],
		"big": {"name": "Corroding Ooze", "turns": 2, "len": 3, "do": {"kind": "vulnerable", "n": 3}}},
	"bramble_back": {"hp": 30, "moves": [{"kind": "attack", "n": 1, "hits": 1, "also": {"kind": "thorns", "n": 1}}],
		"big": {"name": "Briar Wall", "turns": 2, "len": 3, "do": {"kind": "block", "n": 5, "also": {"kind": "thorns", "n": 4}}}},
	"mirror_fairy": {"moves": [{"kind": "attack", "n": 3, "hits": 1}],
		"big": {"name": "Bewitching Glare", "turns": 2, "len": 3, "do": {"kind": "confuse", "also": {"kind": "burn", "n": 4}}}},
	"greenseer": {"hp": 30, "moves": [{"kind": "attack", "n": 3, "hits": 1}, {"kind": "heal", "n": 3, "who": ""}],
		"big": {"name": "Call the Slimes", "turns": 2, "len": 3, "do": {"kind": "summon_slime"}}},  # (only with no slime about; each try 1 marble shorter, down to 2)
	"rolling_bear": {"big": {"name": "Avalanche", "turns": 2, "len": 3, "do": {"kind": "attack", "n": 1, "hits": 5}}},
	"winged_tortoise": {"moves": [{"kind": "block", "n": 3}, {"kind": "attack", "n": 1, "hits": 3}],
		"big": {"name": "Might Up", "turns": 2, "len": 4, "do": {"kind": "power", "n": 2, "who": ""}}},
	"bramble_matron": {"big": {"name": "Overgrowth", "turns": 1, "len": 3, "do": {"kind": "lock_cards", "n": 2}}},
	"triplet_fire": {"moves": [{"kind": "attack", "n": 3, "hits": 1}, {"kind": "power", "n": 2, "who": ""}],
		"big": {"name": "Incinerate", "turns": 3, "len": 4, "do": {"kind": "burn", "n": 5}}},
	"triplet_water": {"moves": [{"kind": "heal", "n": 2, "who": ""}, {"kind": "attack", "n": 1, "hits": 1}],
		"big": {"name": "Tidal Wave", "turns": 3, "len": 4, "wait": 1, "do": {"kind": "block_all", "n": 8}}},
	"triplet_air": {"big": {"name": "Gale Force", "turns": 2, "len": 4, "wait": 2, "do": {"kind": "expose", "n": 3, "also": {"kind": "weak", "n": 3}}}},
}
## No big move: the Wizard (his spells are his anti-spells: 2 a turn, 3 from half HP, 3 marbles each).
const NO_BIG := ["invoker"]


## The big moves (the user's kinds: big heal, big power up, summon or big damage). Numbers are as they hit, not cut
## by DMG_MULT. "turns": enemy turns of charging (2 or 3, by how big it is). "wait": enemy turns before the first one.
const BIG := {
	"yin_yang_beast": {"name": "Balance", "turns": 3, "do": {"kind": "heal", "n": 15}},  # (the user will set his later)
	"enraged_bear": {"name": "Blind Rage", "turns": 2, "do": {"kind": "power", "n": 3}},  # (mine: not set by the user yet)
	"giant_slime": {"name": "Spawn Brood", "turns": 3, "do": {"kind": "summon", "ids": ["purple_slime", "green_slime", "yellow_slime"], "n": 2}},  # (mine: not set by the user yet)
}


## Elites (every member of an elite group), bosses, and the hard pool's own enemies (not ones met in easy or medium
## fights too). The ones not in BIG get a big blow (big_of).
static func significant(id: String, act: int) -> bool:
	if id in NO_BIG:
		return false
	if BIG.has(id) or ENEMY.get(id, {}).has("big"):
		return true
	if EnemyDefs.get_def(id).get("elite", false):
		return true
	for e in EnemyDefs.elites(act):
		if id in EnemyDefs.ids_of(e):
			return true
	if id in EnemyDefs.BOSSES.get(act, []):
		return true
	var pools: Dictionary = EnemyDefs.POOLS.get(act, {})
	var soft := []
	for tier in ["easy", "medium"]:
		for g in pools.get(tier, []):
			soft.append_array(g.ids)
	for g in pools.get("hard", []):
		if id in g.ids and not (id in soft):
			return true
	return false


## An enemy's big move: its own (BIG), or a big blow of 2.5x its hardest hit (at least 10), 3 turns.
static func big_of(id: String, moves: Array) -> Dictionary:
	var b: Dictionary = ENEMY.get(id, {}).get("big", BIG.get(id, {}))
	if b.is_empty():
		var top := 4
		for m in moves:
			if String(m.get("kind", "")) == "attack":
				top = maxi(top, int(m.n) * int(m.get("hits", 1)))
		b = {"name": "Crushing Blow", "turns": 3, "do": {"kind": "attack", "n": maxi(10, roundi(top * 2.5)), "hits": 1}}
	b = b.duplicate(true)
	var cap := 4 if is_major(id) else 3  # (the user 2026-12-03: an enemy's big move takes 2 or 3 marbles, a slime's 3; 4 only for bosses and mini bosses)
	b["len"] = mini(int(b.get("len", cap)), cap)
	b["orbs"] = pattern_for(id + "|big", b["do"], int(b.len))
	return b


## A boss or a mini boss (an elite, or one of an elite group), in any act.
static func is_major(id: String) -> bool:
	var d := EnemyDefs.get_def(id)
	if d.get("elite", false) or d.get("boss", false):
		return true
	for act in [1, 2, 3]:
		if id in EnemyDefs.BOSSES.get(act, []):
			return true
		for e in EnemyDefs.elites(act):
			if id in EnemyDefs.ids_of(e):
				return true
	return false


## What a move is made of (the user, 2026-11-29): damage and burning are Fire, healing and shielding Water, and the
## bad stuff (debuffs), summoning and the rest Air.
const FIRE_KINDS := ["attack", "burn", "thorns", "thorns_team", "ignite"]
const WATER_KINDS := ["heal", "heal_all", "regen", "block", "block_all", "block_team", "cleanse", "cleanse_self"]


static func element_of(kind: String) -> String:
	if kind in FIRE_KINDS:
		return "F"
	if kind in WATER_KINDS:
		return "W"
	return "A"


## Its elements, one for each part of it (a move with "also": two), in order.
static func elements_of(m: Dictionary) -> Array:
	var out := [element_of(String(m.get("kind", "")))]
	if m.get("also", null) is Dictionary:
		for e in elements_of(m.also):
			if not (e in out):
				out.append(e)
	return out


## A move's pattern, n marbles, from what it does (the user, 2026-11-29: more mixed, so it's easier to match): one
## marble of each colour, and the extra marbles go to its element(s). A 3-marble pattern is one of each, its element
## first; a longer one is mixed up. The order is fixed for that move (key).
static func pattern_for(key: String, m: Dictionary, n: int) -> String:
	var r := RandomNumberGenerator.new()
	r.seed = hash(key)
	var els := elements_of(m)
	if n <= 2:  # (the Slimelord's last, easiest call: its element and one other)
		var others := LETTERS.filter(func(x): return x != els[0])
		return els[0] + String(others[r.randi() % others.size()]) if n == 2 else els[0]
	var bag := LETTERS.duplicate()
	for i in n - 3:
		bag.append(els[i % els.size()])
	var lead := ""
	if n == 3:  # (one of each: its own colour leads)
		bag.erase(els[0])
		lead = els[0]
	for i in range(bag.size() - 1, 0, -1):  # (mixed up: a fixed shuffle)
		var j := r.randi() % (i + 1)
		var tmp = bag[i]
		bag[i] = bag[j]
		bag[j] = tmp
	return lead + "".join(bag)


## A fixed pattern: the same every time for the same key.
static func pattern(key: String, n: int) -> String:
	var r := RandomNumberGenerator.new()
	r.seed = hash(key)
	var s := ""
	for i in n:
		s += String(LETTERS[r.randi() % 3])
	if n >= 3 and s == s[0].repeat(n):  # (not one colour all through)
		s = s.substr(0, n - 1) + String(LETTERS[(LETTERS.find(s[0]) + 1) % 3])
	return s


## How hard a move is to cancel: 3, 4 or 5 marbles, by how strong it is.
static func length_of(m: Dictionary) -> int:
	var k := String(m.get("kind", ""))
	var n := int(m.get("n", 1))
	var L := 3
	match k:
		"attack":
			var total := n * int(m.get("hits", 1))
			L = 3 if total <= 4 else (4 if total <= 8 else 5)
		"block", "heal", "thorns", "foe_dodge", "regen":
			L = 3 if n <= 4 else 4
		"power", "weak", "vulnerable", "expose", "burn", "freeze", "confuse", "ignite", "thorns_team", "block_team", "mirror":
			L = 4
		"silence", "stun", "steal_card", "summon", "summon_hedges", "heal_all", "power_all":
			L = 5
	if m.get("also", null) is Dictionary:
		L = mini(5, L + 1)
	return clampi(L, 3, 5)


## Moves that get no anti-spell (nothing to stop, or another system's: the Wizard's spells, a Charge, the Pianist).
const NO_CARD := ["", "hold", "charging", "invoke", "take_off", "play", "clock", "recharge"]


## The move's name on its card.
static func name_of(m: Dictionary) -> String:
	match String(m.get("kind", "")):
		"attack":
			return "Flurry" if int(m.get("hits", 1)) > 1 else "Strike"
		"block", "block_team":
			return "Guard"
		"heal", "regen", "heal_all":
			return "Mend"
		"block_all":
			return "Tidal Wave"
		"lock_cards":
			return "Overgrowth"
		"power", "power_all":
			return "Might"
		"weak":
			return "Enfeeble"
		"vulnerable":
			return "Shatter"
		"expose":
			return "Expose"
		"silence":
			return "Hush"
		"foe_dodge":
			return "Evade"
		"summon", "summon_hedges":
			return "Summon"
		"thorns", "thorns_team":
			return "Bristle"
		"burn":
			return "Scorch"
		"mirror":
			return "Mirror"
		"stun":
			return "Daze"
		"freeze":
			return "Freeze"
	return String(m.get("kind", "Move")).capitalize()


## What it will do, spelled out (numbers as they will land: its Power in, halved if it is Weakened).
static func words(m: Dictionary, power := 0, weak := false) -> String:
	var n := int(m.get("n", 0))
	var s := ""
	match String(m.get("kind", "")):
		"attack":
			var d := n + power
			if weak:
				d = d / 2
			var hits := int(m.get("hits", 1))
			s = "Deal %d damage to you%s." % [d, (" %d times" % hits) if hits > 1 else ""]
		"block":
			s = "It gains %d Shield." % n
		"block_team":
			s = "Her hedges gain %d Shield." % n
		"heal":
			s = "It heals %d HP." % n
		"heal_all":
			s = "Every enemy heals %d HP." % n
		"regen":
			s = "It heals %d HP at the start of its next %d turns." % [n, int(m.get("turns", 1))]
		"power":
			s = "It gains %d Might." % n
		"power_all":
			s = "Every enemy gains %d Might." % n
		"weak", "vulnerable", "expose", "burn":  # ("Apply 3 Expose and 3 Weakened.": the user 2026-11-29)
			var parts := [_applied(m)]
			var nx = m.get("also", null)
			while nx is Dictionary and String(nx.get("kind", "")) in APPLIED:
				parts.append(_applied(nx))
				nx = nx.get("also", null)
			s = "Apply %s." % " and ".join(parts)
			if nx is Dictionary:
				s += " " + words(nx, power, weak)
			return s
		"silence":
			s = "Silence %d of your cards for a turn." % maxi(1, n)
		"foe_dodge":
			s = "It gains 1 Dodge."
		"summon":
			s = "It summons %s." % ("a creature" if n <= 1 else "%d creatures" % n)
		"summon_hedges":
			s = "She calls her hedges back."
		"thorns":
			s = "It gains %d Thorns." % n
		"thorns_team":
			s = "Her hedges gain %d Thorns." % n
		"mirror":
			s = "It gains 3 Shield."
		"stun":
			s = "You are Stunned."
		"confuse":
			s = "Confuse you: your next marbles come out hidden."
		"block_all":
			s = "Every enemy gains %d Shield." % n
		"lock_cards":
			s = "Lock %d of your spells (chant a lock's 2 marbles to break it)." % n
		"summon_slime":
			s = "It summons a slime."
		"freeze":
			s = "Freeze 1 of your marbles."
		_:
			s = StageFight.intent_text(m)
	if m.get("also", null) is Dictionary:
		s += " " + words(m.also, power, weak)
	return s


const APPLIED := {"weak": "Weakened", "vulnerable": "Vulnerable", "expose": "Expose", "burn": "Burn"}


static func _applied(m: Dictionary) -> String:
	return "%d %s" % [int(m.get("n", 0)), APPLIED[String(m.kind)]]


## A card from its own words (the Wizard's spells).
static func raw_card(nm: String, orbs: String, desc: String) -> Dictionary:
	return {"id": "anti_spell", "name": nm, "pattern": orbs, "kind": "utility", "rarity": "common", "power": false, "upgraded": false,
		"level": 0, "desc": desc, "effects": [], "marble": true, "anti": true, "targeted": false, "size": orbs.length(), "starter": false, "enemy_move": true}


## The card the fight screen shows for it (SpellCard's anti-spell look: the photo negative).
static func card_of(m: Dictionary, orbs: String, power := 0, weak := false, big := {}) -> Dictionary:
	var nm := name_of(m) if big.is_empty() else String(big.name)
	var desc := words(m, power, weak)
	if not big.is_empty():
		var left := int(big.get("left", 1))
		desc = ("NEXT TURN: " if left <= 1 else "In %d turns: " % left) + desc
	return {"id": "anti_" + String(m.get("kind", "move")), "name": nm, "pattern": orbs, "kind": "damage" if String(m.get("kind", "")) == "attack" else "utility",
		"rarity": "legendary" if not big.is_empty() else "common", "power": false, "upgraded": false, "level": 0, "desc": desc, "effects": [],
		"marble": true, "anti": true, "targeted": false, "size": orbs.length(), "starter": false, "enemy_move": true}
