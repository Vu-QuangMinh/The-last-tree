# Behind the Curtain: rules for Claude

- Reply in Vietnamese (also set globally).
- Art pipeline: `assets/New/_Source/Fight UI.pdf` -> `python tools/export_fight_ui.py` -> `assets/New/...` (layout of `assets/`: see `assets/README.md`; exporters write through `tools/asset_paths.py`) (see `docs/art_progress.md`). Godot: `C:\Program Files\Godot\Godot.exe`; new `class_name` files need `--headless --editor --quit` once; warnings are errors (`project.godot` `[debug] gdscript/warnings/* = 2`, so `check_scripts` and `--check-only` fail on an unused variable / parameter, a shadowed name, an incompatible ternary...; only `unused_signal` stays a warning because `Events` is a signal bus); tests: `--headless --script res://tests/run_tests.gd`.
- **When the user chats "Kết thúc phiên làm việc" ("end the work session"), do all of this at once:**
  1. Commit the work (exclude `project.godot` when it only differs by line endings, the `_Source` folders under `assets/` and other untracked scratch files; end the message with the Co-Authored-By line).
  2. Record what was done in `docs/changelog/<YYYY-MM>_art.md` (new entry on top, create the month's file if missing) and what is still waiting in `docs/art_progress.md`, and update the memory notes if something non-obvious was learned.
  3. Push to the user's fork branch: `git push origin Banana-V2` (the user's branch since 2026-12; Banana-Fork is old).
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
- **VFX Test & Procedural Glow VFX (`VfxTestScreen`, `EnergyPillar`, `ProjectileVfx`, `ExplosionVfx`, `LightningVfx`, 2026-12-06)**:
  - Dev Mode button `"VFX Test"` sits directly below `"SFX Test"` in `MenuScreen._dev_column()`.
  - 3-column layout: Left = scrollable categorized VFX list (18 presets: 1–5 `EnergyPillar`, 6–12 `ProjectileVfx`, 13–15 `ExplosionVfx`, 16–18 `LightningVfx`; must scale to ~50 VFX — **never add a "Show All" button**), Center = single preview stage (`Dark`/`Stage`/`Light` BG + `Replay`), Right = dynamic per-VFX-family live parameter sliders (**no Save button** — dragging sliders updates real-time and auto-saves via 0.15s debounce + flush on `drag_ended`/switch/exit through `EnergyPillar`'s shared store to `data/vfx_pillar_params.json`, with a `Reset` button).
  - Visual & `gl_compatibility` rules: no 2D HDR, so use dual-layer `ColorRect` shaders (`blend_mix` dark backing + `blend_add` 3-tier fake-HDR glow, cached in `static var`) + soft additive `_draw()` particles. **No top/bottom elliptical discs/caps** (feather all outer boundaries smoothly with `smoothstep` + radial vignette so no rectangular `ColorRect` edges ever show). **All particles, streaks, and edges must be soft** using layered/stretched/rotated `Vfx.glow_tex()` (never hard-edged `draw_line()` / `draw_circle()` or sharp unfeathered cutoffs).

## Code map (read this before grepping)

- `scripts/core/` = game logic, no UI (`RefCounted`): `fight.gd` (turn/spell resolution), `run_state.gd` (run progress, rewards) + `run_fusions.gd`, `run_events.gd`, `run_curses.gd`; `enemy_defs.gd` + `enemy_move_text.gd` + `enemy_state.gd`; `player_state.gd`, `spell_db.gd` (+ `docs/spells.xlsx`, `tools/dump_spells.gd`), `artifacts.gd`, `bottles.gd`, `tickets.gd`, `map_gen.gd`, `map_events.gd`, `matador_lore.gd`, `boss_talk.gd`, `chant.gd`, `combat_log.gd`.
- `scripts/marbles/` = Marbles combat & progression mode (`marbles_run.gd`, `stage_fight.gd`, `marbles_fight.gd` + `marble_card_fx.gd`, `marble_damage.gd`, `marble_cards.gd`, `marble_items.gd`, `marble_bridge.gd`, `marble_view.gd`, `mana_hungry.gd`).
- `scripts/ui/` is organized into 10 semantic subfolders (all built in code; `scenes/main.tscn` is the only scene):
  - `theme/`: `ui_skin.gd`, `ui_theme.gd`, `keywords.gd`, `keyword_text.gd`, `letter_metrics.gd`, `new_ui_layout.gd`, `puppet_layout.gd`, `puppet_top_hud.gd`, `carnival_art.gd`
  - `fight/`: `fight_screen.gd` + its helpers `fight_hud.gd`, `fight_anim.gd` (`fight_card_anim.gd`, `fight_boss_anim.gd`), `fight_input.gd` (`fight_choosers.gd`), `fight_machine.gd`, `fight_talk.gd`, `fight_wait.gd`, `carnival_hud.gd`, `enemy_view.gd`, `enemy_hp_bar.gd`, `enemy_info.gd`, `slot_machine.gd`, `puppet_slot_machine.gd`, `chant_drag.gd`
  - `screens/`: `menu_screen.gd`, `menu_actors.gd`, `map_screen.gd`, `map_board.gd`, `shop_screen.gd` (`shop_cart_editor.gd`), `campfire_screen.gd` (`campfire_layout/flame/hot/sparks`), `fuse_screen.gd`, `seal_screen.gd`, `choice_screen.gd`, `codex_screen.gd`, `loadout_screen.gd`, `bottle_swap_screen.gd`, `message_screen.gd`, `pause_menu.gd`
  - `events/`: `event_stage.gd` (`event_camp_fuse.gd`, `event_layout_editor.gd`), `bear_roll_scene.gd`, `matador_scene.gd`, `fish_game.gd`, `farm_game.gd`
  - `stage/`: `puppet_stage.gd`, `stage_curtains.gd`, `stage_light.gd`, `stage_lights.gd`, `backdrop.gd`, `backdrop_fx.gd`, `bramble_stage.gd`, `handyman_stage.gd`, `hedge_wall.gd`, `rope_rig.gd`, `puppet_shadow.gd`
  - `rigs/`: `creature.gd`, `bug_hunter_rig/layout`, `dragon_rig/layout`, `handyman_rig`, `pianist_rig/back_rig/song`, `retainer_rig/layout`, `samurai_rig/layout`
  - `cards/`: `spell_card.gd`, `card_badge/pip/split`, `artifact_card/bar/badge`, `curse_sigil/scene`, `trinity_scene.gd`
  - `fx/`: `vfx.gd`, `energy_pillar.gd`, `projectile_vfx.gd`, `explosion_vfx.gd`, `lightning_vfx.gd`, `card_fx.gd` (`card_fx_primitives/families/powers/specials`), `spell_fx.gd`, `enemy_fx.gd`, `vfx_atmos.gd` (what an enemy blow leaves: GPU sparks/smoke, bending shockwave, Light2D, scorch; one row per style in `LOOK`), `impact_fx.gd`, `show_fx.gd`, `orphan_fx.gd`, `juice.gd`, `comet.gd`, `crescent_slash.gd`, `saber_slash.gd`, `soft_beam.gd`, `dust_cloud.gd`, `shard_burst.gd`, `puppet_shatter.gd`, `paint_splash.gd`, `crack_overlay.gd`, `bottle_vapor.gd`, `orbit_spark.gd`, `boost_line.gd`
  - `widgets/`: `aim_cursor.gd`, `amber_counter.gd`, `attack_path.gd`, `backpack_button.gd`, `bottle_chip.gd`, `danger_vignette.gd`, `element_icon.gd`, `fps_counter.gd`, `hourglass.gd`, `hover_board.gd`, `hp_bar.gd`, `hud_bar.gd`, `ink.gd`, `intent_chip.gd`, `mend_icon.gd`, `pick_overlay.gd`, `scaled_box.gd`, `scroll_thumb.gd`, `status_info.gd`, `ticket_bar/offer/view`, `tip_panel.gd`, `toasts.gd`, `wiggle.gd`, `win_banner.gd`, `wings_icon.gd`, `wood_cursor.gd`
  - `dev/`: `settings_screen.gd`, `font_edit_screen.gd`, `music_edit_screen.gd`, `sfx_test_screen.gd`, `vfx_test_screen.gd`, `test_mode_screen.gd`, `rope_editor.gd`, `text_inspector.gd`
- Layout editors (Test mode): F5 enemy ropes/size (`data/enemy_ropes.json`), F6 in an event (`EventLayoutEditor`, `data/event_layout_overrides.json`), F6 on the zoomed Merchant cart (`ShopCartEditor`, `data/shop_cart_layout.json`), and Dev Mode VFX Test live slider tuning (`data/vfx_pillar_params.json`, redirect `EnergyPillar.params_file` in tests). These data files (and `data/shop_layout_overrides.json`) are the user's own placing/tuning: never delete. Keys are InputMap actions `dev_*` in `project.godot`; they only work outside exported builds (`UiSkin.dev_keys()`).
- Merchant shop (2026-11-11): when `Cart_true_empty.png` exists the shop is the TRUE CART: all goods (4 cards, 3 bottles, candle, soup, 3 artifacts) lie on it, children of `ShopScreen._cart_items` in picture px (slots = `TC_*` constants). Overview: the cart glows as one object under the mouse; click zooms the camera (stage + world scaled together, `_cam_apply`), merchant flipped; zoomed: click an item buys, price boxes under each, hover info board on the canopy (`_cart_info_update`), Back + coin frame top-left. Tests: `tools/shop_cart_flow.gd` (uses `ShopScreen.test_mouse`).
- `scripts/main.gd` is the screen flow; helpers follow the `m.` pattern: `event_flow.gd` (`EventFlow`), `reward_flow.gd` (`RewardFlow`), `ticket_flow.gd` (`TicketFlow`), `test_flow.gd` (`TestFlow`), `tooltip_pin.gd` (`TooltipPin`). The core never looks the save up itself: `BossTalk.store`, `RunState.default_store`, and `MatadorLore.store` are set by `main.gd`.
- Autoloads: `audio.gd`, `save_manager.gd` (settings: theme / font / show_hotkeys), `game_data.gd`, `events.gd`. Entry: `scenes/main.tscn` + `scripts/main.gd`.
- Active themes in Settings (`UiSkin.OPTIONS = ["new_ui", "carnival"]`): `new_ui` (New UI HUD via `NewUiLayout`) and `carnival` (Carnival console via `CarnivalHud` + `CarnivalArt`). Art roots are `UiSkin.roots()` = Puppet, New, Global (Puppet first) for both options, or New, Global only while a tool has called `set_theme("new")` (a tools-only id). Old theme ids in saved configs fall back to `new_ui`. Art is in `assets/{Global,New,Puppet}/`: see `assets/README.md`; run `python tools/optimize_imports.py` after importing new large PNGs to configure mipmaps/VRAM compression/size limits without modifying source PNGs on disk.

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
- `UiTheme.heading()` / `UiTheme.label()` attaches a `minimum_size_changed` listener (`hg` metadata) that resets `font_color` whenever `.text` changes; call `.remove_meta("hg")` on labels whose colour changes dynamically (e.g. Dark/Light preview titles).

## Art generation
- Every NEW asset is generated on a flat pure magenta background (#FF00FF) (user rule 2026-11-30; before that black, earlier white): the `*_style.txt` files in `assets/` say so and also say the subject has no magenta; keep it in any new style file or prompt. Clean the pink edge afterwards (`tools/clean_pink.py`). (Old pictures were made on white or black; `cut_ball` / `cut_light` in `tools/import_puppet_ui.py` are for white subjects on white.)

