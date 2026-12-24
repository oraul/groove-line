extends RefCounted
## Everything astronauts say, and the words for who they were, what happened to them and how they are
## remembered. Texts only; what picks them is in src/systems/crew/ (life.gd, diary.gd, talk.gd, bonds.gd).
##
## In bubbles "♪" and "♫" are drawn as notes, and TUNE as a few notes that follow the last elevator phrase.

const TUNE := "♪~"

## First names by the face they go with: astronautA, and astronautB with the beard.
const NAMES_A := ["Ada", "Amara", "Anouk", "Asha", "Bao", "Birgit", "Carmen", "Chiara", "Dalia", "Elena", "Esther", "Fatou",
	"Freya", "Greta", "Hana", "Imani", "Ines", "Isla", "Jaya", "Kemi", "Leila", "Linnea", "Lucia", "Malia", "Marta", "Mei",
	"Nadia", "Noor", "Oksana", "Paloma", "Petra", "Priya", "Rosa", "Salma", "Sefa", "Signe", "Soledad", "Tala", "Uma",
	"Vera", "Wanda", "Xiomara", "Yara", "Zoe"]
const NAMES_B := ["Alvaro", "Anders", "Bruno", "Chidi", "Cyrus", "Dmitri", "Emeka", "Emil", "Farid", "Goran", "Hamza", "Hugo",
	"Ivo", "Jonas", "Joaquim", "Kaito", "Kofi", "Lars", "Luca", "Mateo", "Milo", "Nilo", "Omar", "Otto", "Pavel", "Rafael",
	"Rohan", "Sami", "Stefan", "Tariq", "Tomas", "Viktor", "Wendell", "Yusuf"]

# ---------------------------------------------------------------- who they were

## Fits after "from". "cold" and "warm" keep some traits away from some places.
const HOMES := [["a fishing village far in the north", "cold"], ["a mountain town in the Andes", "cold"],
	["a harbour city on the Baltic", "cold"], ["a farm at the edge of the steppe", "cold"], ["a snowy valley in the Alps", "cold"],
	["a small island in the Pacific", "warm"], ["a hill town in East Africa", "warm"], ["an old quarter by the Mediterranean", "warm"],
	["a river town in Bengal", "warm"], ["an oasis town in the Sahara", "warm"], ["a coffee farm in Central America", "warm"],
	["a coastal town in West Africa", "warm"], ["a village among rice terraces", "warm"], ["a mining town in the outback", "warm"],
	["a very large city in East Asia", ""], ["a quiet suburb with too many roundabouts", ""], ["a railway town on the prairie", ""],
	["a rainy town full of bookshops", ""], ["a lighthouse island with nine houses", ""], ["a vineyard in the south", ""],
	["a floating market town", "warm"], ["a university town by a lake", ""], ["a street of workshops in the old city", ""],
	["a windy cape at the end of the road", ""]]

## fits: traits that make the job likely. never: traits it does not go with. only: at least one is needed.
## plays: the instrument that comes with the job. a: the article.
const JOBS := [
	{"name": "nurse", "only": ["medic"]}, {"name": "paramedic", "only": ["medic"]}, {"name": "midwife", "only": ["medic"]},
	{"name": "village doctor", "only": ["medic"]}, {"name": "ship's medic", "only": ["medic"]},
	{"name": "cellist", "only": ["music_lover"], "never": ["two_left_hands"], "plays": "cello"},
	{"name": "piano tuner", "only": ["music_lover"], "plays": "piano"},
	{"name": "wedding singer", "only": ["music_lover"], "never": ["gloomy"], "plays": "ukulele"},
	{"name": "music teacher", "only": ["music_lover"], "plays": "clarinet"},
	{"name": "sound technician", "only": ["music_lover"]},
	{"name": "welder", "fits": ["quick_hands", "hardy"], "never": ["two_left_hands", "clumsy"]},
	{"name": "watchmaker", "fits": ["quick_hands"], "never": ["two_left_hands", "clumsy", "short_sighted"]},
	{"name": "tailor", "fits": ["quick_hands"], "never": ["two_left_hands"]},
	{"name": "carpenter", "fits": ["quick_hands", "strong_back"], "never": ["two_left_hands", "clumsy", "weak_arms"]},
	{"name": "bicycle mechanic", "fits": ["quick_hands"], "never": ["two_left_hands"]},
	{"name": "farmer", "fits": ["strong_back", "hardy"], "never": ["weak_arms", "heavy_sleeper", "frail"]},
	{"name": "furniture mover", "fits": ["strong_back"], "never": ["weak_arms", "frail"]},
	{"name": "dock worker", "fits": ["strong_back", "hardy"], "never": ["weak_arms", "frail"]},
	{"name": "stonemason", "fits": ["strong_back"], "never": ["weak_arms", "frail", "clumsy"]},
	{"name": "pilot", "fits": ["pathfinder", "sure_footed"], "never": ["short_sighted", "clumsy", "homesick"]},
	{"name": "mountain guide", "fits": ["pathfinder", "sure_footed", "hardy"], "never": ["short_sighted", "slow_walker", "clumsy", "frail", "feels_cold"]},
	{"name": "mapmaker", "fits": ["pathfinder"], "never": ["short_sighted"]},
	{"name": "park ranger", "fits": ["pathfinder", "loner"], "never": ["short_sighted", "slow_walker"]},
	{"name": "letter carrier", "fits": ["long_legs"], "never": ["slow_walker"]},
	{"name": "dancer", "fits": ["long_legs", "sure_footed"], "never": ["slow_walker", "clumsy", "two_left_hands"]},
	{"name": "sailor", "fits": ["sure_footed", "iron_stomach"], "never": ["clumsy", "homesick"]},
	{"name": "roofer", "fits": ["sure_footed"], "never": ["clumsy", "two_left_hands"]},
	{"name": "night baker", "fits": ["night_owl"], "never": ["heavy_sleeper"]},
	{"name": "lighthouse keeper", "fits": ["loner", "night_owl"], "never": ["heavy_sleeper", "short_sighted"]},
	{"name": "cook", "fits": ["big_appetite", "iron_stomach"], "never": ["light_eater"]},
	{"name": "pastry chef", "fits": ["big_appetite"], "never": ["light_eater", "clumsy"]},
	{"name": "street food seller", "fits": ["iron_stomach", "cheerful"], "never": ["loner"]},
	{"name": "school teacher", "fits": ["quick_study", "cheerful"], "never": ["loner"]},
	{"name": "translator", "fits": ["quick_study"]},
	{"name": "lab assistant", "fits": ["quick_study"], "never": ["clumsy"]},
	{"name": "bus driver", "fits": ["cheerful"], "never": ["short_sighted"]},
	{"name": "radio host", "fits": ["cheerful", "night_owl"], "never": ["loner"]},
	{"name": "tax clerk", "fits": ["gloomy", "slow_walker"]},
	{"name": "archivist", "fits": ["loner", "short_sighted", "slow_walker"], "a": "an"},
	{"name": "poet with a day job", "fits": ["gloomy", "homesick"]},
	{"name": "greenhouse gardener", "fits": ["feels_cold", "light_eater"], "never": ["dry_throat"]},
	{"name": "librarian", "fits": ["frail", "weak_arms", "short_sighted"]},
	{"name": "museum guard", "fits": ["slow_walker", "homesick"]},
	{"name": "chess coach", "fits": ["weak_arms", "frail", "clumsy", "two_left_hands"]},
	{"name": "weather reporter", "fits": ["feels_cold", "dry_throat"]},
	{"name": "mattress tester", "fits": ["heavy_sleeper"], "never": ["night_owl"]},
]

## The sentence begins with it. never: traits it does not go with.
const HOBBIES := [["Bakes bread on days off", []], ["Collects old maps", []], ["Builds model ships", ["two_left_hands", "clumsy"]],
	["Keeps a tiny cactus", []], ["Knits scarves nobody asked for", ["two_left_hands"]], ["Writes long letters home", []],
	["Draws birds from memory", []], ["Reads detective stories", []], ["Knows every card trick", ["two_left_hands"]],
	["Names every rock worth naming", []], ["Plays chess by post", []], ["Used to keep bees", []],
	["Repairs old radios", ["two_left_hands"]], ["Swam in every lake at home", []], ["Can juggle three wrenches", ["clumsy", "two_left_hands"]],
	["Grows tomatoes anywhere", []], ["Remembers every dream", []], ["Tells the same joke every week", ["gloomy"]],
	["Watches the stars", ["short_sighted"]], ["Folds paper animals", ["two_left_hands"]], ["Makes a very strong soup", []],
	["Runs before breakfast", ["slow_walker", "heavy_sleeper", "frail"]], ["Keeps a diary of clouds", []], ["Carves spoons", ["two_left_hands", "clumsy"]]]

const INSTRUMENTS := ["accordion", "banjo", "bass", "cello", "clarinet", "drums", "flute", "guitar", "harmonica", "harp", "horn",
	"mandolin", "piano", "tambourine", "trumpet", "ukulele", "violin"]

const LIFE_FIRST := ["Comes from {home} and was {job}.", "Used to be {job}, from {home}.", "Left {home} and a job as {job}."]
const LIFE_PLAYS := ["{hobby} and plays the {instrument}.", "{hobby}. Plays the {instrument}, mostly in tune."]
const LIFE_WISHES := ["{hobby} and always wanted to play the {instrument}.", "{hobby}. Would love to learn the {instrument}."]

# ---------------------------------------------------------------- the personal log

## own: the line in their own log. all: the line for everybody, "" when only they care.
const STORY := {
	"landed": {"own": ["Landed with one small bag.", "Landed and took a first look around.", "Landed. The ground is really red."], "all": ""},
	"first_built": {"own": ["First job done: the {thing}."], "all": "{name} finished a first job here: the {thing}."},
	"built_big": {"own": ["Finished the colony's first {thing}."], "all": "{name} finished the colony's first {thing}."},
	"last_part": {"own": ["Carried the last {item} for {thing}."], "all": "{name} carried the last {item} for {thing}."},
	"last_of": {"own": ["Carried the last of the {item} for {thing}."], "all": "{name} carried the last of the {item} for {thing}."},
	"hurt": {"own": ["Got {what}."], "all": ""},
	"well": {"own": ["Got well again after {what}.", "Back at work after {what}."], "all": "{name} is well again after {what}."},
	"rescued": {"own": ["Collapsed. {other} came to help."], "all": ""},
	"rescuer": {"own": ["Got to {other} in time."], "all": "{name} got to {other} in time."},
	"found_first": {"own": ["Found the colony's first {item}."], "all": "{name} found the colony's first {item}."},
	"found": {"own": ["Found more {item}."], "all": ""},
	"site": {"own": ["Went out to see: {thing}."], "all": ""},
	"beacon": {"own": ["Found {other} at a distress beacon."], "all": "{name} found {other} at a distress beacon."},
	"shipment": {"own": ["Watched shipment {n} ride up into the sky."], "all": ""},
	"shipment_far": {"own": ["Heard shipment {n} go up from far away."], "all": ""},
	"friend": {"own": ["Made a friend: {other}."], "all": "{name} and {other} have become friends."},
	"rival": {"own": ["Had one argument too many with {other}."], "all": ""},
	"lost_friend": {"own": ["Lost a friend, {other}."], "all": ""},
	"land": {"own": ["First steps on the {land}."], "all": ""},
	"birthday": {"own": ["Had a birthday. There was almost cake.", "Had a birthday, with a candle on a ration.",
		"Had a birthday. Everyone sang.", "Had a birthday under two moons."], "all": "{name} had a birthday."},
}

# ---------------------------------------------------------------- remembering

const CAUSES := {"water": "Ran out of water.", "food": "Went without food too long.", "sprained_ankle": "Never recovered from an injury.",
	"strained_back": "Never recovered from an injury.", "bruised_ribs": "Was hurt by a train and did not recover.",
	"stomach_bug": "Fell ill and did not recover.", "frostnip": "Stayed out in the cold too long.", "": "Grew too weak to go on."}
const FAREWELLS := ["I still save you a seat.", "Your mug stays where it is.", "The work is lighter when I hum your tune.",
	"I finished the wall for you.", "You were right about the soup.", "I tell the new ones about you.",
	"I look up for you, too.", "It is too quiet on our shift.", "I kept your gloves.", "The next bell is yours."]

# ---------------------------------------------------------------- bubbles

const SAY := {
	"build": ["This goes here.", "Almost straight.", "One more bolt.", "That will hold.", "Who has the wrench?", "Measured twice.",
		"Looks like the drawing.", "Nice and solid.", "Left a bit.", "Where is part four?", "Good work, hands.", "Built to last."],
	"dismantle": ["Careful, careful.", "Every bolt back in the box.", "It served us well.", "Making room."],
	"carry": ["Coming through.", "Lift with the knees.", "Heavier than it looks.", "Where do you want it?", "Special delivery.",
		"Mind your toes.", "Not far now.", "I have got it.", "Smooth as a train.", "Next stop, storage.", "Hold the door."],
	"tower": ["For the tower.", "One step closer to orbit.", "The tower will like this.", "Handle with care.", "Up it goes, soon."],
	"hungry": ["Is that soup?", "My stomach is singing.", "Lunch would be nice.", "I could eat a ration. Two.", "Thinking about bread.",
		"Food first, then heroics.", "Was that thunder? No, me.", "A snack, perhaps."],
	"thirsty": ["Water, please.", "Dry as the dust.", "Dreaming of rain.", "A sip would do.", "My flask is so light.",
		"Is the canteen open?", "I miss puddles."],
	"tired": ["Long day.", "My pillow misses me.", "Just resting my eyes.", "Five more minutes.", "Is it bedtime?", "Yawn.",
		"Bed. Soon.", "I yawned in my helmet."],
	"hurt": ["Ouch.", "It only hurts when I walk.", "I will be fine.", "Slowly, slowly.", "That one was my fault.", "Has anyone a bandage?"],
	"sick": ["Not my best day.", "My stomach disagrees.", "No soup for me.", "I need to sit down."],
	"cold": ["Brr.", "I cannot feel my nose.", "Who left the planet open?", "Even my socks are cold.", "Thinking warm thoughts.",
		"Tea. Hot tea.", "My breath is freezing."],
	"night": ["So many stars.", "Which one is home?", "Quiet tonight.", "Good night, sun.", "The dark is rather pretty.", "Lamps on.",
		"Night shift, best shift.", "I can see the station."],
	"storm": ["Hold on to your hat.", "I cannot see my boots.", "Sand in everything.", "Is that the wind?", "It will pass.",
		"Close the hatch.", "Loud up there."],
	"shipment": ["Up it goes.", "Did you hear that?", "We made that.", "They can hear us up there.", "I got goosebumps.",
		"Play it again.", "Worth every bolt.", "♪ ♫"],
	"idle": ["Nice view.", "What a sky.", "Anything to do?", "Red dust, red dust.", "I like it here.", "A quiet minute.",
		"Is that a new rock?", "Ready when you are.", "Just stretching.", "Hm.", "My boots squeak.", "Good spot, this."],
	"look_up": ["Getting taller.", "All the way up there.", "It has a nice hum.", "I helped build that.", "Look at it shine."],
	"sleep": ["Zzz.", "Mm, pancakes.", "Zzz. Bolts. Zzz.", "Not yet, mum.", "Zzz. Do re mi."],
	"floor": ["The floor again.", "A bed would be lovely.", "I slept on a wrench."],
	"land_0": ["So this is it.", "Very red.", "Hello, planet.", "First footprints here."],
	"land_1": ["Hear that echo?", "Such tall walls.", "Watch your step here.", "The canyon sings."],
	"land_2": ["It smells like roads.", "My boot is stuck.", "Soft ground, this.", "Black and shiny."],
	"land_3": ["Snow? Real snow?", "It crunches.", "So white, so quiet.", "I can see my breath."],
	"land_4": ["It sparkles.", "Are those crystals?", "Like walking on glass.", "I want to keep one."],
	"new_here": ["Hello, everyone.", "Where do I put my bag?", "It looked smaller from above.", "Which bunk is mine?", "Point me at the work."],
	"happy": ["Good day, this.", "I would not swap this.", "We are getting good at this.", "Life is fine.", "Best crew there is."],
	"low": ["Not today.", "I need a break.", "One of those days.", "It will get better.", "A hot meal would help."],
	"grief": ["I miss {lost}.", "{lost} would like this.", "For {lost}.", "It is too quiet."],
	"care": ["I have got you.", "Hold still.", "You will be fine.", "Drink this slowly.", "Stay with me."],
	"order": ["On my way.", "You asked, I walk.", "Going, going.", "Let us see what is there."],
	"waiting": ["Here I am.", "Standing by.", "This the spot?", "Nice place to wait."],
	"birthday": ["It is my birthday.", "One year wiser.", "Is that cake?", "I made a wish."],
	"party": ["Happy birthday, {star}.", "Who hid the candles?", "Sing along. ♪"],
	"plays": ["I miss my {instrument}.", "The {instrument} part goes ♪", "My fingers want the {instrument}."],
	"wishes": ["One day, the {instrument}.", "How hard is a {instrument}?", "I would play {instrument} badly."],
	"cheerful": ["What a lovely bolt.", "La la la.", "Smile, it is Tuesday.", "Every day a good day.", "Hum hum hum. ♪", "I like all of you."],
	"gloomy": ["It will probably rust.", "Dust again.", "I knew it.", "Could be worse. Will be.", "The sun looks tired.", "Hmph."],
	"music_lover": [TUNE, TUNE, "♪ ♫ ♪", "That clank was a B flat.", "The belts are in three four."],
	"loner": ["Ah, silence.", "A little space, please.", "Just me and the rocks."],
	"homesick": ["It is spring at home.", "I should write home.", "Smells nothing like home."],
	"big_appetite": ["Second lunch?", "I saved a biscuit.", "What is for dinner?"],
	"clumsy": ["Oops.", "Nobody saw that.", "It was like that before.", "I meant to do that."],
	"heavy_sleeper": ["I dreamt I was awake.", "Morning already?"],
	"night_owl": ["Four hours is plenty.", "I like the late shift."],
	"pathfinder": ["What is over that hill?", "I know a short cut.", "The map ends there."],
	"short_sighted": ["Is that a rock or you?", "Who is waving?", "Everything is a bit soft."],
	"feels_cold": ["Two jumpers today.", "Is there a draught?"],
	"quick_study": ["Ah, so that is how.", "I read about this.", "Got it."],
	"strong_back": ["Is that all?", "I can take more."],
	"weak_arms": ["Maybe two trips.", "Who packed this?"],
	"slow_walker": ["I will get there.", "No need to rush."],
	"long_legs": ["Keep up.", "Two steps at a time."],
	"medic": ["Drink some water, all.", "Wash your hands."],
	"dry_throat": ["Just one more sip."],
	"iron_stomach": ["I would eat that."],
	"light_eater": ["Half a ration is plenty."],
	"quick_hands": ["Done. Next."],
	"two_left_hands": ["Which end is up?", "Righty tighty. Right?"],
	"hardy": ["Just a scratch."],
	"frail": ["I bruise like a peach."],
	"sure_footed": ["Did not even wobble."],
}

## Two friends: one says the first, the other answers.
const CHATS := [["How is your day?", "Better now."], ["Tea later?", "Always."], ["Did you hear the bell?", "I hummed it all day."],
	["Look, a cloud.", "That is dust."], ["You missed a spot.", "I left it for you."], ["Cards tonight?", "You still owe me."],
	["What do you miss?", "Rain. And you?"], ["Race you to the hub.", "In these boots?"], ["Is that my wrench?", "Our wrench."],
	["Sing something.", "♪ ♫ ♪"], ["We should form a band.", "We ship drums. Easy."], ["Nice work today.", "You too."],
	["Same shift tomorrow?", "Would not miss it."], ["I saved you a biscuit.", "You are the best."], ["Remember the first day?", "So much dust."],
	["Knock knock.", "It is an airlock."]]
## Two who do not get on. Never worse than this.
const BICKER := [["That is my cup.", "It has no name on it."], ["You hum too loud.", "You breathe too loud."], ["I had that first.", "Did you, though?"],
	["You snore.", "I sing in my sleep."], ["Your boots. My bed.", "Your bed. My boots."], ["I would do it differently.", "I noticed."],
	["After you.", "No, after you."], ["Is that finished?", "Is yours?"], ["You again.", "Me again."]]


static func names() -> Array:
	var all: Array = NAMES_A + NAMES_B
	all.sort()
	return all
