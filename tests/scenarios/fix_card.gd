extends "res://tests/scenarios/fix_common.gd"
## The card of a smelter. --state=full: its belt leads to a full store; hungry: nothing reaches it; none: no recipe.


func setup(main: Node) -> void:
	ground(main)
	var state: String = main.args.get("state", "work")
	var s := line(state == "full")
	if state == "none":
		s.recipe = ""
	if state == "hungry":
		World.remove(World.object_at(O + Vector2i(-3, 0)), false)
	Sim.step(900)
	Sim.set_speed(0)
	main.hud.select_building(s)
	if main.args.has("list"):
		main.hud.card.show_recipes()
	night(main)
