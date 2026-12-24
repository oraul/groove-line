extends "res://tests/scenarios/coach_common.gd"
## The coach after the first shipment, with its line about the tower. --food: food runs low.


func setup(main: Node) -> void:
	reach("2.1")
	var progress := Sim.sys("progress")
	var coach := Sim.sys("coach")
	read_all(coach)
	var facts: Object = coach._facts
	World.place("elevator", facts.free_spot("elevator", facts.home(), 5), 0, 0, true)
	var k := World.place("kitchen", facts.free_spot("kitchen", facts.home()), 0, 0, true)
	k.recipe = "meal"
	progress.section = 1
	progress.stage = "build"
	if main.args.has("food"):
		hub().inv.erase("ration")
		World.stock_add("ration", 4)
	else:
		World.stock_add("ration", 90)
	World.stock_add("drinking_water", 80)
	coach._guide.shown = {"try:splitter": 999.0, "try:dish": 999.0, "try:medbay": 999.0}
	await frames(main)
