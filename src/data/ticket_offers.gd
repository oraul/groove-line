extends RefCounted
## What tickets buy: parts of the songbook workshop, and supplies. `most` is how often one can be bought; an offer
## with `gives` is a load of goods that lands at the hub and can be bought as often as there are tickets. A ticket's worth of
## goods stays below the points of the first ticket, see tickets.gd.

const ALL := {
	"song_slot": {"name": "Song page", "text": "Room for one more song of your own.", "cost": 3, "most": 6},
	"line_bass": {"name": "Bass line", "text": "A second line under the melody, for a low instrument.", "cost": 4, "most": 1},
	"line_drum": {"name": "Drum line", "text": "A line for the beat.", "cost": 4, "most": 1},
	"longer_songs": {"name": "Longer songs", "text": "Songs may be twice as long.", "cost": 5, "most": 1},
	"scale_minor": {"name": "Wistful notes", "text": "A sadder set of notes to write with.", "cost": 4, "most": 1},
	"scale_blues": {"name": "Blues notes", "text": "A set of notes with a bend in it.", "cost": 4, "most": 1},
	"scale_bright": {"name": "Bright notes", "text": "A wide, open set of notes.", "cost": 4, "most": 1},
	"give_water": {"name": "Drinking water", "text": "25 bottles, set down at the hub.", "cost": 1, "gives": {"drinking_water": 25}},
	"give_ration": {"name": "Packed rations", "text": "40 rations, set down at the hub.", "cost": 2, "gives": {"ration": 40}},
	"give_iron": {"name": "Iron ore", "text": "55 pieces, set down at the hub.", "cost": 1, "gives": {"iron_ore": 55}},
	"give_copper": {"name": "Copper ore", "text": "55 pieces, set down at the hub.", "cost": 1, "gives": {"copper_ore": 55}},
	"give_coal": {"name": "Coal", "text": "55 pieces, set down at the hub.", "cost": 1, "gives": {"coal": 55}},
	"give_stone": {"name": "Limestone", "text": "55 pieces, set down at the hub.", "cost": 1, "gives": {"limestone": 55}},
	"give_wood": {"name": "Wood", "text": "35 logs, set down at the hub.", "cost": 1, "gives": {"wood": 35}},
}
