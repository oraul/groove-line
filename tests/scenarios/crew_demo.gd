extends RefCounted
## Astronauts at work: building, carrying, hopping a low piece, thirsty, collapsed, and a grave.

const Nav := preload("res://src/systems/crew/nav.gd")


func setup(main: Node) -> void:
	var crew := Sim.sys("crew")
	var o := World.start_cell + Vector2i(0, 14)
	for y in range(-14, 15):
		for x in range(-14, 15):
			var c := o + Vector2i(x, y)
			World.terrain[World.idx(c)] = World.T.GROUND
			World.decor.erase(c)
			World.deposits.erase(c)
	World.reveal(o, 14)
	main.view.reload()
	Defs.add_item("t_plate", {"name": "Plate", "shape": "plate", "color": Color("a9b2bc")})
	Defs.add_item("t_ore", {"name": "Ore", "shape": "ore", "color": Color("c9783c")})
	Defs.add_building("t_store", {"class": "storage", "height": "low", "sprite": "barrels", "capacity": 100})
	Defs.add_building("t_big", {"class": "deco", "sprite": "machine_generatorLarge", "size": Vector2i(2, 2), "build_time": 60.0})
	Defs.add_building("t_low", {"class": "deco", "height": "low", "sprite": "rail"})
	Defs.add_building("t_machine", {"class": "deco", "sprite": "machine_generator"})
	World.place("t_big", o + Vector2i(-1, -4))
	World.place("t_store", o + Vector2i(3, -3), 0, 0, true)
	World.place("t_machine", o + Vector2i(-4, 0), 0, 0, true)
	for y in range(-1, 5):
		World.place("t_low", o + Vector2i(1, y), 1, 0, true)
	crew.astronauts.clear()
	crew.graves.append({"cell": o + Vector2i(-3, 3), "name": "Test"})
	var spots := [Vector2i(-2, -3), Vector2i(0, -2), Vector2i(-6, 1), Vector2i(-1, 1), Vector2i(-1, 4), Vector2i(4, 2), Vector2i(4, 0), Vector2i(-4, -2)]
	for s in spots:
		crew.spawn(o + s)
	var a: Array = crew.astronauts
	a[2].carry = {"t_ore": 4}
	a[3].state = "thirsty"
	a[3].water = 0.15
	a[4].water = 0.0
	a[7].food = 0.12
	crew.selected = a[5]
	# Two of them cross the low pieces.
	crew.send_to(a[5], o + Vector2i(-1, 2))
	crew.send_to(a[6], o + Vector2i(-1, 0))
	crew.send_to(a[2], o + Vector2i(-2, 1))
	main.view.set_focus(Vector2(o))
	main.view.set_zoom(float(main.args.get("zoom", "0.9")))
	main.view.turn(int(main.args.get("rot", "0")))
	if main.args.has("care"):
		_care(crew, o)


## Someone landing, someone carried to a medical bay, someone asleep, someone on a platform.
func _care(crew: Node, o: Vector2i) -> void:
	Defs.add_building("t_medbay", {"class": "medbay", "sprite": "hangar_smallB", "size": Vector2i(2, 2)})
	Defs.add_building("t_stairs", {"class": "stairs", "sprite": "stairs", "sprite_turn": 2})
	Defs.add_building("t_platform", {"class": "platform", "height": "floor", "sprite": "platform_center"})
	World.place("t_medbay", o + Vector2i(4, 5), 0, 0, true)
	World.place("t_stairs", o + Vector2i(-6, -5), 0, 0, true)
	for x in 3:
		World.place("t_platform", o + Vector2i(-5 + x, -5), 0, 1, true)
	var a: Array = crew.astronauts
	World.flags["rescue"] = true
	a[7].put_at(Nav.node(o + Vector2i(-7, -5)))
	crew.send_to(a[7], o + Vector2i(-3, -5), 1)
	crew.send_to(a[0], o + Vector2i(-4, -5), 1)
	a[6].awake = Sim.DAY
	a[6].busy = 20.0
	a[6].job = {"kind": "sleep", "steps": [{"do": "wait", "t": 20.0}]}
	crew.spawn(o + Vector2i(5, 1)).landing = 4.0
