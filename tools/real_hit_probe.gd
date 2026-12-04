extends SceneTree
## A real Spark cast on a puppet (chant, click the card): the hit's swing, then a killing cast: godot --path . --position 6000,0 --no-focus --audio-driver Dummy -s tools/real_hit_probe.gd -- <out dir>


func _init() -> void:
	create_timer(150.0).timeout.connect(quit)
	await process_frame
	var impl = load("res://tools/real_hit_probe_impl.gd").new()
	await impl.run(self)
	quit()
