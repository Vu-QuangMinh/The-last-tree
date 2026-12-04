extends SceneTree
## Frame costs on the main screens (idle fight, a card cast, an enemy attack, the map): CPU process time, draw calls,
## nodes, and which nodes run _process / redraw every frame.
## Usage (windowed, off screen): godot --path . --position 6000,0 --no-focus --audio-driver Dummy -s tools/perf_probe.gd


func _init() -> void:
	create_timer(120.0).timeout.connect(quit)
	await process_frame
	await load("res://tools/perf_probe_impl.gd").new().run(self)
	quit()
