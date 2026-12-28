extends RefCounted
## What tickets buy: parts of the songbook workshop. `most` is how often one can be bought.

const ALL := {
	"song_slot": {"name": "Song page", "text": "Room for one more song of your own.", "cost": 3, "most": 6},
	"line_bass": {"name": "Bass line", "text": "A second line under the melody, for a low instrument.", "cost": 4, "most": 1},
	"line_drum": {"name": "Drum line", "text": "A line for the beat.", "cost": 4, "most": 1},
	"longer_songs": {"name": "Longer songs", "text": "Songs may be twice as long.", "cost": 5, "most": 1},
	"scale_minor": {"name": "Wistful notes", "text": "A sadder set of notes to write with.", "cost": 4, "most": 1},
	"scale_blues": {"name": "Blues notes", "text": "A set of notes with a bend in it.", "cost": 4, "most": 1},
	"scale_bright": {"name": "Bright notes", "text": "A wide, open set of notes.", "cost": 4, "most": 1},
}
