extends "res://tests/scenarios/sides_common.gd"
## The outline of a smelter (above) and a refinery and manufacturer (below) at each facing.

var ghosts := Ghosts.new()


func setup(main: Node) -> void:
	plain(main, 0.62)
	for f in 4:
		var x := -4.5 + 3.0 * f
		ghosts.add(main, "smelter", x - 4.0, -x - 4.0, f)
		ghosts.add(main, "refinery", x, -x, f)
		ghosts.add(main, "manufacturer", x + 4.5, -x + 4.5, f)
	main.view.overlay_painters.append(ghosts.paint)
	main.set_meta("keep", self)
