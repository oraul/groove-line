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
	var load: int = int(tickets.Offers.ALL["give_iron"]["gives"]["iron_ore"])
	check(World.stock("iron_ore") == before + 2 * load and tickets.count == spent - 2, "and land as goods: %d" % World.stock("iron_ore"))
	# Saving.
	var kept: Dictionary = tickets.save_state().duplicate(true)
	var count: int = tickets.count
	World.reset(1)
	check(tickets.count == 0 and tickets.owned("line_bass") == 0, "a new colony starts without")
	tickets.load_state(kept)
	check(tickets.count == count and tickets.owned("song_slot") == 2 and tickets.owned("line_bass") == 1, "a save keeps them")
	tickets.count = 0
	check(not tickets.can_buy("scale_blues")["ok"] and tickets.can_buy("scale_blues")["reason"].contains("short"), "without tickets it says how many are missing")
	_no_gain(tickets)
	World.reset(1)
	return fails == 0


## However many tickets were earned: what one buys is never worth more than what was crushed for it, and at the most a
## ticket costs, raw goods are still a fair trade.
func _no_gain(tickets: Object) -> void:
	# A second, wasteful way to make something does not make it worth more, and a cheap one makes it worth less than one.
	Defs.add_item("t_disc", {"name": "Disc"})
	Defs.add_recipe("t_disc", {"machine": "t_none", "in": {"t_raw": 9}, "out": {"t_disc": 1}, "time": 1.0})
	Defs.add_recipe("t_disc_2", {"machine": "t_none", "in": {"t_raw": 3}, "out": {"t_disc": 8}, "time": 1.0})
	tickets._values.clear()
	check(is_equal_approx(tickets.value("t_disc"), 0.375), "the cheapest way counts: %s" % tickets.value("t_disc"))
	# No recipe gives goods worth more than what goes in.
	for id in Defs.recipes:
		var into := 0.0
		var out := 0.0
		for k in Defs.recipes[id]["in"]:
			into += tickets.value(k) * int(Defs.recipes[id]["in"][k])
		for k in Defs.recipes[id]["out"]:
			out += tickets.value(k) * int(Defs.recipes[id]["out"][k])
		if into > 0.0:
			check(out <= into + 0.001, "%s makes no points out of nothing: %s from %s" % [id, out, into])
	var best := 0.0
	for id in tickets.Offers.ALL:
		var o: Dictionary = tickets.Offers.ALL[id]
		var worth := 0.0
		for k in o.get("gives", {}):
			worth += tickets.value(k) * int(o["gives"][k]) / float(o["cost"])
		best = maxf(best, worth)
		if worth > 0.0 and id != "give_ration":
			var rate: float = tickets.MOST / worth
			check(rate >= 3.0 and rate <= 4.0, "%s at the most a ticket costs: %.1f crushed for 1" % [id, rate])
	for had in 61:
		check(tickets.cost_at(had) > best, "ticket %d costs %d and buys goods worth %.1f" % [had + 1, tickets.cost_at(had), best])
	check(tickets.cost_at(60) == tickets.MOST and tickets.cost_at(5) < tickets.cost_at(6), "the price rises, and then no more")
