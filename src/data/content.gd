extends RefCounted
## Game content. See res://src/core/defs.gd for the schema of every table.
## This is the small starting set; the full catalogue replaces it.

static func items() -> Dictionary:
	return {
		"iron_ore": {"name": "Iron ore", "color": Color("8a5a4a"), "shape": "ore"},
		"copper_ore": {"name": "Copper ore", "color": Color("c9783c"), "shape": "ore"},
		"limestone": {"name": "Limestone", "color": Color("cfc7b4"), "shape": "ore"},
		"iron_ingot": {"name": "Iron ingot", "color": Color("9aa3ad"), "shape": "ingot"},
		"copper_ingot": {"name": "Copper ingot", "color": Color("d98a4a"), "shape": "ingot"},
		"iron_plate": {"name": "Iron plate", "color": Color("a9b2bc"), "shape": "plate"},
		"iron_rod": {"name": "Iron rod", "color": Color("8f98a2"), "shape": "rod"},
		"water": {"name": "Water", "color": Color("5aa7e0"), "shape": "drop", "fluid": true},
		"ration": {"name": "Packed ration", "color": Color("b9c46a"), "shape": "food"},
	}


static func recipes() -> Dictionary:
	return {
		"iron_ingot": {"name": "Iron ingot", "machine": "smelter", "in": {"iron_ore": 1}, "out": {"iron_ingot": 1}, "time": 2.0},
		"copper_ingot": {"name": "Copper ingot", "machine": "smelter", "in": {"copper_ore": 1}, "out": {"copper_ingot": 1}, "time": 2.0},
		"iron_plate": {"name": "Iron plate", "machine": "constructor", "in": {"iron_ingot": 3}, "out": {"iron_plate": 2}, "time": 4.0},
		"iron_rod": {"name": "Iron rod", "machine": "constructor", "in": {"iron_ingot": 1}, "out": {"iron_rod": 1}, "time": 2.0},
	}


static func buildings() -> Dictionary:
	return {
		"hub": {"name": "Hub", "category": "base", "class": "hub", "size": Vector2i(2, 2), "height": "tall",
			"sprite": "hangar_smallA", "rotatable": false, "capacity": 400, "desc": "The centre of the colony. Stores parts and takes milestone deliveries.",
			"ports": [{"io": "in", "kind": "belt", "cell": Vector2i(0, 1), "dir": 2}]},
		"crate": {"name": "Small crate", "category": "storage", "class": "storage", "height": "low", "sprite": "barrels",
			"capacity": 40, "cost": {"iron_plate": 2}, "desc": "Holds a few parts."},
		"miner": {"name": "Miner", "category": "extraction", "class": "miner", "height": "tall", "sprite": "machine_barrel",
			"needs_deposit": ["iron_ore", "copper_ore", "limestone"], "cost": {"iron_plate": 2}, "capacity": 10, "on_rough": true,
			"ports": [{"io": "out", "kind": "belt", "cell": Vector2i(0, 0), "dir": 0}], "params": {"rate": 0.5},
			"desc": "Digs ore from the deposit it stands on."},
		"smelter": {"name": "Smelter", "category": "smelting", "class": "machine", "machine": "smelter", "height": "tall",
			"sprite": "machine_generator", "cost": {"iron_plate": 3}, "capacity": 10,
			"ports": [{"io": "in", "kind": "belt", "cell": Vector2i(0, 0), "dir": 2}, {"io": "out", "kind": "belt", "cell": Vector2i(0, 0), "dir": 0}],
			"desc": "Melts ore into ingots."},
		"belt": {"name": "Belt", "category": "belts", "class": "belt", "height": "low", "sprite": "", "cost": {"iron_plate": 1},
			"build_time": 0.6, "params": {"speed": 1.0}, "desc": "Carries items one way."},
		"foundation": {"name": "Foundation", "category": "structures", "class": "foundation", "height": "floor",
			"sprite": "platform_center", "rotatable": false, "build_time": 0.6, "desc": "Level floor to build on."},
	}


static func milestones() -> Dictionary:
	return {
		"0.1": {"tier": 0, "name": "Hub", "desc": "Set up the hub.", "cost": {}, "buildings": ["hub", "crate"], "recipes": []},
		"0.2": {"tier": 0, "name": "First machines", "desc": "Mine and smelt.", "cost": {"iron_ore": 10},
			"buildings": ["miner", "smelter"], "recipes": ["iron_ingot", "copper_ingot"]},
		"0.3": {"tier": 0, "name": "Moving goods", "desc": "Belts.", "cost": {"iron_ingot": 10}, "buildings": ["belt", "foundation"], "recipes": []},
	}


static func tiers() -> Array:
	return [{"name": "Landing", "sections": 0}]


static func elevator() -> Array:
	return []


static func biomes() -> Array:
	return [
		{"name": "Red plains", "ground": Color("c8643f"), "rock_tint": Color("ffffff"), "resources": {"iron_ore": 4, "copper_ore": 3, "limestone": 3}},
		{"name": "Canyons", "ground": Color("8f4a38"), "rock_tint": Color("d9b0a0"), "resources": {}},
		{"name": "Tar basin", "ground": Color("5b4a52"), "rock_tint": Color("9a8f9a"), "resources": {}},
		{"name": "Frost flats", "ground": Color("b9cfdc"), "rock_tint": Color("dfeaf2"), "resources": {}},
		{"name": "Crystal highlands", "ground": Color("5f8f8c"), "rock_tint": Color("a8e0d8"), "resources": {}},
	]
