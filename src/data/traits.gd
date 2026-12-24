extends RefCounted
## What astronauts are like. Each trait: name, good, desc (one sentence for the player), effects, conflicts.
##
## `effects` change a number that the crew system looks up with Astronaut.mod(key, base). Keys in ADDED are
## added to the base, all others multiply it:
##   carry     items carried at a time            sight    cells of shadow lifted around them
##   pace      walking speed                      rough    walking speed on rough ground
##   build     building speed                     work     speed of all work
##   food, water   how fast they get hungry and thirsty   sleep    how long they sleep
##   heal      speed of treating and reviving others      learn    how fast skills rise
##   injury    chance of an accident              stomach  chance of a stomach bug
##   harm      health lost to anything            cold     how fast the cold gets to them
##   mood      mood at all times                  ship     mood from a shipment
##   chill     how much hungrier and thirstier the frost makes them
##   far       mood when far from the hub         crowd    mood when every bed is taken

const ADDED := ["carry", "sight", "mood", "far", "crowd"]

const ALL := {
	# Strengths.
	"strong_back": {"name": "Strong back", "good": true, "desc": "Carries 6 items at a time instead of 4.",
		"effects": {"carry": 2}, "conflicts": ["weak_arms"]},
	"quick_hands": {"name": "Quick hands", "good": true, "desc": "Builds 30% faster.",
		"effects": {"build": 1.3}, "conflicts": ["two_left_hands"]},
	"light_eater": {"name": "Light eater", "good": true, "desc": "Gets hungry 25% slower.",
		"effects": {"food": 0.75}, "conflicts": ["big_appetite"]},
	"night_owl": {"name": "Light sleeper", "good": true, "desc": "Needs only half the sleep.",
		"effects": {"sleep": 0.5}, "conflicts": ["heavy_sleeper"]},
	"pathfinder": {"name": "Pathfinder", "good": true, "desc": "Sees 3 tiles further into the dark and is not slowed by rough ground.",
		"effects": {"sight": 3, "rough": 2.0}, "conflicts": ["short_sighted"]},
	"medic": {"name": "Medic", "good": true, "desc": "Treats and revives others twice as fast.",
		"effects": {"heal": 2.0}, "conflicts": []},
	"music_lover": {"name": "Music lover", "good": true, "desc": "Every shipment lifts their mood twice as much.",
		"effects": {"ship": 2.0}, "conflicts": []},
	"long_legs": {"name": "Long legs", "good": true, "desc": "Walks 15% faster.",
		"effects": {"pace": 1.15}, "conflicts": ["slow_walker"]},
	"sure_footed": {"name": "Sure-footed", "good": true, "desc": "Has half as many accidents.",
		"effects": {"injury": 0.5}, "conflicts": ["clumsy"]},
	"hardy": {"name": "Hardy", "good": true, "desc": "Loses 30% less health when hurt or sick.",
		"effects": {"harm": 0.7}, "conflicts": ["frail"]},
	"cheerful": {"name": "Cheerful", "good": true, "desc": "Always in a slightly better mood.",
		"effects": {"mood": 0.1}, "conflicts": ["gloomy"]},
	"quick_study": {"name": "Quick study", "good": true, "desc": "Skills rise 50% faster.",
		"effects": {"learn": 1.5}, "conflicts": []},
	"iron_stomach": {"name": "Iron stomach", "good": true, "desc": "Unclean water almost never makes them sick.",
		"effects": {"stomach": 0.2}, "conflicts": []},
	# Weaknesses.
	"slow_walker": {"name": "Slow walker", "good": false, "desc": "Walks 20% slower.",
		"effects": {"pace": 0.8}, "conflicts": ["long_legs"]},
	"clumsy": {"name": "Clumsy", "good": false, "desc": "Has twice as many accidents.",
		"effects": {"injury": 2.0}, "conflicts": ["sure_footed"]},
	"big_appetite": {"name": "Big appetite", "good": false, "desc": "Gets hungry 25% faster.",
		"effects": {"food": 1.25}, "conflicts": ["light_eater"]},
	"heavy_sleeper": {"name": "Heavy sleeper", "good": false, "desc": "Sleeps twice as long.",
		"effects": {"sleep": 2.0}, "conflicts": ["night_owl"]},
	"homesick": {"name": "Homesick", "good": false, "desc": "Unhappy more than 40 tiles from the hub.",
		"effects": {"far": -0.25}, "conflicts": []},
	"frail": {"name": "Frail", "good": false, "desc": "Has 30% less health to lose.",
		"effects": {"harm": 1.43}, "conflicts": ["hardy"]},
	"loner": {"name": "Loner", "good": false, "desc": "Unhappy when every bed in the colony is taken.",
		"effects": {"crowd": -0.2}, "conflicts": []},
	"two_left_hands": {"name": "Two left hands", "good": false, "desc": "Builds 20% slower.",
		"effects": {"build": 0.8}, "conflicts": ["quick_hands"]},
	"weak_arms": {"name": "Weak arms", "good": false, "desc": "Carries 3 items at a time instead of 4.",
		"effects": {"carry": -1}, "conflicts": ["strong_back"]},
	"dry_throat": {"name": "Dry throat", "good": false, "desc": "Gets thirsty 20% faster.",
		"effects": {"water": 1.2}, "conflicts": []},
	"short_sighted": {"name": "Short-sighted", "good": false, "desc": "Sees 2 tiles less far into the dark.",
		"effects": {"sight": -2}, "conflicts": ["pathfinder"]},
	"feels_cold": {"name": "Feels the cold", "good": false, "desc": "Gets frostnip twice as fast.",
		"effects": {"cold": 2.0}, "conflicts": []},
	"gloomy": {"name": "Gloomy", "good": false, "desc": "Always in a slightly worse mood.",
		"effects": {"mood": -0.1}, "conflicts": ["cheerful"]},
}


static func ids(good: bool) -> Array:
	return ALL.keys().filter(func(id: String) -> bool: return ALL[id]["good"] == good)


static func clash(a: String, b: String) -> bool:
	return a == b or ALL[a]["conflicts"].has(b) or ALL[b]["conflicts"].has(a)


## One of `from` that goes with all of `have`, or "".
static func pick(rng: RandomNumberGenerator, from: Array, have: Array) -> String:
	var fits := from.filter(func(id: String) -> bool: return not have.any(func(h: String) -> bool: return clash(id, h)))
	return fits[rng.randi() % fits.size()] if not fits.is_empty() else ""


## Two or three traits: a strength, a weakness and sometimes one more of either.
static func roll(rng: RandomNumberGenerator, strengths: Array = ids(true), weaknesses: Array = ids(false)) -> Array:
	var out: Array = [pick(rng, strengths, [])]
	out.append(pick(rng, weaknesses, out))
	if rng.randf() < 0.5:
		var good := rng.randf() < 0.5
		var more := pick(rng, strengths if good else weaknesses, out)
		if more != "":
			out.insert(1 if good else 2, more)
	return out
