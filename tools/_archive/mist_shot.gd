extends SceneTree
## Frames of the heal / shield mist on the HP bar (CardFx.heal_mist / shield_mist), for judging by eye.
## Usage (windowed, off screen): godot --path . --position -3000,0 --no-focus --audio-driver Dummy -s tools/mist_shot.gd -- <out_dir>


func _init() -> void:
	create_timer(120.0).timeout.connect(quit)
	await process_frame
	var impl = load("res://tools/mist_shot_impl.gd").new()
	await impl.run(self)
	quit()
