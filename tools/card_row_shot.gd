extends SceneTree
## The fight's row of spell cards with 5 and with 8 cards: godot --path . --position 6000,0 --no-focus --audio-driver Dummy -s tools/card_row_shot.gd -- <out_dir> [theme]


func _init() -> void:
	create_timer(90).timeout.connect(quit)
	var far := 0  # (off every monitor: never on the user's screens)
	for sc in DisplayServer.get_screen_count():
		far = maxi(far, DisplayServer.screen_get_position(sc).x + DisplayServer.screen_get_size(sc).x)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_position(Vector2i(far + 200, 0))
	await process_frame
	var impl = load("res://tools/card_row_shot_impl.gd").new()
	await impl.run(self)
