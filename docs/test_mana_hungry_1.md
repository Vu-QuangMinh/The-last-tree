# Test "mana hungry_1" (2026-11-29)

An experiment on the marble fights. **To revert: set `MarblesFight.mana_hungry_1 = false`** (one line in
`scripts/marbles/marbles_fight.gd`). Every change of the test is behind that switch; with it off the game is as before.
To remove the test for good, delete `scripts/marbles/mana_hungry.gd` and everything marked `mana hungry_1` (search for
`mana_hungry_1` / `ManaHungry`).

## The rules

1. **Numbers:** enemies deal 20% less damage per hit (rounded, at least 1) and have 20% more HP
   (`ManaHungry.DMG_MULT`, `ManaHungry.HP_MULT`, applied after the Act 1 changes).
2. **Only the big moves are anti-spells** (changed the same day: at first every enemy move was one, with a 3-5
   marble pattern; the user kept it for the big moves only). Normal moves keep their intent bubble and can't be
   cancelled.
3. **Big moves:** a negative card as big as your own cards, right on top of the enemy's head, its intention spelled
   out. Significant enemies (elites, bosses, and hard-pool enemies not met in easy or medium fights) also
   charge one big move (big heal, power up, summon or big hit): a 5-marble pattern, going off after 2-3 of their turns
   ("In 3 turns: ..." on the card, counting down each turn, then "NEXT TURN: ..."). While it charges the enemy does
   nothing else (no other intent; its normal moves go on where they were afterwards); cancelled, it does nothing that
   turn. Chant its pattern and it
   is cancelled; after it goes off or is cancelled it rests 2 enemy turns, then charges again. A Stunned enemy's charge
   doesn't tick. The list is `ManaHungry.BIG`; any other significant enemy gets a "Crushing Blow" (2.5x its hardest
   hit, at least 10, 3 turns).

4. **The user's own Act 1 set** (2026-11-29), `ManaHungry.ENEMY`: HP, moves and big moves (with "turns" and "len",
   the pattern's length) exactly as the user gave them, no -20% / +20% on those. See docs/enemy_moves.md. New kinds:
   the Slimelord's slime call (only with no slime about, each try a marble shorter down to 2), the Matron's Overgrowth
   (locks on your cards: `MarblesFight.locks`, broken by chanting the lock's 2 marbles), every enemy's Shield.
   The Wizard has no big move: his spells show as anti-spell cards (2 a turn, 3 from half HP, 3 marbles).
   **Not behind the switch:** the Greenseer is named the Slimelord and comes alone in Act 1's hard pool
   (`scripts/core/enemy_defs.gd`); turn the switch off and he is the old Greenseer's moves under the new name.

5. **Patterns say what the move does** (`ManaHungry.pattern_for`): damage and Burn are Fire, healing and Shield
   Water, debuffs, summoning and the rest Air. Every pattern has one marble of each colour (easier to match), and the
   extra marbles go to the move's element(s); a 3-marble one leads with its element. The order is mixed, fixed per
   move. The Wizard's spells too.

6. **No heal at full HP:** an enemy whose move is a heal, with nobody on its side hurt, does its next move instead;
   a big heal waits to charge until someone is hurt.

**Not behind the switch (kept either way):** intentions are revealed Into the Breach style
(`FightAnim._reveal_intents`, `EnemyView.reveal`): nothing shows before the fight; then, left to right, each enemy
whose intention is new lights up (the others dim) and comes up with it; again at each new turn, only for the ones
that changed.

7. **The cards in play** (2026-11-29): while you build the chant, an anti-spell card lights its orbs as your own cards
   do; a full match puts a faint red X and a veil over it (`SpellCard.set_doomed`, `FightAnim._light_anti`). Chanted,
   the matching marbles fly at it one at a time, each to its orb, then it shatters into pieces that fall on the stage
   and fade (`FightAnim._break_anti` / `_shatter_anti`). A big move that goes off is cast from its card with the look of
   your own spells for what it does: strike, Burn, curse, heal, shield... (`FightAnim._anti_cast`, the "casts" event
   carries `do`). Frames: `tools/anti_break_shot.gd`.

Moves with no card: the Wizard's own spells and the Yin Yang Charge (they already have orb patterns), taking off,
the Pianist's play/clock, holding.

## Where

- `scripts/marbles/mana_hungry.gd`: the rules' data and words (patterns, lengths, names, card text, big moves).
- `scripts/marbles/marbles_fight.gd`: the switch; `_spawn_def` (numbers, big move), `_plan` (the pattern),
  `_cancel_intents` (the chant cancels), `_after_act` (the big move goes off), `snap` (the cards for the screen),
  `hp_of`.
- `scripts/marbles/stage_fight.gd`: the `_after_act` hook (empty).
- `scripts/marbles/marble_bridge.gd`: the "anti" meta on each enemy.
- `scripts/ui/enemy_view.gd`: `_refresh_anti` (the big move's card over the enemy's head; a cancelled card fizzles
  away).
- Tests: `test_mana_hungry_normal_moves_plain`, `test_mana_hungry_big_move` (tests/test_fight.gd). Pictures:
  `tools/mana_hungry_shot.gd`.
