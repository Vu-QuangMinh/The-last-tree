extends SceneTree
## The Farmer's Farm: entrance, shooting, tally: godot --path . --position 6000,0 --no-focus --audio-driver Dummy -s tools/farm_shot.gd -- <out folder>
var impl


func _init() -> void:
	create_timer(120.0).timeout.connect(quit)
	await process_frame
	impl = load("res://tools/farm_shot_impl.gd").new()
	await impl.run(self)
