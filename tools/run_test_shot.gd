extends SceneTree
## Test mode Run test: start, jump to a far fight: godot --path . --position 6000,0 --no-focus --audio-driver Dummy -s tools/run_test_shot.gd -- <out folder>
var impl


func _init() -> void:
	create_timer(120.0).timeout.connect(quit)
	await process_frame
	impl = load("res://tools/run_test_shot_impl.gd").new()
	await impl.run(self)
