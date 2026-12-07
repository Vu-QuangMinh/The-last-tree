extends SceneTree
## The arcade score screen (ScoreTally) as it counts: godot --path . --position 6000,0 --no-focus --audio-driver Dummy -s tools/score_tally_shot.gd -- <out folder>
var impl


func _init() -> void:
	create_timer(90.0).timeout.connect(quit)
	await process_frame
	impl = load("res://tools/score_tally_shot_impl.gd").new()
	await impl.run(self)
