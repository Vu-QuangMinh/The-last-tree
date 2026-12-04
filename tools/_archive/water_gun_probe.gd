extends SceneTree
## Water Gun cast for real (chant W W F, click the card) at a bear: frames of the gather, the lob and the splash; then a kill.


func _init() -> void:
	create_timer(150.0).timeout.connect(quit)
	await process_frame
	await load("res://tools/water_gun_probe_impl.gd").new().run(self)
	quit()
