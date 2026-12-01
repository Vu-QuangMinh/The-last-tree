extends SceneTree
## Smoke test of the real UI, once per theme, no screenshots: keepsake -> map -> a fight (begun early, then won) -> rewards -> map again.
## Fails (exit 1) on any engine/script error or when a step does not end where it should.
##   godot --path . --position 6000,0 --no-focus --audio-driver Dummy --script res://tools/smoke_flow.gd [-- theme ...]


func _init() -> void:
	var far := 0  # (its window goes past the right edge of every monitor: the user's screens stay untouched)
	for sc in DisplayServer.get_screen_count():
		far = maxi(far, DisplayServer.screen_get_position(sc).x + DisplayServer.screen_get_size(sc).x)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_position(Vector2i(far + 200, 0))
	await process_frame
	create_timer(600.0).timeout.connect(func(): quit(2))
	var impl = load("res://tools/smoke_flow_impl.gd").new()
	await impl.run(self)
