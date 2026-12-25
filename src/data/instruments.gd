extends RefCounted
## What the game knows about each instrument beyond its item and recipe:
##   family   0 bells, 1 drums, 2 strings, 3 brass, 4 electric; the order of the elevator's sections
##   inst     the sample it plays, see src/systems/audio/score.gd
##   play     a few notes of its own, [note, beats], over the chords of the elevator music
##   ask      how many orbit asks for in a small request
##   thanks   what Lantern station says the first time some arrive: [who, text]
## and for the crew's band (src/systems/band.gd):
##   weight   how many people dream of it
##   parts    what it can play, best first
##   low, high   the notes it sounds well on
##   ground   it stands on the floor in front of the player

const MARIT := "Marit, Lantern station"
const BENNO := "Benno, station kitchen"
const PIM := "Pim, age seven"

const TABLE := {
	"bell": {"family": 0, "inst": "bell", "ask": 3,
		"weight": 2, "parts": ["melody", "shine"], "low": 72, "high": 96, "play": [[84, 1], [79, 1], [76, 2], [79, 1], [84, 3]],
		"thanks": [MARIT, "The new bells hang in the school. Lessons end on time now, to the second."]},
	"chime_set": {"family": 0, "inst": "bell", "ask": 2,
		"weight": 1, "parts": ["melody", "shine"], "low": 72, "high": 96, "play": [[72, 0.5], [76, 0.5], [79, 0.5], [84, 0.5], [88, 2], [84, 0.5], [79, 0.5], [76, 3]],
		"thanks": [BENNO, "I hung the chimes over the stove. When the soup boils, the steam plays them."]},
	"cymbal": {"family": 0, "inst": "cymbal", "ask": 3,
		"weight": 1, "parts": ["shine"], "play": [[0, 1], [0, 0.5], [0, 0.5], [0, 2], [0, 4]],
		"thanks": [PIM, "I dropped one and it was the best sound I ever made. Nobody was cross."]},
	"xylophone": {"family": 0, "inst": "xylophone", "ask": 2,
		"weight": 2, "parts": ["melody", "harmony", "chords"], "low": 65, "high": 91, "ground": true, "play": [[72, 0.5], [76, 0.5], [79, 0.5], [76, 0.5], [81, 1], [79, 1], [76, 0.5], [74, 0.5], [72, 3]],
		"thanks": [PIM, "The bars are in order, big to small. I put them in a better order."]},
	"drum": {"family": 1, "inst": "tom", "ask": 3,
		"weight": 3, "parts": ["beat"], "ground": true, "play": [[48, 1], [48, 0.5], [55, 0.5], [52, 1], [48, 1], [48, 0.5], [55, 0.5], [48, 3]],
		"thanks": [MARIT, "The drums are here. So is everybody who heard the drums."]},
	"tambourine": {"family": 1, "inst": "tambourine", "ask": 3,
		"weight": 2, "parts": ["shine"], "play": [[0, 1], [0, 0.5], [0, 0.5], [0, 1], [0, 0.5], [0, 0.5], [0, 2]],
		"thanks": [BENNO, "I keep a tambourine by the oven. It is quicker than calling everyone to supper."]},
	"guitar": {"family": 2, "inst": "pluck", "ask": 2,
		"weight": 3, "parts": ["chords", "bass", "melody"], "low": 57, "high": 88, "play": [[60, 0.5], [64, 0.5], [67, 0.5], [72, 0.5], [71, 1], [67, 1], [69, 1], [67, 3]],
		"thanks": [MARIT, "Someone is playing in the corridor outside my door. I have stopped working to listen."]},
	"violin": {"family": 2, "inst": "violin", "ask": 2,
		"weight": 3, "parts": ["melody", "harmony"], "low": 62, "high": 89, "play": [[76, 1.5], [77, 0.5], [79, 2], [76, 1], [74, 1], [72, 2]],
		"thanks": [BENNO, "One of these is lighter than mine was. I play it more softly, and it answers."]},
	"banjo": {"family": 2, "inst": "pluck", "ask": 2,
		"weight": 2, "parts": ["chords", "melody"], "low": 57, "high": 88, "play": [[72, 0.5], [67, 0.5], [76, 0.5], [67, 0.5], [72, 0.5], [67, 0.5], [74, 0.5], [67, 0.5], [72, 4]],
		"thanks": [PIM, "It is a drum with strings on. Who thought of that? I would like to meet them."]},
	"piano": {"family": 2, "inst": "epiano", "ask": 1,
		"weight": 3, "parts": ["chords", "bass", "melody"], "low": 48, "high": 84, "ground": true, "play": [[60, 1], [64, 1], [67, 1], [72, 1], [71, 0.5], [67, 0.5], [64, 1], [60, 2]],
		"thanks": [MARIT, "It took eleven people to carry the piano through the lock. All eleven stayed for the first song."]},
	"harp": {"family": 2, "inst": "harp", "ask": 1,
		"weight": 2, "parts": ["chords", "melody", "harmony"], "low": 55, "high": 91, "ground": true, "play": [[60, 0.5], [64, 0.5], [67, 0.5], [72, 0.5], [76, 0.5], [79, 0.5], [84, 2], [79, 0.5], [76, 0.5], [72, 2]],
		"thanks": [MARIT, "The harp stands by the big window. At night the strings catch the light from your side."]},
	"accordion": {"family": 3, "inst": "reed", "ask": 2,
		"weight": 2, "parts": ["harmony", "chords", "melody"], "low": 55, "high": 84, "play": [[67, 1], [72, 0.5], [72, 0.5], [76, 1], [74, 0.5], [72, 0.5], [71, 1], [67, 3]],
		"thanks": [BENNO, "An accordion breathes. Mine is out of breath, but so am I."]},
	"trumpet": {"family": 3, "inst": "brass", "ask": 2,
		"weight": 3, "parts": ["melody", "harmony"], "low": 57, "high": 84, "play": [[67, 0.5], [67, 0.5], [72, 1], [76, 1], [72, 1], [79, 4]],
		"thanks": [PIM, "I can play one note. It is a very good note."]},
	"horn": {"family": 3, "inst": "brass", "ask": 2,
		"weight": 2, "parts": ["harmony", "bass"], "low": 45, "high": 72, "play": [[60, 2], [67, 2], [64, 1], [62, 1], [60, 2]],
		"thanks": [MARIT, "The horns are for the docking bay. Ships say it feels like coming home to somewhere old."]},
	"saxophone": {"family": 3, "inst": "sax", "ask": 2,
		"weight": 3, "parts": ["melody", "harmony"], "low": 55, "high": 81, "play": [[67, 0.5], [69, 0.5], [72, 1.5], [69, 0.5], [67, 1], [64, 1], [67, 3]],
		"thanks": [BENNO, "Late shift, low lights, one saxophone. Even the beans tasted better."]},
	"electric_guitar": {"family": 4, "inst": "pluck", "ask": 2,
		"weight": 1, "parts": ["bass", "melody"], "low": 57, "high": 88, "play": [[64, 0.5], [67, 0.5], [69, 0.5], [67, 0.5], [72, 1], [69, 1], [67, 0.5], [64, 0.5], [60, 3]],
		"thanks": [PIM, "It goes louder than the alarm. We checked."]},
	"electric_piano": {"family": 4, "inst": "epiano", "ask": 2,
		"weight": 1, "parts": ["chords", "bass"], "ground": true, "play": [[60, 0.5], [67, 0.5], [71, 1], [72, 1], [67, 1], [64, 0.5], [62, 0.5], [60, 3]],
		"thanks": [MARIT, "It has a socket for headphones. The night shift sends you its love."]},
	"synthesizer": {"family": 4, "inst": "synth", "ask": 2,
		"weight": 1, "parts": ["bass", "chords"], "ground": true, "play": [[60, 0.5], [60, 0.5], [67, 0.5], [60, 0.5], [71, 0.5], [67, 0.5], [72, 1], [67, 1], [60, 3]],
		"thanks": [BENNO, "Someone found the button that sounds like a frog. It has been a long day of frogs."]},
	"organ": {"family": 4, "inst": "organ", "ask": 1,
		"weight": 1, "parts": ["chords", "bass", "harmony"], "low": 48, "high": 79, "ground": true, "play": [[60, 2], [67, 1], [64, 1], [65, 1], [62, 1], [60, 4]],
		"thanks": [MARIT, "We felt the organ in the floor before we heard it. Three decks came to see what it was."]},
}

## Said for whatever comes after the first time. {things} is what was sent.
const THANKS := [
	[MARIT, "Your small cabin is in. The {things} were gone from the shelf in a minute."],
	[BENNO, "More {things}. I will have to set another place at the table."],
	[PIM, "I carried the {things} up myself. Well, one end."],
	[MARIT, "The {things} arrived without a scratch. Someone is trying them out already."],
	[BENNO, "We wrote a list of who gets the {things}. The list is longer than the corridor."],
	[MARIT, "Thank you for the {things}. It is good to know someone down there is listening."],
]
## Now and then a capsule comes back, by family.
const PARTS := [{"iron_plate": 15, "copper_plate": 15}, {"steel_plate": 10, "plastic": 10}, {"board": 12, "frame": 3},
	{"brass_ingot": 15, "motor": 3}, {"circuit": 8, "motor": 5}]

## For an instrument without a row: it can at least ring along.
const UNKNOWN := {"family": 0, "inst": "bell", "weight": 1, "parts": ["melody", "shine"], "low": 72, "high": 96}
## Hands instead of an instrument.
const CLAP := {"family": -1, "inst": "tambourine", "parts": ["shine"]}
## What people used to dream of although nobody here can make it, and what comes closest.
const NEAREST := {"cello": "violin", "ukulele": "guitar", "mandolin": "guitar", "bass": "guitar", "clarinet": "saxophone",
	"flute": "trumpet", "harmonica": "accordion", "drums": "drum", "french_horn": "horn"}
## Instruments that can be made up to this tier are the early ones. The first people to come mostly love one of these.
const EARLY_TIER := 2

## The lists below are made once for the content there is.
static var _list: Array = []
static var _early: Array = []
static var _list_of: int = -1


static func has(item: String) -> bool:
	return TABLE.has(item)


static func ids() -> Array:
	return TABLE.keys()


## Item ids of the instruments the factory can make, in the order of the content. With `early` only those of the
## first tiers.
static func all(early: bool = false) -> Array:
	var now := Defs.items.size() * 1000 + Defs.recipes.size()
	if now != _list_of:
		_list_of = now
		var tier := _tiers()
		_list = Defs.items.keys().filter(func(item: String) -> bool:
			var shape: String = Defs.items[item].get("shape", "")
			return tier.has(item) and (shape == "instrument" or has(shape)))
		_early = _list.filter(func(item: String) -> bool: return tier[item] <= EARLY_TIER)
	return _early if early else _list


## Item -> the tier it can first be made in, for everything a recipe makes.
static func _tiers() -> Dictionary:
	var of_recipe := {}
	for m in Defs.milestones.values():
		for r in m.get("recipes", []):
			of_recipe[r] = mini(int(m["tier"]), int(of_recipe.get(r, 99)))
	var out := {}
	for r in Defs.recipes:
		for item in Defs.recipes[r]["out"]:
			out[item] = mini(int(of_recipe.get(r, 99)), int(out.get(item, 99)))
	return out


static func of(item: String) -> Dictionary:
	return CLAP if item == "" else TABLE.get(item, UNKNOWN)


## Turns one roll of the dice into an instrument, the well loved ones more often. `early`: only one of the first tiers.
static func pick(roll: int, early: bool = false) -> String:
	var from := all(early)
	if from.is_empty():
		from = all()
	var sum := 0
	for item in from:
		sum += int(of(item)["weight"])
	var left := posmod(roll, maxi(1, sum))
	for item in from:
		left -= int(of(item)["weight"])
		if left < 0:
			return item
	return ""


## The word for it inside a sentence.
static func word(item: String) -> String:
	var w := Defs.item_name(item)
	return w if w.begins_with("French") else w.to_lower()


static func with_a(item: String) -> String:
	var w := word(item)
	return ("an " if "aeiou".contains(w.left(1)) else "a ") + w


## The makeable instrument that stands for an item id or a word such as "cello".
static func settle(what: String) -> String:
	var id := what.to_lower().replace(" ", "_")
	id = NEAREST.get(id, id).trim_prefix("tuned_")
	if all().has(id):
		return id
	return pick(absi(hash(what)))


static func family(item: String) -> int:
	return int(of(item)["family"])
