extends RefCounted
## Colours of everything that is drawn in code on the map: belts, pipes, track, the marks at the sides of machines
## and the tokens of items. Two sets with the same names: "placeholder" goes with the picture pack in use now,
## "colony" with our own art (see ART.md). USE picks the set for the game; `--palette=colony` after `--` on the
## command line tries the other one. Changing USE is all it takes to switch.

const USE := "placeholder"

const SETS := {
	"placeholder": {
		"belt_surface": Color("343941"), "belt_rail": Color("a4adb8"), "belt_chevron": Color("f4c04a"),
		"belt_mouth": Color("1d2026"), "belt_hub": Color("2c3138"), "belt_hint": Color("9fb0c2"), "belt_hood": Color("6d7784"),
		"splitter": Color("5f8fc4"), "merger": Color("63a37a"), "smart_splitter": Color("9a6fc0"),
		"pipe": Color("b9c2cc"), "open": Color("58b368"), "closed": Color("d8574a"),
		"track_top": Color("dfe5ee"), "track_light": Color("a9b3c4"), "track_dark": Color("7f899b"), "track_groove": Color("8f9aab"),
		"track_post_light": Color("5b6270"), "track_post_dark": Color("454b57"), "track_load": Color("f2b13c"), "track_unload": Color("57b7e8"),
		"port_in": Color("4db4ff"), "port_out": Color("ffa02e"), "port_edge": Color(0.07, 0.05, 0.06),
		"items": {},
	},
	"colony": {
		# Dark leather between rails of pale brass; the marks on it in cream so that they do not read as goods.
		"belt_surface": Color("3a2c28"), "belt_rail": Color("c9a45c"), "belt_chevron": Color("f0dcae"),
		"belt_mouth": Color("211714"), "belt_hub": Color("33251f"), "belt_hint": Color("c8b79a"), "belt_hood": Color("7a4e36"),
		# The three boxes on belts keep their hues, a little dustier.
		"splitter": Color("4a86a8"), "merger": Color("5f9a78"), "smart_splitter": Color("8a6aa8"),
		"pipe": Color("d9a441"), "open": Color("4e9a90"), "closed": Color("c8503c"),
		"track_top": Color("e8dcc0"), "track_light": Color("b98f4c"), "track_dark": Color("85622f"), "track_groove": Color("8a5a3a"),
		"track_post_light": Color("6b4430"), "track_post_dark": Color("4a2e21"), "track_load": Color("f2b13c"), "track_unload": Color("57b7e8"),
		"port_in": Color("55b8f5"), "port_out": Color("ffa62e"), "port_edge": Color("1c1210"),
		# Only goods whose old colour would vanish on brown leather or clash with brass.
		"items": {
			"iron_ore": Color("a86a55"), "coal": Color("4a4852"), "crude_oil": Color("5a4668"), "steel_cable": Color("4f6684"),
			"brass_ingot": Color("e6bd4c"), "brass_tube": Color("f0c640"), "piano": Color("4a4450"), "pickup": Color("565a78"),
			"plastic": Color("f4efe2"), "concrete": Color("b2aa9a"), "wood": Color("b57c45"),
		},
	},
}

static var _set: Dictionary = {}


static func current() -> Dictionary:
	if _set.is_empty():
		_set = SETS[USE]
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--palette=") and SETS.has(a.get_slice("=", 1)):
				_set = SETS[a.get_slice("=", 1)]
	return _set


static func of(key: String) -> Color:
	return current()[key]


## Gives items the colours of the set in use, where it has its own.
static func paint_items(items: Dictionary) -> void:
	var own: Dictionary = current()["items"]
	for id in own:
		if items.has(id):
			items[id]["color"] = own[id]
