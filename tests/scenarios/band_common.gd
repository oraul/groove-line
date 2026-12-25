extends "res://tests/scenarios/people_common.gd"
## Shared pieces for the scenarios about music: a village with a circle and people who own instruments.

const ITEMS := ["violin", "drum", "guitar", "trumpet", "bell", "synthesizer", "tambourine", "banjo", "horn", "piano"]


## `owners`: how many have an instrument. Returns the circle or the bandstand.
static func music(main: Node, crew_size: int, owners: int, stage: bool = false) -> Building:
	var crew := village(main, crew_size)
	var at := World.start_cell + (Vector2i(4, -5) if stage else Vector2i(4, -4))
	var b := World.place("bandstand" if stage else "music_circle", at, 0, 0, true)
	b.data["name"] = Music.band_name(8, 0)
	for i in crew.astronauts.size():
		var a: Object = crew.astronauts[i]
		a.mood = 0.7
		a.music = 3.0 + i
		if i < owners:
			give(a, ITEMS[i], 12)
	# Nobody calls and nothing happens meanwhile.
	var events := Sim.sys("events")
	events.current = {}
	events.radio.clear()
	for k in ["_next", "_next_chat"]:
		events.set(k, 1e9)
	main.view.set_focus(b.centre() - Vector2.ONE * (3.8 if stage else 2.2))
	main.view.zoom = 0.95
	return b


static func give(a: Object, item: String, day: int) -> void:
	wish(a, item)
	a.owns = {"item": item, "day": day}


static func wish(a: Object, item: String) -> void:
	var was: String = a.life["instrument"]
	a.life["favourite"] = item
	a.life["instrument"] = Instruments.word(item)
	a.life["line"] = String(a.life["line"]).replace("the " + was, "the " + a.life["instrument"])


## Puts everybody into their seats and starts to play.
static func play(b: Building, kind: String = "called") -> void:
	var band := Sim.sys("band")
	if not band.sessions.start(kind, b):
		printerr("nobody comes")
		return
	for g in band.sessions.now["guests"]:
		g["a"].put_at(g["seat"])
	Sim.step(8)
	Sim.sys("crew").talk.gap = 100.0
	Sim.sys("crew").talk.current = {}


const Music := preload("res://src/data/band_music.gd")
const Instruments := preload("res://src/data/instruments.gd")
