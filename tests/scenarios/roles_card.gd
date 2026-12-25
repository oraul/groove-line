extends "res://tests/scenarios/roles_common.gd"
## The card of an astronaut: role and gear. --choose opens the five roles, --slot=pack a slot, --story the other
## side with a nickname, --low scrolls down, --owner with an instrument of their own.


func setup(main: Node) -> void:
	var crew := roles(main)
	World.place("locker", World.start_cell + Vector2i(3, -3), 0, 0, true)
	Depot.give("carry_frame", 2)
	Depot.give("tool_belt", 1)
	Depot.give("trail_boots", 1)
	Sim.running = false
	var who: Object = crew.astronauts[1]
	who.skills["hauling"] = 8.3
	who.gear = {"pack": "carry_frame", "suit": "trail_boots"}
	who.changed()
	if main.args.has("owner"):
		who.owns = {"item": "violin", "day": 1}
		who.life["favourite"] = "violin"
	crew.roles.tick()
	main.hud.alerts.clear()
	main.hud.select_astronaut(who)
	var panel: Control = main.hud.card._person
	if main.args.has("choose"):
		panel._role.toggle()
	if main.args.has("slot"):
		panel._gear.toggle(main.args["slot"])
	if main.args.has("story"):
		panel.show_side("story")
	if main.args.has("low"):
		await _scroll(main)


func _scroll(main: Node) -> void:
	var bar: ScrollContainer = main.hud.card._scroll
	for i in 60:
		await main.get_tree().process_frame
		bar.scroll_vertical = 5000
