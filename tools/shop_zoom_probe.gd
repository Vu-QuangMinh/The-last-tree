extends SceneTree
## The shop's zoom after the shop is built again while zoomed in (back from a card choice): the stage must come back to its rest.


func _init() -> void:
	create_timer(120.0).timeout.connect(quit)
	await process_frame
	await load("res://tools/shop_zoom_probe_impl.gd").new().run(self)
	quit()
