extends SceneTree
## Hovering an enemy (real mouse moves): its puppet, its HP, its intent bubble; with no status and with some.


func _init() -> void:
	create_timer(120.0).timeout.connect(quit)
	await process_frame
	await load("res://tools/hover_probe_impl.gd").new().run(self)
	quit()
