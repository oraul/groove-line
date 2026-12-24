extends RefCounted
## Shared pieces for the scenarios and tests of discoveries and events.


static func frames(main: Node, n: int = 4) -> void:
	for i in n:
		await main.get_tree().process_frame


## The nth site of a kind.
static func nth(type: String, n: int = 0) -> Dictionary:
	for s in Sim.sys("finds").sites:
		if s["type"] == type:
			if n == 0:
				return s
			n -= 1
	return {}


## Lifts the shadow around a site and looks at it.
static func look_at(main: Node, s: Dictionary, zoom: float = 0.8) -> void:
	World.reveal(s["cell"], 13.0)
	main.view.set_zoom(zoom)
	main.view.set_focus(Vector2(s["cell"]))


## Puts an astronaut next to a site and lets them look around.
static func visit(s: Dictionary, who: int = 0) -> void:
	var a: Object = Sim.sys("crew").astronauts[who]
	World.reveal(s["cell"], 9.0)
	a.put_at(World.idx(s["stand"]))
	Sim.sys("finds").investigate(s["id"], a)
	Sim.step(60)


static func parts() -> void:
	for item in ["iron_plate", "copper_plate", "steel_plate", "iron_rod", "motor", "meal", "bell"]:
		preload("res://tests/play/depot.gd").give(item, 40)
