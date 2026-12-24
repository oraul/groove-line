extends RefCounted
## Core rules: placing, collision, item transfer, storage, save and load.

var fails: int = 0

func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func run(main: Node) -> bool:
	World.seen.fill(1)
	for id in World.buildings.keys():
		World.remove(World.buildings[id], false)
	var o := Vector2i(40, 40)
	var hub := World.place("hub", o, 0, 0, true)
	check(hub != null and hub.built, "hub placed instantly")
	check(not World.can_place("smelter", o + Vector2i(1, 1))["ok"], "cannot overlap the hub")
	check(World.walk(o) == World.Walk.BLOCKED, "tall building blocks walking")
	var belt := World.place("belt", o + Vector2i(5, 0), 0, 0, true)
	check(World.walk(belt.cell) == World.Walk.HOP, "low piece is hopped over")
	World.terrain[World.idx(o + Vector2i(8, 0))] = World.T.ROUGH
	check(not World.can_place("smelter", o + Vector2i(8, 0))["ok"], "rough ground needs a foundation")
	check(World.place("foundation", o + Vector2i(8, 0), 0, 0, true) != null, "foundation on rough ground")
	var sm := World.place("smelter", o + Vector2i(8, 0))
	check(sm != null and not sm.built, "smelter blueprint on the foundation")
	check(World.walk(sm.cell) != World.Walk.BLOCKED, "blueprints do not block")
	check(not World.can_remove(World.floor_at(sm.cell))["ok"], "foundation cannot go while something stands on it")
	check(World.insert(sm, "iron_plate", 5) == 3 and sm.wants.is_empty(), "blueprint takes exactly its cost")
	World.finish(sm)
	sm.recipe = "iron_ingot"
	check(World.accepts(sm, "iron_ore") and not World.accepts(sm, "copper_ore"), "machine accepts only its recipe's inputs")
	World.insert(sm, "iron_ore", 2)
	check(int(sm.inbuf.get("iron_ore", 0)) == 2, "inputs land in the input buffer")
	sm.outbuf["iron_ingot"] = 2
	check(World.output_item(sm) == "iron_ingot" and World.take(sm, "iron_ingot", 5) == 2, "outputs come from the output buffer")
	check(World.insert(hub, "iron_plate", 7) == 0 and not World.accepts(hub, "iron_plate"), "the hub takes no goods")
	var crate := World.place("crate", o + Vector2i(14, 4), 0, 0, true)
	World.insert(crate, "iron_plate", 7)
	check(World.stock("iron_plate") == 7 and World.stock_take({"iron_plate": 5}) and World.stock("iron_plate") == 2, "colony stock")
	check(not World.can_place("miner", o + Vector2i(12, 0))["ok"], "miner needs a deposit")
	World.deposits[o + Vector2i(12, 0)] = {"item": "iron_ore", "quality": 1, "found": true, "quality_known": false}
	check(World.can_place("miner", o + Vector2i(12, 0))["ok"], "miner on a found deposit")
	var port: Dictionary = sm.ports()[1]
	check(port["io"] == "out" and port["to"] == sm.cell + Vector2i(1, 0), "port position at facing 0")
	var turned := World.place("smelter", o + Vector2i(0, 8), 1, 0, true)
	check(turned.ports()[1]["to"] == turned.cell + Vector2i(0, 1), "port turns with the building")
	check(Iso.pick(Iso.to_screen(Vector2(12, 7), 3), 3) == Vector2i(12, 7), "screen and cell conversion round-trips when turned")
	var n := World.buildings.size()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	check(World.load_dict(saved), "save loads")
	check(World.buildings.size() == n and World.object_at(o) != null and World.stock("iron_plate") == 2, "world is the same after loading")
	return fails == 0
