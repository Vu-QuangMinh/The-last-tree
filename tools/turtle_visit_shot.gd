extends SceneTree
## The Flying Turtle's visit at the start of the next fight: godot --path . --position 6000,0 --no-focus --audio-driver Dummy -s tools/turtle_visit_shot.gd -- <out folder>
var impl


func _init() -> void:
	create_timer(120.0).timeout.connect(quit)
	await process_frame
	impl = load("res://tools/turtle_visit_shot_impl.gd").new()
	await impl.run(self)
