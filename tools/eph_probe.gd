extends SceneTree
## Ludwig's Inspiration is Ephemeral: cast once, then gone from the run when the fight ends.
func _init() -> void:
	await process_frame
	await load("res://tools/eph_probe_impl.gd").new().run()
	quit()
