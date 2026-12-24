extends "res://tests/scenarios/sides_common.gd"
## Shared pieces for the scenarios about honest cards, swaps and working at night. --night, --turn=N


static func ground(main: Node, zoom: float = 1.0) -> void:
	plain(main, zoom, int(main.args.get("turn", "0")))
	Sim.sys("coach").collapsed = true


## Call it last: the clock goes on to the middle of the night.
static func night(main: Node) -> void:
	var weather := Sim.sys("weather")
	if main.args.has("night"):
		while not weather.is_night():
			Sim.time += 1.0
		Sim.time += 25.0


## A miner and a smelter on a belt that leads to a store.
static func line(full: bool) -> Building:
	var m := put("miner", -5, 0, 0)
	for x in range(-4, -1):
		put("belt", x, 0)
	var s := put("smelter", -1, 0)
	Sim.sys("machines").set_recipe(s, "iron_ingot")
	for x in range(0, 5):
		put("belt", x, 0)
	var box := put("container", 5, 0)
	if full:
		box.inv = {"iron_ingot": int(box.def["capacity"])}
	m.data["item"] = "iron_ore"
	return s
