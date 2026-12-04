extends SceneTree
## Frames of enemies' attacks and moves (EnemyFx, FightAnim._foe_strike / _foe_self / _foe_hex) in real marble fights.
## Usage (windowed, off screen): godot --path . --position 6000,0 --no-focus --audio-driver Dummy -s tools/enemy_fx_shot.gd -- <out_dir> [id:what,...]
## what: a number (an attack of that much damage) or a move kind (block, heal, power, summon, burn, weak...).


func _init() -> void:
	create_timer(300.0).timeout.connect(quit)
	await process_frame
	await load("res://tools/enemy_fx_shot_impl.gd").new().run(self)
	quit()
