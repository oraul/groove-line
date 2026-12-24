extends RefCounted
## What each instrument of the factory does in a band. Which ones there are follows from the content: every
## item with the shape "instrument" that some recipe makes, except the tuned ones, which are for the elevator.

const Score := preload("res://src/systems/audio/score.gd")

## weight: how many people dream of it. voice: its sample in audio/score.gd. parts: what it can play, best first.
## low, high: the notes it sounds well on. ground: it stands on the floor in front of the player. family: 0 bells,
## 1 drums, 2 strings, 3 brass, 4 electric, in the order of the elevator's sections.
const PLAYS := {
	"bell": {"weight": 2, "voice": "bell", "parts": ["melody", "shine"], "low": 72, "high": 96, "family": 0},
	"chime_set": {"weight": 1, "voice": "bell", "parts": ["melody", "shine"], "low": 72, "high": 96, "family": 0},
	"cymbal": {"weight": 1, "voice": "cymbal", "parts": ["shine"], "family": 0},
	"tambourine": {"weight": 2, "voice": "tambourine", "parts": ["shine"], "family": 1},
	"drum": {"weight": 3, "voice": "tom", "parts": ["beat"], "family": 1, "ground": true},
	"guitar": {"weight": 3, "voice": "pluck", "parts": ["chords", "bass", "melody"], "low": 57, "high": 88, "family": 2},
	"violin": {"weight": 3, "voice": "violin", "parts": ["melody", "harmony"], "low": 62, "high": 89, "family": 2},
	"banjo": {"weight": 2, "voice": "pluck", "parts": ["chords", "melody"], "low": 57, "high": 88, "family": 2},
	"piano": {"weight": 3, "voice": "epiano", "parts": ["chords", "bass", "melody"], "low": 48, "high": 84, "family": 2, "ground": true},
	"trumpet": {"weight": 3, "voice": "brass", "parts": ["melody", "harmony"], "low": 57, "high": 84, "family": 3},
	"horn": {"weight": 2, "voice": "brass", "parts": ["harmony", "bass"], "low": 45, "high": 72, "family": 3},
	"electric_guitar": {"weight": 1, "voice": "pluck", "parts": ["bass", "melody"], "low": 57, "high": 88, "family": 4},
	"electric_piano": {"weight": 1, "voice": "epiano", "parts": ["chords", "bass"], "family": 4, "ground": true},
	"synthesizer": {"weight": 1, "voice": "synth", "parts": ["bass", "chords"], "family": 4, "ground": true},
}
## For an instrument that is not in the table: it can at least mark the beat.
const UNKNOWN := {"weight": 1, "voice": "bell", "parts": ["melody", "shine"], "low": 72, "high": 96, "family": 0}
## Hands instead of an instrument.
const CLAP := {"voice": "tambourine", "parts": ["shine"], "family": -1}
## What people used to dream of although nobody here can make it, and what comes closest.
const NEAREST := {"cello": "violin", "ukulele": "guitar", "mandolin": "guitar", "bass": "guitar", "harp": "piano", "accordion": "piano",
	"clarinet": "trumpet", "flute": "trumpet", "harmonica": "trumpet", "drums": "drum"}

static var _list: Array = []
static var _list_of: int = -1


## Item ids of the instruments the factory can make, in the order of the content.
static func all() -> Array:
	var now := Defs.items.size() * 1000 + Defs.recipes.size()
	if now != _list_of:
		_list_of = now
		var made := {}
		for id in Defs.recipes:
			made.merge(Defs.recipes[id]["out"])
		_list = Defs.items.keys().filter(func(item: String) -> bool:
			return made.has(item) and Defs.items[item].get("shape", "") == "instrument" and not item.begins_with("tuned_"))
	return _list


static func of(item: String) -> Dictionary:
	return CLAP if item == "" else PLAYS.get(item, UNKNOWN)


## Turns one roll of the dice into an instrument, the well loved ones more often.
static func pick(roll: int) -> String:
	var sum := 0
	for item in all():
		sum += int(of(item)["weight"])
	var left := posmod(roll, maxi(1, sum))
	for item in all():
		left -= int(of(item)["weight"])
		if left < 0:
			return item
	return ""


## The word for it inside a sentence.
static func word(item: String) -> String:
	return Defs.item_name(item).to_lower()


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
