extends "res://tests/scenarios/fix_common.gd"
## A smelter on its way to another place. --bad: over the belt, where it does not fit; --copy: a copy of it instead.


func setup(main: Node) -> void:
	ground(main)
	var s := line(false)
	Sim.step(300)
	main.hud.alerts.clear()
	if main.args.has("copy"):
		main.hud.start_copy(s)
		return
	main.hud.start_move(s)
	main.hud.tool_rotate()
	main.hud.tool_move(s.centre() + (Vector2(3, 0) if main.args.has("bad") else Vector2(1, 4)))
