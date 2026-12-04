extends SceneTree
## The map's backpack, then a fight's arrival (props let down / popping up): godot --path . --position 6000,0 --no-focus --audio-driver Dummy -s tools/arrive_shot.gd -- <out dir>


func _init() -> void:
	create_timer(150.0).timeout.connect(quit)
	await process_frame
	var impl = load("res://tools/arrive_shot_impl.gd").new()
	await impl.run(self)
	quit()
