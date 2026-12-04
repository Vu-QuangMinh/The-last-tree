extends SceneTree
## The run's first two fights, 100 times each, played by the scripted player of tools/act1_sim_impl.gd (the user 2026-12-03):
## fight 1 with the starting cards; fight 2 after a won fight 1 (its HP carried over) with one random attack card added.
## Headless: godot --headless --path . --audio-driver Dummy --script res://tools/first_fights_sim.gd


func _init() -> void:
	create_timer(300.0).timeout.connect(quit)
	await process_frame
	await load("res://tools/first_fights_sim_impl.gd").new().run(self)
	quit()
