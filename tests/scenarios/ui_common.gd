extends RefCounted
## Shared pieces for the interface scenarios: a small base and stand-ins for systems that may be absent.

const O := Vector2i(150, 150)


class Walker extends RefCounted:
	var name: String
	var pos: Vector2
	var level: int = 0
	var alive: bool = true
	var food: float = 1.0
	var water: float = 1.0
	var state: String = "fine"
	var job_text: String = ""

	func _init(n: String, p: Vector2, f: float, w: float, s: String, j: String) -> void:
		name = n; pos = p; food = f; water = w; state = s; job_text = j; alive = s != "dead"


class Crew extends Node:
	var selected: Object = null
	var sent: Array = []
	var astronauts: Array = [
		Walker.new("Ana", Vector2(148.0, 153.0), 0.9, 0.8, "fine", "Carrying iron plates to the smelter"),
		Walker.new("Bo", Vector2(152.0, 154.0), 0.6, 0.15, "thirsty", "Going to the canteen"),
		Walker.new("Chidi", Vector2(146.0, 151.0), 0.05, 0.4, "collapsed", "Needs help"),
		Walker.new("Dee", Vector2(155.0, 156.0), 0.0, 0.0, "dead", ""),
	]

	func beds() -> int:
		return 4

	func astronaut_near(c: Vector2, r: float) -> Object:
		for a in astronauts:
			if a.pos.distance_to(c) <= r:
				return a
		return null

	func send_to(a: Object, c: Vector2i) -> void:
		sent.append([a, c])

	func site_status(_b: Building) -> String:
		return "Ana is bringing parts."

	func collect_draw(view: WorldView, out: Array) -> void:
		for a in astronauts:
			if a.alive:
				view.add_sprite(out, a.pos, 0.0, "astronautA", 1)


class Explore extends Node:
	var pings: Array = []

	func scannable() -> Array:
		return ["iron_ore", "copper_ore", "limestone"]

	func scan(_a: Object, item: String) -> void:
		for c in [Vector2i(170, 150), Vector2i(150, 172), Vector2i(130, 128)]:
			pings.append({"cell": c, "item": item, "born": Sim.time})


class Power extends Node:
	func summary() -> Dictionary:
		return {"gen": 120.0, "use": 135.0, "stored": 0.0}


class Progress extends Node:
	signal game_won()

	func available() -> Array:
		return ["0.2"]

	var collecting: String = ""

	func can_collect(_id: String) -> Dictionary:
		return {"ok": true, "reason": ""}

	func collect(id: String) -> bool:
		collecting = id
		return true

	func stop_collecting() -> void:
		collecting = ""

	func delivered(id: String) -> Dictionary:
		return {"iron_ore": 4} if id == collecting else {}

	func missing(id: String) -> Dictionary:
		var out: Dictionary = Defs.milestones[id]["cost"].duplicate()
		for k in delivered(id):
			out[k] = int(out[k]) - 4
		return out

	func can_buy(id: String) -> Dictionary:
		var ok := World.has_stock(Defs.milestones[id]["cost"])
		return {"ok": ok, "reason": "" if ok else "Not enough parts in storage."}

	func buy(id: String) -> bool:
		World.milestones_done[id] = true
		return true

	func tier_open(t: int) -> bool:
		return t == 0

	func elevator_status() -> Dictionary:
		return {"section": 0, "name": "Foundation and base", "stage": "build", "wants": {"iron_plate": 60, "limestone": 40}}


## Registers a stand-in unless the real system is there. Pass replace = true to take its place.
static func stand_in(main: Node, sys_name: String, node: Node, replace: bool = true) -> void:
	if Sim.sys(sys_name) != null and not replace:
		return
	for s in Sim.systems.duplicate():
		if s["name"] == sys_name:
			Sim.systems.erase(s)
	main.add_child(node)
	Sim.register(sys_name, node, 50)


## Flat known ground with nothing on it.
static func clear_ground() -> void:
	for id in World.buildings.keys():
		World.remove(World.buildings[id], false)
	World.terrain.fill(World.T.GROUND)
	World.decor.clear()
	World.deposits.clear()


static func first_of(classes: Array, sprite_only: bool = false) -> String:
	for id in Defs.buildings:
		var d: Dictionary = Defs.buildings[id]
		if classes.has(d.get("class", "")) and (not sprite_only or d["sprite"] != ""):
			return id
	return ""


static func base(main: Node) -> void:
	clear_ground()
	World.reveal(O, 26)
	main.view.reload()
	for id in Defs.buildings:
		World.unlocked_buildings[id] = true
	for id in Defs.recipes:
		World.unlocked_recipes[id] = true
	var hub := World.place(first_of(["hub"]), O, 0, 0, true)
	hub.inv = {"iron_plate": 24, "iron_ore": 6, "ration": 12}
	var m := first_of(["machine"], true)
	World.place(m, O + Vector2i(4, 0), 0, 0, true)
	World.place(m, O + Vector2i(4, 3), 1)
	for i in 4:
		World.deposits[O + Vector2i(-3 + (i & 1), 3 + (i >> 1))] = {"item": "iron_ore", "quality": 1, "found": true, "quality_known": i == 0}
	main.view.things_changed()
	main.view.set_focus(Vector2(O) + Vector2(1, 1))
	main.view.set_zoom(0.8)


static func settle(main: Node, frames: int = 20) -> void:
	for i in frames:
		await main.get_tree().process_frame
