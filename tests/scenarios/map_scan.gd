extends RefCounted
## The start of a new game with two scans just made: rings on the ground.

func setup(main: Node) -> void:
	World.flags["scanner"] = true
	main.view.set_zoom(0.6)
	Sim.sys("explore").scan_at(World.start_cell, "iron_ore")
	await main.get_tree().create_timer(0.8).timeout
	Sim.sys("explore").scan_at(World.start_cell, "water")
