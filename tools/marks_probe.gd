extends SceneTree
## Stage stains, a held card's edge, an enemy's attack path, splinters: godot --path . --position 6000,0 --no-focus --audio-driver Dummy -s tools/marks_probe.gd -- <out dir>


func _init() -> void:
	create_timer(170.0).timeout.connect(quit)
	await process_frame
	var impl = load("res://tools/marks_probe_impl.gd").new()
	await impl.run(self)
	quit()
