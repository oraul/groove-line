extends RefCounted
## Storage: the hub takes nothing in, the crew and belts fill the stores the player builds and respect what these
## are set to, loose goods, the stock screen, and saving. Also that the crew never gets stuck with full hands and
## serves an open order before anything is made from its parts.

const O := Vector2i(150, 150)
var fails: int = 0
var crew: Node
var storage: Node
var said: Array = []


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("  FAIL: ", what)


func run(main: Node) -> bool:
	crew = Sim.sys("crew")
	storage = Sim.sys("storage")
	_define()
	World.alert.connect(_hear)
	_hub(main)
	_rules()
	_filters()
	_belts()
	_loose()
	_clear_out()
	_strays()
	_belts_only()
	_by_itself()
	_crusher()
	_full_hands()
	_orders()
	_limits()
	_reasons()
	_screen(main)
	_old_save(main)
	World.alert.disconnect(_hear)
	return fails == 0


func _hear(_kind: String, text: String, _cell: Vector2i) -> void:
	said.append(text)


func _define() -> void:
	for i in ["t_a", "t_b", "t_c", "t_kit"]:
		Defs.add_item(i, {"name": i.trim_prefix("t_").to_upper() + " part"})
	Defs.add_item("t_gong", {"name": "Gong", "shape": "instrument"})
	Defs.add_building("t_box", {"name": "Box", "class": "storage", "height": "low", "capacity": 40,
		"ports": [{"cell": Vector2i.ZERO, "dir": 2, "io": "in", "kind": "belt"}, {"cell": Vector2i.ZERO, "dir": 0, "io": "out", "kind": "belt"}]})
	Defs.add_building("t_tray", {"name": "Tray", "class": "storage", "height": "low", "capacity": 20, "params": {"kinds": 2}})
	Defs.add_building("t_larder", {"name": "Larder", "class": "storage", "height": "low", "capacity": 40, "params": {"accept": ["ration"]}})
	Defs.add_building("t_mine", {"name": "Mine", "class": "miner", "ports": [{"cell": Vector2i.ZERO, "dir": 0, "io": "out", "kind": "belt"}]})
	Defs.add_building("t_belt", {"class": "belt", "height": "low", "params": {"speed": 2.0}})
	Defs.add_recipe("t_pack", {"machine": "t_packer", "in": {"t_gong": 2}, "out": {"t_kit": 1}, "time": 1.0})
	Defs.add_building("t_packer", {"name": "Packer", "class": "machine", "machine": "t_packer", "capacity": 10})
	Defs.add_building("t_site", {"class": "deco", "cost": {"t_a": 4, "t_b": 4}})


## Bare ground with one or more astronauts who need nothing for a while.
func fresh(people: int = 1) -> void:
	World.reset(1)
	World.seen.fill(1)
	for i in people:
		crew.spawn(O + Vector2i(i, 4))
	fed()


func fed() -> void:
	for a in crew.astronauts:
		a.food = 1.0
		a.water = 1.0
		a.awake = 0.0


func put(id: String, x: int, y: int, facing: int = 0) -> Building:
	var b := World.place(id, O + Vector2i(x, y), facing, 0, true)
	check(b != null, "test setup: %s at %d, %d" % [id, x, y])
	return b


func until(cond: Callable, seconds: float) -> bool:
	for i in int(seconds * 2.0):
		if cond.call():
			return true
		Sim.step(5)
		fed()
	return cond.call()


func _hub(main: Node) -> void:
	main.new_game(1)
	var hub: Building = World.of_class("hub")[0]
	check(World.stock("ration") == 24 and World.stock("iron_plate") == 40, "the landing supplies are there")
	check(not World.accepts(hub, "iron_plate") and World.insert(hub, "ration", 1) == 0, "the hub takes nothing in")
	check(World.take(hub, "iron_plate", 5) == 5 and World.stock_take({"iron_plate": 5}) and World.stock("iron_plate") == 30, "but its supplies can be used")
	check(hub.ports().is_empty(), "no belt can run into it")
	hub.inv.clear()
	check(crew.needs.table() == "", "with nothing left it is no table")


func _rules() -> void:
	fresh()
	var hub := put("hub", -8, -8)
	var far := put("t_box", 12, 0)
	var near := put("t_box", 5, 3)
	var mine := put("t_mine", 4, 0)
	mine.outbuf = {"t_a": 4}
	check(until(func() -> bool: return int(near.inv.get("t_a", 0)) == 4, 40.0), "goods go to the nearest store: near %s, far %s, hub %s" % [near.inv, far.inv, hub.inv])
	check(far.inv.is_empty() and hub.inv.is_empty(), "and nowhere else")
	check(storage.trips(near.id) == 1 and storage.describe(near).contains("1 trip in the last minute."), "the visit is counted: " + storage.describe(near))
	Sim.step(620)
	check(storage.trips(near.id) == 0, "for a minute")

	# Two kinds at most on a tray.
	var tray := put("t_tray", 0, -4)
	check(World.insert(tray, "t_a", 3) == 3 and World.insert(tray, "t_b", 3) == 3 and World.insert(tray, "t_c", 3) == 0, "a tray holds two kinds")
	check(World.insert(tray, "t_a", 50) == 14, "and twenty things")

	# Costs come from stores and the landing supplies together.
	hub.inv = {"t_c": 3}
	World.insert(near, "t_c", 3)
	check(World.stock("t_c") == 6 and World.stock_take({"t_c": 5}) and World.stock("t_c") == 1, "a cost is paid from both")


func _filters() -> void:
	fresh()
	var near := put("t_box", 5, 3)
	var far := put("t_box", 12, 0)
	World.set_filter(near, ["t_b"])
	check(not World.accepts(near, "t_a") and World.accepts(near, "t_b") and World.accepts(far, "t_a"), "a store takes what it is set to")
	var mine := put("t_mine", 4, 0)
	mine.outbuf = {"t_a": 4}
	check(until(func() -> bool: return int(far.inv.get("t_a", 0)) == 4, 60.0), "the crew walks on to one that takes it: %s, %s" % [near.inv, far.inv])
	mine.outbuf = {"t_b": 4}
	check(until(func() -> bool: return int(near.inv.get("t_b", 0)) == 4, 60.0), "and brings the rest here")
	World.set_filter(near, ["t_a", "t_b", "t_c", "t_kit", "t_gong"])
	check(near.data["filter"].size() == World.filter_size(near), "there is a limit to the kinds")
	World.set_filter(near, [])
	check(World.accepts(near, "t_a") and World.accepts(near, "t_gong"), "and back to anything")
	var larder := put("t_larder", 0, -5)
	World.set_filter(larder, ["t_a"])
	check(not World.accepts(larder, "t_a") and World.accepts(larder, "ration"), "a larder never takes parts")


func _belts() -> void:
	fresh(0)
	var src := put("t_mine", 0, 0)
	var belt := put("t_belt", 1, 0)
	put("t_belt", 2, 0)
	var box := put("t_box", 3, 0)
	src.outbuf = {"t_a": 6}
	Sim.step(80)
	check(int(box.inv.get("t_a", 0)) == 6, "a belt fills a store: %s" % box.inv)
	World.set_filter(box, ["t_b"])
	src.outbuf = {"t_a": 6}
	Sim.step(80)
	check(int(box.inv["t_a"]) == 6 and not belt.data["items"].is_empty(), "but only with what it takes")
	# A belt that only runs past the way out of a store picks nothing up; one that starts there does.
	for y in [-1, 0, 1]:
		put("t_belt", 4, y, 1)
	Sim.step(40)
	check(int(box.inv["t_a"]) == 6, "a passing belt takes nothing from a store")
	World.remove(World.object_at(O + Vector2i(4, -1)), false)
	Sim.step(40)
	check(int(box.inv["t_a"]) == 6 and World.object_at(O + Vector2i(4, 0)).data.get("items", []).is_empty(),
		"nor does one that starts there take what the store's choice leaves out")
	World.set_filter(box, [])
	Sim.step(40)
	var away: Building = World.object_at(O + Vector2i(4, 0))
	check(not away.data.get("items", []).is_empty(), "a belt that starts there takes what the store may hold")

	# The crew leaves a store on a belt alone, unless it is set to something.
	fresh()
	var fed_box := put("t_box", 5, 3)
	put("t_belt", 4, 3)
	put("t_mine", 3, 3)
	var other := put("t_box", 14, 0)
	var mine := put("t_mine", 6, 0)
	mine.outbuf = {"t_b": 4}
	check(until(func() -> bool: return int(other.inv.get("t_b", 0)) == 4, 60.0), "the crew takes goods past the store on a belt: %s, %s" % [fed_box.inv, other.inv])
	World.set_filter(fed_box, ["t_b"])
	Sim.step(20)
	mine.outbuf = {"t_b": 4}
	check(until(func() -> bool: return int(fed_box.inv.get("t_b", 0)) == 4, 60.0), "unless the player wants them there")


func _loose() -> void:
	fresh()
	var box := put("t_box", 5, 3)
	World.insert(box, "t_c", 40)
	check(storage.describe(box).contains("Full of c parts. Build more storage or use"), "a full store says what fills it: " + storage.describe(box))
	said.clear()
	var site := put("t_site", 9, 0)
	World.remove(site, true)
	var piles := World.of_class("pile")
	check(piles.size() == 1 and piles[0].inv == {"t_a": 4, "t_b": 4}, "what fits nowhere lies on the ground: %s" % [piles.map(func(b: Building) -> Dictionary: return b.inv)])
	check(World.stock("t_a") == 4, "and still belongs to the colony")
	check(said.count("No room in storage. Goods are lying on the ground.") == 1, "somebody says so once: %s" % [said])
	Sim.step(300)
	check(World.of_class("pile").size() == 1, "it stays while there is no room")
	# Somebody may build where it lies.
	var at: Vector2i = piles[0].cell
	var mine := World.place("t_tray", at)
	check(mine != null and World.object_at(at) == mine and World.stock("t_a") == 4 and World.of_class("pile").size() == 1, "a new building pushes it aside")
	World.remove(mine, false)
	World.take(box, "t_c", 30)
	check(until(func() -> bool: return World.of_class("pile").is_empty(), 60.0), "with room again the crew puts it away")
	until(func() -> bool: return box.count(box.inv) == 18, 20.0)
	check(int(box.inv.get("t_a", 0)) == 4 and int(box.inv.get("t_b", 0)) == 4, "all of it: %s" % box.inv)


func _clear_out() -> void:
	fresh(2)
	var old := put("t_box", 5, 3)
	World.insert(old, "t_a", 12)
	Sim.step(20)
	check(int(old.inv["t_a"]) == 12, "nobody moves goods without being asked")
	check(storage.actions(old)[0]["label"] == "Take everything out", "the card offers it")
	storage.do_action(old, "clear")
	check(not World.accepts(old, "t_a") and storage.describe(old).contains("Nothing else") or crew.work.homeless().is_empty(), "with nowhere to go it says so")
	var fresh_box := put("t_box", -5, 3)
	check(until(func() -> bool: return old.inv.is_empty(), 90.0), "the crew empties it: %s" % old.inv)
	check(until(func() -> bool: return int(fresh_box.inv.get("t_a", 0)) == 12, 20.0), "into the other one")
	storage.do_action(old, "clear")
	check(World.accepts(old, "t_a"), "and it opens again")


## Choosing items for a store that already holds others: those go to another store and never onto a belt.
func _strays() -> void:
	fresh(2)
	var line := put("t_box", 5, 3)
	World.insert(line, "t_a", 6)
	World.insert(line, "t_b", 6)
	var other := put("t_box", -5, 3)
	World.set_filter(line, ["t_a"])
	check(World.strays(line) == ["t_b"], "what the choice leaves out counts as stray: %s" % [World.strays(line)])
	check(World.output_item(line, "belt") == "t_a", "a belt gets only what was chosen")
	check(storage.describe(line).contains("did not choose"), "the card says the rest is on its way out")
	check(until(func() -> bool: return not line.inv.has("t_b"), 90.0), "the crew takes the rest out: %s" % line.inv)
	check(until(func() -> bool: return int(other.inv.get("t_b", 0)) == 6, 30.0) and int(line.inv.get("t_a", 0)) == 6,
		"into another store, and the chosen goods stay: %s, %s" % [other.inv, line.inv])
	World.take(line, "t_a", 6)
	World.set_filter(line, ["t_b"])
	World.insert(other, "t_a", 1)
	World.set_filter(other, ["t_a"])
	check(World.output_item(other, "belt") == "t_a" and World.strays(line).is_empty(), "nothing is stray in an empty store")


## A store for belts only: belts use it as before, the crew only for food and water, what is ordered, and emptying it.
func _belts_only() -> void:
	fresh(1)
	var shut := put("t_box", 3, 3)
	check(World.brings_to(shut) and World.hauled(shut) and storage.describe(shut).contains("brings goods and takes out"), "a new store is for all: " + storage.describe(shut))
	check(storage.actions(shut).is_empty(), "the choice is on the panel, not among the buttons: %s" % [storage.actions(shut)])
	World.set_belts_only(shut, true)
	check(not World.brings_to(shut) and not World.hauled(shut) and storage.describe(shut).contains("brings only food and water") \
			and storage.describe(shut).contains("only takes what a building site, the hub or the tower needs, and food and water."), "it says so: " + storage.describe(shut))
	check(crew.work.store_for("t_a", Vector2(O)) == null, "the crew has nowhere to bring goods")
	check(World.stock_add("t_a", 3, O) == 3, "and nothing handed back goes in")
	check(World.insert(shut, "t_a", 4) == 4, "a belt still fills it")
	check(crew.work.available(shut, "t_a") == 0 and World.stock_free("t_a") == 0, "the crew takes nothing for machines")
	check(crew.work.available(shut, "t_a", true) == 4 and World.stock("t_a") == 4, "but what is ordered")
	check(World.output_item(shut, "belt") == "t_a", "a belt still takes from it")
	World.insert(shut, "drinking_water", 3)
	check(crew.work.available(shut, "drinking_water") == 3 and World.stock_free("drinking_water") == 3, "water is always there to drink")
	World.take(shut, "drinking_water", 3)
	check(crew.work.store_for("drinking_water", Vector2(O)) == shut, "and may always be put away")
	World.set_filter(shut, ["t_b"])
	check(crew.work.available(shut, "t_a") == 4, "what the choice of items leaves out may go")
	World.set_filter(shut, [])
	storage.do_action(shut, "clear")
	check(crew.work.available(shut, "t_a") == 4, "taking everything out still works")
	storage.do_action(shut, "clear")
	World.set_belts_only(shut, false)
	check(World.brings_to(shut) and World.hauled(shut), "and it opens again")

	# A site, the hub and the tower get their parts out of it; a machine does not.
	World.set_belts_only(shut, true)
	World.insert(shut, "t_b", 4)
	World.insert(shut, "t_gong", 4)
	var site := put_plan("t_site", 8, 3)
	var packer := put("t_packer", 7, 0)
	packer.recipe = "t_pack"
	check(until(func() -> bool: return site.built, 60.0), "a site is served from it: %s" % site.wants)
	check(packer.inbuf.is_empty() and int(shut.inv["t_gong"]) == 4, "a machine is not: %s" % packer.inbuf)

	# What a player pays may come from anywhere, from the open stores first.
	var open := put("t_box", -3, 3)
	World.insert(open, "t_c", 2)
	World.insert(shut, "t_c", 5)
	check(World.stock_take({"t_c": 3}) and not open.inv.has("t_c") and int(shut.inv["t_c"]) == 4, "a cost is paid from the open store first: %s %s" % [open.inv, shut.inv])

	# Saves from when there were two switches.
	for e in [[{"take_only": true, "no_take": true}, true], [{"no_haul": true}, true], [{"take_only": true}, false], [{"no_take": true}, false]]:
		shut.data = e[0].duplicate()
		var d: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
		check(World.load_dict(d), "it loads")
		shut = World.object_at(O + Vector2i(3, 3))
		check(shut.data == {"belts_only": e[1]}, "%s becomes %s" % [e[0], shut.data])


func put_plan(id: String, x: int, y: int) -> Building:
	return World.place(id, O + Vector2i(x, y))


## Belts in and out make a store the belts' own, once, and never against the player's choice.
func _by_itself() -> void:
	fresh(0)
	put("t_mine", 0, 0)
	put("t_belt", 1, 0)
	put("t_belt", 2, 0)
	var box := put("t_box", 3, 0)
	World.insert(box, "t_a", 5)
	Sim.step(120)
	check(not World.belts_only(box) and World.hauled(box) and not World.brings_to(box), "a belt in alone changes nothing")
	check(storage.describe(box).contains("takes out what is needed. It brings nothing to a store on a belt until"), "the card says what goes: " + storage.describe(box))
	World.set_filter(box, ["t_a"])
	check(World.brings_to(box) and storage.describe(box).contains("brings what you chose below"), "with a choice they bring that")
	World.set_filter(box, [])
	put("t_belt", 4, 0)
	var last := put("t_box", 5, 0)
	# As long as a machine beside it is fed from it by hand, it stays open.
	Defs.add_recipe("t_use", {"machine": "t_user", "in": {"t_a": 2}, "out": {"t_b": 1}, "time": 1.0})
	Defs.add_building("t_user", {"name": "User", "class": "machine", "machine": "t_user", "capacity": 10})
	var user := put("t_user", 4, 4)
	user.recipe = "t_use"
	World.insert(box, "t_a", 40)
	Sim.step(60)
	check(not World.belts_only(box) and box.inv.has("t_a"), "a store a machine is fed from by hand is not closed")
	World.remove(user, false)
	said.clear()
	Sim.step(120)
	check(World.belts_only(box) and said.count("Belts run in and out of the box now, so the crew leaves it to them.") == 1, "belts in and out close it, and somebody says so once: %s" % [said])
	check(storage.describe(box).contains("Set by itself when belts ran in and out. The crew brings nothing."), "and the card: " + storage.describe(box))
	check(not World.belts_only(last), "the store at the end stays open")
	World.remove(World.object_at(O + Vector2i(4, 0)), false)
	Sim.step(120)
	check(World.belts_only(box), "without the belt it stays as it is")
	World.set_belts_only(box, false)
	check(not storage.describe(box).contains("by itself"), "now the player has chosen")
	put("t_belt", 4, 0)
	Sim.step(120)
	check(not World.belts_only(box), "and nobody changes that")


## A crusher destroys what a belt brings; the crew brings nothing and nothing handed back ends up in it.
func _crusher() -> void:
	fresh(1)
	Defs.add_building("t_crusher", {"name": "Crusher", "class": "storage", "height": "low", "capacity": 1, "params": {"crush": true},
		"ports": [{"cell": Vector2i.ZERO, "dir": 2, "io": "in", "kind": "belt"}]})
	var src := put("t_mine", 0, 0)
	put("t_belt", 1, 0)
	put("t_belt", 2, 0)
	var jaws := put("t_crusher", 3, 0)
	src.outbuf = {"t_a": 9}
	Sim.step(120)
	check(int(jaws.data.get("crushed", 0)) == 9 and jaws.inv.is_empty() and src.outbuf.is_empty(), "a belt empties into it: %s" % jaws.data)
	check(World.stock("t_a") == 0, "what went in is gone")
	check(not World.accepts(jaws, "drinking_water") and not World.accepts(jaws, "ration") and World.accepts(jaws, "t_a"), "food and water are never crushed")
	check(crew.work.store_for("t_a", Vector2(O)) == null and World.stock_add("t_a", 2, O) == 2, "nobody brings anything by hand")
	check(storage.actions(jaws).all(func(x: Dictionary) -> bool: return x["id"] == "tickets") and storage.describe(jaws).contains("9 items crushed"), "its card counts: %s" % storage.describe(jaws))
	World.set_filter(jaws, ["t_b"])
	src.outbuf = {"t_a": 3}
	Sim.step(80)
	check(int(jaws.data["crushed"]) == 9, "with items chosen it takes only those")


## Whoever holds goods no store takes gets no carrying job; they lay the goods down and go on.
func _full_hands() -> void:
	fresh()
	var box := put("t_box", 5, 3)
	World.set_filter(box, ["t_a"])
	var mine := put("t_mine", 6, 0)
	mine.outbuf = {"t_a": 4}
	var a: Object = crew.astronauts[0]
	a.carry = {"t_b": 4}
	var broken := 0
	for i in 40:
		Sim.step(1)
		if a.job.get("kind", "") == "haul" and a.carry.has("t_b"):
			broken += 1
	check(broken == 0, "no carrying job with full hands")
	check(until(func() -> bool: return a.carry.is_empty() or a.carry.has("t_a"), 20.0) and World.of_class("pile").size() == 1, "the load is laid down")
	check(until(func() -> bool: return int(box.inv.get("t_a", 0)) == 4, 60.0), "and work goes on")
	check(World.stock("t_b") == 4, "nothing is lost")
	# A dig site nobody uses does not fill the only store.
	World.set_filter(box, [])
	for i in 8:
		mine.outbuf = {"t_a": 4}
		Sim.step(120)
		fed()
	check(int(box.inv["t_a"]) <= 16 and storage.describe(box).contains("The crew brings no more a parts"), "one item leaves room for others: %s, %s" % [box.inv, storage.describe(box)])


## An open order comes before machines that would use up what it asks for.
func _orders() -> void:
	fresh()
	put("t_box", 5, 3)
	var packer := put("t_packer", 7, 0)
	packer.recipe = "t_pack"
	World.unlocked_recipes["t_pack"] = true
	var tower := put("elevator", -6, -4)
	tower.data["hold"] = false
	tower.wants = {"t_gong": 4}
	crew.work.index_all()
	crew.work._rank()
	check(crew.work._ranks[0] == [tower.id], "the elevator is served first: %s, tower %d" % [crew.work._ranks, tower.id])
	check(crew.work._missed.has("t_gong"), "its instruments are missed")
	var mine := put("t_mine", 6, -2)
	mine.outbuf = {"t_gong": 4}
	for i in 120:
		tower.wants = {"t_gong": 4 - int(tower.inv.get("t_gong", 0))} if int(tower.inv.get("t_gong", 0)) < 4 else {}
		Sim.step(5)
		fed()
		if tower.wants.is_empty():
			break
	check(int(packer.inbuf.get("t_gong", 0)) == 0 and World.stock("t_kit") == 0, "nothing ordered is packed into something else: %s" % packer.inbuf)
	World.remove(tower, false)


## Stores do not fill up with instruments and sets nobody ordered.
func _limits() -> void:
	fresh()
	for i in 10:
		put("t_box", i * 2 - 10, 8)
	check(crew.work.share("t_kit") == 4, "four sets, got %d" % crew.work.share("t_kit"))
	check(crew.work.share("t_gong") == 8, "eight instruments, got %d" % crew.work.share("t_gong"))
	check(crew.work.share("t_a") == crew.work.ENOUGH, "a working reserve of a part however much room there is, got %d" % crew.work.share("t_a"))
	World.remove(World.object_at(O + Vector2i(8, 8)), false)
	for i in 9:
		World.remove(World.object_at(O + Vector2i(i * 2 - 10, 8)), false)
	put("t_box", 0, 8)
	Sim.step(1)
	check(crew.work.share("t_a") == 12, "and less with little room, got %d" % crew.work.share("t_a"))


## A full machine says why nobody empties it, and its button leads to the store that is in the way or to Stock.
func _reasons() -> void:
	fresh(0)
	var packer := put("t_packer", 7, 0)
	packer.recipe = "t_pack"
	packer.outbuf = {"t_kit": 10}
	packer.inbuf = {"t_gong": 4}
	var machines := Sim.sys("machines")
	Sim.step(2)
	var s: Dictionary = machines.status(packer)
	check(s["sheet"] == "stock" and s["cause"] == null and s["why"].begins_with("No store has room"), "without a store it leads to Stock: %s" % s)
	var box := put("t_box", 5, 3)
	crew.work._rank()
	s = machines.status(packer)
	check(s["cause"] == null and s["why"].begins_with("The crew will carry"), "with one the crew comes: %s" % s)
	World.set_filter(box, ["t_a"])
	crew.work._rank()
	check(machines.status(packer)["sheet"] == "stock", "a store meant for other goods is none: %s" % machines.status(packer))
	World.set_filter(box, [])
	World.stock_add("t_kit", 4)
	crew.work._rank()
	s = machines.status(packer)
	check(s["cause"] == box and s["label"] == "Show the box" and s["why"].contains("holds 4"), "enough is stored, and it shows where: %s" % s)


func _screen(main: Node) -> void:
	fresh(0)
	var one := put("t_box", 0, 0)
	var two := put("t_box", 6, 0)
	World.insert(one, "t_a", 5)
	World.insert(two, "t_a", 9)
	World.insert(two, "t_gong", 2)
	World.insert(one, "iron_ore", 3)
	World.insert(one, "ration", 2)
	World.drop_loose("t_a", 1, O + Vector2i(0, 5))
	check(storage.totals() == {"t_a": 15, "t_gong": 2, "iron_ore": 3, "ration": 2}, "the totals: %s" % storage.totals())
	var groups: Array = storage.grouped(storage.totals()).map(func(g: Dictionary) -> String: return g["id"])
	check(groups == ["raw", "parts", "instruments", "food"], "sorted into groups: %s" % [groups])
	check(storage.fullest("t_a") == two, "it knows where most of it lies")
	storage.new_game()
	Sim.step(60)
	check(storage.trend("t_a") == 0, "nothing changes")
	World.insert(one, "t_a", 5)
	check(storage.trend("t_a") == 1, "more of it")
	World.stock_take({"t_a": 10})
	check(storage.trend("t_a") == -1, "less of it")
	if main.hud != null:
		main.hud.open_sheet("stock")
		check(main.hud.sheet != null, "the stock sheet opens")
		main.hud.close_sheet()

	# Saving keeps goods, choices and what lies on the ground.
	World.set_filter(one, ["t_a", "t_b"])
	two.data["clearing"] = true
	var before: Dictionary = storage.totals()
	check(World.load_dict(JSON.parse_string(JSON.stringify(World.save_dict()))), "the game loads")
	check(storage.totals() == before, "the same goods: %s" % storage.totals())
	one = World.object_at(O)
	two = World.object_at(O + Vector2i(6, 0))
	check(World.filter_of(one) == ["t_a", "t_b"] and not World.accepts(one, "iron_ore") and not World.accepts(two, "t_a"), "the same rules")
	check(World.of_class("pile").size() == 1, "and the loose goods")


## A colony saved while the hub was still its warehouse.
func _old_save(main: Node) -> void:
	main.new_game(1)
	var hub: Building = World.of_class("hub")[0]
	hub.inv = {"iron_plate": 90, "iron_ore": 120}
	World.unlocked_buildings["delivery_port"] = true
	World.unlocked_buildings.erase("pallet")
	World.milestones_done["0.1"] = true
	World.seen.fill(1)
	var at: Vector2i = Depot.put().cell
	World.remove(World.object_at(at), false)
	var port := World.place("delivery_port", at, 0, 0, true)
	port.inv = {"iron_ingot": 30}
	check(World.load_dict(JSON.parse_string(JSON.stringify(World.save_dict()))), "an old game loads")
	hub = World.of_class("hub")[0]
	check(World.stock("iron_ore") == 120 and not World.accepts(hub, "iron_ore"), "the hub keeps what it had and takes no more")
	check(World.object_at(at).inv == {"iron_ingot": 30} and World.accepts(World.object_at(at), "iron_ingot"), "a delivery port goes on working")
	check(World.is_unlocked("pallet") and not World.is_unlocked("delivery_port"), "the new stores are there to build")
	check(storage.actions(hub).size() == 1, "the crew can be told to move it all")


const Depot := preload("res://tests/play/depot.gd")
