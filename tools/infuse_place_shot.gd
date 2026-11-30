extends SceneTree
## An infused marble being placed in a real marble fight (MarbleBridge._place_pending -> FightInput._placer).
## Usage (windowed, off screen): godot --path . --position 6000,0 --no-focus --audio-driver Dummy -s tools/infuse_place_shot.gd -- <out_dir>


func _init() -> void:
	create_timer(90.0).timeout.connect(quit)
	await process_frame
	await load("res://tools/infuse_place_shot_impl.gd").new().run(self)
	quit()
