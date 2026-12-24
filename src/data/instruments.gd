extends RefCounted
## What the game knows about each instrument beyond its item and recipe:
##   family   0 bells, 1 drums, 2 strings, 3 brass, 4 electric; the order of the elevator's sections
##   inst     the sample it plays, see src/systems/audio/score.gd
##   play     a few notes of its own, [note, beats], over the chords of the elevator music
##   ask      how many orbit asks for in a small request
##   thanks   what Lantern station says the first time some arrive: [who, text]

const MARIT := "Marit, Lantern station"
const BENNO := "Benno, station kitchen"
const PIM := "Pim, age seven"

const TABLE := {
	"bell": {"family": 0, "inst": "bell", "ask": 3, "play": [[84, 1], [79, 1], [76, 2], [79, 1], [84, 3]],
		"thanks": [MARIT, "The new bells hang in the school. Lessons end on time now, to the second."]},
	"chime_set": {"family": 0, "inst": "bell", "ask": 2, "play": [[72, 0.5], [76, 0.5], [79, 0.5], [84, 0.5], [88, 2], [84, 0.5], [79, 0.5], [76, 3]],
		"thanks": [BENNO, "I hung the chimes over the stove. When the soup boils, the steam plays them."]},
	"cymbal": {"family": 0, "inst": "cymbal", "ask": 3, "play": [[0, 1], [0, 0.5], [0, 0.5], [0, 2], [0, 4]],
		"thanks": [PIM, "I dropped one and it was the best sound I ever made. Nobody was cross."]},
	"xylophone": {"family": 0, "inst": "xylophone", "ask": 2, "play": [[72, 0.5], [76, 0.5], [79, 0.5], [76, 0.5], [81, 1], [79, 1], [76, 0.5], [74, 0.5], [72, 3]],
		"thanks": [PIM, "The bars are in order, big to small. I put them in a better order."]},
	"drum": {"family": 1, "inst": "tom", "ask": 3, "play": [[48, 1], [48, 0.5], [55, 0.5], [52, 1], [48, 1], [48, 0.5], [55, 0.5], [48, 3]],
		"thanks": [MARIT, "The drums are here. So is everybody who heard the drums."]},
	"tambourine": {"family": 1, "inst": "tambourine", "ask": 3, "play": [[0, 1], [0, 0.5], [0, 0.5], [0, 1], [0, 0.5], [0, 0.5], [0, 2]],
		"thanks": [BENNO, "I keep a tambourine by the oven. It is quicker than calling everyone to supper."]},
	"guitar": {"family": 2, "inst": "pluck", "ask": 2, "play": [[60, 0.5], [64, 0.5], [67, 0.5], [72, 0.5], [71, 1], [67, 1], [69, 1], [67, 3]],
		"thanks": [MARIT, "Someone is playing in the corridor outside my door. I have stopped working to listen."]},
	"violin": {"family": 2, "inst": "violin", "ask": 2, "play": [[76, 1.5], [77, 0.5], [79, 2], [76, 1], [74, 1], [72, 2]],
		"thanks": [BENNO, "One of these is lighter than mine was. I play it more softly, and it answers."]},
	"banjo": {"family": 2, "inst": "pluck", "ask": 2, "play": [[72, 0.5], [67, 0.5], [76, 0.5], [67, 0.5], [72, 0.5], [67, 0.5], [74, 0.5], [67, 0.5], [72, 4]],
		"thanks": [PIM, "It is a drum with strings on. Who thought of that? I would like to meet them."]},
	"piano": {"family": 2, "inst": "epiano", "ask": 1, "play": [[60, 1], [64, 1], [67, 1], [72, 1], [71, 0.5], [67, 0.5], [64, 1], [60, 2]],
		"thanks": [MARIT, "It took eleven people to carry the piano through the lock. All eleven stayed for the first song."]},
	"harp": {"family": 2, "inst": "harp", "ask": 1, "play": [[60, 0.5], [64, 0.5], [67, 0.5], [72, 0.5], [76, 0.5], [79, 0.5], [84, 2], [79, 0.5], [76, 0.5], [72, 2]],
		"thanks": [MARIT, "The harp stands by the big window. At night the strings catch the light from your side."]},
	"accordion": {"family": 3, "inst": "reed", "ask": 2, "play": [[67, 1], [72, 0.5], [72, 0.5], [76, 1], [74, 0.5], [72, 0.5], [71, 1], [67, 3]],
		"thanks": [BENNO, "An accordion breathes. Mine is out of breath, but so am I."]},
	"trumpet": {"family": 3, "inst": "brass", "ask": 2, "play": [[67, 0.5], [67, 0.5], [72, 1], [76, 1], [72, 1], [79, 4]],
		"thanks": [PIM, "I can play one note. It is a very good note."]},
	"horn": {"family": 3, "inst": "brass", "ask": 2, "play": [[60, 2], [67, 2], [64, 1], [62, 1], [60, 2]],
		"thanks": [MARIT, "The horns are for the docking bay. Ships say it feels like coming home to somewhere old."]},
	"saxophone": {"family": 3, "inst": "sax", "ask": 2, "play": [[67, 0.5], [69, 0.5], [72, 1.5], [69, 0.5], [67, 1], [64, 1], [67, 3]],
		"thanks": [BENNO, "Late shift, low lights, one saxophone. Even the beans tasted better."]},
	"electric_guitar": {"family": 4, "inst": "pluck", "ask": 2, "play": [[64, 0.5], [67, 0.5], [69, 0.5], [67, 0.5], [72, 1], [69, 1], [67, 0.5], [64, 0.5], [60, 3]],
		"thanks": [PIM, "It goes louder than the alarm. We checked."]},
	"electric_piano": {"family": 4, "inst": "epiano", "ask": 2, "play": [[60, 0.5], [67, 0.5], [71, 1], [72, 1], [67, 1], [64, 0.5], [62, 0.5], [60, 3]],
		"thanks": [MARIT, "It has a socket for headphones. The night shift sends you its love."]},
	"synthesizer": {"family": 4, "inst": "synth", "ask": 2, "play": [[60, 0.5], [60, 0.5], [67, 0.5], [60, 0.5], [71, 0.5], [67, 0.5], [72, 1], [67, 1], [60, 3]],
		"thanks": [BENNO, "Someone found the button that sounds like a frog. It has been a long day of frogs."]},
	"organ": {"family": 4, "inst": "organ", "ask": 1, "play": [[60, 2], [67, 1], [64, 1], [65, 1], [62, 1], [60, 4]],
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


static func has(item: String) -> bool:
	return TABLE.has(item)


static func ids() -> Array:
	return TABLE.keys()
