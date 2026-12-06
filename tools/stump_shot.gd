extends SceneTree
## The Hollow Stump on its stage, throwing a marble in: godot --path . --position 6000,0 --no-focus --audio-driver Dummy -s tools/stump_shot.gd -- <out folder>
var impl


func _init() -> void:
	create_timer(120.0).timeout.connect(quit)
	await process_frame
	impl = load("res://tools/stump_shot_impl.gd").new()
	await impl.run(self)
