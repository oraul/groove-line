extends RefCounted
## What of the song workshop the player has: the parts they got with tickets, and what each of them opens.

const FREE_SLOTS := 2
## Scale or line -> the part that opens it; what is not here is always there.
const NEEDS := {"wistful": "scale_minor", "blues": "scale_blues", "bright": "scale_bright", "bass": "line_bass", "drum": "line_drum"}

## Tests and scenarios put {part: n} here to stand for what was bought.
static var pretend: Variant = null


static func owned(part: String) -> int:
	if pretend is Dictionary:
		return int(pretend.get(part, 0))
	var tickets := Sim.sys("tickets")
	return int(tickets.owned(part)) if tickets != null and tickets.has_method("owned") else 0


## Whether a scale or a line can be used.
static func has(what: String) -> bool:
	return not NEEDS.has(what) or owned(NEEDS[what]) > 0


static func long_songs() -> bool:
	return owned("longer_songs") > 0


## How many songs of their own the player can keep.
static func slots() -> int:
	return FREE_SLOTS + owned("song_slot")
