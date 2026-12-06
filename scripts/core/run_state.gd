class_name RunState
extends RefCounted
## One run: 3 acts of branching maps. Pure logic (no autoloads) so the balance sim can drive it.

const ACTS := 3
const BASE_ACTIVE := 5
const MAX_ACTIVE := 8
const REST_HEAL := 0.3
## Spell reward odds, Slay the Spire's (their common / uncommon / rare = our Common / Rare / Legendary), per card:
## [Common, Rare, Legendary]. A boss always gives Legendary.
## Rare: 7.2% a card, so about 1 offer of 3 in 5 (20%) has a Rare (the user, 2026-11-22: "much rarer"; it was 37-40%).
const RARE_CARD := 0.072
## Legendary: 1.7% a card (about 1 offer in 20 has one), elites 2.7% (about 1 in 12) (the user, 2026-11-22).
## Mini bosses (elites): Rare 50% likelier than in a normal fight (the user, 2026-11-27).
const ELITE_RARE := RARE_CARD * 1.5
const ODDS := {"fight": [1.0 - RARE_CARD - 0.017, RARE_CARD, 0.017], "elite": [1.0 - ELITE_RARE - 0.027, ELITE_RARE, 0.027], "shop": [1.0 - RARE_CARD - 0.017, RARE_CARD, 0.017]}
## The Legendary pity counter (it rose 1% with every Common shown) is off since 2026-11-22: flat odds.
const LEGENDARY_OFFSET_START := 0.0
const LEGENDARY_STEP := 0.0
## Normal fights' Rare chance (in place of ODDS.fight's Rare): flat since 2026-11-22 (the pity counter that made a Rare
## likelier after each miss, 12% +6% a card, is off: STEP 0).
const RARE_CHANCE_START := RARE_CARD
const RARE_CHANCE_STEP := 0.0
## Amber: the run's money, spent at merchants and in some events.
const START_AMBER := 3  # (money is tight: the user 2026-12-05, prices about a tenth of what they were)
const AMBER := {"fight": [1, 3], "elite": [3, 5], "boss": [7, 7]}  # (+1 for a Perfect fight: finish_fight)
const PRICES := {"common": 5, "rare": 7, "legendary": 10, "artifact": 10, "artifact_rare": 13, "artifact_legendary": 15, "upgrade": 14, "heal": 4,
	"marble": 3, "marble_carved": 5, "bag": 4}  # (the user 2026-12-05)
const PURGE_PRICES := [2, 5]  # (removing a marble at the merchant: twice a visit, 2 then 5)
const BAG_DISCOUNT := 0.6  # (a bag of cards / of marbles: choose 1 of 3, at 60% of the price of one, the user 2026-11-21)
## What a "?" room turns out to be.
const UNKNOWN_ODDS := {"fight": 0.15, "treasure": 0.08, "shop": 0.07}

signal artifact_gained(id: String)

var rng := RandomNumberGenerator.new()
var db: SpellDB
var player := PlayerState.new()
var spellbook: Array = []  # spell ids owned this run
var loadout: Array = []  # active spell ids (up to active_slots())
var artifacts: Array = []
var artifacts_plus: Array = []  # artifacts upgraded to their + version (the Tinker)
var unlocked_spells: Array = []
var unlocked_artifacts: Array = []
var act := 1
var map: Array = []
var row := -1  # -1 = at the start of the act
var col := 1
var kills := 0
var defeated_ids: Array = []
var met: Array = []  # enemy ids met this run, oldest first
var upgraded: Array = []  # (legacy: upgrades are wax seals now, see `seals`)
var burdens := {}  # spell id -> Essence added to the end of its pattern (the Tangled Grimoire's curse)
var curse_note := ""  # what the last cursed artifact just did (shown when it's found)
## Curses: a red burning sigil on one of your spells (docs: picking up a cursed artifact, some events). spell id -> the
## curses on it (a spell can carry several). See curse() and spell().
const CURSES := ["burden", "fragility", "pain", "hesitation", "binding", "void", "betrayal", "separation"]
const CURSE_NAMES := {"burden": "Curse of Burden", "fragility": "Curse of Fragility", "pain": "Curse of Pain", "hesitation": "Curse of Hesitation",
	"binding": "Curse of Binding", "void": "Curse of the Void", "betrayal": "Curse of Betrayal", "separation": "Curse of Separation"}
const CURSE_TEXT := {"burden": "It needs 1 more Essence.", "fragility": "Its Durability is 1 lower (3 if it had none).",
	"pain": "Casting it hurts you for 3.", "hesitation": "Cooldown +1.", "binding": "It can't leave your active row.",
	"void": "It can't go in your active row.", "betrayal": "Half the time, casting it does nothing.", "separation": "Torn out of its fusion; it can't be fused again."}
var curses := {}
var pending_curses: Array = []  # [{kind, spell, parts, fused}]: each one the screen shows as it lands (then it is taken off)
var refusal := ""  # why the last loadout move was refused (a curse), for the screen to say
var seals := {}  # spell id -> [indices of its pattern sealed by upgrades]: those Essence are no longer needed
var amber := START_AMBER
var seen_events: Array = []
var burn_next := 0  # an event's Burn you start your next fight with
var fight_gift: Array = []  # Essence you start your next fight with (the Lost Sprite's 2 Air)
var due_events := {}  # event id -> how many events from now it comes, whatever the act (the Flying Turtle falling on you, the Rolling Bear's revenge)
var stun_next := 0  # turns you start your next fight Stunned (the Rolling Bear's revenge)
var lasting_next := 0  # Lasting Shield you start your next fight with (the Mausoleum's blue light)
var matador_met := 0  # times the Crowned Matador came this run (he comes at least once: see resolve_unknown)
var act_bosses := {}  # act -> the boss at the end of that act's map (chosen the first time it is needed)
var trial_fight := false  # a boss the Crowned Matador set on you: you can't die in it (lose: back on the map at 1 HP)
var no_talk_next := false  # the next fight's boss doesn't talk first (the Ruined Watchtower's monster)
var encounter: Array = []  # the ids of the encounter being prepared
var encounter_name := ""  # its name (Act 1's hand-made encounters, e.g. "The Slime Trio"; "" otherwise)
var fight_plan: Array = []  # this act's normal fights, in the order they will be met (see EnemyDefs.roll_fight_plan)
var fight_plan_act := 0  # the act that list was rolled for
var encounter_extra: Array = []  # the extra Essence each of those enemies will have (rolled once)
var first_run := false  # the player's very first run (and the Anxious Armadillo not met yet): he waits in Act 2's 2nd fight
var fight_rooms: Array = []  # "act:row:col" of every normal fight room entered (to count Act 2's fights)
var fused := {}  # id -> spell dict, for spells forged at campfires ("fused_1", ...)
var inverted: Array = []  # spell ids inverted for the run: a spell plays as an anti-spell, and back
var fuse_count := 0
var over := false
var won := false
## Tickets (2026-11-27): carnival tickets took the bottles' place. See Tickets.
var tickets: Array = []  # ticket ids, at most Tickets.SLOTS
var reward_ticket := ""  # a ticket the last won fight dropped: its own scene offers it ("" if none)
var discount_ready := false  # a Ticket of Discount was used: the next price (the shop, an event) is cut
var free_pick: Array = []  # the merchant's thanks: "spell" / "artifact": the next one of that kind you take from him is free
var merchant_talked := ""  # the room ("act:row:col") where you last talked with the merchant (one favour a visit)
var fight_snapshot := {}  # you as you went into the current fight (the Seed of Life puts it back)
## The new cards and marbles (2026-11-21, the user's rebuild: see data/HP_spell_new.json and scripts/marbles/).
var marble_bag: Array = []  # every marble you own: {c: "F"/"W"/"A", sym: "" or a carving}
var card_levels := {}  # card id -> 1 or 2: upgraded by finding it again
var shorts := {}  # card id -> [indices of its pattern cracked away by its Shorten upgrades] (MarbleCards.SHORTEN, 2026-12-05)
var card_perm := {}  # card id -> numbers that grow for the whole run (Circle of Life, Knivel's Innocence...)
var marble_start := {}  # what events left for the next fight: {burn, stun, shield, gift: [marble colours / "random"]}
var card_lean := CARD_LEAN_START  # after a normal fight: the chance of a card (else a marble); what you get makes the other likelier
var rewards_given := 0  # normal-fight rewards so far this run (the first one is always a card)
const MAX_BACKPACK := 5  # cards you carry outside your active row
const SEED_MEND_PRICE := 9


func setup(p_db: SpellDB, p_unlocked_spells: Array, p_unlocked_artifacts: Array, p_seed := 0) -> void:
	db = p_db
	unlocked_spells = p_unlocked_spells
	unlocked_artifacts = p_unlocked_artifacts
	if p_seed != 0:
		rng.seed = p_seed
	else:
		rng.randomize()
	for s in db.starters():
		spellbook.append(s.id)
		loadout.append(s.id)
	for c in ["F", "W", "A"]:
		for k in 4:  # (4 of each colour, 12 in all: the user 2026-11-22)
			marble_bag.append({"c": c, "sym": ""})
	artifacts.append("seed_of_life")  # every run starts with its second chance
	map = MapGen.generate(rng)


## Everything about the run, for the save file (see SaveManager.save_run): every variable of the run and of you,
## and where the random numbers had got to (so the next room comes out the same).
func to_save() -> Dictionary:
	var d := _vars_of(self, ["db", "rng", "player"])
	d.rng_seed = rng.seed
	d.rng_state = rng.state
	d.player = _vars_of(player, [])
	return d


static func from_save(d: Dictionary, p_db: SpellDB) -> RunState:
	var r := RunState.new()
	r.db = p_db
	for k in d:
		if not (k in ["rng_seed", "rng_state", "player"]) and k in r:
			r.set(k, d[k])
	r.rng.seed = d.rng_seed
	r.rng.state = d.rng_state
	if d.get("map_style", "") == "curtain":
		r.new_map()  # (a run saved on the old Curtain map, now gone: this act starts again on a classic map)
	for k in d.player:
		if k in r.player:
			r.player.set(k, d.player[k])
	# spells removed from the game since this run was saved are dropped
	var known := func(id) -> bool: return r.fused.has(id) or not p_db.get_spell(id).is_empty()
	r.spellbook = r.spellbook.filter(known)
	r.loadout = r.loadout.filter(known)
	r.unlocked_spells = r.unlocked_spells.filter(known)
	# artifacts and bottles removed since (the Echo ones, the Calm Stone: 2026-11-21) are dropped too
	r.artifacts = r.artifacts.filter(func(id): return not Artifacts.get_def(String(id)).is_empty())
	r.unlocked_artifacts = r.unlocked_artifacts.filter(func(id): return not Artifacts.get_def(String(id)).is_empty())
	r.player.bottles = r.player.bottles.filter(func(id): return not Bottles.get_def(String(id)).is_empty())
	return r


static func _vars_of(o: Object, skip: Array) -> Dictionary:
	var out := {}
	for p in o.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not (p.name in skip):
			var v = o.get(p.name)
			out[p.name] = v.duplicate(true) if (v is Array or v is Dictionary) else v
	return out


## Active spell slots: 5, changed by artifacts (never by the chant length), at most 8.
func active_slots() -> int:
	var n := BASE_ACTIVE
	for a in ["spell_satchel", "broken_crown", "tangled_grimoire", "spell_pouch", "cursed_book"]:  # (+1 each; the Pouch is retired)
		if a in artifacts:
			n += 1
	n += artifacts.count("mystery_book")  # (+1 for every Mystery Book: they stack)
	return clampi(n, 3, MAX_ACTIVE)


## The spell as you have it this run: sealed Essence (upgrades) are taken out of its pattern. The card still
## shows them, under a wax seal (full_pattern + seals).
func spell(id: String) -> Dictionary:
	var s: Dictionary = fused[id] if fused.has(id) else db.get_spell(id)
	if MarbleCards.has(id):
		s = MarbleCards.as_spell(id, int(card_levels.get(id, 0)), card_perm)
		s.rarity_name = db.get_spell(id).get("rarity_name", "Common")
		var cut: Array = shorts.get(id, [])
		if not cut.is_empty():  # (Shorten: those orbs are gone for good; a wax seal or a curse works on what is left)
			var p0 := String(s.pattern)
			var p1 := ""
			for i in p0.length():
				if not (i in cut):
					p1 += p0[i]
			s.pattern = p1
			s.size = p1.length()
	if id in inverted and not s.is_empty():
		s = s.duplicate(true)
		s.anti = not s.get("anti", false)
	var extra: String = burdens.get(id, "")
	if extra != "" and not s.is_empty():
		s = s.duplicate(true)
		s.pattern = String(s.pattern) + extra  # cursed: it needs more Essence
		s.size = String(s.pattern).length()
		s.burden = extra
	var cs: Array = curses.get(id, [])
	if not cs.is_empty() and not s.is_empty():
		s = s.duplicate(true)
		s.curses = cs.duplicate()  # (the card shows their sigils)
		var frag := cs.count("fragility")
		if frag > 0:
			s.durability = maxi(1, int(s.get("durability", 4)) - frag)  # (no Durability: it gets 3)
			if MarbleCards.has(id):  # (the new cards: their words say their Durability)
				var base_dur := int(MarbleCards.card(id, int(card_levels.get(id, 0))).p.get("dur", 4))
				s.desc = MarbleCards.with_durability(String(s.get("desc", "")), maxi(1, base_dur - frag))
		var hes := cs.count("hesitation")
		if hes > 0:
			s.cooldown = int(s.get("cooldown", 0)) + hes
		if "pain" in cs:
			s.pain = 3 * cs.count("pain")
		if "betrayal" in cs:
			s.betrayal = true
		if "separation" in cs:
			s.no_fuse = true
	var sl: Array = seals.get(id, [])
	if sl.is_empty() or s.is_empty():
		return s
	s = s.duplicate(true)
	s.full_pattern = s.pattern
	s.seals = sl.duplicate()
	var p := ""
	for i in String(s.full_pattern).length():
		if not (i in sl):
			p += s.full_pattern[i]
	s.pattern = p
	s.size = p.length()
	return s


# ------------------------------------------------------------------ bottles

func bottle_slots() -> int:
	return Bottles.BASE_SLOTS + (2 if "bandolier" in artifacts else 0)


## Take a bottle if there's a free slot. Returns false when you're full.
func gain_bottle(id: String) -> bool:
	if player.bottles.size() >= bottle_slots() or Bottles.get_def(id).is_empty():
		return false
	player.bottles.append(id)
	return true


## Enemy strength within the act, 1-8, spread over the act's floors.
func depth() -> int:
	return clampi(int(ceil((row + 1) * 7.0 / maxf(1.0, map.size() - 1))), 1, 8)


## The floor you're on (1-based; the boss is one past the last floor).
func floor_no() -> int:
	return row + 1


# ------------------------------------------------------------------ map

## Columns you can step to next.
func choices() -> Array:
	return MapGen.reachable(map, row, col)


func current_node() -> Dictionary:
	return map[row][col] if row >= 0 and map[row][col] != null else {}


## What the current room really is ("?" rooms are revealed when you enter).
func current_kind() -> String:
	var n := current_node()
	return n.get("as", n.get("type", ""))


func move_to(c: int) -> Dictionary:
	row += 1
	col = c
	return current_node()


## A new act's map.
func new_map() -> void:
	map = MapGen.generate(rng)
	row = -1
	col = MapGen.COLS / 2


## The rooms you can go to next, as Vector2i(row, col).
func options() -> Array:
	return choices().map(func(c): return Vector2i(row + 1, c))


## Enemy ids for the fight at the current node.
func encounter_ids() -> Array:
	var kind := current_kind()
	if not (kind in ["fight", "elite", "boss"]):
		kind = "fight"
	var ids: Array
	encounter_name = ""
	var key := "%d:%d:%d" % [act, row, col]
	if kind == "fight" and not (key in fight_rooms):
		fight_rooms.append(key)
	var act_fights := fight_rooms.filter(func(k): return String(k).begins_with("%d:" % act)).size()
	if first_run and act == 2 and kind == "fight" and act_fights == 2:
		ids = ["anxious_armadillo"]  # (once ever: main.gd records it when the fight starts)
		encounter_name = "The Anxious Armadillo"
	elif EnemyDefs.POOLS.has(act) and kind == "fight":
		# the next fight on this act's list, whatever row this is (the same room asks again: the same fight)
		if fight_plan_act != act:
			fight_plan = EnemyDefs.roll_fight_plan(act, rng, MarblesRun.simple)  # (no reserved enemies: the Winged Turtle...)
			fight_plan_act = act
		var enc: Dictionary = fight_plan[mini(act_fights, fight_plan.size()) - 1]
		ids = enc.ids.duplicate()
		encounter_name = enc.name
	elif kind == "boss" and not current_node().get("no_advance", false):
		ids = [boss_for(act)]  # (chosen ahead: the Crowned Matador's trial must not be this one)
	else:
		ids = EnemyDefs.encounter(kind, act, depth(), rng, met)
	ids = marble_ids(ids)  # (the new fight's enemies: what the board, the stage and the fight all show)
	met.append_array(ids)
	encounter = ids.duplicate()
	encounter_extra = ids.map(func(id): return EnemyDefs.extra_for(id, act, depth(), rng, ids.size()))
	return ids


## The boss at the end of this act's map (picked the first time it is asked for, then kept).
func boss_for(a: int) -> String:
	if not act_bosses.has(a):
		var pool: Array = EnemyDefs.BOSSES.get(a, []).filter(func(id): return MarblesRun.simple(id))
		act_bosses[a] = pool[rng.randi() % pool.size()] if not pool.is_empty() else ""
	return String(act_bosses[a])


## The Crowned Matador's trial: a boss of this act, never the one at the end of its map.
func trial_boss() -> String:
	var pool: Array = EnemyDefs.BOSSES.get(act, []).filter(func(id): return id != boss_for(act))
	if pool.is_empty():
		pool = EnemyDefs.BOSSES.get(act, [])
	return String(pool[rng.randi() % pool.size()])


## Test mode: swap the encounter being prepared for these enemies (their extra Essence rolled the usual way).
func set_encounter(ids: Array) -> void:
	encounter = ids.duplicate()
	encounter_name = ""
	encounter_extra = ids.map(func(id): return EnemyDefs.extra_for(id, act, depth(), rng, ids.size()))


## Exactly the Essence an enemy of this encounter will start the fight with.
func encounter_hp(i: int) -> Array:
	var hp: Array = Array(EnemyDefs.get_def(encounter[i]).hp.split(""))
	return hp + (encounter_extra[i] if i < encounter_extra.size() else [])


# ------------------------------------------------------------------ fights

func make_fight(enemy_ids: Array) -> Fight:
	fight_snapshot = {"hp": player.hp, "max_hp": player.max_hp, "bottles": player.bottles.duplicate(),
		"kindling_chants": player.kindling_chants, "kindling_charged": player.kindling_charged}
	var f := Fight.new(db, player)
	f.rng.seed = rng.randi()
	f.artifacts = artifacts
	f.artifact_plus = artifacts_plus
	f.loadout = loadout.map(func(id): return spell(id))
	f.spellbook = spellbook.map(func(id): return spell(id))
	if enemy_ids == encounter:
		f.preset_extra = encounter_extra  # the Essence the player was shown before the fight
	f.start(enemy_ids, act, depth())
	if not enemy_ids.is_empty():
		# what an event left for this fight: Burn, Essence to start with (the Lost Sprite)
		# (the new fight takes these from marble_start: see marble_run)
		marble_start.burn = int(marble_start.get("burn", 0)) + burn_next
		marble_start.stun = maxi(int(marble_start.get("stun", 0)), stun_next)
		marble_start.shield = int(marble_start.get("shield", 0)) + lasting_next
		marble_start.gift = (marble_start.get("gift", []) as Array) + fight_gift
		if burn_next > 0:
			player.burn += burn_next
			burn_next = 0
		if no_talk_next:
			f.talk_id = ""  # (no conversation: it is already charging at you)
			no_talk_next = false
		if lasting_next > 0:
			player.lasting += lasting_next  # (the Mausoleum's blue light)
			lasting_next = 0
		if stun_next > 0:
			player.stun_turns = maxi(player.stun_turns, stun_next)  # (the Rolling Bear knocked you silly)
			stun_next = 0
		for el in fight_gift:
			player.add_element(Elements.random(rng) if el == "random" else String(el))
		fight_gift.clear()
		if not loadout.is_empty() and loadout.all(func(id): return MarbleCards.has(String(id)) or _marble_fusion(String(id))):
			# the new cards (2026-11-22): the same fight screen, the new rules underneath (MarbleBridge)
			var b := MarbleBridge.new(db, player)
			b.begin(self, enemy_ids, f)
			return b
	return f


## A fused spell made of the new cards only: the new fight plays it (MarblesRun.fused).
func _marble_fusion(id: String) -> bool:
	return fused.has(id) and (fused[id].get("fused_ids", []) as Array).all(func(p): return MarbleCards.has(String(p)))


## After a won fight: codex, healing. Returns ids newly defeated this run.
func finish_fight(f: Fight) -> void:
	var kind := current_kind()
	if not (kind in ["fight", "elite", "boss"]):
		kind = "fight"
	if not f.won and trial_fight:
		trial_fight = false  # (the Crowned Matador's trial: you can't die in it)
		player.hp = 1.0
		return
	if not f.won:
		over = true
		return
	trial_fight = false
	for id in f.exhausted:  # Exhausted spells: gone for the rest of the run
		spellbook.erase(id)
		loadout.erase(id)
	if f.trinity_formed:
		form_trinity()
	kills += f.defeated.size()
	for id in f.defeated:
		if not (id in defeated_ids):
			defeated_ids.append(id)
	reward_ticket = Tickets.random(rng) if "golden_ticket" in artifacts or rng.randf() < float(Tickets.DROP.get(kind, 0.25)) else ""  # (offered on its own scene: you take it or not; the Golden Ticket: always)
	if "candy_apple" in artifacts:
		player.heal(5.0)
	var am: Array = AMBER.get(kind, AMBER.fight)
	amber += rng.randi_range(am[0], am[1])
	if f.player != null and f.player.damage_taken <= 0.0:
		amber += 1  # (a Perfect fight: 1 more)
	if "healing_sap" in artifacts:
		player.heal(Artifacts.num("healing_sap", "healing_sap" in artifacts_plus))
	if "half_eaten_candy" in artifacts:
		player.heal(2.0)  # (the Half-Eaten Candy)
	if kind == "boss" and current_node().get("no_advance", false):
		player.heal(player.max_hp * 0.5)  # (a boss met in an event: its rewards, but the act goes on)
	elif kind == "boss":
		player.heal(player.max_hp * 0.5)
		var sm := _notes()
		if sm != null and sm.has_method("boss_beaten"):
			sm.call("boss_beaten", act)  # (unlocks the next stage of the main menu)
		if act >= ACTS:
			over = true
			won = true
		else:
			act += 1
			row = -1
			new_map()


## The Seed of Life: lose with it intact and the fight starts over.
func can_revive() -> bool:
	return "seed_of_life" in artifacts and not fight_snapshot.is_empty()


## Put you back as you were when the fight began; the Seed breaks.
func revive() -> void:
	for k in fight_snapshot:
		player.set(k, fight_snapshot[k] if not (fight_snapshot[k] is Array) else fight_snapshot[k].duplicate())
	var i := artifacts.find("seed_of_life")
	if i >= 0:
		artifacts[i] = "broken_seed_of_life"
	artifacts_plus.erase("seed_of_life")
	over = false


## The merchant mends a Broken Seed of Life.
func mend_seed() -> void:
	var i := artifacts.find("broken_seed_of_life")
	if i >= 0:
		artifacts[i] = "seed_of_life"


# ------------------------------------------------------------------ rewards

## Spells you don't own yet, each card's rarity rolled by _roll_rarity (bosses: legendaries).
## The Scholar's Quill adds a 4th card. Offers always mix at least two categories.
var legendary_offset := LEGENDARY_OFFSET_START  # (the pity counter, see ODDS)
var rare_chance := RARE_CHANCE_START  # (normal fights' Rare pity counter, see RARE_CHANCE_START)


## One card's rarity for a reward of this kind (fight, elite, shop, boss), moving the pity counter.
func _roll_rarity(kind: String) -> String:
	if kind == "boss":
		return "legendary"
	var o: Array = ODDS.get(kind, ODDS.fight)
	var leg := maxf(0.0, o[2] + (legendary_offset if kind != "shop" else 0.0))
	var rare: float = minf(rare_chance, 1.0 - leg) if kind == "fight" else o[1]
	var r := rng.randf()
	if r < leg:
		if kind != "shop":
			legendary_offset = LEGENDARY_OFFSET_START
		if kind == "fight":
			rare_chance += RARE_CHANCE_STEP  # (not a Rare: the Rare chance still rises)
		return "legendary"
	if r < leg + rare:
		if kind == "fight":
			rare_chance = RARE_CHANCE_START
		return "rare"
	if kind != "shop":
		legendary_offset += LEGENDARY_STEP
	if kind == "fight":
		rare_chance += RARE_CHANCE_STEP
	return "common"


func spell_offer(n := 3, kind := "fight") -> Array:
	if "scholar_quill" in artifacts:
		n += int(Artifacts.num("scholar_quill", "scholar_quill" in artifacts_plus)) - 3
	var by_rarity := {"common": [], "rare": [], "legendary": []}
	for sp in db.all_spells:
		var id := String(sp.id)
		if id in spellbook and int(card_levels.get(id, 0)) >= 2:
			continue  # (yours, already upgraded twice)
		if id == "whim_of_the_pianist" and marble_bag.filter(func(m): return String(m.sym) != "").size() < 2:
			continue  # (only once you have 2 carved marbles)
		if id == "a_daughters_secret" and not _game_won():
			continue  # (unlocked by beating the game once, the user 2026-11-27)
		var s := db.get_spell(id)
		if not s.is_empty() and not s.get("starter", false) and by_rarity.has(s.rarity):  # (never the starters, nor Unique ones)
			by_rarity[s.rarity].append(s)
	var out := []
	for i in n:
		var r := _roll_rarity(kind)
		var pool: Array = by_rarity[r]
		if pool.is_empty():  # nothing of that rarity left: fall back to the next one down
			for alt in ["rare", "common", "legendary"]:
				if not by_rarity[alt].is_empty():
					pool = by_rarity[alt]
					break
		if pool.is_empty():
			break
		var pick: Dictionary = pool[rng.randi() % pool.size()]
		pool.erase(pick)
		out.append(pick)
	# always offer at least two categories (offensive / defensive / utility)
	if out.size() >= 2 and out.all(func(s): return s.kind == out[0].kind):
		var want: String = out[-1].rarity
		var others: Array = by_rarity[want].filter(func(s): return s.kind != out[0].kind)
		if others.is_empty():
			for r in by_rarity:
				others.append_array(by_rarity[r].filter(func(s): return s.kind != out[0].kind))
		if not others.is_empty():
			out[out.size() - 1] = others[rng.randi() % others.size()]
	return out


## Is there room for this card (a card you have only upgrades; a new one needs a place in your row or backpack)?
func has_room(id: String) -> bool:
	if not MarbleCards.has(id):
		return true  # (the old spells, in the tests: no backpack cap)
	return id in spellbook or loadout.size() < active_slots() or backpack().size() < MAX_BACKPACK


## Throw a backpack card away (to make room for a new one).
func throw_away(id: String) -> void:
	if id in loadout:
		return
	spellbook.erase(id)


const OLD_SPELL_TO_CARD := {"trade_winds": "aoles_last_wish"}  # (events that give an old spell: the new card they give now)


func _resolve_spell_id(id: String) -> String:
	if db != null and db.get_spell(id).is_empty() and OLD_SPELL_TO_CARD.has(id) and not db.get_spell(String(OLD_SPELL_TO_CARD[id])).is_empty():
		return String(OLD_SPELL_TO_CARD[id])
	return id


func learn_spell(id: String) -> void:
	id = _resolve_spell_id(id)
	if db.get_spell(id).is_empty() and not fused.has(id):
		return  # (an old spell with no new card: Summoning Bill)
	if id in spellbook:
		if MarbleCards.has(id):
			card_levels[id] = mini(2, int(card_levels.get(id, 0)) + 1)  # (found again: yours is upgraded)
		return
	if not has_room(id):
		return  # (full: the screen asks which card to throw away first, see main.gd _learn)
	spellbook.append(id)
	if loadout.size() < active_slots():
		loadout.append(id)


## The marble fight's view of this run (MarblesFight / MarblesFightView play on it); take_back() brings what changed
## home after the fight.
func marble_run() -> MarblesRun:
	var mr := MarblesRun.new()
	mr.rng.seed = rng.randi()
	mr.act = act
	mr.hp = int(ceil(player.hp))
	mr.max_hp = int(player.max_hp)
	mr.leaves = amber
	mr.cards = loadout.duplicate()
	mr.backpack = backpack()
	mr.levels = card_levels.duplicate()
	mr.perm = card_perm
	mr.bag = marble_bag
	mr.artifacts = artifacts.duplicate()  # (the carnival artifacts work in the fight: MarblesFight reads them)
	mr.slots = active_slots()
	mr.tickets = tickets  # (the same array: a ticket won in the fight is in your slots at once)
	mr.start = marble_start
	marble_start = {}
	for id in loadout:
		var sp := spell(id)
		if fused.has(id):
			var parts := []
			for pid in sp.get("fused_ids", []):
				parts.append([String(pid), int(card_levels.get(pid, 0))])
			mr.fused[id] = {"name": String(sp.name), "parts": parts, "text": String(sp.get("desc", ""))}
		if String(sp.get("pattern", "")) != String(MarbleCards.card(id).get("pattern", "")):
			mr.patterns[id] = String(sp.pattern)  # (wax seals, curses, a fusion change it)
		var mods := {}
		var cs: Array = curses.get(id, [])
		if cs.count("fragility") > 0:
			mods.frag = cs.count("fragility")
		if cs.count("hesitation") > 0:
			mods.cd = cs.count("hesitation")
		if cs.count("pain") > 0:
			mods.pain = 3 * cs.count("pain")
		if not mods.is_empty():
			mr.mods[id] = mods
	return mr


func take_back(mr: MarblesRun) -> void:
	player.hp = float(mr.hp)
	player.max_hp = float(mr.max_hp)
	amber = mr.leaves
	card_levels = mr.levels
	card_perm = mr.perm
	marble_bag = mr.bag
	loadout = mr.cards.duplicate()
	spellbook = loadout + mr.backpack


## The enemies of a fight as the new fight can play them (one puppet each: no Handyman, no dragon parts). The run's
## first fight is always one spirit alone; from the second on, a spirit never comes alone (the user, 2026-11-21).
func marble_ids(ids: Array) -> Array:
	var seed_k := absi(hash("%d:%d:%d" % [act, row, col]))  # (the same room: the same answer, however often it is asked)
	if act == 1 and kills == 0 and current_kind() == "fight":
		return [StageFight.LINGS[seed_k % StageFight.LINGS.size()]]
	var out := ids.filter(func(id): return MarblesRun.simple(String(id)))
	if out.size() == 1 and String(out[0]) in StageFight.LINGS:  # (spirits come two at a time, their attacks in turn)
		var others := StageFight.LINGS.filter(func(x): return x != out[0])
		out.append(others[seed_k % others.size()])
	return out if not out.is_empty() else ["ashling", "iceling"]


## After a normal fight: "card" or "marble", 70 / 30 over a run, pseudo-random (the user, 2026-11-22): the chance of a
## card starts at 70%, drops CARD_LEAN_DOWN after a card and rises CARD_LEAN_UP after a marble, so marbles never come
## more than twice in a row and the cards average 70%. The first reward of a run is always a card.
const CARD_LEAN_START := 0.7
const CARD_LEAN_DOWN := 0.15
const CARD_LEAN_UP := 0.4


func reward_kind() -> String:
	rewards_given += 1
	if rewards_given == 1:
		return "card"
	var card := rng.randf() < card_lean
	card_lean = clampf(card_lean + (-CARD_LEAN_DOWN if card else CARD_LEAN_UP), 0.3, 1.0)
	return "card" if card else "marble"


## Marbles to choose from: carved 70% of the time (a rare carving a quarter as often); after a mini boss, ELITE_CARVED.
const CARVED := 0.7
## Mini bosses: the odds of a carved marble against a plain one 50% higher (the user, 2026-11-27): 7:3 -> 10.5:3, 78%.
const ELITE_CARVED := CARVED * 1.5 / (CARVED * 1.5 + (1.0 - CARVED))


func marble_offer(n := 3, carved := CARVED) -> Array:
	var out := []
	var syms := ["sword", "shield", "coin", "heart", "star", "fist", "ghost", "skull", "wing"]  # (Spent is gone, 2026-11-22)
	for k in n:
		var m := {"c": ["F", "W", "A"][rng.randi() % 3], "sym": ""}
		if rng.randf() < carved:
			var pool := []
			for s in syms:
				for j in (1 if s in ["skull", "wing"] else 4):
					pool.append(s)
			m.sym = pool[rng.randi() % pool.size()]
		out.append(m)
	return out


## The backpack: the cards you have outside your active row.
func backpack() -> Array:
	return spellbook.filter(func(id): return not (id in loadout))


func artifact_offer(n := 3) -> Array:
	return Artifacts.offer(unlocked_artifacts, artifacts, rng, n)


## Treasure rooms: two normal artifacts and one cursed one.
func treasure_offer() -> Array:
	return Artifacts.offer(unlocked_artifacts, artifacts, rng, 2) + Artifacts.offer(unlocked_artifacts, artifacts, rng, 1, "curse")


## Bosses: pick one relic that raises your element income.
func boss_relic_offer() -> Array:
	return Artifacts.offer(unlocked_artifacts, artifacts, rng, 3, "boss")


func gain_artifact(id: String) -> void:
	if id in artifacts and not Artifacts.get_def(id).get("stack", false):
		return
	artifacts.append(id)
	if id == "mystery_book" and artifacts.count("mystery_book") >= 3 and not ("summoning_bill" in spellbook):
		learn_spell("summoning_bill")  # (three Mystery Books: their pages glow, and a spell writes itself into your mind)
	curse_note = ""
	if Artifacts.is_curse(id):
		# a cursed artifact: one of the 8 curses, at random, lands on one of your spells
		var c := curse()
		if not c.is_empty():
			curse_note = "%s on %s." % [CURSE_NAMES[c.kind], spell(String(c.spell)).get("name", c.spell) if c.kind != "separation" else String(c.fused.name)]
	match id:  # (the carnival artifacts that do something when picked up, 2026-11-27)
		"blood_pact":
			player.max_hp = maxf(1.0, player.max_hp - 10.0)
			player.hp = minf(player.hp, player.max_hp)
		"cursed_book":
			var pool := loadout.duplicate()
			var notes := []
			for k in 3:
				if pool.is_empty():
					break
				var sid: String = pool.pop_at(rng.randi() % pool.size())
				var kinds := ["fragility", "pain", "hesitation", "betrayal"]
				if String(spell(sid).get("pattern", "")) != "":
					kinds.append("burden")
				var c2 := _curse_spell(sid, String(kinds[rng.randi() % kinds.size()]))
				if not c2.get("blocked", false):
					notes.append("%s on %s" % [CURSE_NAMES[c2.kind], spell(sid).get("name", sid)])
			if not notes.is_empty():
				curse_note = ", ".join(notes) + "."
	artifact_gained.emit(id)  # (the UI shows the artifact that was found, and what its curse did)
	if id == "bandolier":
		for b in Bottles.random(rng, 2):
			gain_bottle(b)
	while loadout.size() > active_slots():
		loadout.pop_back()


## Lose an artifact (traded away): what it gave or took goes with it.
func remove_artifact(id: String) -> void:
	artifacts.erase(id)
	artifacts_plus.erase(id)
	while player.bottles.size() > bottle_slots():
		player.bottles.pop_back()
	while loadout.size() > active_slots():
		loadout.pop_back()


func upgrade_artifact(id: String) -> void:
	if id in artifacts and not (id in artifacts_plus):
		artifacts_plus.append(id)


## Rest site, option 1: heal 30% of max HP.
func rest() -> float:
	return player.heal(player.max_hp * REST_HEAL)


# ------------------------------------------------------------------ fusing (campfires) -> RunFusions
const MIN_WAX_COST := 1


func can_fuse(id: String) -> bool:
	return RunFusions.can_fuse(self, id)


func can_fuse_pair(id_a: String, id_b: String) -> bool:
	return RunFusions.can_fuse_pair(self, id_a, id_b)


func fusable() -> Array:
	return RunFusions.fusable(self)


static func fusion_name(id_a: String, id_b: String, name_a := "", name_b := "") -> String:
	return RunFusions.fusion_name(id_a, id_b, name_a, name_b)


func fuse_preview(id_a: String, id_b: String, drop := -1) -> Dictionary:
	return RunFusions.fuse_preview(self, id_a, id_b, drop)


static func default_fusion_name(id_a: String, id_b: String) -> String:
	return RunFusions.default_fusion_name(id_a, id_b)


func form_trinity() -> void:
	RunFusions.form_trinity(self)


func fuse_commit(new_spell: Dictionary, id_a: String, id_b: String) -> void:
	RunFusions.fuse_commit(self, new_spell, id_a, id_b)


func seal_spell(id: String, idx: int) -> void:
	RunFusions.seal_spell(self, id, idx)


func upgradable() -> Array:
	return RunFusions.upgradable(self)


func sealable(id: String) -> Array:
	return RunFusions.sealable(self, id)


# ------------------------------------------------------------------ ? rooms and events -> RunEvents
var note_store: Object = null  # (where the note is kept: the SaveManager; a test sets its own)
static var default_store: Object = null  # (main.gd sets it to the SaveManager at start)


func resolve_unknown() -> String:
	return RunEvents.resolve_unknown(self)


func can_choose(opt: Dictionary) -> bool:
	return RunEvents.can_choose(self, opt)


func _game_won() -> bool:
	var sm := _notes()
	if sm == null or not ("data" in sm):
		return false
	return int((sm.get("data") as Dictionary).get("stats", {}).get("wins", 0)) > 0


func _notes() -> Object:
	return note_store if note_store != null else default_store


func note_spell_id() -> String:
	var sm := _notes()
	var raw := String(sm.call("note_spell")) if sm != null else "trade_winds"
	return _resolve_spell_id(raw)


func storable_spells() -> Array:
	return spellbook.filter(func(id): return not fused.has(id))


func note_swap(leave: String) -> String:
	var take := note_spell_id()
	learn_spell(take)
	if leave != take:
		spellbook.erase(leave)
		loadout.erase(leave)
		seals.erase(leave)
		burdens.erase(leave)
		inverted.erase(leave)
	var sm := _notes()
	if sm != null:
		sm.call("set_note_spell", leave)
	return take


func _unlock_found(id: String) -> void:
	if Artifacts.get_def(id).get("unlock_by", "") == "":
		return
	var sm := _notes()
	if sm != null and sm.has_method("unlock_artifact"):
		sm.call("unlock_artifact", id)


func recyclable(kind: String) -> Array:
	return RunEvents.recyclable(self, kind)


static func bottle_band(id: String) -> int:
	return RunEvents.bottle_band(id)


func recycle_offer(kind: String, id: String, all := false) -> Array:
	return RunEvents.recycle_offer(self, kind, id, all)


func recycle(kind: String, give: String, take: String) -> void:
	RunEvents.recycle(self, kind, give, take)


func waxable_spells() -> Array:
	return RunEvents.waxable_spells(self)


func waxable_spots() -> int:
	return RunEvents.waxable_spots(self)


func giftable_artifacts() -> Array:
	return RunEvents.giftable_artifacts(self)


func event_outcome(opt: Dictionary, bottle_at := -1, spell_id := "") -> Dictionary:
	return RunEvents.event_outcome(self, opt, bottle_at, spell_id)


func bear_choice(what: String) -> void:
	RunEvents.bear_choice(self, what)


func fish_reward(big: int, medium: int, small: int, points: int) -> Dictionary:
	return RunEvents.fish_reward(self, big, medium, small, points)


func farm_reward(goblins: int, hobgoblins: int, fairies: int) -> Dictionary:
	return RunEvents.farm_reward(self, goblins, hobgoblins, fairies)


func choose_event_option(opt: Dictionary) -> Dictionary:
	return RunEvents.choose_event_option(self, opt)


func lose_random_spells(n: int) -> Array:
	return RunEvents.lose_random_spells(self, n)


func burden_random_spells(n: int) -> Array:
	return RunEvents.burden_random_spells(self, n)


# ------------------------------------------------------------------ the merchant

## What the merchant sells: 4 spells, 3 artifacts, 3 bottles, an upgrade and a meal. `discount`: his 10% once he's drunk.
func shop_stock(discount := 0.0) -> Array:
	var items := []
	var spells := spell_offer(4, "shop")
	var seen := {}
	for s in spells:
		if seen.has(s.id):
			continue
		seen[s.id] = true
		items.append({"kind": "spell", "spell": s, "price": PRICES[s.rarity]})
	for a in artifact_offer(3):
		items.append({"kind": "artifact", "artifact": a, "price": PRICES.artifact_legendary if a.tier == "legendary" else (PRICES.artifact_rare if a.tier == "rare" else PRICES.artifact)})
	var shelf := []
	for k in 3:  # (tickets stand where the bottles stood: three different ones)
		var t := Tickets.random(rng, shelf)
		shelf.append(t)
		items.append({"kind": "ticket", "ticket": t, "price": Tickets.price(t)})
	for m in marble_offer(3):
		items.append({"kind": "marble", "marble": m, "price": PRICES.marble_carved if String(m.sym) != "" else PRICES.marble})
	items.append({"kind": "card_bag", "price": PRICES.bag})
	items.append({"kind": "marble_bag", "price": PRICES.bag})
	items.append({"kind": "purge", "price": PURGE_PRICES[0], "done": 0})  # (remove a marble: twice a visit, ShopScreen._purge)
	items.append({"kind": "upgrade", "price": PRICES.upgrade})
	if "broken_seed_of_life" in artifacts:
		items.append({"kind": "mend_seed", "price": SEED_MEND_PRICE})
	items.append({"kind": "heal", "price": PRICES.heal})
	if "dollar_bill" in artifacts:
		discount = 1.0 - (1.0 - discount) * 0.8  # (the Dollar Bill: 20% off, on top of any other discount)
	if discount > 0.0:
		for it in items:
			it.price = int(round(it.price * (1.0 - discount)))
	return items


## What an item on his shelf costs you now: nothing if he owes you one of that kind (see free_pick).
func shop_price(it: Dictionary) -> int:
	if it.kind in free_pick:
		return 0
	return int(it.price) / 2 if discount_ready else int(it.price)  # (a Ticket of Discount: half price, rounded down)


## This room, as the merchant remembers it.
func room_key() -> String:
	return "%d:%d:%d" % [act, row, col]


## You hand over favour n (0, 1, 2): the item goes to him, and he pays you back on this visit's shelf.
func merchant_reward(n: int, stock: Array) -> void:
	remove_artifact(MerchantQuests.ITEMS[n])
	match n:
		0:
			free_pick.append("spell")
		1:
			free_pick.append("artifact")
		2:
			for it in stock:
				if it.kind == "bottle" or it.kind == "ticket":
					it.price = 0  # (all his bottles/tickets: yours, as many as you have room for)


## Pay for an item (the caller applies it). Returns false if you can't afford it.
func pay(price: int) -> bool:
	if amber < price:
		return false
	amber -= price
	return true


## Loadout order (press and hold a spell before the fight to move it): the spell at `from` goes to `to`.
func move_active(from: int, to: int) -> void:
	if from < 0 or from >= loadout.size():
		return
	var id: String = loadout[from]
	loadout.remove_at(from)
	loadout.insert(clampi(to, 0, loadout.size()), id)


## Loadout drag & drop (before each encounter): spell `id` is let go over the active row (to_active) or the
## spellbook, on top of spell `onto` ("" = empty space). Dropped on another spell, the two switch places (in the row,
## between the row and the book, or in the book's order). False when it can't go there (the active row is full).
func drop_spell(id: String, to_active: bool, onto := "") -> bool:
	refusal = ""
	if not (id in spellbook) or onto == id:
		return id in spellbook
	var from_active := id in loadout
	var onto_active := onto in loadout
	# the curses: a Bound spell never leaves the row (it may move within it), a Void one never goes in
	var leaving := ""
	if to_active and not from_active and "void" in curses.get(id, []):
		refusal = "Curse of the Void: %s can't go in your active row." % spell(id).name
		return false
	if to_active and onto_active and not from_active:
		leaving = onto  # (it would take the place of that one, which goes back to the book)
	if not to_active and from_active:
		leaving = id
		if onto != "" and onto in spellbook and not onto_active and "void" in curses.get(onto, []):
			refusal = "Curse of the Void: %s can't go in your active row." % spell(onto).name
			return false
	if leaving != "" and "binding" in curses.get(leaving, []):
		refusal = "Curse of Binding: %s can't leave your active row." % spell(leaving).name
		return false
	if not to_active and from_active and not (onto != "" and onto in spellbook and not onto_active) and backpack().size() >= MAX_BACKPACK:
		refusal = "Your backpack is full (%d spells)." % MAX_BACKPACK
		return false
	if to_active:
		if onto_active:
			var j := loadout.find(onto)
			if from_active:
				loadout[loadout.find(id)] = onto  # two active spells switch places
			loadout[j] = id  # (a spellbook spell takes its place: the other one goes back to the book)
			return true
		if from_active:
			loadout.erase(id)
			loadout.append(id)  # dropped on an empty slot: to the end of the row
			return true
		if loadout.size() >= active_slots():
			return false
		loadout.append(id)
		return true
	# over the spellbook
	if from_active:
		if onto != "" and onto in spellbook and not onto_active:
			loadout[loadout.find(id)] = onto  # it switches places with the spell it was dropped on
		else:
			loadout.erase(id)
		return true
	if onto != "" and onto in spellbook and not onto_active:
		var a := spellbook.find(id)
		var b := spellbook.find(onto)
		spellbook[a] = onto
		spellbook[b] = id
	return true


## A curse lands on one of your spells (a red burning sigil): `kind` one of CURSES, or "" for a random one that can
## apply. Burden, Fragility, Pain, Hesitation, the Void and Betrayal pick a random active spell; Binding a spell NOT in
## the row (it is forced in, taking the place of a random unbound one if the row is full); Separation a fused spell (it is
## torn back into its two spells, which both carry the sigil and can't be fused again). Returns {kind, spell, ...} (also
## queued in pending_curses for the screen), or {} when nothing could be cursed.
func curse(kind := "", el := "") -> Dictionary:
	return RunCurses.curse(self, kind, el)


func _curse_spell(id: String, k: String) -> Dictionary:
	return RunCurses.curse_spell(self, id, k)


## Loadout editing (before each encounter).
func toggle_active(id: String) -> bool:
	refusal = ""
	if id in loadout:
		if "binding" in curses.get(id, []):
			refusal = "Curse of Binding: %s can't leave your active row." % spell(id).name
			return false
		if backpack().size() >= MAX_BACKPACK:
			refusal = "Your backpack is full (%d spells)." % MAX_BACKPACK
			return false
		loadout.erase(id)
		return true
	if "void" in curses.get(id, []):
		refusal = "Curse of the Void: %s can't go in your active row." % spell(id).name
		return false
	if loadout.size() >= active_slots() or not (id in spellbook):
		return false
	loadout.append(id)
	return true


# ------------------------------------------------------------------ tickets (2026-11-27, see Tickets)

## The outcome ops that are a price paid in something other than coins: a Ticket of Discount waives them.
const PRICE_OPS := ["blood", "lose_spell"]  # (a bite or a fall is bad luck, not a price)


func ticket_room() -> bool:
	return tickets.size() < Tickets.SLOTS


## Take a ticket into a free slot. Returns false when your slots are full (use or throw one away first).
func gain_ticket(id: String) -> bool:
	if not ticket_room() or Tickets.get_def(id).is_empty():
		return false
	tickets.append(id)
	return true


func discard_ticket(i: int) -> void:
	if i >= 0 and i < tickets.size():
		tickets.remove_at(i)


## An event option with a Ticket of Discount waiting: the ticket is spent and the line the event's character says
## is returned (or "" when no discount is waiting, or the option asks no price at all).
func _discount_event(opt: Dictionary) -> String:
	if not discount_ready:
		return ""
	var costly := int(opt.get("amber", 0)) > 0 or opt.has("hp") or opt.has("max_hp") or int(opt.get("lose_spells", 0)) > 0 or int(opt.get("burden", 0)) > 0
	for o in opt.get("outcomes", []):
		for d in o.get("do", []):
			if String(d.get("op", "")) in PRICE_OPS:
				costly = true
	if not costly:
		return ""
	discount_ready = false
	if int(opt.get("amber", 0)) > 0 and not (opt.has("hp") or opt.has("max_hp")):
		return "Your ticket is taken with a little bow: the price is halved."
	return "Your ticket is met with an amused look. \"Very well,\" it says, \"I will ask nothing of you this time.\""


## The shop sold something: a waiting Discount is spent on it.
func spend_discount() -> void:
	discount_ready = false


## Remove one curse (the Ticket of Blessing): the first of `kind` on spell `id` (any kind when "").
func remove_curse(id: String, kind := "") -> bool:
	return RunCurses.remove_curse(self, id, kind)


## Your spells that carry a curse.
func cursed_spells() -> Array:
	return spellbook.filter(func(id): return not (curses.get(id, []) as Array).is_empty())


## Cards that can still go up a level (the Ticket of Upgrade).
func upgradable_cards() -> Array:
	return spellbook.filter(func(id): return MarbleCards.has(id) and int(card_levels.get(id, 0)) < 2)


## Cards upgraded by Shorten whose orb hasn't been picked yet (the screens ask for it: Main.ask_shorten).
func shorten_pending() -> Array:
	return spellbook.filter(func(id): return id in MarbleCards.SHORTEN and int(card_levels.get(id, 0)) > (shorts.get(id, []) as Array).size() 		and String(spell(id).get("full_pattern", spell(id).get("pattern", ""))).length() > 1)


## Shorten: crack orb k of the card's pattern (as it is now, wax seals included) away for good.
func shorten(id: String, k: int) -> void:
	var cut: Array = (shorts.get(id, []) as Array).duplicate()
	var base := String(MarbleCards.card(id).get("pattern", ""))
	var left := []
	for i in base.length():
		if not (i in cut):
			left.append(i)
	if k < 0 or k >= left.size() or left.size() <= 1:
		return
	cut.append(left[k])
	shorts[id] = cut
	if seals.has(id):  # (a wax seal on a later orb moves down one; one on that orb is gone with it)
		var sl := []
		for i in seals[id]:
			if int(i) != k:
				sl.append(int(i) - 1 if int(i) > k else int(i))
		seals[id] = sl


func upgrade_card(id: String) -> void:
	if id in upgradable_cards():
		card_levels[id] = int(card_levels.get(id, 0)) + 1


## Outside a fight, the tickets that need no choice: what they did, in a few words (for a toast).
func use_ticket_plain(id: String) -> String:
	match id:
		"health":
			var h := player.heal(ceilf(player.max_hp * Tickets.HEAL_PCT))
			return "Healed %d HP" % int(h)
		"money":
			var had := amber
			amber *= 2
			return "Your coins doubled: %d -> %d" % [had, amber]
		"discount":
			discount_ready = true
			return "Discount ready: the next price is cut"
		"mystery":
			return "Two tickets"
	return ""


## Three carvings to choose from for a marble (the Ticket of Carving): different ones, rare ones a quarter as often.
func carving_offer(n := 3) -> Array:
	var syms := ["sword", "shield", "coin", "heart", "star", "fist", "ghost", "skull", "wing"]
	var pool := []
	for s2 in syms:
		for j in (1 if s2 in ["skull", "wing"] else 4):
			pool.append(s2)
	var out := []
	while out.size() < n and not pool.is_empty():
		var pick: String = pool[rng.randi() % pool.size()]
		out.append(pick)
		pool = pool.filter(func(x): return x != pick)
	return out


## The Hollow Stump: a marble of colour c goes in (a plain one if you have one), and one of that colour comes back,
## carved at random (as marble_offer carves). Returns the new marble, or {} when you have none of that colour.
func stump_trade(c: String) -> Dictionary:
	var at := -1
	for i in marble_bag.size():
		if String(marble_bag[i].c) == c and (at < 0 or String(marble_bag[i].get("sym", "")) == ""):
			at = i
	if at < 0:
		return {}
	marble_bag.remove_at(at)
	var m: Dictionary = marble_offer(1, 1.0)[0]
	while String(m.sym) == "star":  # (a Star is the any-colour marble: it would not come back in your colour)
		m = marble_offer(1, 1.0)[0]
	m.c = c
	marble_bag.append(m)
	return m


## Plain (uncarved) marbles of your bag, by their index in it.
func plain_marbles() -> Array:
	var out := []
	for i in marble_bag.size():
		if String(marble_bag[i].get("sym", "")) == "":
			out.append(i)
	return out
