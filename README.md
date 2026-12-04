# Behind the Curtain

A Godot 4.6 chanting roguelite (GL Compatibility renderer, also exported to the web). Three acts on a branching map, one encounter at a time, first person, enemies in front of you like puppets on a stage. Enemies' HP is a row of Fire, Water and Wind; you chant elements to break those rows and wake your spells.

## Play

Open the folder in Godot 4.6 and press F5, or:

```
"C:\Program Files\Godot\Godot.exe" --path .
```

### The loop (the settled rules: see CLAUDE.md before changing any of them)
1. Draw marbles (Fire, Water, Wind, plain or carved) into your bag, build a chant (up to 10 slots), and press **Chant**. Every active card whose pattern appears in the chant wakes up.
2. **No spell casts itself.** Click each awake card to cast it (targeted cards ask for a target). Right-click / Esc puts back a *selected* card before it is cast; a cast card cannot be taken back.
3. When all awake cards are cast — or when you press **Pass** (`E`) — the enemies act.

Cards are Common, Rare, or Legendary (with level 0/1/2 upgrades and campfire fusion). Elites drop artifacts, fights drop Carnival Tickets and marbles/cards, and bosses drop Legendary cards & relics and talk before the fight.

## Project layout
| Path | What |
|---|---|
| `scripts/core/` | Pure rules, no UI (`RefCounted`): `fight.gd`, `chant.gd`, `run_state.gd` (`run_fusions/events/curses`), `enemy_defs.gd` (`enemy_move_text.gd`), `enemy_state.gd`, `player_state.gd`, `spell_db.gd`, `artifacts.gd`, `bottles.gd`, `tickets.gd`, `map_gen.gd`, `map_events.gd`, `boss_talk.gd`, `matador_lore.gd`, `fuse_rules.gd`, `combat_log.gd` |
| `scripts/marbles/` | Marbles combat & progression mode (`marbles_run.gd`, `stage_fight.gd`, `marbles_fight.gd`, `marble_card_fx.gd`, `marble_damage.gd`, `marble_cards.gd`, `marble_items.gd`, `marble_bridge.gd`, `marble_view.gd`, `mana_hungry.gd`) |
| `scripts/ui/` | Built in code (`scenes/main.tscn` is the only scene), organized into 10 subfolders: `theme/`, `fight/`, `screens/`, `events/`, `stage/`, `rigs/`, `cards/`, `fx/`, `widgets/`, `dev/` |
| `scripts/autoload/` | `Events` (signal bus), `GameData` (spell DB), `SaveManager` (`user://save.json` + `save_run.txt`), `Audio` |
| `data/` | `HP_spell_new.json`, `spells.json`, `pianist_notes.json`, `fusion_names.json`, plus hand-placed layouts (`enemy_ropes.json`, `event_layout_overrides.json`, `shop_layout_overrides.json`, `shop_cart_layout.json`): never delete |
| `assets/` | `Global/` shared, `New/` and `Puppet/` per theme, same shape inside: see `assets/README.md` |
| `tools/` | Active Godot verification/QA scripts (`check_scripts.gd`, `smoke_flow.gd`, `perf_probe.gd`, etc.) and Python asset/import pipelines (`optimize_imports.py`, `export_*.py`); historical one-off scripts live in `tools/_archive/` |
| `tests/` | Headless unit tests (`tests/run_tests.gd`, 261 tests) |
| `docs/` | `art_progress.md`, `changelog/`, design notes, and archived legacy data (`docs/_archive/`) |

## Verify a change (cheapest first)
```
# every script parses (warnings are errors: project.godot [debug])
"C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tools/check_scripts.gd
# unit tests (-- filter narrows to tests whose "file:name" contains it)
"C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/run_tests.gd
# smoke: keepsake -> map -> fight -> win -> rewards -> map on both active themes (new_ui, carnival)
"C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tools/smoke_flow.gd
# performance benchmark (fight idle, card cast, enemy attack, map)
"C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tools/perf_probe.gd
# texture import optimizer (mipmaps, VRAM compression, size_limit, orphan pruning)
python tools/optimize_imports.py --dry-run
```
After adding a `class_name` file or new art, run the editor once headless so Godot imports it: `--headless --editor --quit`.

## Working here
Two people commit to this repo. Read `CLAUDE.md` first: the settled rules, the code map, what is locked and what is free, and the end-of-session routine. `docs/audit_2026-11-12.md` lists the known debts and the plan to pay them.
