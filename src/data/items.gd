extends RefCounted
## All items. See res://src/core/defs.gd for the shared schema. Extra keys used here:
##   scan: String   raw resources only: the milestone from which the scanner may search for it
##   mass: bool     the name has no plural ("20 concrete", not "20 concretes")

static func items() -> Dictionary:
	return {
		# Raw resources
		"iron_ore": _i("Iron ore", "8a4f3d", "ore", {"scan": "0.2", "mass": true}),
		"copper_ore": _i("Copper ore", "f08a2c", "ore", {"scan": "0.2", "mass": true}),
		"limestone": _i("Limestone", "e0d6b8", "ore", {"scan": "2.1", "mass": true}),
		"coal": _i("Coal", "33333b", "ore", {"scan": "2.2", "mass": true}),
		"sulfur": _i("Sulfur", "f2de3a", "ore", {"scan": "2.7", "mass": true}),
		"bauxite": _i("Bauxite", "c44f5f", "ore", {"scan": "5.7", "mass": true}),
		"tin_ore": _i("Tin ore", "7f9a94", "ore", {"scan": "5.7", "mass": true}),
		"quartz": _i("Quartz", "d9b8f5", "gem", {"scan": "6.5", "mass": true}),
		"crude_oil": _i("Crude oil", "3a2a3f", "drop", {"scan": "3.3", "mass": true, "fluid": true}),
		"water": _i("Water", "3f97e6", "drop", {"scan": "0.4", "mass": true, "fluid": true}),
		# Grown
		"wood": _i("Wood", "a9713c", "log", {"mass": true}),
		"crops": _i("Crops", "6fbf3f", "food", {"mass": true}),
		# Refined
		"iron_ingot": _i("Iron ingot", "98a2ad", "ingot"),
		"copper_ingot": _i("Copper ingot", "e08a48", "ingot"),
		"steel_ingot": _i("Steel ingot", "56708f", "ingot"),
		"brass_ingot": _i("Brass ingot", "dcb43c", "ingot"),
		"concrete": _i("Concrete", "b9b4a8", "box", {"mass": true}),
		"plastic": _i("Plastic", "f0f2f5", "box", {"mass": true}),
		"fuel": _i("Fuel", "f08a24", "drop", {"mass": true, "fluid": true}),
		# Parts
		"iron_plate": _i("Iron plate", "aeb8c2", "plate"),
		"copper_plate": _i("Copper plate", "e8924e", "plate"),
		"steel_plate": _i("Steel plate", "5f7fa6", "plate"),
		"iron_rod": _i("Iron rod", "a3abb5", "rod"),
		"tone_bar": _i("Tone bar", "58c4c9", "rod"),
		"tuning_peg": _i("Tuning peg", "7a4bb0", "rod"),
		"steel_beam": _i("Steel beam", "3f5f8c", "log"),
		"copper_wire": _i("Copper wire", "f0843a", "coil", {"mass": true}),
		"steel_wire": _i("Steel wire", "8ea6c4", "coil", {"mass": true}),
		"steel_cable": _i("Steel cable", "34465f", "coil", {"mass": true}),
		"strings": _i("Strings", "f3e3b0", "coil", {"mass": true}),
		"brass_tube": _i("Brass tube", "e8bf2f", "rod"),
		"valve": _i("Valve", "b98a1e", "gem"),
		"board": _i("Board", "c99257", "plate"),
		"key": _i("Key", "fbf7ea", "plate"),
		"shell": _i("Shell", "c7434b", "coil"),
		"membrane": _i("Membrane", "f3dcc4", "drop"),
		"plastic_hoop": _i("Plastic hoop", "e85fa0", "coil"),
		"copper_disc": _i("Copper disc", "c96f2e", "food"),
		# Assemblies
		"frame": _i("Frame", "4f7fc0", "box"),
		"motor": _i("Motor", "e0632e", "box"),
		"magnet": _i("Magnet", "d8323c", "gem"),
		"pickup": _i("Pickup", "3b3f57", "box"),
		"circuit": _i("Circuit", "2fa35a", "plate"),
		"winch_gear": _i("Winch gear", "6b7a3a", "box", {"mass": true}),
		"cabin_panel": _i("Cabin panel", "8fd0e8", "plate"),
		"cabin_system": _i("Cabin system", "2f8fa8", "box"),
		"control_unit": _i("Control unit", "1f7a4a", "box"),
		"power_link": _i("Power link", "ffd83a", "gem"),
		"orchestra_crate": _i("Orchestra crate", "9a5f2c", "box"),
		# Instruments
		"bell": _i("Bell", "e3a03a", "instrument"),
		"chime_set": _i("Chime set", "7fdada", "instrument"),
		"cymbal": _i("Cymbal", "f5cf58", "instrument"),
		"drum": _i("Drum", "d63a3a", "instrument"),
		"tambourine": _i("Tambourine", "f07ab0", "instrument"),
		"guitar": _i("Guitar", "b8652a", "instrument"),
		"violin": _i("Violin", "7d3418", "instrument"),
		"banjo": _i("Banjo", "ead9b0", "instrument"),
		"piano": _i("Piano", "2a2a32", "instrument"),
		"trumpet": _i("Trumpet", "ffc61f", "instrument"),
		"horn": _i("Horn", "c9861a", "instrument"),
		"electric_guitar": _i("Electric guitar", "2f6fe0", "instrument"),
		"electric_piano": _i("Electric piano", "8a3fc4", "instrument"),
		"synthesizer": _i("Synthesizer", "35c48a", "instrument"),
		# Tuned instruments: the same hue, lighter
		"tuned_guitar": _i("Tuned guitar", "e09a5c", "instrument"),
		"tuned_violin": _i("Tuned violin", "9c5a4e", "instrument"),
		"tuned_banjo": _i("Tuned banjo", "fff3d0", "instrument"),
		"tuned_piano": _i("Tuned piano", "62626f", "instrument"),
		"tuned_trumpet": _i("Tuned trumpet", "ffe47a", "instrument"),
		"tuned_horn": _i("Tuned horn", "c8b04a", "instrument"),
		"tuned_electric_guitar": _i("Tuned electric guitar", "7fa8f5", "instrument"),
		"tuned_electric_piano": _i("Tuned electric piano", "c08af0", "instrument"),
		"tuned_synthesizer": _i("Tuned synthesizer", "8cf0c4", "instrument"),
		# Sets
		"drum_kit": _i("Drum kit", "a81f2e", "box"),
		"marching_set": _i("Marching set", "f2a71b", "box"),
		"percussion_section": _i("Percussion section", "e04848", "box"),
		"strings_section": _i("Strings section", "c47a45", "box"),
		"brass_section": _i("Brass section", "ffd24a", "box"),
		"electric_section": _i("Electric section", "6a5cf0", "box"),
		# Crew supplies
		"ration": _i("Packed ration", "a8b060", "food"),
		"meal": _i("Meal", "f0b050", "food"),
		"drinking_water": _i("Drinking water", "8fe0ff", "drop", {"mass": true}),
	}


static func _i(item_name: String, color: String, shape: String, extra: Dictionary = {}) -> Dictionary:
	var d := {"name": item_name, "color": Color(color), "shape": shape}
	d.merge(extra)
	return d
