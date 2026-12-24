extends RefCounted
## Every text and definition of the discoveries in the shadow and of the events. Nothing here runs.
##
## In event texts {a} and {b} are two members of the crew, {d} is someone who died and {m} is a machine.
##
## FINDS: TYPES says what each kind of site is called, SITES lists what is hidden on a map.
##
## EVENTS: one dictionary each:
##   id, title, text       two sentences at most
##   when                  conditions, see src/systems/events/checks.gd
##   again                 seconds until it may come back; without it the event happens once
##   weight                how often it is picked compared with others (default 1)
##   first                 true for moments that go before the ordinary ones
##   start                 effects that happen when the card appears
##   choices               one to three of {label, note, cost, needs, do, after}. The first is always safe: it is
##                         what happens when nobody answers. `after` becomes a line in the log.
## Effects are lists such as ["stock", {...}]; see src/systems/events/effects.gd.
## RADIO holds messages that answer a section or a shipment, CHATTER the ones that just happen.
## A message is a list of [speaker, text] pages.

const MARIT := "Marit, Lantern station"
const BENNO := "Benno, station kitchen"
const PIM := "Pim, age seven"

# ---------------------------------------------------------------- finds

## name: once visited. hint: before that. spot: the alert, %s is a direction. guess: on the card before the visit.
const TYPES := {
	"lander": {"name": "Wrecked lander", "hint": "Something metallic", "spot": "Something metallic glints to the %s.",
		"guess": "A lander, by the shape of it. Nobody has answered the radio, but the hold looks closed."},
	"probe": {"name": "Silent probe", "hint": "A bent dish", "spot": "A bent dish points at nothing, to the %s.",
		"guess": "An old survey probe, still aimed at the sky. It might have a few good parts left in it."},
	"rover": {"name": "Old rover", "hint": "Wheel tracks", "spot": "Old wheel tracks lead %s and stop.",
		"guess": "The tracks end at a small rover, up to its axles in dust. Someone switched it off with care."},
	"ruin": {"name": "Old outpost", "hint": "Someone was here", "spot": "There are walls to the %s, and we did not build them.",
		"guess": "A few walls and a door that still closes. Somebody lived here before us."},
	"cave": {"name": "Cave", "hint": "A dark opening", "spot": "A dark opening in the rocks, to the %s.",
		"guess": "Cool air comes out of the rock. A lamp and a steady hand would tell us more."},
	"lookout": {"name": "Lookout hill", "hint": "High ground", "spot": "There is high ground to the %s.",
		"guess": "The only hill for a long way. From the top you could see where everything is."},
	"arch": {"name": "Canyon arch", "hint": "A strange shadow", "spot": "The rock to the %s has a hole full of sky in it.",
		"guess": "Wind has worked on this rock for longer than there have been people. It is worth the walk."},
	"geyser": {"name": "Tar geyser", "hint": "Something breathing", "spot": "Something breathes in the tar, to the %s.",
		"guess": "Every minute or so the ground sighs. It smells of old roads."},
	"lake": {"name": "Frozen lake", "hint": "A flat light", "spot": "A flat white light lies to the %s.",
		"guess": "Ice, and a lot of it, perfectly still. We should go and look before we build anything near it."},
	"garden": {"name": "Crystal garden", "hint": "Coloured light", "spot": "There is coloured light on the rocks to the %s.",
		"guess": "The stones here have grown into something like flowers. They ring a little when the wind is up."},
	"beacon": {"name": "Distress beacon", "hint": "A distress beacon", "spot": "The beacon is calling from the %s.",
		"guess": "A small capsule, a slow light, three short and three long. Someone is waiting there."},
}
const VISTAS := ["lookout", "arch", "geyser", "lake", "garden"]

## What is hidden on a map: [type, biome, nearest, farthest] in cells from the landing.
const SITES := [
	["lander", 0, 21, 34], ["lander", 0, 34, 50], ["lander", 0, 44, 72],
	["lander", 1, 60, 120], ["lander", 2, 60, 125], ["lander", 3, 70, 150], ["lander", 4, 75, 150],
	["probe", 0, 26, 46], ["probe", 1, 66, 130], ["probe", 3, 70, 140], ["probe", 4, 70, 150],
	["rover", 0, 38, 66], ["rover", 2, 66, 130], ["rover", 3, 80, 150],
	["ruin", 1, 66, 110], ["ruin", 1, 90, 150], ["ruin", 2, 70, 140], ["ruin", 3, 70, 140], ["ruin", 4, 75, 150],
	["cave", 0, 30, 60], ["cave", 1, 66, 140], ["cave", 2, 66, 140], ["cave", 3, 70, 150], ["cave", 4, 75, 160],
	["lookout", 0, 28, 44], ["arch", 1, 68, 120], ["geyser", 2, 68, 120], ["lake", 3, 72, 130], ["garden", 4, 78, 140],
]

## One per lander, in the order of SITES.
const LANDERS := [
	{"items": {"ration": 8, "drinking_water": 8},
		"text": "The log has one page. \"Down in one piece, a little left of where we meant to be. The kettle survived.\" They left supplies for whoever came next."},
	{"items": {"iron_plate": 20, "iron_rod": 10},
		"text": "A cargo lander that came down before we did, with nobody on board. The packing list ends with a drawing of a fish and the words \"good luck\"."},
	{"items": {"copper_plate": 20, "ration": 6},
		"text": "\"Two days of dust,\" says the log. \"We played cards for the last orange, and everybody cheated so that Jo would win it.\""},
	{"items": {"steel_beam": 10, "coal": 20},
		"text": "It landed on the only flat stone in the canyon. The pilot's last note says, \"Nobody will ever believe this, so I am writing it down.\""},
	{"items": {"plastic": 20, "steel_plate": 15},
		"text": "The tar has it up to the windows. The crew walked out, and someone went back to water the plant. It is still alive."},
	{"items": {"motor": 4, "drinking_water": 15},
		"text": "Frost on the inside of the glass, and a word written in it with a finger: \"Home\". The rescue tag on the door is stamped and signed."},
	{"items": {"circuit": 8, "motor": 4},
		"text": "The recorder still runs. It is forty minutes of somebody whistling while they pack, and then a door."},
]
const PROBES := [
	{"salvage": {"copper_plate": 8, "iron_rod": 6}, "cost": {"iron_plate": 8},
		"text": "It has been sending the same good morning for sixteen years. Nobody told it that the station it talks to is gone."},
	{"salvage": {"steel_plate": 10, "copper_plate": 10}, "cost": {"iron_plate": 15, "copper_plate": 10},
		"text": "Its last picture is still on the little screen: the canyon at sunrise, a bit out of focus. Someone must have smiled at that once."},
	{"salvage": {"motor": 3, "steel_plate": 10}, "cost": {"steel_plate": 10, "copper_plate": 15},
		"text": "The ice has bent its legs, but the dish turns freely. It wants to work."},
	{"salvage": {"circuit": 6, "motor": 2}, "cost": {"motor": 2, "copper_plate": 20},
		"text": "It was sent to count stars from here. The counter stopped at nine hundred and four."},
]
const ROVERS := [
	{"salvage": {"iron_rod": 12, "iron_plate": 8}, "cost": {"iron_plate": 10, "iron_rod": 5},
		"text": "The wheels are fine. It simply reached the end of its list one day and waited for a new one."},
	{"salvage": {"motor": 3, "steel_plate": 8}, "cost": {"steel_plate": 10, "iron_rod": 10},
		"text": "Tar to the axles, and a sticker on the side that says \"Biscuit\". It is hard to be strict with a machine called Biscuit."},
	{"salvage": {"motor": 5, "circuit": 3}, "cost": {"motor": 2, "steel_plate": 10},
		"text": "It drove in one large circle for a year to keep warm. You can still see the ring it wore into the ice."},
]
## What is in a cave, by biome.
const CAVES := [
	{"item": "iron_ore", "text": "The walls are red and heavy with iron. {who} came out grinning, and covered in it."},
	{"item": "coal", "text": "A black seam as thick as a table, all the way back. {who} says it is warm in there, and very quiet."},
	{"item": "crude_oil", "text": "Oil has been dripping in the dark for a million years, one drop at a time. {who} stood and listened to it for a while."},
	{"item": "tin_ore", "text": "Behind the ice the rock shines like old spoons. It is tin, and plenty of it."},
	{"item": "quartz", "text": "The lamp went in and the whole cave answered. Quartz, floor to roof, as clear as water."},
]
const VISTA_TEXTS := {
	"lookout": "From the top you can see the hub, and how small it is, and how nobody else is anywhere. {who} sat down for a minute. Then they gave this place a name.",
	"arch": "The wind goes through the arch and makes one low note. {who} hummed along until it stopped, and then put a name on the map.",
	"geyser": "It rose twice as high as a person and fell back without a sound. {who} waited to see it again, and wrote a name down in the meantime.",
	"lake": "The ice is so clear that the stars seem to be under it. {who} walked out a little way, very gently, and gave the place a name.",
	"garden": "Touch one stone and the others answer. {who} played four notes, badly, and could not stop smiling. The place has a name now.",
}
## Names for the land around a vista, by biome.
const REGIONS := [
	["Kettle Plain", "The Long Porch", "Rust Meadow", "Slow Morning"],
	["The Whistling Halls", "Echo Rows", "Sleeve Canyon", "The Organ Pipes"],
	["Blackwater Rest", "The Inkwell", "Old Road Basin", "Low Drum Marsh"],
	["The White Table", "Candle Flats", "Stillwater", "The Quiet Mile"],
	["Lantern Heights", "The Glass Orchard", "Chime Hills", "Bright Shelf"],
]
const VISTA_MOOD := {"reason": "Saw %s", "amount": 0.12, "days": 1.0}

## The pages of the earlier crew, told in this order wherever they are found.
const PAGES := [
	"\"Day 12. Four of us, one shelter, and a case of wire that was not on the packing list. Maren says a house needs something that makes a sound.\"",
	"\"Day 96. The wind comes at the same hour every evening. Maren has tied a wire between two posts to hear which note it is. Teodor says it is a B flat.\"",
	"\"Day 210. The second ship is not coming. We have the food to stay or the fuel to go home, but not both. We voted at supper. Afterwards Maren went out and added another string.\"",
	"\"Day 214. We leave tomorrow. The harp has eleven strings and wants twenty. Wick asked if we should break it up for the metal. Maren said no. Somebody will come, and they will want something to start from.\"",
	"\"If you are reading this, somebody came. The harp is under the grey sheet and the missing strings are in the tin. Play it when the wind is right. Wherever we are, we will say that we heard it.\"",
]
const RUIN_NAMES := ["Old shelter", "Old mast", "Old workshop", "Old store room", "Old lookout post"]
const RUIN_ITEMS := [{"iron_plate": 10}, {"copper_wire": 20}, {"steel_plate": 10}, {"steel_cable": 6}, {"strings": 12, "steel_cable": 12}]
const HARP := {"title": "The unfinished harp", "reason": "The harp by the hub", "amount": 0.05,
	"text": "The crew carried it home and strung the last nine wires. It stands by the hub now, and in the evening it hums."}

const STRANDED := "They had water for two more days and had stopped counting. {name} asked what the sound was, the one coming over the radio at night. It was us."
const STRANDED_WAIT := "{name} is safe and warm in the capsule, and in no hurry. They will come as soon as there is a free bed."

# ---------------------------------------------------------------- radio

const RADIO := {
	"section:0": [[MARIT, "This is Marit on Lantern station. There is a new light on the ground where your tower stands. It does not blink. We like that."]],
	"section:1": [[MARIT, "Your tower has a shadow now. It crossed the plain this morning, and half the station stopped work to watch it go."]],
	"section:2": [[BENNO, "Benno here, from the kitchen. There is a cable outside my window. I have waited four years for a view like that."]],
	"section:3": [[MARIT, "We have the cabin in sight. I checked the seals, and then I checked them again, because I wanted to keep looking."]],
	"section:4": [[MARIT, "Your control station answered on the first call. We can hear you breathe down there. It is good to have neighbours."]],
	"shipment:0": [[MARIT, "The crate is open. Somebody rang one bell in the long corridor, and every door opened. We had forgotten that a room can ring."],
		[MARIT, "The largest hangs by the airlock now. We ring it when a shift ends. People walk more slowly, to hear it finish."]],
	"shipment:1": [[PIM, "This is Pim. I got the small drum. I am not allowed to play it after supper, so I am playing it now."],
		[MARIT, "Nobody has slept. Nobody minds."]],
	"shipment:2": [[BENNO, "I used to play the violin. Then for eleven years there was no room for one. My hands remember more than I do."],
		[MARIT, "He played in the kitchen with the lights off. Supper was late, and nobody said a word about it."]],
	"shipment:3": [[MARIT, "A freighter was passing and heard trumpets on the open channel. They asked who was playing. I said, the ground is."]],
	"shipment:4": [[PIM, "We have a band now. Benno is old but he is allowed. We played along with you last night, and it fit."]],
	"shipment:5": [[MARIT, "One from each family, and every one has found a pair of hands. We tuned to your bell. It seemed right to tune to the ground."]],
	"shipment:6": [[MARIT, "Every corridor is full, and somebody has brought chairs. Look up tonight. We are going to play it back to you."],
		[MARIT, "From all of us on Lantern station, to everyone down there. We heard you. All of it."]],
	"request_done": [[MARIT, "Your crate is here, and in good time. I did not tell them it was coming. I wanted to see their faces."]],
}

## Messages that come by themselves: {id, when, say}.
const CHATTER := [
	{"id": "c_lamp", "when": {}, "say": [[MARIT, "This is Marit on Lantern station. We pass over you every ninety minutes. Each time I look for your lamp, and each time it is there."]]},
	{"id": "c_town", "when": {"night": true}, "say": [[MARIT, "You are the only lights on that half of the planet tonight. From up here it looks like a very small town."]]},
	{"id": "c_beans", "when": {"crew": 2}, "say": [[BENNO, "A question from the kitchen. What do you cook down there? I have forty tins of beans and no ideas left."]]},
	{"id": "c_nightshift", "when": {"night": true, "day": 3}, "say": [["Night shift, Lantern station", "I am not supposed to use this channel. I only wanted to say that your machines hum nicely. It is good company."]]},
	{"id": "c_window", "when": {"crew": 4}, "say": [[MARIT, "I counted you through the big lens. I waved. I know you could not see it, but I thought you should know."]]},
	{"id": "c_pim_drum", "when": {"sent": 1, "sent_max": 1}, "say": [[PIM, "Is this the tower? My name is Pim. I have heard the bells. Do you make drums as well? A small one is fine."]]},
	{"id": "c_bells", "when": {"sent": 1}, "say": [[MARIT, "Someone asked me what a bell is for. I said it tells you that something is over, or that something begins. Then I was not sure which."]]},
	{"id": "c_fast", "when": {"sent": 2}, "say": [[PIM, "I know a slow one and a fast one. Benno likes the slow one. Marit says we are both right, but the fast one is better."]]},
	{"id": "c_tomatoes", "when": {"sent": 2}, "say": [["Greenhouse, Lantern station", "Our tomatoes lean towards the drums. I have written it down as interesting, not proven."]]},
	{"id": "c_strings", "when": {"sent": 3}, "say": [[BENNO, "Four people are learning the guitar at once. It sounds like rain on a tin roof. I would not change it for anything."]]},
	{"id": "c_freighter", "when": {"sent": 4}, "say": [["Freighter Long Way Round", "We changed course a little to hear the end of your song. We will be two days late. Nobody on board has complained."]]},
	{"id": "c_harp", "when": {"harp": true}, "say": [[MARIT, "I looked up the four from the old outpost. They all got home. Maren is eighty-one now, and she answers the phone herself."],
		[MARIT, "I played her your harp down the line. She was quiet for a bit. Then she said, that is a B flat."]]},
	{"id": "c_after", "when": {"flag": "won"}, "say": [[MARIT, "It has been quiet here since the concert. The good kind of quiet. Pim shows visitors where to stand to hear it best."]]},
]

# ---------------------------------------------------------------- events

const REQUEST_NOTE := "Nothing is lost."

static func events() -> Array:
	return [
		# Requests from orbit
		_ask("r_bells", "Bells for the far wing", "The far wing of the station cannot hear the bell by the airlock. They ask for 6 more bells within 10 minutes.",
			{"sent": 1}, "bell", 6, {"copper_plate": 40, "iron_rod": 40}, "a crate of copper plates and iron rods", true),
		_ask("r_cymbals", "One loud evening", "The mechanics upstairs have finished a long repair and want to end it with a crash. They ask for 4 cymbals within 10 minutes.",
			{"sent": 1}, "cymbal", 4, {"steel_beam": 12, "coal": 40}, "a crate of steel beams and coal"),
		_ask("r_drums", "Nine children, one drum", "Pim has been told to share, and sharing is going badly. They ask for 3 more drums within 10 minutes.",
			{"sent": 2}, "drum", 3, {"motor": 6, "plastic": 40}, "a crate of motors and plastic", true),
		_ask("r_guitars", "A slow trip home", "A ship leaves tomorrow, and the way home takes seven months. The crew asks for 2 guitars within 10 minutes.",
			{"sent": 3}, "guitar", 2, {"motor": 12, "steel_cable": 30}, "a crate of motors and steel cable"),
		_ask("r_trumpets", "A proper welcome", "New people arrive on the station next week. Marit would like 2 trumpets at the door, within 10 minutes.",
			{"sent": 4}, "trumpet", 2, {"circuit": 25, "motor": 10}, "a crate of circuits and motors", true),
		_ask("r_meals", "Tired visitors", "A crew has docked upstairs after a hard month, and Benno only has beans. He asks for 8 meals within 10 minutes.",
			{"sent": 1, "stock": {"meal": 4}}, "meal", 8, {"concrete": 60, "iron_plate": 40}, "a crate of concrete and iron plates"),

		# Capsules and trade
		{"id": "d_first", "title": "A gift from above", "text": "Lantern station has a spare capsule and three crates, but room for only one. Which one should they send?",
			"when": {"milestone": "0.4"}, "weight": 3, "choices": [
				{"label": "Food and water", "note": "8 rations and 12 drinking water.", "do": [["drop", {"ration": 8, "drinking_water": 12}]]},
				{"label": "Iron parts", "note": "25 iron plates and 15 iron rods.", "do": [["drop", {"iron_plate": 25, "iron_rod": 15}]]},
				{"label": "Copper parts", "note": "20 copper plates and 10 copper ingots.", "do": [["drop", {"copper_plate": 20, "copper_ingot": 10}]]}]},
		{"id": "d_second", "title": "A thank you from orbit", "text": "The station took up a collection after your first shipment. It came to three crates, and a capsule that holds one.",
			"when": {"sent": 1}, "weight": 2, "choices": [
				{"label": "Concrete and steel", "note": "50 concrete and 15 steel beams.", "do": [["drop", {"concrete": 50, "steel_beam": 15}]]},
				{"label": "Good food", "note": "20 meals. Everyone cheers up for a day.", "do": [["drop", {"meal": 20}], ["mood", 0.08, "A crate of good food", 1.0]]},
				{"label": "Frames", "note": "10 frames, already bolted.", "do": [["drop", {"frame": 10}]]}]},
		{"id": "d_third", "title": "Spare parts", "text": "They are clearing out the station workshop upstairs. One crate of your choice can come down today.",
			"when": {"sent": 3}, "weight": 2, "choices": [
				{"label": "Motors", "note": "12 motors in oiled paper.", "do": [["drop", {"motor": 12}]]},
				{"label": "Plastic and cable", "note": "60 plastic and 30 steel cable.", "do": [["drop", {"plastic": 60, "steel_cable": 30}]]},
				{"label": "Circuits", "note": "15 circuits, tested twice.", "do": [["drop", {"circuit": 15}]]}]},
		{"id": "t_plates", "title": "A trader overhead", "text": "A small freighter is passing and has more copper than it needs. It can drop a crate, and you can pay from storage.",
			"when": {"day": 3, "milestone": "0.6"}, "again": 2400, "choices": [
				{"label": "Let it pass", "note": "Nothing changes.", "do": []},
				{"label": "Pay in iron plates", "note": "Give 20 iron plates for 25 copper plates.", "cost": {"iron_plate": 20}, "do": [["drop", {"copper_plate": 25}]]},
				{"label": "Pay in meals", "note": "Give 6 meals for 30 concrete.", "cost": {"meal": 6}, "do": [["drop", {"concrete": 30}]]}]},
		{"id": "t_bells", "title": "A captain with an ear", "text": "The captain of a freighter heard your shipment go by and would like a bell for the bridge. She pays well.",
			"when": {"sent": 1}, "again": 3000, "choices": [
				{"label": "Not today", "note": "She says she will ask again.", "do": []},
				{"label": "Sell her 2 bells", "note": "Give 2 bells for 12 steel beams.", "cost": {"bell": 2}, "do": [["drop", {"steel_beam": 12}]]},
				{"label": "Sell her a chime set", "note": "Give 1 chime set for 30 steel plates.", "cost": {"chime_set": 1}, "do": [["drop", {"steel_plate": 30}]]}]},

		# Moments in the crew
		{"id": "m_birthday", "title": "A birthday", "text": "It is {a}'s birthday. {a} has not mentioned it, but {b} found out.",
			"when": {"crew": 2}, "again": 3600, "choices": [
				{"label": "Sing on the way to work", "note": "{a} feels better for a day.", "do": [["mood", 0.1, "A birthday song", 1.0, "a"]]},
				{"label": "Have a small party", "note": "Costs 3 rations. Everyone feels better for a day.", "cost": {"ration": 3}, "do": [["mood", 0.1, "A birthday party", 1.0]]},
				{"label": "Let {a} rest", "note": "{a} feels much better. Work is 10% slower for 2 minutes.", "do": [["mood", 0.2, "A quiet birthday", 1.0, "a"], ["work", 0.9, 120]]}]},
		{"id": "m_tune", "title": "The tune", "text": "{a} and {b} both know the same tune, but not the same ending. It has been going on since breakfast.",
			"when": {"crew": 2}, "choices": [
				{"label": "Teach us both endings", "note": "Everyone feels a little better for a day.", "do": [["mood", 0.05, "A tune with two endings", 1.0]]},
				{"label": "{a} has it right", "note": "{a} is pleased. {b} is not.", "do": [["mood", 0.1, "Was right about the tune", 1.0, "a"], ["mood", -0.05, "Was told they were wrong", 0.5, "b"]]},
				{"label": "{b} has it right", "note": "{b} is pleased. {a} is not.", "do": [["mood", 0.1, "Was right about the tune", 1.0, "b"], ["mood", -0.05, "Was told they were wrong", 0.5, "a"]]}]},
		{"id": "m_humming", "title": "Humming", "text": "{a} hums while working, and has not noticed. The machines seem to keep time with it.",
			"when": {"crew": 2, "building": "machine"}, "choices": [
				{"label": "Join in", "note": "Work is 10% faster for 3 minutes.", "do": [["work", 1.1, 180]]},
				{"label": "Say nothing and listen", "note": "Everyone feels a little better for a day.", "do": [["mood", 0.05, "Someone was humming", 1.0]]}]},
		{"id": "m_day_off", "title": "A day off", "text": "{a} asks for a day with nothing in it. It is the first thing {a} has asked for since the landing.",
			"when": {"crew": 3, "day": 3}, "again": 3600, "choices": [
				{"label": "Take the day", "note": "{a} feels much better. Work is 10% slower for 3 minutes.", "do": [["mood", 0.2, "A day off", 1.0, "a"], ["work", 0.9, 180]]},
				{"label": "Take it together", "note": "Everyone feels better. Work is 25% slower for 3 minutes.", "do": [["mood", 0.12, "A day off together", 1.0], ["work", 0.75, 180]]},
				{"label": "Next week, we promise", "note": "{a} is a little low for a day.", "do": [["mood", -0.08, "Was asked to wait", 1.0, "a"]]}]},
		{"id": "m_homesick", "title": "Rain", "text": "{a} was sitting by the airlock with their eyes closed. They said they were trying to remember what rain sounds like.",
			"when": {"crew": 2, "day": 2}, "choices": [
				{"label": "Sit with {a}", "note": "{a} feels better for a day.", "do": [["mood", 0.12, "Someone sat with them", 1.0, "a"]]},
				{"label": "Tap it out on the roof", "note": "Everyone feels better. Work is 10% slower for 1 minute.", "do": [["mood", 0.08, "Rain on the roof", 1.0], ["work", 0.9, 60]]}]},
		{"id": "m_letter", "title": "A letter", "text": "A letter for {a} came down with the last signal. {a} read it twice, folded it, and went back to work.",
			"when": {"crew": 2, "sent": 1}, "choices": [
				{"label": "Ask how things are at home", "note": "{a} feels better for a day.", "do": [["mood", 0.12, "Talked about home", 1.0, "a"]], "after": "It was good news. {a}'s sister has a daughter, and the daughter has a very loud voice."},
				{"label": "Let {a} keep it", "note": "{a} is thoughtful, and works well.", "do": [["mood", 0.05, "A letter from home", 2.0, "a"]]}]},
		{"id": "m_helmet", "title": "Paint", "text": "{a} has painted a small sun on their helmet. {b} would like one too, and so would everyone else.",
			"when": {"crew": 3}, "choices": [
				{"label": "Paint them all", "note": "Everyone feels better for two days.", "do": [["mood", 0.06, "A sun on every helmet", 2.0]]},
				{"label": "Only one sun", "note": "{a} is proud. The others will live.", "do": [["mood", 0.15, "The only sun", 1.0, "a"]]}]},
		{"id": "m_race", "title": "To the pad and back", "text": "{a} says they can run to the landing pad and back before {b} can find their boots. {b} is looking for their boots.",
			"when": {"crew": 3, "building": "landing_pad"}, "choices": [
				{"label": "Time it", "note": "Everyone feels better. Work is 10% slower for 1 minute.", "do": [["mood", 0.08, "The great boot race", 1.0], ["work", 0.9, 60]], "after": "{b} never found the left boot, and won anyway."},
				{"label": "After work, please", "note": "Nothing changes.", "do": []}]},
		{"id": "m_bread", "title": "Bread, almost", "text": "{a} has made something out of crops and hope. It is flat, warm and slightly blue.",
			"when": {"crew": 2, "stock": {"crops": 4}}, "choices": [
				{"label": "Eat it anyway", "note": "Costs 4 crops. Everyone feels better for a day.", "cost": {"crops": 4}, "do": [["mood", 0.08, "Blue bread", 1.0]]},
				{"label": "Keep to the menu", "note": "{a} will try again another day.", "do": [["mood", -0.03, "Nobody tried the bread", 0.5, "a"]]}]},
		{"id": "m_stars", "title": "No clouds", "text": "The sky is very clear tonight. {a} knows the names of all the stars, or is good at making them up.",
			"when": {"crew": 2, "night": true}, "again": 3000, "choices": [
				{"label": "Go out and look", "note": "Everyone feels better. Work is 10% slower for 2 minutes.", "do": [["mood", 0.1, "A night of stars", 1.0], ["work", 0.9, 120]]},
				{"label": "Another night", "note": "Nothing changes.", "do": []}]},
		{"id": "m_bucket", "title": "A bucket and two rods", "text": "{b} has turned a bucket over and is playing it with two iron rods. {a} wants to know if this counts as work.",
			"when": {"crew": 2, "sent_max": 1, "stock": {"iron_rod": 2}}, "choices": [
				{"label": "It counts", "note": "Everyone feels a little better for a day.", "do": [["mood", 0.06, "The bucket drum", 1.0]]},
				{"label": "Use it to keep time", "note": "Work is 10% faster for 2 minutes.", "do": [["work", 1.1, 120]]}]},
		{"id": "m_tools", "title": "The good wrench", "text": "{a} lent {b} the good wrench. {b} says it was already like that.",
			"when": {"crew": 2, "day": 4}, "choices": [
				{"label": "Mend it together", "note": "Both feel a little better for a day.", "do": [["mood", 0.06, "Mended the good wrench", 1.0, "a"], ["mood", 0.06, "Mended the good wrench", 1.0, "b"]]},
				{"label": "Make a new one", "note": "Costs 2 iron plates. The matter is closed.", "cost": {"iron_plate": 2}, "do": [["mood", 0.08, "A new wrench", 1.0, "a"]]}]},

		# Someone out there
		{"id": "b_beacon", "title": "Three short, three long", "text": "A weak signal is coming from the shadow. It has been repeating for some time, and somebody is still winding it by hand.",
			"when": {"day": 3, "crew": 3, "finds": true}, "weight": 2, "choices": [
				{"label": "Answer it", "note": "Marks a far place. Whoever is there may join us.", "do": [["beacon"]], "after": "We answered. The signal stopped for a moment, then came back faster."},
				{"label": "Listen a little longer", "note": "It will call again.", "do": [["forget"]]}]},
		{"id": "b_beacon_2", "title": "Another light", "text": "There is a second beacon, slower than the first. Between the pulses you can hear someone reading aloud.",
			"when": {"sent": 2, "crew": 4, "finds": true}, "choices": [
				{"label": "Answer it", "note": "Marks a far place. Whoever is there may join us.", "do": [["beacon"]]},
				{"label": "Listen a little longer", "note": "It will call again.", "do": [["forget"]]}]},

		# Small troubles
		{"id": "x_jam", "title": "A jam", "text": "The {m} has swallowed something and stopped. {a} says it is a rod, and {b} says it is a spoon.",
			"when": {"crew": 2, "building": "busy_machine"}, "again": 1500, "start": [["jam"]], "choices": [
				{"label": "Send {a} to clear it", "note": "It runs again once {a} gets there.", "do": [["fix"]], "after": "It was a spoon."},
				{"label": "Knock on the side", "note": "Runs at once, but at half speed for 3 minutes.", "do": [["knock"]]}]},
		{"id": "x_squeak", "title": "A squeak", "text": "One of the belts has started to squeak, twice a second. {a} hears it at night.",
			"when": {"crew": 2, "building": "belt"}, "choices": [
				{"label": "Oil it", "note": "{a} sleeps better.", "do": [["mood", 0.08, "The squeak is gone", 1.0, "a"]]},
				{"label": "Leave it, it keeps time", "note": "{b} likes it. {a} does not.", "do": [["mood", 0.08, "The belt keeps time", 1.0, "b"], ["mood", -0.05, "That squeak", 0.5, "a"], ["squeak"]]}]},
		{"id": "x_filter", "title": "Dust in the filter", "text": "The water tastes of chalk, and the {m} is running at half speed. The filter is full of dust.",
			"when": {"crew": 2, "building": "still"}, "again": 1800, "start": [["clog"]], "choices": [
				{"label": "Send {a} to clean it", "note": "Full speed once {a} gets there.", "do": [["fix"]]},
				{"label": "Leave it to settle", "note": "Half speed for 3 minutes, then it clears.", "do": []}]},
		{"id": "x_crate", "title": "The wrong crate", "text": "{a} has stacked forty crates in perfect order, and has just found the list. It was upside down.",
			"when": {"crew": 2, "day": 2}, "choices": [
				{"label": "Turn the list around", "note": "The crates are fine. {a} feels better.", "do": [["mood", 0.08, "The list was upside down", 1.0, "a"]]},
				{"label": "Stack them again, together", "note": "Work is 10% slower for 1 minute. Everyone feels better.", "do": [["work", 0.9, 60], ["mood", 0.05, "Forty crates, twice", 1.0]]}]},

		# Moments of the colony
		{"id": "f_night", "title": "A long evening", "text": "The sun went down behind the hub, and nobody wanted to go in. {a} said it looks the same as at home, only quieter.",
			"when": {"night": true}, "first": true, "choices": [
				{"label": "Stay out a while", "note": "Everyone feels better for a day.", "do": [["mood", 0.08, "The long evening", 1.0]]},
				{"label": "Bed, early start", "note": "Work is 10% faster for 2 minutes.", "do": [["work", 1.1, 120]]}]},
		{"id": "f_death", "title": "{d}", "text": "The bunk is made, and nobody has moved the cup. {d} was one of us.",
			"when": {"deaths": 1, "crew": 1}, "first": true, "choices": [
				{"label": "Stop work for an hour", "note": "It helps everyone. Work is 25% slower for 2 minutes.", "do": [["work", 0.75, 120], ["mood", 0.08, "We said goodbye", 2.0]], "after": "We stood by the stone until the light went. Somebody hummed the tune {d} always hummed."},
				{"label": "Say a few words and go on", "note": "It helps a little.", "do": [["mood", 0.04, "We said a few words", 1.0]]}]},
		{"id": "f_ten", "title": "Ten at the table", "text": "There are ten of us now, and nine chairs. {a} is sitting on a drum of bolts and says it is better.",
			"when": {"crew": 10}, "first": true, "choices": [
				{"label": "Eat together tonight", "note": "Costs 5 meals. Everyone feels much better for a day.", "cost": {"meal": 5}, "do": [["mood", 0.15, "Ten at the table", 1.0]]},
				{"label": "Build a longer table", "note": "Everyone feels a little better for two days.", "do": [["mood", 0.05, "A longer table", 2.0]]}]},
		{"id": "f_halfway", "title": "Halfway up", "text": "The tower is halfway up. From the top step {a} could see the curve of the world, and took the lift down without a word.",
			"when": {"tower": 3}, "first": true, "choices": [
				{"label": "Everyone gets a turn", "note": "Everyone feels better. Work is 10% slower for 2 minutes.", "do": [["mood", 0.12, "Saw the curve of the world", 2.0], ["work", 0.9, 120]]},
				{"label": "Save it for the top", "note": "Work is 10% faster for 3 minutes.", "do": [["work", 1.1, 180]]}]},
		{"id": "f_day_ten", "title": "Day ten", "text": "Ten days. {a} has scratched ten lines beside the airlock, and left a lot of room after them.",
			"when": {"day": 10}, "first": true, "choices": [
				{"label": "Add everyone's name", "note": "Everyone feels better for two days.", "do": [["mood", 0.08, "Our names on the wall", 2.0]]}]},
		{"id": "f_first_song", "title": "The first one", "text": "The first shipment is up there now. {a} keeps looking at the sky as if something might fall back out of it.",
			"when": {"sent": 1}, "first": true, "choices": [
				{"label": "Play it again tonight", "note": "Everyone feels better for two days.", "do": [["mood", 0.1, "The first shipment", 2.0]]},
				{"label": "Start on the next one", "note": "Work is 15% faster for 3 minutes.", "do": [["work", 1.15, 180]]}]},
	]


## A request for a small extra delivery. With `hands` the reward can also be a new astronaut.
static func _ask(id: String, title: String, text: String, when: Dictionary, item: String, n: int, reward: Dictionary, what: String, hands: bool = false) -> Dictionary:
	var choices: Array = [{"label": "We will try", "note": "Reward: %s. No harm if we are late." % what,
		"do": [["request", item, n, 600, [["drop", reward]]]]}]
	if hands:
		choices.append({"label": "We could use a pair of hands", "note": "Reward: a new astronaut. Needs a free bed.", "needs": "bed",
			"do": [["request", item, n, 600, [["candidate", reward]]]]})
	choices.append({"label": "Not this time", "note": REQUEST_NOTE, "do": []})
	return {"id": id, "title": title, "text": text, "when": when, "again": 3000, "choices": choices}
