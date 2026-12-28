extends RefCounted
## Tickets: the crusher earns them from what a belt brings, each costs more, and they buy workshop parts.

var fails: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("  FAIL: " + what)


func run(_main: Node) -> bool:
	var tickets := Sim.sys("tickets")
	check(tickets != null, "the system is loaded")
	if tickets == null:
		return false
	Defs.add_item("t_raw", {"name": "Raw"})
	Defs.add_item("t_part", {"name": "Part"})
	Defs.add_item("t_thing", {"name": "Thing"})
	Defs.add_recipe("t_part", {"machine": "t_none", "in": {"t_raw": 3}, "out": {"t_part": 1}, "time": 1.0})
	Defs.add_recipe("t_thing", {"machine": "t_none", "in": {"t_part": 2, "t_raw": 4}, "out": {"t_thing": 2}, "time": 1.0})
	Defs.add_building("t_crusher", {"name": "Crusher", "class": "storage", "height": "low", "capacity": 1, "params": {"crush": true}})
	World.reset(1)
	World.seen.fill(1)
	check(is_equal_approx(tickets.value("t_raw"), 1.0) and is_equal_approx(tickets.value("t_part"), 3.0) and is_equal_approx(tickets.value("t_thing"), 5.0),
		"what took more to make is worth more: %s, %s, %s" % [tickets.value("t_raw"), tickets.value("t_part"), tickets.value("t_thing")])
	var jaws: Building = null
	for r in range(5, 20):
		var c: Vector2i = World.start_cell + Vector2i(r, r)
		if jaws == null and World.can_place("t_crusher", c)["ok"]:
			jaws = World.place("t_crusher", c, 0, 0, true)
	check(jaws != null, "test setup: a crusher")
	var first: int = tickets.next_cost()
	World.insert(jaws, "t_raw", first - 1)
	check(tickets.count == 0 and tickets.progress() > 0.9, "almost a ticket: %s" % tickets.progress())
	World.insert(jaws, "t_raw", 1)
	check(tickets.count == 1 and tickets.total == 1, "the first ticket: %d" % tickets.count)
	check(tickets.next_cost() > first, "the next costs more")
	World.insert(jaws, "t_thing", 40)
	check(tickets.count >= 3, "better goods earn faster: %d" % tickets.count)
	# Buying.
	tickets.add(20)
	var have: int = tickets.count
	check(tickets.owned("line_bass") == 0 and tickets.can_buy("line_bass")["ok"], "an offer can be bought")
	check(tickets.buy("line_bass") and tickets.owned("line_bass") == 1 and tickets.count < have, "buying takes tickets")
	var parts: GDScript = load("res://src/systems/band/parts.gd")
	check(parts.has("bass") and not parts.has("drum") and parts.slots() == parts.FREE_SLOTS, "the workshop sees what was bought")
	check(not tickets.buy("line_bass") and tickets.can_buy("line_bass")["reason"] == "You have it.", "once is enough")
	check(tickets.buy("song_slot") and tickets.buy("song_slot") and tickets.owned("song_slot") == 2, "pages can be bought again")
	check(not tickets.can_buy("t_nothing")["ok"], "what is not on offer cannot be bought")
	var list: Array = tickets.offers()
	check(list.size() >= 5 and list.all(func(o: Dictionary) -> bool: return o["name"] != "" and int(o["cost"]) > 0), "the page has its offers")
	# Supplies come as goods, as often as there are tickets.
	var before: int = World.stock("iron_ore") if Defs.items.has("iron_ore") else 0
	var spent: int = tickets.count
	check(tickets.buy("give_iron") and tickets.buy("give_iron"), "supplies can be bought again and again")
	check(World.stock("iron_ore") == before + 60 and tickets.count == spent - 2, "and land as goods: %d" % World.stock("iron_ore"))
	# Saving.
	var kept: Dictionary = tickets.save_state().duplicate(true)
	var count: int = tickets.count
	World.reset(1)
	check(tickets.count == 0 and tickets.owned("line_bass") == 0, "a new colony starts without")
	tickets.load_state(kept)
	check(tickets.count == count and tickets.owned("song_slot") == 2 and tickets.owned("line_bass") == 1, "a save keeps them")
	tickets.count = 0
	check(not tickets.can_buy("scale_blues")["ok"] and tickets.can_buy("scale_blues")["reason"].contains("short"), "without tickets it says how many are missing")
	World.reset(1)
	return fails == 0
