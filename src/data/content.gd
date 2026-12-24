extends RefCounted
## Game content: the one place Defs loads. The big tables live in items.gd, recipes.gd and buildings.gd.
## See res://src/core/defs.gd for the schema of every table.

const Items := preload("res://src/data/items.gd")
const Recipes := preload("res://src/data/recipes.gd")
const Buildings := preload("res://src/data/buildings.gd")


static func items() -> Dictionary:
	return Items.items()


static func recipes() -> Dictionary:
	return Recipes.recipes()


static func buildings() -> Dictionary:
	return Buildings.buildings()


## What the hub holds when the colony lands, the only goods that are ever in it: food for two astronauts for some twenty days, water for about
## six and the parts for the first miners and smelters. Iron plates can only be made again from milestone 0.6.
static func start_stock() -> Dictionary:
	return {"ration": 24, "drinking_water": 20, "iron_plate": 40}


static func milestones() -> Dictionary:
	var all := {
		"0.1": _m("Hub", "Unpack the hub, lay out a pallet and dig the first ore by hand.", {},
			["pallet", "dig_site"]),
		"0.2": _m("First machines", "Find ore with the scanner, mine it and smelt it.", {"iron_ore": 10},
			["miner", "smelter"], ["iron_ingot", "copper_ingot"], ["scanner"]),
		"0.3": _m("Moving goods", "Let belts carry goods into crates.", {"iron_ingot": 10},
			["belt", "crate"]),
		"0.4": _m("Survival", "Pump water and pipe it to a still before the packed supplies run out.", {"iron_ingot": 15, "copper_ingot": 5},
			["water_pump", "pipe", "still", "canteen"], ["drinking_water"]),
		"0.5": _m("Shelter", "Build more beds and welcome a new astronaut.", {"iron_ingot": 25, "copper_ingot": 10},
			["habitat", "landing_pad"]),
		"0.6": _m("Workbench", "Make simple parts by hand.", {"iron_ingot": 30, "copper_ingot": 15},
			["workbench"], ["hand_iron_plate", "hand_iron_rod"]),

		"1.1": _m("Shaping", "Machines that turn ingots into plates and rods.", {"iron_plate": 15, "iron_rod": 10},
			["constructor"], ["iron_plate", "iron_rod", "copper_plate"]),
		"1.2": _m("Sorting", "Split one belt into many and join them again.", {"iron_plate": 30, "iron_rod": 20},
			["splitter", "merger"]),
		"1.3": _m("Foundation", "Mark the site of the space elevator.", {"iron_plate": 40, "copper_plate": 20},
			["elevator"]),
		"1.4": _m("Farming", "Grow crops, cook fresh meals and keep them safe.", {"iron_plate": 30, "iron_rod": 20, "copper_plate": 20},
			["crop_dome", "kitchen", "food_store"], ["crops", "meal"]),
		"1.5": _m("Bell foundry", "Make the first instruments: bells and chimes.", {"copper_plate": 30, "iron_rod": 30},
			["bell_foundry"], ["bell", "tone_bar", "chime_set"]),
		"1.6": _m("Stockroom", "More room for parts, and gear for the crew to wear.", {"iron_plate": 50, "iron_rod": 20},
			["container", "locker"], ["carry_frame", "tool_belt"]),

		"2.1": _m("Stone", "Dig limestone and turn it into concrete.", {"iron_plate": 60, "iron_rod": 40},
			[], ["concrete"]),
		"2.2": _m("Power", "Burn coal to keep machines at full speed.", {"iron_plate": 60, "copper_plate": 40, "concrete": 20},
			["coal_generator", "power_pole", "lamp"], [], ["power_grid"]),
		"2.3": _m("Speed", "Belts that move twice as fast.", {"iron_plate": 80, "concrete": 30},
			["belt_2"]),
		"2.4": _m("Paving", "Level floors, stairs and paths.", {"concrete": 60, "iron_rod": 40},
			["foundation", "walkway", "stairs", "ramp", "wall", "wall_corner"]),
		"2.5": _m("Clean water", "Clean and store plenty of water.", {"copper_plate": 50, "concrete": 30},
			["purifier", "water_tank"]),
		"2.6": _m("Cymbals", "Hammer cymbals and get ready to pack sets.", {"copper_plate": 60, "bell": 2},
			["packing_station"], ["cymbal"]),
		"2.7": _m("Lookout", "See further and find the way to the canyons.", {"iron_rod": 60, "copper_plate": 60, "concrete": 40},
			["dish", "radar", "sign"], [], ["map_canyons"]),

		"3.1": _m("Foundry", "Make steel from iron and coal.", {"iron_plate": 100, "concrete": 80, "coal": 40},
			["foundry"], ["steel_ingot", "steel_plate"]),
		"3.2": _m("Assembly", "Join two parts into beams and frames.", {"steel_ingot": 60, "iron_plate": 80},
			["assembler"], ["steel_beam", "frame", "trail_boots"]),
		"3.3": _m("Scouting", "Find the way to the oil of the tar basin.", {"steel_plate": 30, "meal": 10, "drinking_water": 10},
			[], [], ["map_tar"]),
		"3.4": _m("Deep mining", "A stronger miner for every deposit.", {"steel_beam": 20, "steel_plate": 40},
			["miner_2"]),
		"3.5": _m("Second level", "Build above the ground.", {"steel_beam": 30, "concrete": 100},
			["platform", "pillar", "belt_lift", "railing"]),
		"3.6": _m("Care", "Treat astronauts who have collapsed.", {"steel_plate": 30, "copper_plate": 60, "drinking_water": 20},
			["medbay"], ["medic_kit"], ["rescue"]),

		"4.1": _m("Wells", "Pump oil, and far more water.", {"steel_beam": 30, "steel_plate": 60, "copper_plate": 60},
			["oil_well", "valve", "big_pump"]),
		"4.2": _m("Refining", "Turn crude oil into plastic.", {"frame": 15, "steel_plate": 80, "concrete": 100},
			["refinery"], ["plastic"]),
		"4.3": _m("Drums", "Make drums, tambourines and drum kits.", {"plastic": 40, "steel_plate": 60},
			["drum_workshop"], ["membrane", "cured_membrane", "shell", "plastic_hoop", "copper_disc", "drum", "tambourine", "drum_kit"]),
		"4.4": _m("Fuel", "Strong generators that run on fuel.", {"plastic": 60, "frame": 20},
			["fuel_generator", "fluid_tank"], ["fuel"]),
		"4.5": _m("Filters", "Send each item down its own belt, into a store as large as you need.", {"plastic": 40, "copper_plate": 100},
			["smart_splitter", "warehouse"]),
		"4.6": _m("Bigger crew", "More beds, more food and better meals.", {"frame": 25, "plastic": 60, "meal": 30},
			["bunk_module", "mess_hall"], ["hearty_meal"], ["better_meals"]),
		"4.7": _m("Monorail", "Trains for goods from far away.", {"steel_beam": 80, "frame": 30, "plastic": 50},
			["track", "station", "tank_station"]),

		"5.1": _m("Wire", "Draw wire and twist it into cable.", {"steel_ingot": 150, "frame": 30},
			["wire_drawer"], ["copper_wire", "steel_wire", "steel_cable"]),
		"5.2": _m("Greenhouse", "Grow trees and cut them into boards.", {"plastic": 100, "steel_beam": 40, "concrete": 150},
			["greenhouse", "sawmill"], ["wood", "board"]),
		"5.3": _m("Luthier", "Make guitars, violins, banjos and pianos.", {"board": 60, "steel_wire": 60, "frame": 30},
			["luthier_bench"], ["strings", "tuning_peg", "key", "guitar", "violin", "banjo", "piano"]),
		"5.4": _m("Manufacturing", "Large machines that join three or four parts.", {"steel_cable": 40, "copper_wire": 100, "frame": 40},
			["manufacturer"], ["motor", "winch_gear", "cabin_panel"]),
		"5.5": _m("Crossings", "Let belts cross over and under each other.", {"steel_plate": 150, "steel_beam": 60},
			["belt_bridge", "underground", "arch"]),
		"5.6": _m("Tuning", "Tune instruments for the later shipments.", {"motor": 10, "guitar": 2, "violin": 2},
			["tuning_station"], ["tuned_guitar", "tuned_violin", "tuned_banjo", "tuned_piano"]),
		"5.7": _m("Frost expedition", "Find the way to the frost flats.", {"motor": 15, "plastic": 100, "meal": 40, "drinking_water": 40},
			["deep_radar"], ["warm_suit"], ["map_frost"]),

		"6.1": _m("Alloy", "Melt copper and tin into brass.", {"tin_ore": 60, "motor": 20, "concrete": 300},
			["alloy_furnace"], ["brass_ingot"]),
		"6.2": _m("Tubing", "Bend brass into tubes and fit valves.", {"brass_ingot": 100, "motor": 25},
			["tube_bender"], ["brass_tube", "valve", "cabin_system"]),
		"6.3": _m("Brass workshop", "Make trumpets, horns and marching sets.", {"brass_tube": 60, "valve": 20, "frame": 50},
			["brass_workshop"], ["trumpet", "horn", "marching_set", "tuned_trumpet", "tuned_horn"]),
		"6.4": _m("Rover", "Drive far without tiring the crew.", {"motor": 40, "frame": 50, "plastic": 150},
			["rover_bay"]),
		"6.5": _m("Rich veins", "The best miner, and the way to the crystal highlands.", {"motor": 50, "steel_beam": 150, "meal": 50},
			["miner_3"], [], ["map_highlands"]),
		"6.6": _m("High lines", "Carry power far and switch it on and off.", {"steel_cable": 150, "frame": 60, "copper_wire": 300},
			["power_tower", "power_switch"]),

		"7.1": _m("Quartz", "Print circuits from quartz and copper wire.", {"quartz": 100, "brass_ingot": 150, "motor": 60},
			["circuit_printer"], ["circuit", "control_unit"]),
		"7.2": _m("Grid", "Power from the sun, stored for the night.", {"circuit": 40, "steel_cable": 200, "plastic": 250},
			["solar_panel", "battery_bank"], ["power_link"]),
		"7.3": _m("Magnets", "Make magnets and wind them into pickups.", {"circuit": 50, "bauxite": 150, "copper_wire": 400},
			[], ["magnet", "pickup"]),
		"7.4": _m("Overdrive", "Run any production machine faster for more power.", {"control_unit": 20, "motor": 100},
			[], [], ["overdrive"]),
		"7.5": _m("Express", "The fastest belts there are.", {"control_unit": 25, "motor": 100, "steel_beam": 300},
			["belt_3"]),
		"7.6": _m("Studio", "Make electric guitars, electric pianos and synthesizers.", {"pickup": 40, "circuit": 100, "board": 200},
			["electronics_studio"], ["plastic_key", "electric_guitar", "electric_piano", "synthesizer",
				"tuned_electric_guitar", "tuned_electric_piano", "tuned_synthesizer"]),

		"8.1": _m("The score", "Read the full order and pack the orchestra.", {"control_unit": 50, "circuit": 200, "motor": 150},
			[], ["orchestra_crate", "percussion_section", "strings_section", "brass_section", "electric_section"]),
		"8.2": _m("Rehearsal", "Send up one instrument from each family.", {"orchestra_crate": 2, "control_unit": 60, "cabin_system": 20}),
		"8.3": _m("Final shipment", "Send the full orchestra and hear the whole piece.", {"orchestra_crate": 6, "circuit": 300, "motor": 250}),
	}
	for id in all:
		all[id]["tier"] = int(id.get_slice(".", 0))
	return all


## Fills in one milestone; its tier comes from its id.
static func _m(milestone_name: String, desc: String, cost: Dictionary, buildings_: Array = [], recipes_: Array = [], flags: Array = []) -> Dictionary:
	return {"name": milestone_name, "desc": desc, "cost": cost, "buildings": buildings_, "recipes": recipes_, "flags": flags}


static func tiers() -> Array:
	return [
		{"name": "Landing", "sections": 0},
		{"name": "Workshop", "sections": 0},
		{"name": "Groundwork", "sections": 0},
		{"name": "Steel", "sections": 1},
		{"name": "Fluids", "sections": 1},
		{"name": "Strings", "sections": 2},
		{"name": "Brass", "sections": 3},
		{"name": "Electronics", "sections": 4},
		{"name": "Orchestra", "sections": 5},
	]


## Entries 0 to 4 are the five tower sections. Entries 5 and 6 are the rehearsal and the final shipment:
## they have nothing to build (empty cost) and open only when their `milestone` is bought.
## `tier` is the tier that must be open before the entry can start (progress checks it).
## Every phrase is 16 beats in C major over the same chords (C, A minor, F, G), so they can play together.
static func elevator() -> Array:
	return [
		{"name": "Foundation and base", "tier": 1, "cost": {"concrete": 100, "iron_plate": 100},
			"ship": {"bell": 6, "chime_set": 4, "cymbal": 6},
			"phrase": [[84, 2], [79, 2], [81, 2], [76, 2], [77, 2], [81, 2], [79, 2], [74, 2]]},
		{"name": "Tower frame", "tier": 3, "cost": {"steel_beam": 100, "concrete": 150},
			"ship": {"drum": 6, "tambourine": 6, "drum_kit": 2},
			"phrase": [[48, 1.5], [48, 0.5], [55, 1], [52, 1], [45, 1.5], [45, 0.5], [52, 1], [48, 1],
				[41, 1.5], [41, 0.5], [48, 1], [45, 1], [43, 1.5], [43, 0.5], [50, 1], [47, 1]]},
		{"name": "Cable and winch", "tier": 5, "cost": {"steel_cable": 100, "motor": 30, "winch_gear": 8},
			"ship": {"tuned_guitar": 4, "tuned_violin": 4, "banjo": 4, "tuned_piano": 2},
			"phrase": [[64, 1], [67, 1], [72, 1.5], [71, 0.5], [69, 1], [72, 1], [76, 2],
				[77, 1], [76, 1], [72, 1], [69, 1], [71, 1], [74, 1], [67, 2]]},
		{"name": "Cargo cabin", "tier": 6, "cost": {"frame": 80, "plastic": 200, "cabin_panel": 30, "cabin_system": 10},
			"ship": {"tuned_trumpet": 6, "tuned_horn": 4, "marching_set": 3},
			"phrase": [[67, 3], [64, 1], [64, 3], [69, 1], [69, 2], [72, 2], [71, 2], [74, 2]]},
		{"name": "Control station", "tier": 7, "cost": {"circuit": 120, "control_unit": 20, "power_link": 20},
			"ship": {"tuned_electric_guitar": 4, "tuned_electric_piano": 3, "tuned_synthesizer": 3},
			"phrase": [[60, 1], [64, 1], [67, 1], [64, 1], [57, 1], [60, 1], [64, 1], [60, 1],
				[53, 1], [57, 1], [60, 1], [57, 1], [55, 1], [59, 1], [62, 1], [67, 1]]},
		{"name": "Rehearsal", "tier": 8, "milestone": "8.2", "cost": {},
			"ship": {"bell": 1, "drum": 1, "tuned_violin": 1, "tuned_trumpet": 1, "tuned_synthesizer": 1},
			"phrase": [[72, 2], [76, 1], [79, 1], [76, 2], [72, 2], [77, 2], [76, 1], [72, 1], [74, 2], [71, 2]]},
		{"name": "Final shipment", "tier": 8, "milestone": "8.3", "cost": {},
			"ship": {"percussion_section": 2, "strings_section": 2, "brass_section": 2, "electric_section": 2, "tuned_banjo": 2, "tambourine": 4},
			"phrase": [[79, 1.5], [76, 0.5], [72, 1], [76, 1], [81, 1.5], [76, 0.5], [72, 1], [76, 1],
				[77, 1], [81, 1], [84, 2], [83, 1], [79, 1], [84, 2]]},
	]


## The rocks in the atlas are orange and a tint can only take colour away, so grey and blue rocks need a
## tint with little red.
static func biomes() -> Array:
	return [
		{"name": "Red plains", "ground": Color("c8643f"), "rock_tint": Color("ffffff"),
			"resources": {"iron_ore": 5, "copper_ore": 4, "limestone": 3, "coal": 1, "water": 2}},
		{"name": "Canyons", "ground": Color("a34a36"), "rock_tint": Color("e0a890"),
			"resources": {"coal": 5, "sulfur": 4, "iron_ore": 1}},
		{"name": "Tar basin", "ground": Color("5f4d52"), "rock_tint": Color("6a8c94"),
			"resources": {"crude_oil": 6, "sulfur": 1}},
		{"name": "Frost flats", "ground": Color("bcd2de"), "rock_tint": Color("78c8ff"),
			"resources": {"water": 3, "bauxite": 4, "tin_ore": 4}},
		{"name": "Crystal highlands", "ground": Color("6a7fa8"), "rock_tint": Color("6cb4ff"),
			"resources": {"quartz": 6, "iron_ore": 2, "copper_ore": 2, "limestone": 1, "coal": 1, "sulfur": 1, "bauxite": 1, "tin_ore": 1}},
	]
