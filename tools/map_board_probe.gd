extends SceneTree
## The board map opening: a frame every 0.3 s for 5 s and the frame times (for the lag and the missing lines).
## Usage (windowed, off screen): godot --path . --position 6000,0 --no-focus --audio-driver Dummy -s tools/map_board_probe.gd -- <out_dir>


func _init() -> void:
	create_timer(90.0).timeout.connect(quit)
	await process_frame
	await load("res://tools/map_board_probe_impl.gd").new().run(self)
	quit()
