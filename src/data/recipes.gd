extends RefCounted
## All recipes, grouped by the machine that runs them. See res://src/core/defs.gd for the schema.
## A recipe that is another way to make something has its own id (hand_iron_plate, cured_membrane...).

static func recipes() -> Dictionary:
	return {
		# Smelter: one input
		"iron_ingot": _r("Iron ingot", "smelter", {"iron_ore": 1}, {"iron_ingot": 1}, 2.0),
		"copper_ingot": _r("Copper ingot", "smelter", {"copper_ore": 1}, {"copper_ingot": 1}, 2.0),
		# Workbench: slow and wasteful, but needs nothing else
		"hand_iron_plate": _r("Hand-cut iron plate", "workbench", {"iron_ingot": 2}, {"iron_plate": 1}, 4.0),
		"hand_iron_rod": _r("Hand-cut iron rod", "workbench", {"iron_ingot": 2}, {"iron_rod": 1}, 4.0),
		# Constructor: one input
		"iron_plate": _r("Iron plate", "constructor", {"iron_ingot": 3}, {"iron_plate": 2}, 4.0),
		"iron_rod": _r("Iron rod", "constructor", {"iron_ingot": 1}, {"iron_rod": 1}, 2.0),
		"copper_plate": _r("Copper plate", "constructor", {"copper_ingot": 3}, {"copper_plate": 2}, 4.0),
		"tone_bar": _r("Tone bar", "constructor", {"iron_rod": 1}, {"tone_bar": 1}, 3.0),
		"concrete": _r("Concrete", "constructor", {"limestone": 3}, {"concrete": 2}, 4.0),
		"steel_plate": _r("Steel plate", "constructor", {"steel_ingot": 3}, {"steel_plate": 2}, 4.0),
		"plastic_hoop": _r("Plastic hoop", "constructor", {"plastic": 1}, {"plastic_hoop": 1}, 3.0),
		"copper_disc": _r("Copper discs", "constructor", {"copper_plate": 1}, {"copper_disc": 4}, 3.0),
		"tuning_peg": _r("Tuning pegs", "constructor", {"iron_rod": 1}, {"tuning_peg": 2}, 3.0),
		"key": _r("Wooden keys", "constructor", {"board": 1}, {"key": 4}, 4.0),
		"plastic_key": _r("Plastic keys", "constructor", {"plastic": 1}, {"key": 6}, 4.0),
		# Foundry and alloy furnace: two inputs
		"steel_ingot": _r("Steel ingot", "foundry", {"iron_ingot": 2, "coal": 1}, {"steel_ingot": 2}, 4.0),
		"brass_ingot": _r("Brass ingot", "foundry", {"copper_ingot": 2, "tin_ore": 1}, {"brass_ingot": 2}, 4.0),
		# Assembler: two inputs
		"steel_beam": _r("Steel beam", "assembler", {"steel_ingot": 2, "iron_plate": 1}, {"steel_beam": 1}, 4.0),
		"frame": _r("Frame", "assembler", {"steel_beam": 2, "iron_rod": 4}, {"frame": 1}, 6.0),
		"shell": _r("Shell", "assembler", {"steel_plate": 2, "iron_rod": 2}, {"shell": 1}, 5.0),
		"strings": _r("Strings", "assembler", {"steel_wire": 3, "copper_wire": 2}, {"strings": 1}, 5.0),
		"valve": _r("Valve", "assembler", {"brass_ingot": 1, "iron_rod": 1}, {"valve": 1}, 4.0),
		"magnet": _r("Magnet", "assembler", {"steel_ingot": 1, "bauxite": 2}, {"magnet": 1}, 5.0),
		"pickup": _r("Pickup", "assembler", {"magnet": 1, "copper_wire": 4}, {"pickup": 1}, 6.0),
		"power_link": _r("Power link", "assembler", {"steel_cable": 2, "circuit": 1}, {"power_link": 1}, 8.0),
		# Refinery: one or two inputs, fluids
		"plastic": _r("Plastic", "refinery", {"crude_oil": 3}, {"plastic": 2}, 4.0),
		"membrane": _r("Membrane", "refinery", {"plastic": 2}, {"membrane": 1}, 4.0),
		"cured_membrane": _r("Cured membrane", "refinery", {"crude_oil": 2, "sulfur": 1}, {"membrane": 2}, 6.0),
		"fuel": _r("Fuel", "refinery", {"crude_oil": 3}, {"fuel": 2}, 4.0),
		# Manufacturer: three or four inputs
		"motor": _r("Motor", "manufacturer", {"steel_plate": 1, "iron_rod": 2, "copper_wire": 4}, {"motor": 1}, 8.0),
		"winch_gear": _r("Winch gear", "manufacturer", {"motor": 1, "steel_cable": 4, "steel_plate": 2}, {"winch_gear": 1}, 12.0),
		"cabin_panel": _r("Cabin panel", "manufacturer", {"steel_plate": 2, "plastic": 2, "iron_rod": 2}, {"cabin_panel": 1}, 8.0),
		"cabin_system": _r("Cabin system", "manufacturer", {"motor": 1, "copper_wire": 4, "brass_tube": 2, "plastic": 2}, {"cabin_system": 1}, 14.0),
		"control_unit": _r("Control unit", "manufacturer", {"circuit": 3, "copper_wire": 4, "plastic": 2, "steel_plate": 1}, {"control_unit": 1}, 14.0),
		"orchestra_crate": _r("Orchestra crate", "manufacturer", {"board": 4, "iron_rod": 4, "plastic": 2, "cabin_panel": 1}, {"orchestra_crate": 1}, 16.0),
		# Specialised production
		"copper_wire": _r("Copper wire", "wire_drawer", {"copper_ingot": 1}, {"copper_wire": 2}, 2.0),
		"steel_wire": _r("Steel wire", "wire_drawer", {"steel_ingot": 1}, {"steel_wire": 2}, 2.0),
		"steel_cable": _r("Steel cable", "wire_drawer", {"steel_wire": 4}, {"steel_cable": 1}, 4.0),
		"board": _r("Boards", "sawmill", {"wood": 1}, {"board": 2}, 3.0),
		"brass_tube": _r("Brass tube", "tube_bender", {"brass_ingot": 1}, {"brass_tube": 1}, 3.0),
		"circuit": _r("Circuit", "circuit_printer", {"quartz": 1, "copper_wire": 3}, {"circuit": 1}, 6.0),
		# Food and water
		"drinking_water": _r("Drinking water", "purifier", {"water": 2}, {"drinking_water": 1}, 4.0),
		"crops": _r("Crops", "crop_dome", {"water": 2}, {"crops": 2}, 10.0),
		"wood": _r("Wood", "greenhouse", {"water": 3}, {"wood": 2}, 8.0),
		"meal": _r("Meal", "kitchen", {"crops": 2, "water": 1}, {"meal": 1}, 6.0),
		"hearty_meal": _r("Hearty meals", "kitchen", {"crops": 3, "drinking_water": 1}, {"meal": 3}, 8.0),
		# Instruments
		"bell": _r("Bell", "bell_foundry", {"copper_plate": 2, "iron_rod": 1}, {"bell": 1}, 8.0),
		"chime_set": _r("Chime set", "bell_foundry", {"tone_bar": 5, "iron_rod": 2}, {"chime_set": 1}, 10.0),
		"cymbal": _r("Cymbal", "bell_foundry", {"copper_plate": 3}, {"cymbal": 1}, 8.0),
		"drum": _r("Drum", "drum_workshop", {"shell": 1, "membrane": 2}, {"drum": 1}, 10.0),
		"tambourine": _r("Tambourine", "drum_workshop", {"membrane": 1, "plastic_hoop": 1, "copper_disc": 4}, {"tambourine": 1}, 8.0),
		"guitar": _r("Guitar", "luthier_bench", {"board": 4, "strings": 1, "tuning_peg": 6}, {"guitar": 1}, 12.0),
		"violin": _r("Violin", "luthier_bench", {"board": 2, "strings": 1, "tuning_peg": 4}, {"violin": 1}, 12.0),
		"banjo": _r("Banjo", "luthier_bench", {"shell": 1, "membrane": 1, "strings": 1, "tuning_peg": 5}, {"banjo": 1}, 14.0),
		"piano": _r("Piano", "luthier_bench", {"frame": 1, "board": 6, "strings": 4, "key": 16}, {"piano": 1}, 20.0),
		"trumpet": _r("Trumpet", "brass_workshop", {"brass_tube": 3, "valve": 3}, {"trumpet": 1}, 14.0),
		"horn": _r("Horn", "brass_workshop", {"brass_tube": 5, "valve": 4}, {"horn": 1}, 16.0),
		"electric_guitar": _r("Electric guitar", "electronics_studio", {"board": 3, "strings": 1, "pickup": 2, "circuit": 1}, {"electric_guitar": 1}, 16.0),
		"electric_piano": _r("Electric piano", "electronics_studio", {"tone_bar": 8, "key": 16, "pickup": 2, "circuit": 2}, {"electric_piano": 1}, 18.0),
		"synthesizer": _r("Synthesizer", "electronics_studio", {"key": 12, "circuit": 4, "plastic": 4}, {"synthesizer": 1}, 20.0),
		# Tuning
		"tuned_guitar": _r("Tuned guitar", "tuning_station", {"guitar": 1}, {"tuned_guitar": 1}, 8.0),
		"tuned_violin": _r("Tuned violin", "tuning_station", {"violin": 1}, {"tuned_violin": 1}, 8.0),
		"tuned_banjo": _r("Tuned banjo", "tuning_station", {"banjo": 1}, {"tuned_banjo": 1}, 8.0),
		"tuned_piano": _r("Tuned piano", "tuning_station", {"piano": 1}, {"tuned_piano": 1}, 12.0),
		"tuned_trumpet": _r("Tuned trumpet", "tuning_station", {"trumpet": 1}, {"tuned_trumpet": 1}, 8.0),
		"tuned_horn": _r("Tuned horn", "tuning_station", {"horn": 1}, {"tuned_horn": 1}, 8.0),
		"tuned_electric_guitar": _r("Tuned electric guitar", "tuning_station", {"electric_guitar": 1}, {"tuned_electric_guitar": 1}, 10.0),
		"tuned_electric_piano": _r("Tuned electric piano", "tuning_station", {"electric_piano": 1}, {"tuned_electric_piano": 1}, 12.0),
		"tuned_synthesizer": _r("Tuned synthesizer", "tuning_station", {"synthesizer": 1}, {"tuned_synthesizer": 1}, 12.0),
		# Sets
		"drum_kit": _r("Drum kit", "packing_station", {"drum": 3, "cymbal": 2, "frame": 1}, {"drum_kit": 1}, 12.0),
		"marching_set": _r("Marching set", "packing_station", {"trumpet": 1, "drum": 1, "cymbal": 2}, {"marching_set": 1}, 12.0),
		"percussion_section": _r("Percussion section", "packing_station", {"drum_kit": 1, "chime_set": 1, "bell": 2, "orchestra_crate": 1}, {"percussion_section": 1}, 20.0),
		"strings_section": _r("Strings section", "packing_station", {"tuned_violin": 3, "tuned_guitar": 1, "tuned_piano": 1, "orchestra_crate": 1}, {"strings_section": 1}, 20.0),
		"brass_section": _r("Brass section", "packing_station", {"tuned_trumpet": 2, "tuned_horn": 2, "orchestra_crate": 1}, {"brass_section": 1}, 20.0),
		"electric_section": _r("Electric section", "packing_station", {"tuned_electric_guitar": 1, "tuned_electric_piano": 1, "tuned_synthesizer": 1, "orchestra_crate": 1}, {"electric_section": 1}, 20.0),
		# Gear for the crew
		"tool_belt": _r("Tool belt", "constructor", {"iron_plate": 4}, {"tool_belt": 1}, 10.0),
		"carry_frame": _r("Carry frame", "constructor", {"iron_rod": 6}, {"carry_frame": 1}, 10.0),
		"trail_boots": _r("Trail boots", "assembler", {"steel_plate": 2, "iron_rod": 4}, {"trail_boots": 1}, 12.0),
		"medic_kit": _r("Medic kit", "assembler", {"copper_plate": 2, "drinking_water": 4}, {"medic_kit": 1}, 12.0),
		"warm_suit": _r("Warm suit", "assembler", {"membrane": 3, "plastic": 2}, {"warm_suit": 1}, 14.0),
	}


static func _r(recipe_name: String, machine: String, ins: Dictionary, outs: Dictionary, time: float) -> Dictionary:
	return {"name": recipe_name, "machine": machine, "in": ins, "out": outs, "time": time}
