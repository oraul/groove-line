extends RefCounted
## What astronauts can wear. Each piece is an item with the same id, made in ordinary machines and handed out at the
## gear locker (src/systems/crew/gear.gd).
##   slot      "tool", "pack" or "suit": one piece each
##   effects   as those of traits, see traits.gd: they go through Astronaut.mod()
##   text      what it does, for the player
##   worn      the colour it has on them
##   used      "{name}" had it before: a line for the story of the next one who gets it

const SLOTS := ["tool", "pack", "suit"]
const SLOT_NAMES := {"tool": "Tool", "pack": "Pack", "suit": "Suit"}

static var ALL := {
	"tool_belt": {"slot": "tool", "effects": {"build": 1.4}, "text": "Builds 40% faster.", "worn": Color("d9862e"),
		"used": "Works with the tool belt {name} used to wear."},
	"medic_kit": {"slot": "tool", "effects": {"heal": 1.6}, "text": "Treats and rescues 60% faster.", "worn": Color("ef4b42"),
		"used": "Took over the medic kit of {name}."},
	"carry_frame": {"slot": "pack", "effects": {"carry": 3}, "text": "Carries 3 more at a time.", "worn": Color("c98a4a"),
		"used": "Carries with the frame {name} used to carry."},
	"trail_boots": {"slot": "suit", "effects": {"pace": 1.15, "rough": 1.7}, "text": "Walks 15% faster, and much faster on rough ground.", "worn": Color("a8602f"),
		"used": "Wears the boots {name} used to wear."},
	"warm_suit": {"slot": "suit", "effects": {"cold": 0.33, "chill": 0.0}, "text": "Stands the cold three times as long and is no hungrier for it.", "worn": Color("f04a3c"),
		"used": "Wears the warm suit {name} used to wear."},
}

## What each role puts on by itself, the best first.
static var WANTS := {
	"any": {"tool": ["tool_belt"], "pack": ["carry_frame"], "suit": ["trail_boots"]},
	"builder": {"tool": ["tool_belt"], "pack": ["carry_frame"], "suit": ["trail_boots"]},
	"hauler": {"tool": ["tool_belt"], "pack": ["carry_frame"], "suit": ["trail_boots"]},
	"scout": {"tool": [], "pack": [], "suit": ["warm_suit", "trail_boots"]},
	"medic": {"tool": ["medic_kit"], "pack": [], "suit": ["trail_boots"]},
}
## Who comes first when there is not enough for everyone.
static var FIRST := {
	"tool_belt": ["builder", "any", "hauler"], "medic_kit": ["medic"], "carry_frame": ["hauler", "any", "builder"],
	"trail_boots": ["hauler", "scout", "builder", "medic", "any"], "warm_suit": ["scout"],
}


static func ids() -> Array:
	return ALL.keys()


static func slot_of(item: String) -> String:
	return ALL.get(item, {}).get("slot", "")
