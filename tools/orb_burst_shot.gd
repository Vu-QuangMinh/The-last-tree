extends SceneTree
## The Shorten screen and its exploding orb, frame by frame: godot --path . --position 6000,0 --no-focus --audio-driver Dummy -s tools/orb_burst_shot.gd -- <out folder>
var impl


func _init() -> void:
	create_timer(90.0).timeout.connect(quit)
	await process_frame
	impl = load("res://tools/orb_burst_shot_impl.gd").new()
	await impl.run(self)
