extends SceneTree
## An event's entrance (props growing / dropping in): -- <out folder> <event id>: godot --path . --position 6000,0 --no-focus --audio-driver Dummy -s tools/event_enter_shot.gd -- <out folder>
var impl


func _init() -> void:
	create_timer(120.0).timeout.connect(quit)
	await process_frame
	impl = load("res://tools/event_enter_shot_impl.gd").new()
	await impl.run(self)
