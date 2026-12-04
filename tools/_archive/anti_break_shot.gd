extends SceneTree
## Frames of an anti-spell being matched, broken by the chant, and of a big move being cast (test mana hungry_1).
## godot --path . --position 6000,0 --no-focus --audio-driver Dummy -s tools/anti_break_shot.gd -- <out_dir>


func _init() -> void:
	create_timer(150.0).timeout.connect(quit)
	await process_frame
	var impl = load("res://tools/anti_break_shot_impl.gd").new()
	await impl.run(self)
	quit()
