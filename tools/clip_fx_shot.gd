extends SceneTree
## Screenshots of every ShowFx effect (the clip effects lab): godot --path . --position 6000,0 --no-focus --audio-driver Dummy -s tools/clip_fx_shot.gd -- <out dir>


func _init() -> void:
	create_timer(180.0).timeout.connect(quit)
	await process_frame
	var impl = load("res://tools/clip_fx_shot_impl.gd").new()
	await impl.run(self)
	quit()
