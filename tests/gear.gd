extends RefCounted
## Gear: who puts on what, the player's choice, what it does, and where it goes afterwards.

const Gear := preload("res://src/data/gear.gd")
const O := Vector2i(150, 150)

var fails: int = 0
var crew: Node


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


## Pieces of its own, so that the numbers of the real ones may change.
func content() -> void:
	Defs.add_building("t_hub", {"class": "hub", "size": Vector2i(2, 2), "capacity": 1000})
	Gear.ALL["t_belt_a"] = {"slot": "tool", "effects": {"build": 2.0}, "text": "Test.", "worn": Color.RED, "used": "Has the belt of {name}."}
	Gear.ALL["t_pack"] = {"slot": "pack", "effects": {"carry": 5}, "text": "Test.", "worn": Color.RED}
	Gear.ALL["t_boots"] = {"slot": "suit", "effects": {"pace": 1.5, "rough": 1.5}, "text": "Test.", "worn": Color.RED}
	Gear.ALL["t_coat"] = {"slot": "suit", "effects": {"cold": 0.5, "chill": 0.0}, "text": "Test.", "worn": Color.RED}
	for id in ["t_belt_a", "t_pack", "t_boots", "t_coat"]:
		Defs.add_item(id, {"name": id, "shape": "plate"})
	for role in Gear.WANTS:
		Gear.WANTS[role] = {"tool": ["t_belt_a"] if role != "medic" else [], "pack": ["t_pack"] if role in ["any", "hauler", "builder"] else [],
			"suit": ["t_coat", "t_boots"] if role == "scout" else ["t_boots"]}
	Gear.FIRST = {"t_pack": ["hauler", "any", "builder"], "t_belt_a": ["builder", "any"]}
	Defs.add_building("t_locker", {"name": "Test locker", "class": "storage", "capacity": 30, "params": {"accept": Gear.ids(), "gear": true}})
	Defs.add_building("t_crate", {"name": "Test crate", "class": "storage", "capacity": 200})


func fresh(n: int) -> Building:
	World.reset(1)
	World.seen.fill(1)
	Sim.time = 0.0
	crew.auto_choose = false
	for i in n:
		crew.spawn(O + Vector2i(-2 - i, 0), "T%d" % i)
		crew.astronauts[i].awake = 0.0
	World.place("t_hub", O, 0, 0, true)
	return World.place("t_locker", O + Vector2i(0, 5), 0, 0, true)


func until(cond: Callable, seconds: float) -> float:
	for i in int(seconds * 10):
		if cond.call():
			return i * 0.1
		Sim.step(1)
	return seconds if cond.call() else -1.0


func run(main: Node) -> bool:
	crew = Sim.sys("crew")
	var systems: Array = Sim.systems
	Sim.systems = systems.filter(func(s: Dictionary) -> bool: return s["name"] == "crew")
	Sim.running = false
	_real()
	var kept := [Gear.ALL.duplicate(true), Gear.WANTS.duplicate(true), Gear.FIRST.duplicate(true)]
	content()
	for t in ["issue", "no_locker", "who_first", "better_piece", "effects", "lock", "take_off", "role_change", "death", "heir", "stored_first", "saving", "words"]:
		var before := fails
		call("t_" + t)
		if fails > before:
			printerr("  in ", t)
	Gear.ALL = kept[0]
	Gear.WANTS = kept[1]
	Gear.FIRST = kept[2]
	World.reset(1)
	Sim.systems = systems
	return fails == 0


## The real pieces are complete.
func _real() -> void:
	for id in Gear.ALL:
		check(Defs.items.has(id) and Defs.recipes.has(id), "%s is an item with a recipe" % id)
		check(Gear.SLOTS.has(Gear.ALL[id]["slot"]), "%s has a slot" % id)
		check(Gear.ALL[id]["used"].contains("{name}"), "%s has a line for its next owner" % id)
		check(Defs.milestones.values().any(func(m: Dictionary) -> bool: return m.get("recipes", []).has(id)), "%s is unlocked somewhere" % id)
	for role in Gear.WANTS:
		for slot in Gear.WANTS[role]:
			for id in Gear.WANTS[role][slot]:
				check(Gear.slot_of(id) == slot, "%s belongs in slot %s" % [id, slot])


func t_issue() -> void:
	var locker := fresh(2)
	crew.astronauts[1].role = "medic"
	World.insert(locker, "t_belt_a", 2)
	World.insert(locker, "t_boots", 1)
	var a: Object = crew.astronauts[0]
	check(until(func() -> bool: return a.gear.get("tool", "") == "t_belt_a" and crew.astronauts.any(func(x: Object) -> bool: return x.gear.has("suit")), 60.0) >= 0.0, "they fetch it")
	Sim.step(300)
	check(int(locker.inv.get("t_belt_a", 0)) == 1, "a medic has no use for the belt")
	check(a.pos.distance_to(Vector2(locker.cell)) < 25.0, "they walked there")


func t_no_locker() -> void:
	var locker := fresh(1)
	World.remove(locker, false)
	var crate := World.place("t_crate", O + Vector2i(0, 5), 0, 0, true)
	World.insert(crate, "t_pack", 1)
	Sim.step(200)
	check(crew.astronauts[0].gear.is_empty(), "nothing is handed out without a gear locker")
	World.place("t_locker", O + Vector2i(4, 5), 0, 0, true)
	check(until(func() -> bool: return crew.astronauts[0].gear.has("pack"), 60.0) >= 0.0, "with one, also what lies in other stores")


func t_who_first() -> void:
	var locker := fresh(3)
	crew.astronauts[2].role = "hauler"
	crew.astronauts[0].role = "builder"
	World.insert(locker, "t_pack", 1)
	until(func() -> bool: return crew.astronauts.any(func(a: Object) -> bool: return a.gear.has("pack")), 60.0)
	check(crew.astronauts[2].gear.has("pack"), "the only pack goes to the hauler")


func t_better_piece() -> void:
	var locker := fresh(1)
	var a: Object = crew.astronauts[0]
	a.role = "scout"
	World.insert(locker, "t_boots", 1)
	check(until(func() -> bool: return a.gear.get("suit", "") == "t_boots", 60.0) >= 0.0, "boots first")
	World.insert(locker, "t_coat", 1)
	check(until(func() -> bool: return a.gear.get("suit", "") == "t_coat", 60.0) >= 0.0, "then the better coat")
	check(World.stock("t_boots") == 1, "the boots go back")


func t_effects() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	a.traits = []
	a.changed()
	var before := [a.mod("build"), a.mod("carry", 6.0), a.mod("pace"), a.mod("cold"), a.mod("chill")]
	a.gear = {"tool": "t_belt_a", "pack": "t_pack", "suit": "t_boots"}
	a.changed()
	check(is_equal_approx(a.mod("build"), before[0] * 2.0) and is_equal_approx(a.mod("carry", 6.0), before[1] + 5.0) and is_equal_approx(a.mod("pace"), before[2] * 1.5), "belt, pack and boots count")
	a.gear = {"suit": "t_coat"}
	a.changed()
	check(is_equal_approx(a.mod("cold"), before[3] * 0.5) and a.mod("chill") == 0.0 and is_equal_approx(a.mod("build"), before[0]), "the coat counts, the rest is gone")


func t_lock() -> void:
	var locker := fresh(1)
	var a: Object = crew.astronauts[0]
	World.insert(locker, "t_boots", 1)
	World.insert(locker, "t_coat", 1)
	crew.gear.lock(a, "suit", "t_coat")
	check(until(func() -> bool: return a.gear.get("suit", "") == "t_coat", 60.0) >= 0.0, "the player's choice comes first")
	Sim.step(300)
	check(a.gear["suit"] == "t_coat", "and stays")
	crew.gear.unlock(a, "suit")
	check(until(func() -> bool: return a.gear.get("suit", "") == "t_boots", 60.0) >= 0.0, "the crew decides again")


func t_take_off() -> void:
	var locker := fresh(1)
	var a: Object = crew.astronauts[0]
	a.gear = {"pack": "t_pack"}
	crew.gear.lock(a, "pack", "")
	check(until(func() -> bool: return a.gear.is_empty(), 60.0) >= 0.0, "they hand it back")
	check(int(locker.inv.get("t_pack", 0)) == 1, "it lies in the locker")
	Sim.step(300)
	check(a.gear.is_empty(), "and the slot stays empty")


func t_role_change() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	a.gear = {"pack": "t_pack"}
	a.role = "medic"
	check(until(func() -> bool: return a.gear.is_empty(), 60.0) >= 0.0, "what the new role does not wear goes back")


func t_death() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	a.gear = {"pack": "t_pack", "suit": "t_boots"}
	crew._die(a)
	check(World.stock("t_pack") + _loose("t_pack") == 1 and World.stock("t_boots") + _loose("t_boots") == 1, "what they wore is not lost")


func _loose(item: String) -> int:
	var n := 0
	for id in World.buildings:
		var b: Building = World.buildings[id]
		if b.cls() != "storage" and b.cls() != "hub":
			n += int(b.inv.get(item, 0))
	return n


func t_heir() -> void:
	fresh(2)
	var a: Object = crew.astronauts[0]
	a.gear = {"tool": "t_belt_a"}
	crew._die(a)
	var next: Object = crew.astronauts.filter(func(x: Object) -> bool: return x.alive)[0]
	check(until(func() -> bool: return next.gear.get("tool", "") == "t_belt_a", 90.0) >= 0.0, "someone else wears it")
	check(next.story.any(func(e: Array) -> bool: return e[1].contains("Has the belt of T0")), "and thinks of them")


func t_stored_first() -> void:
	var locker := fresh(1)
	World.place("t_crate", O + Vector2i(1, 1), 0, 0, true)
	check(crew.work._drop_off("t_pack", Vector2(O + Vector2i(1, 2))) == locker, "gear goes to the locker, even if a crate is closer")
	check(not World.accepts(locker, "iron_plate"), "nothing else does")
	check(crew.gear.enough("t_pack") == 1 + crew.gear.SPARE, "enough for those who want one, and a few spare")


func t_saving() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	a.gear = {"pack": "carry_frame"}
	a.gear_lock = {"suit": ""}
	a.changed()
	var carry: float = a.mod("carry", 6.0)
	crew.load_state(JSON.parse_string(JSON.stringify(crew.save_state())))
	a = crew.astronauts[0]
	check(a.gear == {"pack": "carry_frame"} and a.gear_lock == {"suit": ""} and is_equal_approx(a.mod("carry", 6.0), carry), "gear and choices are saved")


func t_words() -> void:
	var locker := fresh(2)
	check(crew.describe(locker).contains("have no pack"), "the locker says who has nothing: " + crew.describe(locker))
	var a: Object = crew.astronauts[0]
	check(crew.gear.slot_text(a, "pack") == "Nothing yet.", crew.gear.slot_text(a, "pack"))
	a.gear = {"pack": "carry_frame"}
	check(crew.gear.slot_text(a, "pack").contains("Carries 3 more"), crew.gear.slot_text(a, "pack"))
