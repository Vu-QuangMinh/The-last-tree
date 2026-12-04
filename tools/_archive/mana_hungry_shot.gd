extends SceneTree
## Pictures of the test "mana hungry_1": enemy moves as anti-spell cards over them, in a few real fights.
## Usage (windowed, off screen): godot --path . --position -3000,0 --no-focus --audio-driver Dummy -s tools/mana_hungry_shot.gd -- <out_dir>


func _init() -> void:
	create_timer(200.0).timeout.connect(quit)
	await process_frame
	var impl = load("res://tools/mana_hungry_shot_impl.gd").new()
	await impl.run(self)
	quit()
