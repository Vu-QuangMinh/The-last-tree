# Behind the Curtain: rules for Claude

- Reply in Vietnamese (also set globally).
- Art pipeline: `assets/New/_Source/Fight UI.pdf` -> `python tools/export_fight_ui.py` -> `assets/New/...` (layout of `assets/`: see `assets/README.md`; exporters write through `tools/asset_paths.py`) (see `docs/art_progress.md`). Godot: `C:\Program Files\Godot\Godot.exe`; new `class_name` files need `--headless --editor --quit` once; warnings are errors (`project.godot` `[debug] gdscript/warnings/* = 2`, so `check_scripts` and `--check-only` fail on an unused variable / parameter, a shadowed name, an incompatible ternary...; only `unused_signal` stays a warning because `Events` is a signal bus); tests: `--headless --script res://tests/run_tests.gd`.
- **When the user chats "Kết thúc phiên làm việc" ("end the work session"), do all of this at once:**
  1. Commit the work (exclude `project.godot` when it only differs by line endings, the `_Source` folders under `assets/` and other untracked scratch files; end the message with the Co-Authored-By line).
  2. Record what was done in `docs/changelog/<YYYY-MM>_art.md` (new entry on top, create the month's file if missing) and what is still waiting in `docs/art_progress.md`, and update the memory notes if something non-obvious was learned.
  3. Push to the user's fork branch: `git push origin Banana-Fork`.
  Then reply with a short report: the commit, what was recorded, what is still pending.
- Vu-QuangMinh also commits to this repo from an older copy and has dropped the user's work in merges before: after a pull, compare against the last commit by sonvtbatdan.
- Two people (and their Claude sessions) work here. Something that looks "lost in a merge" may be a deliberate design change by the other side: check the settled rules below and ask before restoring an older version. (Commit d661230 re-added auto-cast, the picture card, painted artifact slots, the green-cross Mend icon and the Chant button's dark base strip; all five had been removed on purpose and were taken out again.)

## Settled game rules (don't "restore" older versions of these)

- **No spell casts itself.** After Chant, every awake spell waits for the player's click, even one with nothing to aim at (shield, heal, a lone enemy). No `_auto_cast`.
- **No Release (2026-11-22, the user).** After the Chant you cast the awake cards; the turn ends by itself when they are all cast (or the chant woke none), or when you press Pass (E). The Release button is gone (`Fight.no_release`, set by `MarbleBridge`; the old rules keep it only for the old tests). There is no Undo: a cast card can't be taken back; right-click or Esc puts back a *selected* card (arrow / crosshair) before it's cast.
- **Spell cards have no picture.** Classic layout: name banner on top, pattern orbs under it, coloured rules text, and no rarity or category words: Rare and Legendary cards get ONE green / gold metal corner plate at the top-left only, inside the wood, off the iron rim (`SpellCard.RarityCorners`, 2026-11-11), Commons none (2026-11-08). The card tooltip only explains its keywords (none: no tooltip); artifact tooltips are the name in its rarity colour (white / green / orange, red cursed) plus what it does. Wax seals on sealed orbs; anti-spells use the dark holo look; a fused anti-spell shows its two patterns as two rows.
- **Artifact slots**: no painted box, just a faint outline (72 px in fights, 56 px in the top bar).
- **Mend intent**: a red heart with a green up-arrow (`MendIcon`), never a "+" sign.
- **Chant button**: the amber face only, without the art's dark base strip.

- **Dialogue boxes** (an event's story, a boss's talk, the merchant) all use ONE plain cream board, `UiTheme.dialogue_board()` (nine-patch of `UI/Panels/dialogue_board_cream.png`), with dark ink (`UiTheme.BOARD_INK`); the red `dialogue_panel` is only the fallback when the theme has no cream board (2026-11-11).

## Code map (read this before grepping)

- `scripts/core/` = game logic, no UI: `fight.gd` (turn/spell resolution, 2k lines), `run_state.gd` (run progress, rewards), `enemy_defs.gd`/`enemy_state.gd`, `player_state.gd`, `spell_db.gd` (+ `docs/spells.xlsx`, `tools/dump_spells.gd`), `artifacts.gd`, `bottles.gd`, `map_gen.gd`/`map_events.gd`, `chant.gd`.
- `scripts/ui/fight_screen.gd` (1.6k lines) is the fight screen's state, `_ready` and public API; its code lives in five helpers it owns, each `extends RefCounted` and reaching the screen through `scr.`: `fight_anim.gd` (animations and effects), `fight_hud.gd` (building / fitting the HUD, refresh), `fight_input.gd` (chant building, casting, choosers, drags), `fight_machine.gd` (the Essence machine, tube, tray), `fight_talk.gd` (talk before a fight, the Pianist's scenes). Moved code is unchanged; a call from another file to a moved name goes through a one-line forwarder at the end of `fight_screen.gd`. Find a function with `grep -n "func _name" scripts/ui/fight_*.gd`, read by function. Other screens: `map_screen`, `campfire_screen`, `shop_screen`, `fuse_screen`, `loadout_screen`, `settings_screen`, `tutorial_screen`.
- Look & theme: `ui_skin.gd` (art lookup, null when art is missing), `ui_theme.gd`, `backdrop.gd`/`backdrop_fx.gd`, `puppet_stage.gd` (+ generated `puppet_layout.gd`), `spell_card.gd`, `creature.gd`, `enemy_view.gd`, `spell_fx.gd`, `vfx.gd`.
- Layout editors (Test mode): F5 enemy ropes/size (`data/enemy_ropes.json`), F6 in an event (`data/event_layout_overrides.json`) and F6 in the Merchant shop (`ShopScreen._edit_*`, `data/shop_layout_overrides.json`: shelf, slots, all artifacts / all bottles size). These data files are the user's own placing: never delete. Keys are InputMap actions `dev_*` in `project.godot`; they only work outside exported builds (`UiSkin.dev_keys()`). The F6 shop editor is off while the true cart exists (see next line).
- Merchant shop (2026-11-11): when `Cart_true_empty.png` exists the shop is the TRUE CART: all goods (4 cards, 3 bottles, candle, soup, 3 artifacts) lie on it, children of `ShopScreen._cart_items` in picture px (slots = `TC_*` constants). Overview: the cart glows as one object under the mouse; click zooms the camera (stage + world scaled together, `_cam_apply`), merchant flipped; zoomed: click an item buys, price boxes under each, hover info board on the canopy (`_cart_info_update`), Back + coin frame top-left. Tests: `tools/shop_cart_flow.gd` (uses `ShopScreen.test_mouse`).
- Debts and plans: `docs/audit_2026-11-12.md`, `docs/plan_dot1_don_kho.md`, `docs/plan_dot2_chuan_chung.md`.
- `scripts/main.gd` is the screen flow; the "?" events live in `event_flow.gd` (`EventFlow`) and Test mode / room test / rope editor in `test_flow.gd` (`TestFlow`), same `main.` pattern; `class_name Main`. The core never looks the save up itself: `BossTalk.store` and `RunState.default_store` are set by `main.gd`.
- Autoloads: `audio.gd`, `save_manager.gd` (settings: theme / font / show_hotkeys), `game_data.gd`, `events.gd`. Entry: `scenes/main.tscn` + `scripts/main.gd`.
- Themes picked in Settings: `puppet`, `new_ui`, `newui2` (NewUI Ver2, 2026-11-10: New UI HUD, art in `assets/Puppet/UI/NewUiV2/` found first by `UiSkin.path_of`), `hud2` (Puppet HUD ver 2) and `minhhud` (MinhHUD, 2026-11-10: `Hud2Layout.minh`, art `assets/Puppet/UI/MinhHUD/`, see `docs/art_progress.md`); the last three share the New UI HUD code path (`NewUiLayout.use`). Settings offers `OPTIONS = ["puppet", "new_ui", "newui2", "hud2", "minhhud"]`; art roots are `UiSkin.roots()` = Puppet, New, Global (Puppet first) for every option, or New, Global only while a tool has called `set_theme("new")` (a tools-only id); Default/Cirus were dropped, an old save naming them opens as `puppet` (`theme_id()`). `UiSkin.is_circus()` is just `is_puppet()` (Puppet kept the layout first made for Cirus). Art is in `assets/{Global,New,Puppet}/`: see `assets/README.md`.

## Testing the game while the user is working: silent and out of the way

- Anything that only reads data or logic runs `--headless` (no window, no sound): `Godot.exe --headless --path . --script res://tools/<x>.gd`. A script run with `-s` / `--script` is also muted by the `Audio` autoload, so a test can never be heard.
- A test that needs real rendering (screenshots) uses a window: `--position 6000,0 --no-focus --audio-driver Dummy` (off screen, not focused, dummy sound driver), `Window` never topmost, closed at the end of the script (`quit()`), killed by its own PID only; a tool script always ends with `quit()` and starts a `create_timer(60..240).timeout.connect(quit)` guard so an error cannot leave a window hanging.
- Never touch the user's Godot editor or its game window.

## Verify (pick the cheapest that proves the change)

1. Parse: `"C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tools/check_scripts.gd`. New `class_name` file -> run `--headless --editor --quit` once first. Untyped `:=` from a Variant is an error.
2. Logic: `--headless --script res://tests/run_tests.gd` (the only runner; it also fails a test that raises an engine error). Whole-UI smoke on every theme: `tools/smoke_flow.gd` (see README).
3. Visual: `tools/shots.gd` / `tools/puppet_fight_shot.gd` (windowed; `SHOT_THEME=new|puppet`). Per global rules start it hidden/off-screen, kill only the PID you started, never the user's editor. A still shot cannot show tweens, sfx or shaders: say so.
4. Real flow bugs: drive the actual screen functions (see `tools/ui_playtest.gd`, `stage_flow_test.gd`), not an isolated widget.

## Traps

- Lambdas copy captured locals: re-read state inside the callback.
- `HFlowContainer` fights hand-placed children: use a plain `Control`.
- Edit `.gd` with the Edit tool or Python (UTF-8); PowerShell Get/Set-Content turns it into mojibake.
- Art exporters (`tools/export_*.py`) are slow (~100 s) and silently drop a piece when a PDF label is renamed: read their log.

## Art generation
- Every NEW asset is generated on a flat pure magenta background (#FF00FF) (user rule 2026-11-30; before that black, earlier white): the `*_style.txt` files in `assets/` say so and also say the subject has no magenta; keep it in any new style file or prompt. Clean the pink edge afterwards (`tools/clean_pink.py`). (Old pictures were made on white or black; `cut_ball` / `cut_light` in `tools/import_puppet_ui.py` are for white subjects on white.)

