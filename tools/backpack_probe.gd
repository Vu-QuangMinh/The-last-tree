extends SceneTree
## The backpack button clicked for real (a mouse event at its place) on the map, in the shop and in an event; then a card moved in it.


func _init() -> void:
	create_timer(150.0).timeout.connect(quit)
	await process_frame
	await load("res://tools/backpack_probe_impl.gd").new().run(self)
	quit()
