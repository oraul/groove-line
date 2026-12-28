extends "res://tests/scenarios/band_common.gd"
## Shared pieces for the scenarios of the songbook: a village with a small band, and songs to look at.

const Parts := preload("res://src/systems/band/parts.gd")
const EVERYTHING := {"song_slot": 3, "longer_songs": 1, "scale_minor": 1, "scale_blues": 1, "scale_bright": 1, "line_bass": 1, "line_drum": 1}
const TUNE := [[0, 2], [2, 3], [3, 4], [4, 5], [6, 4], [8, 3], [10, 4], [11, 3], [12, 2], [14, 0], [16, 2], [18, 5], [20, 7], [22, 5], [24, 4], [24, 2], [28, 5], [28, 0]]
const BASS := [[0, 0], [4, 0], [8, 3], [12, 2], [16, 0], [20, 4], [24, 3], [28, 0]]
const DRUM := [[0, 0], [4, 3], [6, 1], [8, 0], [10, 0], [12, 3], [14, 2], [15, 2]]


## --locked: nothing was bought. Returns the circle.
static func village_with_songs(main: Node) -> Building:
	Parts.pretend = {} if main.args.has("locked") else EVERYTHING
	var b := music(main, 6, 2)
	Sim.time = Sim.DAY * 16.15
	return b


static func song(name: String, long: bool = false) -> Dictionary:
	var songs: Object = Sim.sys("band").songs
	var s: Dictionary = songs.create()
	songs.rename(s, name)
	songs.set_long(s, long)
	for e in [["melody", TUNE], ["bass", BASS], ["drum", DRUM]]:
		for n in e[1]:
			if n[0] < s["steps"]:
				songs.set_note(s, e[0], n[0], n[1], true)
	return s
