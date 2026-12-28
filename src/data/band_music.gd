extends RefCounted
## What the crew's band plays: chords, tunes, patterns by part and skill, and names for the band.
## Beats count from 0; a phrase is four bars of four beats over C, A minor, F and G like all music of the game.

const CHORDS := [[48, 52, 55, 60], [45, 48, 52, 57], [41, 45, 48, 53], [43, 47, 50, 55]]
const SCALE := [0, 2, 4, 5, 7, 9, 11]

## [note, beats]
const EVENING := [[76, 1], [74, 1], [72, 2], [72, 1], [74, 1], [76, 2], [77, 1], [76, 1], [72, 2], [74, 3], [67, 1]]
const EVENING_NAME := "Evening tune"
## Elevator entries whose phrase is a tune one can sing, and what the band calls it.
const FROM_SHIPMENTS := {0: "Bells of the first shipment", 2: "Strings of the third shipment", 3: "Brass of the fourth shipment",
	5: "Rehearsal tune", 6: "The final tune"}

## Skill from which a player reaches the second and the third level.
const LEVEL_FROM := [3.0, 7.0]

## One bar by level: [beat, chord note, beats long].
const BASS := [[[0, 0, 3]], [[0, 0, 1.75], [2, 2, 1.75]], [[0, 0, 1.25], [1.5, 0, 0.5], [2, 2, 1], [3, 1, 0.75]]]
const STRUM := [[[0, 0, 3], [0, 2, 3]], [[0, 1, 1.5], [0, 2, 1.5], [2, 1, 1.5], [2, 2, 1.5]],
	[[0, 0, 0.5], [0.5, 1, 0.5], [1, 2, 0.5], [1.5, 3, 0.5], [2, 2, 0.5], [2.5, 1, 0.5], [3, 2, 0.5], [3.5, 1, 0.5]]]
## [beat, sample]
const BEAT := [[[0, "kick"], [2, "kick"]], [[0, "kick"], [1, "snare"], [2, "kick"], [3, "snare"]],
	[[0, "kick"], [1, "snare"], [1.5, "kick"], [2, "kick"], [3, "snare"], [3.5, "tom"]]]
## [beat, louder by dB]
const SHAKE := [[[1, 0], [3, 0]], [[0.5, 0], [1.5, 0], [2.5, 0], [3.5, 0]],
	[[0, 0], [0.5, 4], [1, 0], [1.5, 4], [2, 0], [2.5, 4], [3, 0], [3.5, 4]]]
## A cymbal crashes on these beats of the phrase, a bell rings on these of each bar.
const CRASH := [[0], [0, 8], [0, 8, 14]]
const RING := [[0], [0, 2], [0, 1.5, 3]]

## On top of the levels of audio/score.gd, in dB.
const LOUD := {"melody": 0.0, "harmony": -5.0, "chords": -5.0, "bass": -3.0, "beat": -3.0, "shine": -6.0}
const CLAP_DB := -6.0
## With this many players everybody plays softer.
const MANY := 5
const MANY_DB := -2.0
const VOICES := 10

## How far off the beat players are: seconds of spread at skill 0 and at skill 10, and never more than this.
const SPREAD := [0.070, 0.006]
const SPREAD_TOP := 0.14
const FRIENDS := 0.6
const RIVAL_LATE := 0.09
const RIVAL_LOUD := 2.0
const MISSED := [0.18, 6.0]
const WRONG := [0.10, 5.0]

## The songs the player writes. A step is half a beat; a long song fills a phrase, a short one is played twice in it.
const STEP_BEATS := 0.5
const SHORT := 16
const LONG := 32
## Most steps a note rings on when nothing follows it.
const RING_STEPS := 4
## Most notes at the same time in the tune.
const TOGETHER := 3
const MELODY_ROWS := 11
const BASS_ROWS := 7
## Rows of the grid from the bottom: `steps` above `root` for the tune and above `low` for the bass, octave after
## octave. Nearly all of these notes are in the key of the other music.
const SCALES := {
	"sunny": {"name": "Sunny", "root": 60, "low": 48, "steps": [0, 2, 4, 7, 9]},
	"wistful": {"name": "Wistful", "root": 57, "low": 45, "steps": [0, 2, 3, 5, 7, 10]},
	"blues": {"name": "Blues", "root": 57, "low": 45, "steps": [0, 3, 5, 6, 7, 10]},
	"bright": {"name": "Bright", "root": 65, "low": 41, "steps": [0, 2, 4, 6, 7, 11]},
}
## [name, sample, note], from the bottom row up
const DRUMS := [["Boom", "kick", 0], ["Low drum", "tom", 43], ["High drum", "tom", 52], ["Snap", "snare", 0]]
## [name, how much longer a beat lasts than in the other music]
const TEMPOS := [["Slow", 1.25], ["Medium", 1.0], ["Fast", 0.8]]
const LINES := {"melody": "Melody", "bass": "Bass", "drum": "Drum"}
## What each line is for the arranger, and what stands in for it in the workshop while nobody owns an instrument for it.
const PART_OF := {"melody": "melody", "bass": "bass", "drum": "beat"}
const STAND_IN := {"melody": "xylophone", "bass": "electric_piano", "drum": "drum"}
const SONG_FIRST := ["Airlock", "Gravel", "Rivet", "Canteen", "Conveyor", "Smelter", "Pipework", "Night Shift"]
const SONG_LAST := ["Shuffle", "Lullaby", "Stomp", "Hum", "Parade", "Ramble", "Jig"]

const NAME_FIRST := ["Lantern", "Red Dust", "Late Shift", "Loose Bolt", "Quiet Valve", "Second Moon", "Low Orbit", "Copper Wire"]
const NAME_LAST := ["Band", "Choir", "Machine", "Company", "Orchestra", "Society"]
## Only when there are that many.
const NAME_COUNT := {2: "Duo", 3: "Trio", 4: "Quartet", 5: "Five", 6: "Six", 7: "Seven"}

## [skill below which it is said, words]
const WORDS := [[2.0, "first notes"], [4.0, "shaky"], [7.0, "steady"], [99.0, "tight"]]


static func level(skill: float) -> int:
	return 1 if skill < LEVEL_FROM[0] else (2 if skill < LEVEL_FROM[1] else 3)


static func word(skill: float) -> String:
	for w in WORDS:
		if skill < w[0]:
			return w[1]
	return WORDS[-1][1]


## The i-th name for a song. The first 56 are all different.
static func song_name(i: int) -> String:
	var n := SONG_FIRST.size()
	return "%s %s" % [SONG_FIRST[posmod(i, n)], SONG_LAST[posmod(i / n + i, SONG_LAST.size())]]


## The i-th name of the list; `players` allows a name that counts them.
static func band_name(i: int, players: int) -> String:
	var last := NAME_LAST.duplicate()
	if NAME_COUNT.has(players):
		last.push_front(NAME_COUNT[players])
	# Goes once through all pairs before any comes back, with both words changing every time.
	var n := NAME_FIRST.size()
	return "The %s %s" % [NAME_FIRST[(i % n) * 3 % n], last[(i / n + i % n * 5) % last.size()]]
