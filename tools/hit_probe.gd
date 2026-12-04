extends SceneTree
## Logs where a puppet is, frame by frame, after a hit (and saves frames): godot --path . --position 6000,0 --no-focus --audio-driver Dummy -s tools/hit_probe.gd -- <out dir> [enemy id]


func _init() -> void:
	create_timer(120.0).timeout.connect(quit)
	await process_frame
	var impl = load("res://tools/hit_probe_impl.gd").new()
	await impl.run(self)
	quit()
