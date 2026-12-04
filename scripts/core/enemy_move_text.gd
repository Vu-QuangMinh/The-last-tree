class_name EnemyMoveText
extends RefCounted
## Plain-English descriptions for EnemyDefs move dictionaries (extracted from enemy_defs.gd).


static func describe_move(m: Dictionary, bonus := 0, full := false) -> String:
	var E := EnemyDefs.E
	var s := ""
	match m.kind:
		"attack":
			var n: int = m.n + bonus
			s = "Attack %d" % n if m.get("hits", 1) == 1 else "Attack %d×%d" % [n, m.hits]
		"armor":
			s = "Armour its next Essence (the first one not armoured yet)" if m.pos < 0 else "Armour its %s Essence" % ["1st", "2nd", "3rd", "4th"][mini(m.pos, 3)]
			if m.get("who", "self") == "random":
				s = "Armour 1 Essence of one of them, at random"
		"mend":
			var el: String = "random Essence" if m.el == "random" else ("Essence" if m.el == "own" else Elements.NAMES[m.el])
			s = "Mend +%d %s%s" % [m.n, el, {"self": "", "ally": " on an ally", "all": " on every enemy", "weakest": " on the most hurt of them", "random_hurt": " on one of them at random (a hurt one first)", "samurai": " on the Samurai"}[m.get("who", "self")]]
		"shuffle":
			s = "Shuffle its Essence"
		"silence":
			var many: int = m.get("n", 1)
			s = "Silence %s (%d turn%s)" % ["ALL your spells" if m.get("all", false) else ("one of your spells" if many == 1 else "%d of your spells" % many), m.turns, "" if m.turns == 1 else "s"]
		"invert_spells":
			s = "Invert %d of your spell%s (a spell becomes an anti-spell, an anti-spell a spell)" % [m.n, "" if m.n == 1 else "s"]
			if full:
				s += ". A spell turned anti gives it 1 Essence of its pattern; one turned back gains 1 random Essence"
		"invoke":
			s = "Cast %s, then convert" % m.get("spell", "a spell")
			if full:
				s = "Cast %s and every spell your chant contains, then the first Essence of each of his spells becomes Any (they get easier to set off)" % m.get("spell", "the spell he chose")
		"cleanse_self":
			s = "Cleanse all its debuffs"
		"bottle":
			s = "Give the Samurai a bottle: cleanse him, and he is Impervious for a turn (no status can be put on him)"
		"deflect":
			s = "Deflect: this turn your Release can't touch %s (your spells still work)" % ("him or his Retainer" if m.get("pair", false) else "it")
		"drain_essence":
			s = "You lose %d random Essence from your bag" % m.n
		"hammer_spell":
			s = "Hammer the spell closest to breaking (3 hits break a spell for the fight; a spell with Durability loses 1 per hit)"
		"stunned":
			s = "Knocked out: back next turn"
		"grow_thorns":
			s = "Gain %d Thorns (your Release hitting it hurts you that much)" % int(m.n)
		"revive":
			s = "Resurrected in %d turn%s" % [int(m.left), "" if int(m.left) == 1 else "s"]
		"fireball":
			s = "Spit a Fireball: it hovers, and explodes next turn for %d" % (int(m.n) + bonus)
		"fireball_blast":
			s = "The Fireball explodes"
		"charge":
			if not full and int(m.get("left", 1)) == 0:
				s = "Fires at the end of this turn"
			elif full and m.has("n"):
				s = "Charge for %d turns (an hourglass), then hit for %d. While it charges, every spell of its own colour you cast (white: spells, black: anti-spells) raises the hit by 5 (one of the other colour does nothing to it)" % [int(m.get("turns", 3)), m.n]
			elif full:
				s = ""
			else:
				s = "Charging: %d turn%s left" % [m.left, "" if m.left == 1 else "s"]
		"ignite_spell":
			if m.get("until_cast", false):
				s = "Ignite a spell (it stays Ignited until you cast it, then deals %d damage, more if it is lit again; Shield stops it)" % Fight.IGNITE_DAMAGE
			elif m.get("all", false):
				s = "Burst: Ignite ALL your spells for your next turn (casting one burns you for %d)" % Fight.IGNITE_DAMAGE
			else:
				s = "Ignite one of your spells for your next turn (casting it burns you for %d)" % Fight.IGNITE_DAMAGE
		"stun":
			s = "Stun you: your next turn is skipped (you still get your Essence)"
		"lock":
			s = "Lock %s of your spells (%d symbols)" % ["another" if m.get("other", false) else "one", m.len]
		"steal":
			s = "Steal %d of your Essence" % m.n
		"blind":
			s = "Blind you for the rest of the fight: what comes out of the slot machine shows only \"?\"" if m.get("fight", false) else "Blind you (%d turn%s): what comes out of the slot machine shows only \"?\"" % [int(m.get("turns", 1)), "" if int(m.get("turns", 1)) == 1 else "s"]
		"burn":
			s = "Burn you (%d)" % m.n
		"guard":
			s = "Guard: the Necromancer behind it can't be touched"
		"resurrect":
			s = "Raise the skeleton again, with 3 Essence"
		"summon_clock":
			s = "Calls a Sentinel in %d turn%s" % [m.n, "" if int(m.n) == 1 else "s"]
		"grounded":
			s = "Stunned: it skips its action"
		"take_off":
			s = "Take off: it flies back up into the air (your chant can't hit it there)"
		"recharge":
			s = "Recharging: it stuns itself for a turn"
		"dormant":
			s = "Dormant: it does nothing until it is down to 12 Essence, or for 3 turns"
		"glow":
			s = "Shines brighter: at 0 it stuns you (clock: %d)" % m.n
		"freeze":
			s = "Freeze %d of your Essence" % m.n
		"empower":
			s = "Might +%d" % m.n + {"random": " one of them, at random", "samurai": " the Samurai", "all": " every enemy"}.get(m.get("who", "self"), "")
		"summon":
			if m.has("name"):  # (a summon that names what it calls: the Bramble Matron's own hedges)
				s = "Call back %d %s" % [m.n, m.name]
			elif m.has("list"):
				s = "Call %d %s%s" % [m.n, E[m.list[0]].name, "" if m.n == 1 else "s"]
			elif m.has("ids"):
				s = "Call %d of: %s" % [m.n, ", ".join(m.ids.map(func(x): return E[x].name))]
			else:
				s = "Call %d %s" % [m.n, E[m.id].name] if m.has("id") else "Call %d random small slime%s" % [m.n, "" if m.n == 1 else "s"]
		"steal_spell":
			s = "Steal one of your spells (at random) and wrap it in a cocoon: break the cocoon to get it back"
		"hold":
			s = "Nothing: it just hangs there"
		"play":
			s = "He plays on. When the piece ends, you die"
		"toll":
			s = "Burden: your next chant holds at most %d Essence (the slots after it are stone)" % PlayerState.TOLL_CAP
		"vulnerable":
			s = "Make you Vulnerable %d (you take 50%% more damage)" % int(m.n)
		"wall_attack":
			s = "Each wall attacks for %d%s" % [m.n + bonus, (" × %d hits" % m.hits) if m.get("hits", 1) > 1 else ""]
		"regrow":
			s = "Regrow her %s wall" % ("left" if m.get("side", "L") == "L" else "right")
		"sing":
			s = "Sing: Might +1 (her and her walls hit 1 harder)"
		"brittle":
			s = "Brittle %d: the Shield you gain is 50%% smaller" % m.turns
	if m.has("also"):
		s += " + " + describe_move(m.also, bonus, full)
	if m.has("name"):
		s = "%s: %s" % [m.name, s]  # (a named move: the Dragon's Slap, Thrash, Bite...)
	return s
