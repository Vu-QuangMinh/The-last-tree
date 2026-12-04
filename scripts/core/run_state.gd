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
const START_AMBER := 30
const AMBER := {"fight": [14, 22], "elite": [28, 38], "boss": [60, 60]}
const PRICES := {"common": 45, "rare": 75, "legendary": 140, "artifact": 110, "artifact_rare": 170, "upgrade": 160, "heal": 40,
	"marble": 20, "marble_carved": 40}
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
var _fuse_count := 0
var over := false
var won := false
var reward_bottle := ""  # (legacy: bottles no longer drop, tickets do: see reward_ticket)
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
var card_perm := {}  # card id -> numbers that grow for the whole run (Circle of Life, Knivel's Innocence...)
var marble_start := {}  # what events left for the next fight: {burn, stun, shield, gift: [marble colours / "random"]}
var card_lean := CARD_LEAN_START  # after a normal fight: the chance of a card (else a marble); what you get makes the other likelier
var rewards_given := 0  # normal-fight rewards so far this run (the first one is always a card)
const MAX_BACKPACK := 5  # cards you carry outside your active row
const SEED_MEND_PRICE := 100
## Chance to find a bottle after winning a fight (if you have a free slot).
const BOTTLE_DROP := {"fight": 0.25, "elite": 0.5, "boss": 1.0}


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
	reward_bottle = ""
	reward_ticket = Tickets.random(rng) if "golden_ticket" in artifacts or rng.randf() < float(Tickets.DROP.get(kind, 0.25)) else ""  # (offered on its own scene: you take it or not; the Golden Ticket: always)
	if "candy_apple" in artifacts:
		player.heal(5.0)
	var am: Array = AMBER.get(kind, AMBER.fight)
	amber += rng.randi_range(am[0], am[1])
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


func is_boss_node() -> bool:
	return current_node().get("type", "") == "boss"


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


# ------------------------------------------------------------------ fusing (campfires)

## A spell can be fused if it isn't a Power, an anti-spell (they can't be fused: they don't show up at the
## campfire) or fused already.
func can_fuse(id: String) -> bool:
	var s := spell(id)
	return not s.is_empty() and not s.get("power", false) and not s.get("fused", false) and not s.get("anti", false) and not s.get("no_fuse", false)


## Two spells can be fused together if both are anti-spells or neither is.
func can_fuse_pair(id_a: String, id_b: String) -> bool:
	return can_fuse(id_a) and can_fuse(id_b) and id_a != id_b and spell(id_a).get("anti", false) == spell(id_b).get("anti", false)


func fusable() -> Array:
	return spellbook.filter(func(id): return can_fuse(id))


static var _fusion_names := {}


## The fused spell's name: made up in advance for every pair of spells (data/fusion_names.json), and the same
## whichever order they are fused in.
static func fusion_name(id_a: String, id_b: String, name_a := "", name_b := "") -> String:
	if _fusion_names.is_empty():
		var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/fusion_names.json"))
		_fusion_names = data if data is Dictionary else {"_": ""}
	var ids := [id_a, id_b]
	ids.sort()
	return _fusion_names.get("|".join(ids), "%s %s" % [name_a, name_b])


## Forge the fused spell from two spells (not yet committed): the first spell's pattern comes first and the
## second's follows it. (drop: an Essence taken out of it, by its index among the Essence still needed; -1 = none.
## Fusing at a campfire takes none out: a drop of purple wax seals one Essence of the new spell instead, see the
## FuseScreen.) Wax seals stay where they were: the sealed Essence are still shown
## (and still not needed). It does everything both did.
func fuse_preview(id_a: String, id_b: String, drop := -1) -> Dictionary:
	var a := spell(id_a)
	var b := spell(id_b)
	var order := ["common", "rare", "legendary"]
	var rarity: String = order[maxi(order.find(a.rarity), order.find(b.rarity))]
	var effects: Array = a.effects.duplicate(true) + b.effects.duplicate(true)
	if not (a.get("anti", false) and b.get("anti", false)):
		var key := [id_a, id_b]
		key.sort()
		effects = FuseRules.merge(effects, "|".join(key))  # (an override for this pair, if one was hand-made)
	var s := {
		"id": "fused_%d" % (_fuse_count + 1), "name": default_fusion_name(id_a, id_b) if a.get("marble", false) else fusion_name(id_a, id_b, a.name, b.name),
		"pattern": "", "effects": effects, "rarity": rarity,
		"flavor": "Forged at a campfire from %s and %s." % [a.name, b.name],
		"fused": true, "fused_from": [a.name, b.name], "fused_ids": [id_a, id_b],
	}
	var cd := maxi(int(a.get("cooldown", 0)), int(b.get("cooldown", 0)))
	if cd > 0:
		s.cooldown = cd  # (both have one: the stricter, Cooldown 1 + Cooldown 2 = Cooldown 2; Durability keeps the lower)
	if a.get("anti", false) and b.get("anti", false):
		# the mirror of a spell fusion: a spell needs one pattern AND then the other; a fused anti-spell keeps both
		# patterns, one row each, and EITHER one in your chant breaks it. It does both effects. (Nothing to shoot.)
		s.anti = true
		s.patterns = [String(a.pattern), String(b.pattern)]
		s.pattern = a.pattern + b.pattern
	else:
		var full_a: String = a.get("full_pattern", a.pattern)
		var full: String = full_a + String(b.get("full_pattern", b.pattern))
		var sl: Array = a.get("seals", []).duplicate()
		for i in b.get("seals", []):
			sl.append(i + full_a.length())
		if drop >= 0:
			# the drop-th Essence that isn't sealed: take it out, and the seals after it move one to the left
			var live := -1
			for i in full.length():
				if i in sl:
					continue
				live += 1
				if live == drop:
					full = full.substr(0, i) + full.substr(i + 1)
					sl = sl.map(func(k): return k - 1 if k > i else k)
					break
		var p := ""
		for i in full.length():
			if not (i in sl):
				p += full[i]
		s.pattern = p
		if not sl.is_empty():
			s.full_pattern = full
			s.seals = sl
	# Durability: a fused spell keeps the lowest Durability of the two (a spell without Durability doesn't count)
	var durs: Array[int] = []
	for x in [a, b]:
		var d := int(x.get("durability", 1 if x.get("fleeting", false) else 0))
		if d > 0:
			durs.append(d)
	if not durs.is_empty():
		s.durability = durs.min()
	s.size = s.pattern.length()
	s.rarity_name = SpellDB.RARITY_NAMES[rarity]
	s.power = false
	s.starter = false
	s.upgraded = false
	s.kind = SpellDB.kind_of(effects)
	s.targeted = SpellDB._needs_target(effects)
	if a.get("marble", false) or b.get("marble", false):  # (the new cards: it does what both say, in that order)
		s.marble = true
		s.desc = "%s %s" % [String(a.get("desc", "")), String(b.get("desc", ""))]
		s.kind = String(a.get("kind", "utility")) if a.get("kind", "") != "utility" else String(b.get("kind", "utility"))
		s.targeted = bool(a.get("targeted", false)) or bool(b.get("targeted", false))
	return s


static var _fusion_default_names: Array = []
static var _fusion_default_loaded := false


## The name a fused card is given until the player writes their own: one of the user's vague names
## (fusion_default_names in data/HP_spell_new.json), the same for the same pair.
static func default_fusion_name(id_a: String, id_b: String) -> String:
	if not _fusion_default_loaded:
		_fusion_default_loaded = true
		var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/HP_spell_new.json"))
		_fusion_default_names = data.get("fusion_default_names", []) if data is Dictionary else []
	if _fusion_default_names.is_empty():
		return "Elemental Fury"
	var ids := [id_a, id_b]
	ids.sort()
	return String(_fusion_default_names[absi(hash("|".join(ids))) % _fusion_default_names.size()])


## The three Trinity Fragments became Trinity in a fight: it takes their place for the rest of the run (in the active
## row where the first of them was, if any was there).
func form_trinity() -> void:
	var at := -1
	for id in Fight.TRINITY_PARTS:
		var i := loadout.find(id)
		if i >= 0 and (at < 0 or i < at):
			at = i
		spellbook.erase(id)
		loadout.erase(id)
		upgraded.erase(id)
		seals.erase(id)
		burdens.erase(id)
	if not ("trinity" in spellbook):
		spellbook.append("trinity")
	if at >= 0 and not ("trinity" in loadout):
		loadout.insert(mini(at, loadout.size()), "trinity")


## Use up the two spells and add the fused one (into the active row if either of them was there).
func fuse_commit(new_spell: Dictionary, id_a: String, id_b: String) -> void:
	_fuse_count += 1
	var was_active := id_a in loadout or id_b in loadout
	for id in [id_a, id_b]:
		spellbook.erase(id)
		loadout.erase(id)
		upgraded.erase(id)
		seals.erase(id)
		burdens.erase(id)  # (a burdened spell's extra Essence is part of the fused pattern now)
	# kept like any spell: its whole pattern, with the seals on top (see spell())
	var stored := new_spell.duplicate(true)
	if stored.has("full_pattern"):
		stored.pattern = stored.full_pattern
		stored.size = stored.pattern.length()
		seals[stored.id] = stored.seals.duplicate()
		stored.erase("full_pattern")
		stored.erase("seals")
	fused[new_spell.id] = stored
	spellbook.append(new_spell.id)
	if was_active and loadout.size() < active_slots():
		loadout.append(new_spell.id)


## Upgrading (the merchant's study session and some events): a wax seal covers one Essence of a spell's
## pattern (index into its full pattern), which then isn't needed any more. A spell sealed down to nothing
## wakes on every chant.
func seal_spell(id: String, idx: int) -> void:
	if not (id in spellbook):
		return
	var full: String = spell(id).get("full_pattern", spell(id).pattern)
	var sl: Array = seals.get(id, [])
	if idx < 0 or idx >= full.length() or idx in sl or String(spell(id).pattern).length() <= MIN_WAX_COST:
		return
	sl.append(idx)
	sl.sort()
	seals[id] = sl


## A spell that costs this many marbles or fewer can never take wax (the user, 2026-11-28): no wax of any kind
## (Wax Ticket, the Wax Witch, the merchant, fusing, events) brings a spell below 1 marble... nor touches a 1-marble one.
const MIN_WAX_COST := 1


## Spells that can still take a wax seal: they cost more than MIN_WAX_COST marbles.
func upgradable() -> Array:
	return spellbook.filter(func(id): return String(spell(id).pattern).length() > MIN_WAX_COST and not spell(id).has("patterns"))


## Indices (into the full pattern) of a spell that can still be sealed (none once it costs MIN_WAX_COST or less).
func sealable(id: String) -> Array:
	var s := spell(id)
	if String(s.pattern).length() <= MIN_WAX_COST:
		return []
	var full: String = s.get("full_pattern", s.pattern)
	var out := []
	for i in full.length():
		if not (i in s.get("seals", [])):
			out.append(i)
	return out


# ------------------------------------------------------------------ ? rooms and events

## Reveal a "?" room: sometimes a fight, treasure or a merchant, usually an event you haven't seen this run.
func resolve_unknown() -> String:
	var n := current_node()
	if n.get("forced", false) and String(n.get("event", "")) != "":
		n["as"] = "event"  # (the camp before the boss: always its event)
		seen_events.append(String(n.event))
		return "event"
	var r := rng.randf()
	var kind := "event"
	for k in UNKNOWN_ODDS:
		if r < UNKNOWN_ODDS[k]:
			kind = k
			break
		r -= UNKNOWN_ODDS[k]
	if kind == "event" and not due_events.is_empty():
		# a promise kept (the Flying Turtle, the Rolling Bear): when its count runs out, this event is it, in any act
		var now := ""
		for id in due_events.keys():
			due_events[id] = int(due_events[id]) - 1
			if int(due_events[id]) <= 0 and now == "":
				now = id
		if now != "":
			due_events.erase(now)
			for id in due_events:
				due_events[id] = maxi(1, int(due_events[id]))  # (two due at once: the other waits for the next one)
			n["as"] = "event"
			n["event"] = now
			return "event"
	var can_meet := MapEvents.ALL.filter(func(e): return act in e.get("acts", [1, 2, 3]) and not e.get("hidden", false) and not (String(e.get("unless_artifact", "")) in artifacts))
	if kind == "event" and matador_met == 0 and act >= 2:
		# the Crowned Matador comes at least once a run: not met by Act 2, he is the next event
		matador_met += 1
		n["as"] = "event"
		n["event"] = "crowned_matador"
		return "event"
	if kind == "event" and can_meet.is_empty():
		kind = "fight"  # (no events in this act yet: the room is a fight)
	n["as"] = kind
	if kind == "event":
		var pool := can_meet.filter(func(e): return not (e.id in seen_events) or e.get("repeatable", false))  # (the Crowned Matador comes again)
		if pool.is_empty():
			pool = can_meet
		var total := 0.0
		for e in pool:
			total += float(e.get("weight", 1.0))
		var r2 := rng.randf() * total
		var ev: Dictionary = pool[-1]
		for e in pool:
			r2 -= float(e.get("weight", 1.0))
			if r2 < 0.0:
				ev = e
				break
		seen_events.append(ev.id)
		if ev.id == "crowned_matador":
			matador_met += 1
		n["event"] = ev.id
	return kind


## Can you take this event option (enough Amber / HP)?
func can_choose(opt: Dictionary) -> bool:
	if opt.has("outcomes") or opt.has("next") or opt.has("minigame") or opt.has("by_water") or opt.has("by_kind") or opt.has("recycle") or opt.has("fuse"):
		# (the rewritten events: only a Leaves price, or having a bottle to throw, can grey an option out)
		if opt.has("recycle"):
			return not recyclable(String(opt.recycle)).is_empty()
		if opt.has("fuse"):
			return fusable().size() >= 2  # (two spells that can be fused)
		if waxable_spots() < int(opt.get("wax", 0)):
			return false  # (the Wax Witch: no Essence left to seal)
		if giftable_artifacts().size() < int(opt.get("pick_artifact", 0)):
			return false  # (the Mystery Shed wants two toys)
		return amber >= int(opt.get("amber", 0)) and (not opt.get("pick_bottle", false) or not player.bottles.is_empty()) \
			and (not opt.get("pick_spell", false) or spellbook.size() > 1 or opt.get("keep_spell", false))  # (you always keep at least one spell)
	if opt.get("do", "") == "note_swap" and (storable_spells().is_empty() or db.get_spell(note_spell_id()).is_empty()):
		return false
	if spellbook.size() <= opt.get("lose_spells", 0):
		return false  # (you always keep at least one spell)
	return amber >= opt.get("amber", 0) and player.hp > opt.get("hp", 0) and player.max_hp > opt.get("max_hp", 0) + 5


## A Note to Yourself: the spell waiting in the note (from the save; Aole's Blessing the first time).
var note_store: Object = null  # (where the note is kept: the SaveManager; a test sets its own)


static var default_store: Object = null  # (main.gd sets it to the SaveManager at start)


## Has the game ever been beaten (a run won)? (Kept in the save: SaveManager's stats.)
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


## Spells you can leave in the note: your own, not fused ones (a fused spell only lives in this run). It's stored plain:
## its seals, curses and inversion stay behind.
func storable_spells() -> Array:
	return spellbook.filter(func(id): return not fused.has(id))


## Take the note's spell into your spellbook and leave `leave` in the note (it goes from your spellbook). Returns the
## id taken.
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


## An artifact found in an event that unlocks it ("unlock_by"): unlocked for good, so it can turn up anywhere later.
func _unlock_found(id: String) -> void:
	if Artifacts.get_def(id).get("unlock_by", "") == "":
		return
	var sm := _notes()
	if sm != null and sm.has_method("unlock_artifact"):
		sm.call("unlock_artifact", id)


## The Recycler: what you could give him of a kind ("spell" / "artifact" / "bottle"): only things he has 3 of the same
## kind and rarity to offer back for. (Not fused spells, curses or the Seed of Life.)
func recyclable(kind: String) -> Array:
	var have: Array
	match kind:
		"spell":
			have = spellbook.filter(func(id): return not fused.has(id))
		"artifact":
			have = artifacts.filter(func(id): return not Artifacts.is_curse(id) and not (id in ["seed_of_life", "broken_seed_of_life"]))
		_:
			have = player.bottles.duplicate()
	var out := []
	for id in have:
		if not (id in out) and recycle_offer(kind, id, true).size() >= 3:
			out.append(id)
	return out


## A bottle's "rarity", by its price: 0 cheap (under 30 Leaves), 1 middling (under 45), 2 dear.
static func bottle_band(id: String) -> int:
	var price := int(Bottles.get_def(id).get("price", 0))
	return 0 if price < 30 else (1 if price < 45 else 2)


## Three things of the same kind and rarity as `id` (that you don't have), for the Recycler to offer. `all`: every
## candidate (to know if there are enough), not just 3 picked at random.
func recycle_offer(kind: String, id: String, all := false) -> Array:
	var pool: Array
	match kind:
		"spell":
			var rarity: String = spell(id).get("rarity", "common")
			pool = unlocked_spells.filter(func(x): return not (x in spellbook) and not db.get_spell(x).get("starter", false) \
				and not db.get_spell(x).get("hidden", false) and db.get_spell(x).get("rarity", "") == rarity)
		"artifact":
			var a := Artifacts.get_def(id)
			pool = Artifacts.ALL.filter(func(x): return x.pool == a.pool and x.tier == a.tier and x.id != id and (x.id in unlocked_artifacts or x.starter) \
				and (not (x.id in artifacts) or x.get("stack", false))).map(func(x): return x.id)
		_:
			var band := bottle_band(id)
			pool = Bottles.ALL.filter(func(b): return not b.get("no_offer", false) and b.id != id and bottle_band(b.id) == band).map(func(b): return b.id)
	if all:
		return pool
	var out := []
	pool = pool.duplicate()
	while out.size() < 3 and not pool.is_empty():
		out.append(pool.pop_at(rng.randi() % pool.size()))
	return out


## The Recycler: `give` goes onto his cart, `take` is yours.
func recycle(kind: String, give: String, take: String) -> void:
	match kind:
		"spell":
			spellbook.erase(give)
			loadout.erase(give)
			seals.erase(give)
			burdens.erase(give)
			inverted.erase(give)
			learn_spell(take)
		"artifact":
			remove_artifact(give)
			gain_artifact(take)
		_:
			var at := player.bottles.find(give)
			if at >= 0:
				player.bottles[at] = take  # (into the same slot)


## Spells that can still take a wax seal, and how many seals there is room for in all.
func waxable_spells() -> Array:
	return upgradable().filter(func(id): return not sealable(id).is_empty())


func waxable_spots() -> int:
	var n := 0
	for id in waxable_spells():
		n += maxi(0, String(spell(id).pattern).length() - MIN_WAX_COST)  # (it can be sealed down to 1 marble, no further)
	return n


## Artifacts you can give away as a toy (the Mystery Shed): not curses, not the Seed of Life.
func giftable_artifacts() -> Array:
	return artifacts.filter(func(id): return not Artifacts.is_curse(id) and not (id in ["seed_of_life", "broken_seed_of_life"]))


## A rewritten event's option: pay its Leaves (and give away the bottle at `bottle_at`, if it asks for one), roll
## one of its outcomes and do it. Returns {text (what the player reads), fight: {kind, ids?} (a fight starts),
## artifact: id (gained, to show), overflow: [bottle ids that didn't fit in your slots]}.
func event_outcome(opt: Dictionary, bottle_at := -1, spell_id := "") -> Dictionary:
	var waived := _discount_event(opt)
	amber -= int(opt.get("amber", 0)) / (2 if waived != "" else 1)
	if opt.get("pick_bottle", false) and bottle_at >= 0 and bottle_at < player.bottles.size():
		player.bottles.remove_at(bottle_at)
	var outs: Array = opt.get("outcomes", [])
	var out: Dictionary = outs[-1] if not outs.is_empty() else {}
	if opt.has("by_kind"):
		# the Overgrown Vine: the outcome follows the category of the spell you cast (you keep it)
		out = opt.by_kind.get(String(spell(spell_id).get("kind", "utility")), opt.by_kind.utility)
	elif opt.has("by_water"):
		# Climate Change: the outcome follows how many Water the spell you give has (its whole pattern, seals too)
		var sp := spell(spell_id)
		var waters := String(sp.get("full_pattern", sp.get("pattern", ""))).count("W")
		out = opt.by_water[mini(waters, opt.by_water.size() - 1)]
	else:
		var r := rng.randf()
		for o in outs:
			r -= float(o.get("chance", 1.0))
			if r < 0.0:
				out = o
				break
	var res := {"text": String(out.text), "overflow": [], "ok": String(out.get("ok", "")), "curse_card": out.get("curse_card", false)}  # ("ok": the words of the button after it)
	if waived != "":
		res.text = waived + "\n\n" + String(res.text)
		res.curse_card = false
	if out.has("then"):
		res.then = out.then  # (a page of choices comes next, under these words)
	for d in out.get("do", []):
		if waived != "" and String(d.op) in PRICE_OPS:
			continue  # (the Ticket of Discount: a price paid in something other than coins is waived)
		match String(d.op):
			"lose_spell":
				# Far from Any Road: the spell you picked burns, for good
				res.text = String(res.text).replace("{spell}", spell(spell_id).get("name", "Your spell"))
				spellbook.erase(spell_id)
				loadout.erase(spell_id)
				seals.erase(spell_id)
				burdens.erase(spell_id)
				inverted.erase(spell_id)
			"ticket":
				res.ticket = String(d.id)  # (the screen offers it: take it, or leave it)
			"bottles", "bottle_ids":
				var ids: Array = Bottles.random(rng, int(d.n)) if d.op == "bottles" else d.ids
				for b in ids:
					if not gain_bottle(b):
						res.overflow.append(b)
			"burn_next":
				burn_next += int(d.n)
			"grudge":
				due_events[String(d.event)] = int(d.n)
			"soak":
				# the Broken Bridge: a random active spell gets wet, and needs 1 more Water (at the end of its pattern)
				var c := curse("burden", "W")  # (the river: the Curse of Burden, and the Essence it adds is Water)
				if c.get("blocked", false):
					res.text = String(res.text).replace("{spell}", spell(String(c.spell)).get("name", "a spell")) + "\n\nBut your Halo shines, and the water rolls off: no curse."
				elif not c.is_empty():
					var wet: String = c.spell
					res.soaked = wet  # (the stage shows the Water flying into its card)
					res.text = String(res.text).replace("{spell}", spell(wet).name)
					res.spell = wet
				else:
					res.text = String(res.text).replace("{spell}", "a spell")
			"max_hp_pct":
				var more := int(floor(player.max_hp * float(d.pct)))
				player.max_hp += more
				player.heal(more)
				res.text = String(res.text).replace("{n}", str(more))
			"lasting_next":
				lasting_next += int(d.n)
			"skip_stone":
				# Skipping Stones: 95 % of throws skip 1 to 21 times, all as likely; the other 5 % go past that: 22, and each
				# skip after it 87 % likely (50 or more: about 1 in 1000). 20 or more and the lake's spirit gives you a common artifact.
				var n := rng.randi_range(1, 21)
				if rng.randf() < 0.05:
					n = 22
					while rng.randf() < 0.8696 and n < 101:  # (101 skips at most)
						n += 1
				if n >= 20:
					res.ok = "Thank you, lake spirit!"
					res.text = "Your stone skips %d times, all the way to the far shore! Your stone skipping was so great that it impressed the spirit of the lake. A hand of clear water rises from the surface, and offers you a gift." % n
					var pool := Artifacts.ALL.filter(func(x): return x.pool == "normal" and x.tier == "common" and (x.id in unlocked_artifacts or x.starter) and not (x.id in artifacts))
					if not pool.is_empty():
						var pick: Dictionary = pool[rng.randi() % pool.size()]
						gain_artifact(pick.id)
						res.artifact = pick.id
				else:
					var how := "Plip. It sinks at once." if n == 1 else ("Not bad at all." if n >= 12 else ("A decent throw." if n >= 6 else "A little sad, really."))
					res.text = "Your stone skips %d time%s across the water before it sinks. %s" % [n, "" if n == 1 else "s", how]
					res.again = true  # (the same choices again: another stone, or walk away)
				# the best throw ever (kept in the save, over every run): beaten, it is said ("A new personal record!")
				var sm := _notes()
				if sm != null and sm.has_method("skip_record"):
					var best := int(sm.call("skip_record"))
					if n > best:
						sm.call("set_skip_record", n)
						if best > 0:
							res.text += " A new personal record!"
			"room":
				res.room = String(d.kind)  # (the screen takes you there: a campfire, the merchant, or a boss)
			"rest_half":
				var healed := player.heal(floorf(player.max_hp * REST_HEAL * 0.5))  # (half what a campfire's rest heals, rounded down)
				res.text = String(res.text).replace("{n}", str(int(healed)))
			"blood":
				# the Wax Witch: each drop is 20% of your max HP, rounded down (the second drop from what is left)
				var lost := 0
				for k in int(d.n):
					var drop := int(floor(player.max_hp * 0.2))
					player.max_hp = maxf(1.0, player.max_hp - drop)
					lost += drop
				player.hp = minf(player.hp, player.max_hp)
				res.text = String(res.text).replace("{n}", str(lost))
			"mystery_book":
				for toy in spell_id.split(",", false):
					remove_artifact(toy)  # (the toys you gave them: their ids come in as "a,b")
				gain_artifact("mystery_book")
				res.artifact = "mystery_book"
				_unlock_found("mystery_book")
				if "summoning_bill" in spellbook and artifacts.count("mystery_book") == 3:
					res.text = String(res.text) + "\n\nAs the third Mystery Book touches the other two, their pages begin to glow, and a spell writes itself into your mind: Summoning Bill."
					res.spell = "summoning_bill"
			"damage":
				var hurt := int(d.n) if d.has("n") else rng.randi_range(int(d.min), int(d.max))
				player.take_effect(float(hurt))  # (it can kill: the screen ends the run then)
				res.text = String(res.text).replace("{n}", str(hurt))
			"heal":
				var hn := _per_element(d, spell_id)
				player.heal(float(hn))
				res.text = String(res.text).replace("{n}", str(hn))
			"max_hp":
				player.max_hp += float(d.n)
				player.heal(float(d.n))
			"amber":
				var an := _per_element(d, spell_id)
				amber += an
				res.text = String(res.text).replace("{n}", str(an))
			"artifact":
				var cursed := String(d.get("pool", "normal")) == "curse"  # (no cursed artifacts any more, 2026-11-27: a carnival one, and a curse on a spell)
				var a := Artifacts.offer(unlocked_artifacts, artifacts, rng, 1, "normal" if cursed else String(d.get("pool", "normal")))
				if not a.is_empty():
					gain_artifact(a[0].id)
					res.artifact = a[0].id
				if cursed:
					var cz := curse()
					if not cz.is_empty() and not cz.get("blocked", false):
						curse_note = "%s on %s." % [CURSE_NAMES[cz.kind], spell(String(cz.spell)).get("name", cz.spell) if cz.kind != "separation" else String(cz.fused.name)]
			"gift":
				fight_gift.append_array(d.els)  # (Essence you start your next fight with: "random" is any element)
			"learn_spell":
				var sid := _resolve_spell_id(String(d.id))
				if sid in spellbook and d.get("else", "") == "heal_full":
					player.heal(player.max_hp)
					res.text = String(out.get("text_if_owned", res.text))
				else:
					learn_spell(sid)
					res.spell = sid
			"artifact_tier":
				# a random normal artifact of that tier (another tier if none is left)
				var pool := Artifacts.ALL.filter(func(x): return x.pool == "normal" and (x.id in unlocked_artifacts or x.starter) and not (x.id in artifacts))
				var of_tier := pool.filter(func(x): return x.tier == String(d.tier))
				if of_tier.is_empty():
					of_tier = pool
				if not of_tier.is_empty():
					var pick: Dictionary = of_tier[rng.randi() % of_tier.size()]
					gain_artifact(pick.id)
					res.artifact = pick.id
			"artifact_id":
				if not (String(d.id) in artifacts):
					gain_artifact(String(d.id))
					res.artifact = String(d.id)
					_unlock_found(String(d.id))
			"fight":
				res.fight = {"kind": String(d.get("kind", "fight")), "ids": d.get("ids", [])}
				fight_gift.append_array(d.get("gift", []))
	return res


## How much an event's heal or Leaves give: `n`, or `per_element` for every Essence of the spell you picked (its whole pattern,
## seals too: the Overgrown Vine pays for the length of the spell you cast).
func _per_element(d: Dictionary, spell_id: String) -> int:
	if not d.has("per_element"):
		return int(d.n)
	var sp := spell(spell_id) if spell_id != "" else {}
	return int(d.per_element) * String(sp.get("full_pattern", sp.get("pattern", ""))).length()


## They See Me Rolling: you stopped the bear (50 Leaves, 5 damage), or stepped aside (his revenge, 3 events later).
func bear_choice(what: String) -> void:
	if what == "stop":
		amber += 50
		player.take_effect(5.0)
	elif what == "away":
		due_events["bear_revenge"] = 3


## Fisher's Fish, after the minute: 10 Leaves a big fish (8+ Essence), 6 a medium one (5-7), 4 a small one (3-5). Returns {total, text}.
func fish_reward(big: int, medium: int, small: int) -> Dictionary:
	var total := 10 * big + 6 * medium + 4 * small
	amber += total
	var text := "The old man counts the catch on his bony fingers. \"%d big fish, %d medium and %d small.\" " % [big, medium, small]
	if total > 0:
		text += "\"That's %d Leaves' worth of fish. Here, take them, you've earned them.\" He presses the Leaves into your hand, then starts on a small one, raw." % total
	else:
		text += "\"Nothing at all? Oh well.\" He goes back to staring at the water. \"Another two hundred years it is.\""
	return {"total": total, "text": text}


## The Farmer's Farm, after the shooting: 1 Leaf a goblin, 5 a hobgoblin, -2 a fairy (your Leaves never go below
## 0). Returns {total, text}: the farmer's tally.
func farm_reward(goblins: int, hobgoblins: int, fairies: int) -> Dictionary:
	var total := goblins + 5 * hobgoblins - 2 * fairies
	amber = maxi(0, amber + total)
	var count := "The farmer counts on his fingers. \"Let's see: %d goblin%s, %d hobgoblin%s and... %d fair%s.\" " % [
		goblins, "" if goblins == 1 else "s", hobgoblins, "" if hobgoblins == 1 else "s", fairies, "y" if fairies == 1 else "ies"]
	var say := ""
	if total > 0:
		say = "\"That comes to %d Leaves. You've earned every one of them.\" He presses them into your hand." % total
	elif total == 0:
		say = "\"That comes to nothing at all. Well, thank you for trying, I suppose.\""
	else:
		say = "\"That's %d Leaves you owe me, I'm afraid. The fairies' families will need them more than you.\" He holds out his hat." % -total
	if fairies == 0 and goblins + hobgoblins > 0:
		say += " \"And not a single fairy hurt. Bless you.\""
	return {"total": total, "text": count + say}


## Do what an event option says. Returns {text, fight: bool}.
func choose_event_option(opt: Dictionary) -> Dictionary:
	var waived := _discount_event(opt)
	if waived != "":
		opt = opt.duplicate()
		opt.amber = int(opt.get("amber", 0)) / 2
		for k in ["hp", "max_hp", "lose_spells", "burden"]:
			opt.erase(k)
	amber -= opt.get("amber", 0)
	player.hp -= opt.get("hp", 0)
	if opt.has("max_hp"):
		player.max_hp -= opt.max_hp
		player.hp = minf(player.hp, player.max_hp)
	var price := ""
	if opt.get("lose_spells", 0) > 0:
		price = "Gone: %s. " % ", ".join(lose_random_spells(opt.lose_spells))
	if opt.get("burden", 0) > 0:
		price = "Tangled (1 more Essence each): %s. " % ", ".join(burden_random_spells(opt.burden))
	var res := _do_event_option(opt)
	res.text = price + String(res.text)
	if waived != "":
		res.text = waived + "\n\n" + String(res.text)
	return res


## Take n random spells from your spellbook (you always keep at least one). Returns their names.
func lose_random_spells(n: int) -> Array:
	var names := []
	for k in n:
		if spellbook.size() <= 1:
			break
		var gone: String = spellbook[rng.randi() % spellbook.size()]
		names.append(spell(gone).name)
		spellbook.erase(gone)
		loadout.erase(gone)
		seals.erase(gone)
		burdens.erase(gone)
	return names


## n random spells each need 1 more Essence (a random one, added to the end of the pattern). Returns their names.
func burden_random_spells(n: int) -> Array:
	var names := []
	for k in n:
		var c := curse("burden")  # (each one the Curse of Burden, with its sigil)
		if c.is_empty():
			break
		names.append(spell(String(c.spell)).name)
	return names


func _do_event_option(opt: Dictionary) -> Dictionary:
	var n: int = opt.get("n", 0)
	match opt.do:
		"heal":
			return {"text": "You heal %d." % player.heal(n)}
		"amber":
			amber += n
			return {"text": "+%d Leaves." % n}
		"max_hp":
			player.max_hp += n
			player.hp += n
			return {"text": "+%d max HP." % n}
		"upgrade":
			var names := []
			for i in n:
				var ids := upgradable()
				if ids.is_empty():
					break
				var id: String = ids[rng.randi() % ids.size()]
				var free := sealable(id)
				seal_spell(id, free[rng.randi() % free.size()])
				names.append(spell(id).name)
			return {"text": "A purple seal: %s needs one Essence less." % (", ".join(names) if not names.is_empty() else "nothing left to upgrade")}
		"bottle":
			var got := []
			for b in Bottles.random(rng, maxi(1, n)):
				if gain_bottle(b):
					got.append(Bottles.get_def(b).name)
			if got.is_empty():
				amber += opt.get("amber", 0)
				return {"text": "Your bottle slots are full. You keep your Leaves."}
			return {"text": "You take: %s." % ", ".join(got)}
		"spell":
			var pool := unlocked_spells.filter(func(sid): return not (sid in spellbook) and db.get_spell(sid).get("rarity", "") == opt.rarity and not db.get_spell(sid).get("starter", false))
			if pool.is_empty():
				amber += opt.get("amber", 0)
				return {"text": "There was nothing left to learn. You keep your Leaves."}
			var id: String = pool[rng.randi() % pool.size()]
			learn_spell(id)
			return {"text": "You learn %s." % db.get_spell(id).name, "spell": id}  # ("spell": the screen shows its card)
		"artifact":
			var a := Artifacts.offer(unlocked_artifacts, artifacts, rng, 1, opt.get("pool", "normal"))
			if a.is_empty():
				return {"text": "It was empty."}
			gain_artifact(a[0].id)
			return {"text": "You gain %s: %s" % [a[0].name, a[0].desc]}
		"curse_amber":
			amber += n
			var c := Artifacts.offer(unlocked_artifacts, artifacts, rng, 1, "curse")
			if c.is_empty():
				return {"text": "+%d Leaves." % n}
			gain_artifact(c[0].id)
			return {"text": "+%d Leaves, and %s clings to you: %s" % [n, c[0].name, c[0].desc]}
		"gamble":
			if rng.randf() < 0.5:
				player.heal(player.max_hp)
				return {"text": "The mushrooms approve. You feel wonderful (healed to full)."}
			return {"text": "The mushrooms do not approve. Something jumps out!", "fight": true}
		"fight":
			return {"text": "It attacks!", "fight": true}
	return {"text": "You move on."}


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
		items.append({"kind": "artifact", "artifact": a, "price": PRICES.artifact_rare if a.tier == "rare" else PRICES.artifact})
	var shelf := []
	for k in 3:  # (tickets stand where the bottles stood: three different ones)
		var t := Tickets.random(rng, shelf)
		shelf.append(t)
		items.append({"kind": "ticket", "ticket": t, "price": Tickets.price(t)})
	for m in marble_offer(3):
		items.append({"kind": "marble", "marble": m, "price": PRICES.marble_carved if String(m.sym) != "" else PRICES.marble})
	items.append({"kind": "card_bag", "price": int(round(PRICES.rare * BAG_DISCOUNT))})
	items.append({"kind": "marble_bag", "price": int(round(PRICES.marble_carved * BAG_DISCOUNT))})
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
		refusal = "Your backpack is full (%d cards)." % MAX_BACKPACK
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
	var kinds: Array = CURSES.filter(func(kn): return _can_curse(kn)) if kind == "" else ([kind] if _can_curse(kind) else [])
	if kinds.is_empty():
		return {}
	var k: String = kinds[rng.randi() % kinds.size()]
	if "halo" in artifacts:  # (the Halo: the curse's scene still plays, then the halo stops it; nothing changes)
		var hpool := _active_pool().filter(func(x): return k != "burden" or String(spell(x).get("pattern", "")) != "")
		if hpool.is_empty():
			return {}
		var hk := k if not (k in ["separation", "binding", "void"]) else "fragility"
		var blocked := {"kind": hk, "spell": String(hpool[rng.randi() % hpool.size()]), "blocked": true}
		pending_curses.append(blocked)
		return blocked
	var res := {"kind": k}
	match k:
		"separation":
			var pool := spellbook.filter(func(x): return fused.has(x) and not _fused_parts(x).is_empty())
			var fid: String = pool[rng.randi() % pool.size()]
			res.fused = spell(fid)
			var parts := _unfuse(fid)
			for p in parts:
				_mark_curse(p, "separation")
			res.spell = parts[0]
			res.parts = parts
		"binding":
			var pool := spellbook.filter(func(x): return not (x in loadout) and not ("void" in curses.get(x, [])))
			var id: String = pool[rng.randi() % pool.size()]
			if loadout.size() >= active_slots():
				var out := loadout.filter(func(x): return not ("binding" in curses.get(x, [])))
				if not out.is_empty():
					loadout.erase(out[rng.randi() % out.size()])
			if loadout.size() < active_slots():
				loadout.append(id)
			_mark_curse(id, "binding")
			res.spell = id
		"void":
			var pool := loadout.filter(func(x): return not ("binding" in curses.get(x, [])))
			var id: String = pool[rng.randi() % pool.size()]
			loadout.erase(id)
			_mark_curse(id, "void")
			res.spell = id
		_:
			var pool := _active_pool()
			if k == "burden":
				pool = pool.filter(func(x): return String(spell(x).get("pattern", "")) != "")
			var id: String = pool[rng.randi() % pool.size()]
			if k == "burden":
				burdens[id] = String(burdens.get(id, "")) + (el if el != "" else Elements.random(rng))
			_mark_curse(id, k)
			res.spell = id
	pending_curses.append(res)
	return res


## A curse of kind `k` on spell `id` (the Cursed Book: one each on 3 of your active spells). The Halo stops it.
func _curse_spell(id: String, k: String) -> Dictionary:
	var res := {"kind": k, "spell": id}
	if "halo" in artifacts:
		res.blocked = true
	else:
		if k == "burden":
			burdens[id] = String(burdens.get(id, "")) + Elements.random(rng)
		_mark_curse(id, k)
	pending_curses.append(res)
	return res


func _active_pool() -> Array:
	return loadout.duplicate() if not loadout.is_empty() else spellbook.duplicate()


func _can_curse(k: String) -> bool:
	match k:
		"separation":
			return spellbook.any(func(x): return fused.has(x) and not _fused_parts(x).is_empty())
		"binding":
			return spellbook.any(func(x): return not (x in loadout) and not ("void" in curses.get(x, [])))
		"void":
			return loadout.size() > 1 and loadout.any(func(x): return not ("binding" in curses.get(x, [])))
		"burden":
			return _active_pool().any(func(x): return String(spell(x).get("pattern", "")) != "")
	return not _active_pool().is_empty()


func _mark_curse(id: String, k: String) -> void:
	var cs: Array = curses.get(id, [])
	cs.append(k)
	curses[id] = cs


## The two spells a fused one was made from (by id; an older fusion only knew their names).
func _fused_parts(fid: String) -> Array:
	var f: Dictionary = fused.get(fid, {})
	if f.has("fused_ids"):
		return f.fused_ids.filter(func(x): return not db.get_spell(String(x)).is_empty())
	var out := []
	for nm in f.get("fused_from", []):
		for sp in db.all_spells:
			if sp.name == nm:
				out.append(sp.id)
				break
	return out if out.size() == 2 else []


## Undo a fusion: the fused spell is gone, its two spells are back (in the active row if it was there and there is room).
func _unfuse(fid: String) -> Array:
	var parts := _fused_parts(fid)
	var was_active := fid in loadout
	var at := loadout.find(fid)
	spellbook.erase(fid)
	loadout.erase(fid)
	fused.erase(fid)
	seals.erase(fid)
	for p in parts:
		if not (p in spellbook):
			spellbook.append(p)
	if was_active:
		for p in parts:
			if loadout.size() < active_slots() and not (p in loadout):
				loadout.insert(clampi(at, 0, loadout.size()), p)
				at += 1
	return parts


## Loadout editing (before each encounter).
func toggle_active(id: String) -> bool:
	refusal = ""
	if id in loadout:
		if "binding" in curses.get(id, []):
			refusal = "Curse of Binding: %s can't leave your active row." % spell(id).name
			return false
		if backpack().size() >= MAX_BACKPACK:
			refusal = "Your backpack is full (%d cards)." % MAX_BACKPACK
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
	var cs: Array = curses.get(id, [])
	if cs.is_empty():
		return false
	var k: String = kind if kind != "" and kind in cs else String(cs[0])
	cs.erase(k)
	if cs.is_empty():
		curses.erase(id)
	else:
		curses[id] = cs
	if k == "burden":
		var b := String(burdens.get(id, ""))
		if b.length() <= 1:
			burdens.erase(id)
		else:
			burdens[id] = b.substr(0, b.length() - 1)
	return true


## Your spells that carry a curse.
func cursed_spells() -> Array:
	return spellbook.filter(func(id): return not (curses.get(id, []) as Array).is_empty())


## Cards that can still go up a level (the Ticket of Upgrade).
func upgradable_cards() -> Array:
	return spellbook.filter(func(id): return MarbleCards.has(id) and int(card_levels.get(id, 0)) < 2)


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


## Plain (uncarved) marbles of your bag, by their index in it.
func plain_marbles() -> Array:
	var out := []
	for i in marble_bag.size():
		if String(marble_bag[i].get("sym", "")) == "":
			out.append(i)
	return out
