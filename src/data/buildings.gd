extends RefCounted
## All buildings. See res://src/core/defs.gd for the schema and CLAUDE.md for what each class needs.
##
## At facing 0 goods come in at the back (dir 2) and leave at the front (dir 0); extra inputs use the
## sides (dirs 1 and 3). Every recipe input has its own port, and no two ports of a building share a side
## of a cell. A door never shares a side of a cell with a port. Pieces whose picture is drawn by the owning
## system have sprite "".

const Gear := preload("res://src/data/gear.gd")
const ORES := ["iron_ore", "copper_ore", "limestone", "coal", "sulfur", "bauxite", "tin_ore", "quartz"]


static func buildings() -> Dictionary:
	var all := {}
	_base(all)
	_extraction(all)
	_production(all)
	_instruments(all)
	_belts(all)
	_pipes(all)
	_storage(all)
	_power(all)
	_transport(all)
	_structures(all)
	_crew(all)
	return all


# ---------------------------------------------------------------- helpers

## A belt or pipe port on footprint cell (x, y), facing `dir`.
static func _in(x: int, y: int, dir: int, kind: String = "belt") -> Dictionary:
	return {"io": "in", "kind": kind, "cell": Vector2i(x, y), "dir": dir}


static func _out(x: int, y: int, dir: int, kind: String = "belt") -> Dictionary:
	return {"io": "out", "kind": kind, "cell": Vector2i(x, y), "dir": dir}


static func _add(all: Dictionary, id: String, b_name: String, category: String, cls: String, desc: String, d: Dictionary) -> void:
	d["name"] = b_name
	d["category"] = category
	d["class"] = cls
	d["desc"] = desc
	all[id] = d


## A machine that runs the recipes of `group`.
static func _machine(all: Dictionary, id: String, b_name: String, category: String, group: String, desc: String, d: Dictionary) -> void:
	d["machine"] = group
	if not d.has("capacity"): d["capacity"] = 10
	_add(all, id, b_name, category, "machine", desc, d)


# ---------------------------------------------------------------- tables

static func _base(all: Dictionary) -> void:
	_add(all, "hub", "Hub", "base", "hub", "The home of the crew, with beds for two. It holds the supplies you landed with, and the crew brings the parts for a milestone here. Other goods go into storage.", {
		"size": Vector2i(2, 2), "sprite": "hangar_smallA", "rotatable": false,
		"door": {"cell": Vector2i(1, 1), "dir": 0, "shift": 0.3}})
	# Goods that found no room in storage. The game lays them down itself.
	_add(all, "loose_pile", "Loose goods", "base", "pile", "These found no room in storage. They keep, and the crew puts them away as soon as there is space.", {
		"height": "low", "rotatable": false, "on_rough": true, "build_time": 0.0})
	_add(all, "dish", "Satellite dish", "base", "dish", "Clears the shadow far around it once.", {
		"sprite": "satelliteDish", "sprite_scale": 1.5, "cost": {"iron_plate": 20, "copper_plate": 20, "concrete": 10},
		"build_time": 12.0, "params": {"radius": 40}})
	_add(all, "radar", "Radar tower", "base", "radar", "Slowly finds every deposit of the resources you choose.", {
		"size": Vector2i(2, 2), "sprite": "satelliteDish_detailed", "sprite_scale": 2.5, "power": 10.0,
		"cost": {"iron_plate": 40, "copper_plate": 40, "iron_rod": 30, "concrete": 20}, "build_time": 16.0,
		"params": {"radius": 60, "deep": false}})
	_add(all, "deep_radar", "Deep radar", "base", "radar", "Scans a whole biome and shows how rich each deposit is.", {
		"size": Vector2i(2, 2), "sprite": "satelliteDish_large", "sprite_scale": 2.4, "power": 40.0,
		"cost": {"motor": 10, "frame": 10, "copper_wire": 60, "concrete": 60}, "build_time": 30.0,
		"params": {"radius": 150, "deep": true}})
	_add(all, "elevator", "Space elevator", "elevator", "elevator", "Lifts instruments into space. Bring it what each section needs.", {
		"size": Vector2i(3, 3), "sprite": "platform_large", "sprite_scale": 1.55, "rotatable": false,
		"cost": {"iron_plate": 40, "iron_rod": 20}, "build_time": 20.0,
		"ports": [_in(0, 1, 2), _in(1, 0, 3), _in(1, 2, 1), _in(2, 1, 0)]})


static func _extraction(all: Dictionary) -> void:
	_add(all, "dig_site", "Dig site", "extraction", "miner", "An open pit worked by hand. Free but slow.", {
		"height": "low", "sprite": "supports_low", "sprite_scale": 0.9, "capacity": 10, "on_rough": true, "build_time": 2.0,
		"needs_deposit": ["iron_ore", "copper_ore", "limestone", "coal"],
		"ports": [_out(0, 0, 0)], "params": {"rate": 0.2}})
	_add(all, "miner", "Miner", "extraction", "miner", "Digs ore from the deposit it stands on.", {
		"sprite": "machine_barrel", "sprite_scale": 1.35, "capacity": 20, "on_rough": true, "power": 2.0, "build_time": 4.0,
		"needs_deposit": ORES.duplicate(), "cost": {"iron_plate": 4},
		"ports": [_out(0, 0, 0)], "params": {"rate": 0.5}})
	_add(all, "miner_2", "Miner Mk2", "extraction", "miner", "Digs twice as fast as the first miner.", {
		"sprite": "machine_barrelLarge", "sprite_scale": 1.6, "capacity": 30, "on_rough": true, "power": 6.0, "build_time": 8.0,
		"needs_deposit": ORES.duplicate(), "cost": {"steel_plate": 6, "steel_beam": 3, "iron_rod": 6},
		"ports": [_out(0, 0, 0)], "params": {"rate": 1.0}})
	_add(all, "miner_3", "Miner Mk3", "extraction", "miner", "A heavy drill. The more ore under it, the faster it digs.", {
		"size": Vector2i(2, 2), "sprite": "rocket_baseB", "sprite_scale": 1.55, "capacity": 50, "on_rough": true, "power": 16.0, "build_time": 16.0,
		"needs_deposit": ORES.duplicate(), "cost": {"motor": 6, "frame": 4, "steel_plate": 20},
		"ports": [_out(1, 0, 0)], "params": {"rate": 1.5, "per_cell": true}})
	_add(all, "water_pump", "Water pump", "extraction", "miner", "Pumps water from the ground. Lead it on with pipes.", {
		"sprite": "pipe_ringHighEnd", "tint": Color("8fcfff"), "capacity": 20, "on_rough": true, "power": 2.0, "build_time": 4.0,
		"needs_deposit": ["water"], "cost": {"iron_plate": 3, "copper_ingot": 3},
		"ports": [_out(0, 0, 0, "pipe")], "params": {"rate": 1.0}})
	_add(all, "big_pump", "Deep water pump", "extraction", "miner", "A large pump. The more water under it, the faster it pumps.", {
		"size": Vector2i(2, 2), "sprite": "machine_barrelLarge", "sprite_scale": 2.9, "tint": Color("7fb8ff"),
		"capacity": 60, "on_rough": true, "power": 10.0, "build_time": 12.0,
		"needs_deposit": ["water"], "cost": {"steel_plate": 15, "steel_beam": 5, "copper_plate": 15},
		"ports": [_out(1, 0, 0, "pipe")], "params": {"rate": 1.5, "per_cell": true}})
	_add(all, "oil_well", "Oil well", "extraction", "miner", "Pumps crude oil from a tar deposit.", {
		"size": Vector2i(2, 2), "sprite": "rocket_baseA", "sprite_scale": 1.5, "tint": Color("b89a90"),
		"capacity": 60, "on_rough": true, "power": 12.0, "build_time": 14.0,
		"needs_deposit": ["crude_oil"], "cost": {"steel_beam": 10, "steel_plate": 20, "concrete": 20},
		"ports": [_out(1, 0, 0, "pipe")], "params": {"rate": 1.5}})


static func _production(all: Dictionary) -> void:
	_machine(all, "smelter", "Smelter", "smelting", "smelter", "Melts ore into ingots.", {
		"sprite": "machine_generator", "sprite_scale": 1.45, "power": 4.0, "build_time": 4.0, "cost": {"iron_plate": 3},
		"ports": [_in(0, 0, 2), _out(0, 0, 0)]})
	_machine(all, "foundry", "Foundry", "smelting", "foundry", "Melts two materials into one stronger metal.", {
		"size": Vector2i(2, 2), "sprite": "rocket_finsB", "sprite_scale": 1.8, "power": 16.0, "build_time": 10.0, "capacity": 16,
		"cost": {"iron_plate": 25, "concrete": 25, "copper_plate": 10},
		"ports": [_in(0, 0, 2), _in(0, 1, 2), _out(1, 0, 0)]})
	_machine(all, "alloy_furnace", "Alloy furnace", "smelting", "foundry", "A foundry that works three times as fast.", {
		"size": Vector2i(2, 2), "sprite": "rocket_finsA", "sprite_scale": 1.8, "tint": Color("ffd27a"), "power": 28.0, "build_time": 16.0, "capacity": 24,
		"cost": {"motor": 6, "steel_plate": 30, "concrete": 60}, "params": {"speed": 3.0},
		"ports": [_in(0, 0, 2), _in(0, 1, 2), _out(1, 0, 0)]})
	_machine(all, "workbench", "Workbench", "production", "workbench", "Makes simple parts by hand. Slow, but needs no power.", {
		"sprite": "desk_computerCorner", "sprite_scale": 1.15, "build_time": 4.0, "cost": {"iron_ingot": 10, "copper_ingot": 4},
		"ports": [_in(0, 0, 2), _out(0, 0, 0)]})
	_machine(all, "constructor", "Constructor", "production", "constructor", "Shapes one material into parts.", {
		"sprite": "corridor_detailed", "sprite_scale": 0.92, "power": 4.0, "build_time": 6.0, "cost": {"iron_plate": 8, "iron_rod": 6},
		"ports": [_in(0, 0, 2), _out(0, 0, 0)]})
	_machine(all, "assembler", "Assembler", "production", "assembler", "Joins two parts into one.", {
		"size": Vector2i(2, 2), "sprite": "hangar_smallB", "sprite_scale": 0.95, "tint": Color("a8c8f0"), "power": 12.0, "build_time": 10.0, "capacity": 16,
		"cost": {"steel_plate": 16, "iron_rod": 20, "concrete": 20},
		"ports": [_in(0, 0, 2), _in(0, 1, 2), _out(1, 0, 0)]})
	_machine(all, "refinery", "Refinery", "production", "refinery", "Turns oil into plastic, membranes and fuel.", {
		"size": Vector2i(2, 2), "sprite": "rocket_sidesB", "sprite_scale": 1.7, "power": 30.0, "build_time": 14.0, "capacity": 20,
		"cost": {"frame": 5, "steel_plate": 25, "copper_plate": 20},
		"ports": [_in(0, 0, 2, "pipe"), _in(0, 1, 2), _out(1, 0, 0), _out(1, 1, 0, "pipe")]})
	_machine(all, "manufacturer", "Manufacturer", "production", "manufacturer", "Joins three or four parts into one, and builds organs.", {
		"size": Vector2i(3, 2), "sprite": "hangar_largeB", "sprite_scale": 0.97, "power": 60.0, "build_time": 20.0, "capacity": 20,
		"cost": {"frame": 12, "steel_plate": 40, "copper_wire": 60, "plastic": 30},
		"ports": [_in(0, 0, 2), _in(0, 1, 2), _in(1, 0, 3), _in(1, 1, 1), _out(2, 0, 0)]})
	_machine(all, "crop_dome", "Crop dome", "production", "crop_dome", "Grows crops from water.", {
		"size": Vector2i(2, 2), "sprite": "hangar_roundGlass", "sprite_scale": 1.68, "tint": Color(1.5, 2.6, 1.3), "power": 6.0, "build_time": 10.0,
		"cost": {"iron_plate": 20, "iron_rod": 15, "copper_plate": 10},
		"ports": [_in(0, 0, 2, "pipe"), _out(1, 0, 0)]})
	_machine(all, "greenhouse", "Greenhouse", "production", "greenhouse", "Grows trees for wood from water.", {
		"size": Vector2i(3, 3), "sprite": "hangar_roundGlass", "sprite_scale": 2.5, "tint": Color(0.75, 1.5, 1.2), "power": 10.0, "build_time": 16.0, "capacity": 16,
		"cost": {"plastic": 40, "steel_beam": 12, "concrete": 40},
		"ports": [_in(0, 1, 2, "pipe"), _out(2, 1, 0)]})
	_machine(all, "kitchen", "Kitchen", "production", "kitchen", "Cooks crops into meals.", {
		"size": Vector2i(2, 2), "sprite": "hangar_roundA", "sprite_scale": 1.68, "tint": Color("ffc890"), "power": 6.0, "build_time": 8.0,
		"cost": {"iron_plate": 20, "copper_plate": 15, "iron_rod": 10},
		"ports": [_in(0, 0, 2), _in(0, 1, 2, "pipe"), _in(0, 0, 3), _out(1, 0, 0)]})
	_machine(all, "still", "Water still", "production", "purifier", "Boils water until it is safe to drink. Slow, but needs no power.", {
		"sprite": "machine_barrel", "sprite_scale": 1.3, "tint": Color("9ad8ff"), "build_time": 4.0,
		"cost": {"iron_plate": 3, "copper_ingot": 4}, "params": {"speed": 0.5},
		"ports": [_in(0, 0, 2, "pipe"), _out(0, 0, 0)]})
	_machine(all, "purifier", "Water purifier", "production", "purifier", "Cleans and bottles drinking water quickly.", {
		"sprite": "rocket_sidesA", "sprite_scale": 1.05, "tint": Color("a8e4ff"), "power": 6.0, "build_time": 8.0, "capacity": 20,
		"cost": {"copper_plate": 15, "iron_plate": 15, "concrete": 10}, "params": {"speed": 2.0},
		"ports": [_in(0, 0, 2, "pipe"), _out(0, 0, 0)]})
	_machine(all, "sawmill", "Sawmill", "production", "sawmill", "Cuts wood into boards.", {
		"sprite": "corridor_open", "sprite_scale": 0.92, "tint": Color("e0a868"), "power": 6.0, "build_time": 8.0,
		"cost": {"steel_plate": 15, "steel_beam": 4, "iron_rod": 15},
		"ports": [_in(0, 0, 2), _out(0, 0, 0)]})
	_machine(all, "wire_drawer", "Wire drawer", "production", "wire_drawer", "Pulls ingots into wire and twists wire into cable.", {
		"sprite": "pipe_ring", "sprite_scale": 1.05, "tint": Color("ffc8a0"), "power": 6.0, "build_time": 8.0, "capacity": 16,
		"cost": {"steel_plate": 12, "frame": 2, "copper_plate": 10},
		"ports": [_in(0, 0, 2), _out(0, 0, 0)]})
	_machine(all, "tube_bender", "Tube bender", "production", "tube_bender", "Bends brass into tubes.", {
		"sprite": "pipe_split", "sprite_scale": 1.05, "tint": Color("ffdc70"), "power": 8.0, "build_time": 10.0,
		"cost": {"motor": 3, "steel_plate": 20, "brass_ingot": 10},
		"ports": [_in(0, 0, 2), _out(0, 0, 0)]})
	_machine(all, "circuit_printer", "Circuit printer", "production", "circuit_printer", "Prints circuits from quartz and copper wire.", {
		"sprite": "corridor_windowClosed", "sprite_scale": 0.92, "tint": Color("90f0b0"), "power": 14.0, "build_time": 12.0, "capacity": 12,
		"cost": {"motor": 5, "frame": 5, "plastic": 30, "copper_wire": 40},
		"ports": [_in(0, 0, 2), _in(0, 0, 3), _out(0, 0, 0)]})


static func _instruments(all: Dictionary) -> void:
	_machine(all, "bell_foundry", "Bell foundry", "instruments", "bell_foundry", "Makes bells, chimes, cymbals and xylophones.", {
		"size": Vector2i(2, 2), "sprite": "rocket_topB", "sprite_scale": 1.9, "tint": Color("ffd890"), "power": 8.0, "build_time": 10.0,
		"cost": {"iron_plate": 25, "copper_plate": 20, "iron_rod": 15},
		"ports": [_in(0, 0, 2), _in(0, 1, 2), _out(1, 0, 0)]})
	_machine(all, "drum_workshop", "Drum workshop", "instruments", "drum_workshop", "Builds drums and tambourines.", {
		"size": Vector2i(2, 2), "sprite": "rocket_fuelA", "sprite_scale": 2.1, "tint": Color("ff8a80"), "power": 14.0, "build_time": 12.0,
		"cost": {"frame": 6, "steel_plate": 25, "plastic": 20},
		"ports": [_in(0, 0, 2), _in(0, 1, 2), _in(0, 0, 3), _out(1, 0, 0)]})
	_machine(all, "luthier_bench", "Luthier bench", "instruments", "luthier_bench", "Builds guitars, violins, banjos, pianos, harps and accordions.", {
		"size": Vector2i(2, 2), "sprite": "hangar_smallB", "sprite_scale": 0.95, "tint": Color("d89a60"), "power": 16.0, "build_time": 14.0, "capacity": 20,
		"cost": {"board": 30, "frame": 8, "steel_plate": 25},
		"ports": [_in(0, 0, 2), _in(0, 1, 2), _in(0, 0, 3), _in(0, 1, 1), _out(1, 0, 0)]})
	_machine(all, "brass_workshop", "Brass workshop", "instruments", "brass_workshop", "Builds trumpets, French horns and saxophones.", {
		"size": Vector2i(2, 2), "sprite": "hangar_roundB", "sprite_scale": 1.68, "tint": Color("ffe07a"), "power": 32.0, "build_time": 16.0, "capacity": 16,
		"cost": {"motor": 8, "brass_ingot": 40, "frame": 10},
		"ports": [_in(0, 0, 2), _in(0, 1, 2), _in(0, 0, 3), _out(1, 0, 0)]})
	_machine(all, "electronics_studio", "Electronics studio", "instruments", "electronics_studio", "Builds electric guitars, electric pianos and synthesizers.", {
		"size": Vector2i(3, 2), "sprite": "hangar_largeB", "sprite_scale": 0.97, "tint": Color("b8a0ff"), "power": 80.0, "build_time": 22.0, "capacity": 24,
		"cost": {"circuit": 30, "motor": 15, "frame": 20, "plastic": 60},
		"ports": [_in(0, 0, 2), _in(0, 1, 2), _in(1, 0, 3), _in(1, 1, 1), _out(2, 0, 0)]})
	_machine(all, "packing_station", "Packing station", "instruments", "packing_station", "Packs instruments into sets.", {
		"size": Vector2i(2, 2), "sprite": "structure_closed", "sprite_scale": 1.75, "power": 6.0, "build_time": 10.0, "capacity": 6,
		"cost": {"iron_plate": 40, "iron_rod": 30, "concrete": 20},
		"ports": [_in(0, 0, 2), _in(0, 1, 2), _in(0, 0, 3), _in(0, 1, 1), _out(1, 0, 0)]})


static func _belts(all: Dictionary) -> void:
	var inout := [_in(0, 0, 2), _out(0, 0, 0)]
	_add(all, "belt", "Belt", "belts", "belt", "Carries items one way.", {
		"height": "low", "cost": {"iron_ingot": 1}, "build_time": 0.6, "params": {"speed": 1.0}})
	_add(all, "belt_2", "Belt Mk2", "belts", "belt", "Carries items twice as fast.", {
		"height": "low", "cost": {"iron_plate": 1, "iron_rod": 1}, "build_time": 0.6, "params": {"speed": 2.0}})
	_add(all, "belt_3", "Belt Mk3", "belts", "belt", "Carries items four times as fast.", {
		"height": "low", "cost": {"steel_plate": 1, "plastic": 1}, "build_time": 0.6, "params": {"speed": 4.0}})
	_add(all, "splitter", "Splitter", "belts", "splitter", "Shares one belt between up to three.", {
		"height": "low", "cost": {"iron_plate": 3, "iron_rod": 2}, "build_time": 1.5,
		"ports": [_in(0, 0, 2), _out(0, 0, 0), _out(0, 0, 3), _out(0, 0, 1)]})
	_add(all, "merger", "Merger", "belts", "merger", "Joins up to three belts into one.", {
		"height": "low", "cost": {"iron_plate": 3, "iron_rod": 2}, "build_time": 1.5,
		"ports": [_in(0, 0, 2), _in(0, 0, 3), _in(0, 0, 1), _out(0, 0, 0)]})
	_add(all, "smart_splitter", "Smart splitter", "belts", "smart_splitter", "Sends each item to the side you choose.", {
		"height": "low", "cost": {"steel_plate": 4, "plastic": 4, "copper_plate": 4}, "build_time": 2.0,
		"ports": [_in(0, 0, 2), _out(0, 0, 0), _out(0, 0, 3), _out(0, 0, 1)]})
	_add(all, "belt_bridge", "Belt bridge", "belts", "belt_bridge", "Carries a belt over another belt or a pipe.", {
		"height": "low", "cost": {"steel_plate": 4, "steel_beam": 1}, "build_time": 2.0, "ports": inout.duplicate(true)})
	_add(all, "underground", "Underground belt", "belts", "underground", "Takes a belt under whatever is in the way.", {
		"height": "low", "cost": {"steel_plate": 6, "concrete": 4}, "build_time": 2.5, "params": {"range": 6}})
	_add(all, "belt_lift", "Belt lift", "belts", "belt_lift", "Moves items between the ground and the upper level.", {
		"height": "low", "cost": {"steel_beam": 2, "iron_plate": 4}, "build_time": 2.5})


static func _pipes(all: Dictionary) -> void:
	_add(all, "pipe", "Pipe", "pipes", "pipe", "Carries fluids.", {
		"on_rough": true, "height": "low", "rotatable": false, "cost": {"copper_ingot": 1}, "build_time": 0.6})
	_add(all, "valve", "Valve", "pipes", "valve", "A pipe you can close.", {
		"on_rough": true, "height": "low", "rotatable": false, "cost": {"copper_plate": 2, "iron_rod": 1}, "build_time": 1.0})
	_add(all, "water_tank", "Water tank", "pipes", "tank", "Keeps a reserve of water or another fluid.", {
		"sprite": "rocket_fuelB", "sprite_scale": 1.1, "tint": Color("8fc4ff"), "capacity": 200, "build_time": 6.0,
		"cost": {"iron_plate": 20, "copper_plate": 10},
		"ports": [_in(0, 0, 2, "pipe"), _out(0, 0, 0, "pipe")]})
	_add(all, "fluid_tank", "Fluid tank", "pipes", "tank", "Holds a large amount of one fluid.", {
		"size": Vector2i(2, 2), "sprite": "rocket_fuelB", "sprite_scale": 1.9, "tint": Color("ffb870"), "capacity": 1000, "build_time": 12.0,
		"cost": {"steel_plate": 30, "plastic": 20, "concrete": 20},
		"ports": [_in(0, 0, 2, "pipe"), _in(0, 1, 2, "pipe"), _out(1, 0, 0, "pipe"), _out(1, 1, 0, "pipe")]})


static func _storage(all: Dictionary) -> void:
	# The ladder: what is new in each step is room, and from the crate on belts. Everything up to the crate is paid
	# with what a colony without workbench can make again.
	_add(all, "pallet", "Storage pallet", "storage", "storage", "An open stack for two kinds of goods. Put it where the crew works. Too small for belts.", {
		"height": "low", "capacity": 24, "cost": {"iron_plate": 1}, "build_time": 1.5, "params": {"kinds": 2}})
	_add(all, "crate", "Crate", "storage", "storage", "Holds a few parts. A belt can run in at the blue mark and out at the orange one.", {
		"height": "low", "sprite": "barrels", "sprite_scale": 1.45, "tint": Color("b8d8ff"), "capacity": 80, "cost": {"iron_ingot": 6}, "build_time": 2.0,
		"ports": [_in(0, 0, 2), _out(0, 0, 0)]})
	# Kept for old saves, where belts end in it. No milestone brings it any more.
	_add(all, "delivery_port", "Delivery port", "storage", "storage", "An older kind of crate with two ways in for belts.", {
		"sprite": "corridor_end", "sprite_scale": 1.0, "capacity": 120, "params": {"each": true}, "retired": true, "cost": {"iron_plate": 4}, "build_time": 4.0,
		"ports": [_in(0, 0, 2), _in(0, 0, 0)]})
	_add(all, "container", "Storage container", "storage", "storage", "Holds many parts. Works with belts.", {
		"sprite": "monorail_trainBox", "sprite_scale": 1.15, "capacity": 300, "cost": {"iron_plate": 20, "iron_rod": 10}, "build_time": 6.0,
		"ports": [_in(0, 0, 2), _out(0, 0, 0)]})
	_add(all, "crusher", "Crusher", "storage", "storage", "Destroys whatever a belt brings. For goods you have too many of.", {
		"sprite": "machine_barrel", "sprite_scale": 1.7, "tint": Color("c9826a"), "capacity": 1, "build_time": 5.0,
		"cost": {"iron_ingot": 12}, "params": {"crush": true},
		"ports": [_in(0, 0, 2)]})
	_add(all, "food_store", "Food store", "storage", "storage", "Keeps food and drinking water only, so ore can never take their place.", {
		"sprite": "monorail_trainPassenger", "sprite_scale": 1.15, "tint": Color("b0f0a0"), "capacity": 160, "build_time": 6.0,
		"cost": {"iron_plate": 12, "copper_plate": 6}, "params": {"accept": ["ration", "meal", "drinking_water", "crops"]},
		"ports": [_in(0, 0, 2), _out(0, 0, 0)]})
	_add(all, "warehouse", "Large warehouse", "storage", "storage", "Holds a mountain of parts. Works with belts.", {
		"size": Vector2i(3, 2), "sprite": "hangar_largeA", "sprite_scale": 0.97, "capacity": 2000, "build_time": 24.0,
		"cost": {"steel_beam": 60, "frame": 20, "concrete": 150},
		"ports": [_in(0, 0, 2), _in(0, 1, 2), _out(2, 0, 0), _out(2, 1, 0)]})


static func _power(all: Dictionary) -> void:
	_add(all, "coal_generator", "Coal generator", "power", "generator", "Burns coal to make power.", {
		"size": Vector2i(2, 2), "sprite": "machine_generatorLarge", "sprite_scale": 1.6, "gen": 40.0, "capacity": 20, "build_time": 10.0,
		"cost": {"iron_plate": 30, "copper_plate": 20, "concrete": 15}, "params": {"fuel": {"coal": 4.0}},
		"ports": [_in(0, 0, 2)]})
	_add(all, "fuel_generator", "Fuel generator", "power", "generator", "Burns fuel to make a lot of power.", {
		"size": Vector2i(2, 2), "sprite": "machine_generatorLarge", "sprite_scale": 1.6, "tint": Color("ff9a88"), "gen": 200.0, "capacity": 40, "build_time": 16.0,
		"cost": {"frame": 10, "steel_plate": 30, "plastic": 20}, "params": {"fuel": {"fuel": 3.0}},
		"ports": [_in(0, 0, 2, "pipe")]})
	_add(all, "solar_panel", "Solar panel", "power", "generator", "Makes a little power from sunlight. Needs no fuel.", {
		"sprite": "platform_low", "sprite_scale": 1.0, "tint": Color("6a86e8"), "gen": 15.0, "build_time": 6.0,
		"cost": {"circuit": 4, "copper_wire": 20, "steel_plate": 6}, "params": {"fuel": {}}})
	_add(all, "battery_bank", "Battery bank", "power", "battery", "Stores spare power for later.", {
		"sprite": "rocket_fuelA", "sprite_scale": 1.25, "tint": Color("a0f088"), "build_time": 8.0,
		"cost": {"sulfur": 20, "circuit": 5, "plastic": 20, "copper_wire": 40}, "params": {"store": 3000.0}})
	_add(all, "cable", "Cable", "power", "cable", "Brings power from one end to the other. It runs in the ground, under belts and pipes, and never crosses another cable.", {
		"on_rough": true, "height": "buried", "rotatable": false, "cost": {"copper_ingot": 1}, "build_time": 0.4})
	_add(all, "power_pole", "Junction box", "power", "pole", "Joins cables. The only place where a cable can split into several. A machine right beside it needs no cable.", {
		"on_rough": true, "height": "low", "rotatable": false, "build_time": 1.5,
		"cost": {"iron_rod": 2, "copper_plate": 2}})
	# Kept for old saves, where it joins cables like any junction box.
	_add(all, "power_tower", "Old junction box", "power", "pole", "Joins cables, like a junction box.", {
		"on_rough": true, "height": "low", "rotatable": false, "retired": true, "build_time": 6.0,
		"cost": {"steel_beam": 6, "steel_cable": 6, "concrete": 10}})
	_add(all, "power_switch", "Switch box", "power", "switch", "A junction box you can turn off.", {
		"on_rough": true, "height": "low", "rotatable": false, "build_time": 2.0,
		"cost": {"iron_rod": 4, "copper_wire": 10, "plastic": 4}})


static func _transport(all: Dictionary) -> void:
	_add(all, "track", "Track", "transport", "track", "A rail for trains.", {
		"on_rough": true, "height": "low", "sprite": "", "cost": {"steel_beam": 1, "iron_rod": 2}, "build_time": 0.8})
	_add(all, "station", "Cargo station", "transport", "station", "Loads and unloads cargo cars.", {
		"size": Vector2i(2, 1), "sprite": "platform_long", "sprite_turn": 1, "sprite_scale": 1.05, "capacity": 100, "power": 6.0, "build_time": 12.0,
		"cost": {"frame": 8, "steel_plate": 20, "concrete": 30}, "params": {"cargo": "solid", "stores": true},
		"ports": [_in(0, 0, 3), _out(1, 0, 3)]})
	_add(all, "tank_station", "Tank station", "transport", "station", "Loads and unloads tank cars.", {
		"size": Vector2i(2, 1), "sprite": "platform_long", "sprite_turn": 1, "sprite_scale": 1.05, "tint": Color("90c8ff"), "capacity": 200, "power": 6.0, "build_time": 12.0,
		"cost": {"frame": 8, "steel_plate": 20, "plastic": 20}, "params": {"cargo": "fluid", "stores": true},
		"ports": [_in(0, 0, 3, "pipe"), _out(1, 0, 3, "pipe")]})
	_add(all, "rover_bay", "Rover bay", "transport", "rover_bay", "Home of the rover.", {
		"size": Vector2i(2, 2), "sprite": "hangar_smallA", "sprite_scale": 0.95, "tint": Color("c8b0a0"), "capacity": 40, "power": 6.0, "build_time": 16.0,
		"cost": {"motor": 10, "frame": 12, "steel_plate": 40}})


static func _structures(all: Dictionary) -> void:
	_add(all, "foundation", "Foundation", "structures", "foundation", "Level floor to build on.", {
		"height": "floor", "sprite": "platform_center", "rotatable": false, "cost": {"concrete": 1}, "build_time": 0.6})
	_add(all, "platform", "Raised platform", "structures", "platform", "A floor above the ground. Low pieces fit underneath.", {
		"height": "floor", "sprite": "platform_small", "sprite_scale": 1.1, "rotatable": false, "cost": {"steel_beam": 1, "concrete": 1}, "build_time": 1.5,
		"params": {"level": 1}})
	_add(all, "walkway", "Walkway", "structures", "walkway", "A path astronauts walk faster on.", {
		"height": "floor", "sprite": "platform_straight", "cost": {"concrete": 1, "iron_rod": 1}, "build_time": 0.6})
	_add(all, "stairs", "Stairs", "structures", "stairs", "Leads up to a platform or over a cliff edge.", {
		"height": "low", "sprite": "stairs", "sprite_turn": 2, "sprite_scale": 1.2, "cost": {"iron_rod": 4, "iron_plate": 2}, "build_time": 3.0, "on_rough": true})
	_add(all, "ramp", "Ramp", "structures", "stairs", "A gentle way up to a platform or over a cliff edge.", {
		"height": "low", "sprite": "terrain_ramp", "sprite_turn": 2, "tint": Color(0.78, 1.25, 1.6), "cost": {"concrete": 6}, "build_time": 3.0, "on_rough": true})
	_add(all, "wall", "Wall", "structures", "deco", "Keeps things apart.", {
		"sprite": "corridor_wall", "cost": {"concrete": 2}, "build_time": 1.0})
	_add(all, "wall_corner", "Wall corner", "structures", "deco", "Joins two walls with a round corner.", {
		"sprite": "corridor_wallCorner", "cost": {"concrete": 2}, "build_time": 1.0})
	_add(all, "pillar", "Support pillar", "structures", "deco", "Legs for a raised platform.", {
		"height": "low", "sprite": "supports_low", "sprite_scale": 1.0, "rotatable": false, "cost": {"steel_beam": 1}, "build_time": 1.0})
	_add(all, "railing", "Railing", "structures", "deco", "Marks the edge of a floor.", {
		"height": "low", "sprite": "rail_middle", "cost": {"iron_rod": 2}, "build_time": 0.6})
	_add(all, "lamp", "Lamp", "structures", "deco", "Makes a work area feel like home.", {
		"height": "tall", "sprite": "chimney", "sprite_scale": 0.55, "tint": Color("ffe9a0"), "rotatable": false, "cost": {"iron_rod": 2, "copper_plate": 1}, "build_time": 1.0})
	_add(all, "sign", "Sign", "structures", "deco", "Points the way.", {
		"height": "low", "sprite": "desk_computerScreen", "sprite_scale": 1.1, "cost": {"iron_plate": 2, "iron_rod": 1}, "build_time": 1.0})
	_add(all, "arch", "Arch", "structures", "deco", "A proud gate astronauts can step through.", {
		"height": "low", "sprite": "gate_complex", "sprite_scale": 1.3, "cost": {"steel_beam": 4, "steel_plate": 4}, "build_time": 4.0})
	_add(all, "music_circle", "Music circle", "crew", "music_spot", "A lamp to sit around. Up to 4 play, others come to listen.", {
		"size": Vector2i(2, 2), "height": "low", "sprite": "platform_large", "sprite_scale": 1.05, "tint": Color("e8b890"), "rotatable": false,
		"cost": {"iron_plate": 8, "iron_rod": 6}, "build_time": 5.0, "params": {"players": 4, "radius": 6}})
	_add(all, "bandstand", "Bandstand", "crew", "music_spot", "A stage for 7 players, and room for everyone to listen.", {
		"size": Vector2i(3, 3), "height": "low", "sprite": "platform_large", "sprite_scale": 1.55, "tint": Color("d8a888"), "rotatable": false,
		"cost": {"board": 20, "steel_beam": 8, "concrete": 30}, "build_time": 12.0, "params": {"players": 7, "radius": 10}})
	# No milestone brings this one: the crew system unlocks it when someone has died.
	_add(all, "memorial", "Memorial", "structures", "deco", "A quiet place to remember those we lost.", {
		"height": "tall", "sprite": "pipe_supportLow", "sprite_scale": 1.0, "tint": Color(0.8, 1.05, 2.2), "rotatable": false, "cost": {"concrete": 6, "iron_plate": 2}, "build_time": 4.0})


static func _crew(all: Dictionary) -> void:
	_add(all, "habitat", "Habitat", "crew", "habitat", "A warm bed for two astronauts.", {
		"size": Vector2i(2, 2), "sprite": "hangar_roundA", "sprite_scale": 1.68, "build_time": 12.0,
		"cost": {"iron_ingot": 25, "copper_ingot": 10}, "params": {"beds": 2},
		"door": {"cell": Vector2i(1, 1), "dir": 0, "shift": 0.3, "wall": 0.12}})
	_add(all, "bunk_module", "Bunk module", "crew", "habitat", "Beds for four astronauts in little space.", {
		"size": Vector2i(2, 2), "sprite": "hangar_smallA", "sprite_scale": 0.95, "tint": Color("b8dcc8"), "build_time": 14.0,
		"cost": {"frame": 8, "plastic": 30, "steel_plate": 20}, "params": {"beds": 4},
		"door": {"cell": Vector2i(1, 1), "dir": 0, "shift": 0.3}})
	_add(all, "canteen", "Canteen", "crew", "canteen", "The crew comes here to eat and drink. Astronauts stock it from storage, or a belt can bring food and water to its blue marks.", {
		"sprite": "corridor_window", "sprite_scale": 0.92, "capacity": 40, "build_time": 8.0,
		"cost": {"iron_ingot": 12, "copper_ingot": 6}, "params": {"stores": true, "accept": ["ration", "meal", "drinking_water"]},
		# Belts use the open ends, people the hatch in the side.
		"door": {"cell": Vector2i(0, 0), "dir": 1, "wall": 0.13, "step": 3.0},
		"ports": [_in(0, 0, 2), _in(0, 0, 0)]})
	_add(all, "mess_hall", "Mess hall", "crew", "canteen", "A large canteen for a large crew.", {
		"size": Vector2i(2, 2), "sprite": "hangar_smallA", "sprite_scale": 0.95, "tint": Color("ffd0a0"), "capacity": 160, "build_time": 14.0,
		"cost": {"frame": 6, "plastic": 25, "steel_plate": 25}, "params": {"stores": true, "accept": ["ration", "meal", "drinking_water"]},
		"door": {"cell": Vector2i(1, 1), "dir": 0, "shift": 0.3},
		"ports": [_in(0, 0, 2), _in(0, 1, 2)]})
	_add(all, "medbay", "Medical bay", "crew", "medbay", "The hurt, the sick and the collapsed get well here.", {
		"size": Vector2i(2, 2), "sprite": "hangar_roundB", "sprite_scale": 1.68, "tint": Color("ffb0b8"), "power": 4.0, "build_time": 14.0,
		"cost": {"steel_plate": 25, "concrete": 30, "copper_plate": 20}, "params": {"beds": 2},
		"door": {"cell": Vector2i(1, 1), "dir": 0, "shift": 0.3, "wall": 0.12}})
	_add(all, "locker", "Gear locker", "crew", "storage", "Keeps what astronauts wear: carry frames, tool belts, boots. They come and put it on by themselves.", {
		"sprite": "monorail_trainBox", "sprite_scale": 0.7, "tint": Color("a8b8ff"), "capacity": 30, "cost": {"iron_plate": 4}, "build_time": 2.0, "params": {"accept": Gear.ids(), "gear": true}})
	_add(all, "landing_pad", "Landing pad", "crew", "landing_pad", "New astronauts land here.", {
		"size": Vector2i(2, 2), "height": "low", "sprite": "platform_large", "sprite_scale": 1.05, "rotatable": false, "build_time": 8.0,
		"cost": {"iron_ingot": 20}})
