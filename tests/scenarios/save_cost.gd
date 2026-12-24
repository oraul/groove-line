extends RefCounted
## Prints how long saving takes for a colony of about 2000 buildings.

func setup(main: Node) -> void:
	World.seen.fill(1)
	World.terrain.fill(World.T.GROUND)
	World.deposits.clear()
	for y in 40:
		for x in 50:
			var b := World.place("belt", World.start_cell + Vector2i(x + 4, y - 20), 0, 0, true)
			if b != null:
				b.data["items"] = [["iron_ore", 0.8, 0, 0.0], ["iron_ore", 0.4, 0, 0.0]]
	var t0 := Time.get_ticks_usec()
	main.save_game()
	print("SAVE %d buildings: %.1f ms, %d KB" % [World.buildings.size(), (Time.get_ticks_usec() - t0) / 1000.0, FileAccess.get_file_as_bytes(main.SAVE_PATH).size() / 1024])
	DirAccess.remove_absolute(main.SAVE_PATH)
