extends RefCounted
## A loop of track with a branch, two stations, a tank station, two trains and a rover.
## Options: --rot=N turns the view, --zoom=Z, --at=x,y moves the camera.

func setup(main: Node) -> void:
	Defs.add_building("t_track", {"class": "track", "height": "low"})
	Defs.add_building("t_station", {"class": "station", "size": Vector2i(2, 1), "capacity": 100, "params": {"cargo": "solid", "stores": true},
		"sprite": "platform_long", "sprite_turn": 1, "sprite_scale": 1.05,
		"ports": [{"io": "in", "kind": "belt", "cell": Vector2i(0, 0), "dir": 3}, {"io": "out", "kind": "belt", "cell": Vector2i(1, 0), "dir": 3}]})
	Defs.add_building("t_tanks", {"class": "station", "size": Vector2i(2, 1), "capacity": 200, "params": {"cargo": "fluid", "stores": true},
		"sprite": "platform_long", "sprite_turn": 1, "sprite_scale": 1.05, "tint": Color("90c8ff"),
		"ports": [{"io": "in", "kind": "pipe", "cell": Vector2i(0, 0), "dir": 3}, {"io": "out", "kind": "pipe", "cell": Vector2i(1, 0), "dir": 3}]})
	Defs.add_building("t_bay", {"class": "rover_bay", "size": Vector2i(2, 2), "sprite": "hangar_smallA", "sprite_scale": 0.95, "tint": Color("c8b0a0")})
	Defs.add_item("t_plate", {"name": "Plate", "color": Color("aeb8c2"), "shape": "plate"})
	Defs.add_item("t_nut", {"name": "Nut", "color": Color("d98a4a"), "shape": "ingot"})
	Defs.add_item("t_oil", {"name": "Oil", "color": Color("4a3040"), "shape": "drop", "fluid": true})
	for id in World.buildings.keys():
		World.remove(World.buildings[id], false)
	World.deposits.clear()
	World.decor.clear()
	World.terrain.fill(World.T.GROUND)
	World.seen.fill(1)
	main.view.reload()
	var crew := Sim.sys("crew")
	if crew != null:
		crew.astronauts.clear()
	var o := World.start_cell
	for x in range(-5, 6):
		_track(o + Vector2i(x, -4))
		_track(o + Vector2i(x, 4))
	for y in range(-3, 4):
		_track(o + Vector2i(-5, y))
		_track(o + Vector2i(5, y))
	for x in range(-9, -5):
		_track(o + Vector2i(x, 0))
	World.place("t_track", o + Vector2i(0, 0), 0, 0, true)
	for x in range(2, 5):
		World.place("t_track", o + Vector2i(x, 1))
	var a := World.place("t_station", o + Vector2i(-1, -5), 0, 0, true)
	var b := World.place("t_station", o + Vector2i(0, 5), 2, 0, true)
	var c := World.place("t_tanks", o + Vector2i(-3, 5), 2, 0, true)
	var d := World.place("t_tanks", o + Vector2i(-9, -1), 0, 0, true)
	World.insert(a, "t_plate", 60)
	World.insert(a, "t_nut", 40)
	World.insert(c, "t_oil", 100)
	var trains := Sim.sys("trains")
	trains.set_mode(b, "unload")
	trains.set_mode(d, "unload")
	trains.add_train(a, true)
	trains.add_train(c, true)
	var bay := World.place("t_bay", o + Vector2i(-2, -1), 0, 0, true)
	trains.do_action(bay, "scout_east")
	Sim.step(int(main.args.get("steps", "10")))
	for s in [a, b, c, d, bay]:
		print(trains.describe(s).replace("\n", " "))
	main.view.set_focus(Vector2(o))
	if main.args.has("at"):
		main.view.set_focus(Vector2(o + World.unpack(main.args["at"])))
	main.view.set_zoom(float(main.args.get("zoom", "0.75")))
	main.view.turn(int(main.args.get("rot", "0")))


func _track(c: Vector2i) -> void:
	World.place("t_track", c, 0, 0, true)
