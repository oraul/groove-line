extends Node
## The crew's music: whose instrument is whose (band/owners.gd), evenings at the music circle (band/sessions.gd),
## what they play (band/arranger.gd, texts and patterns in src/data/band_music.gd), the songs the player writes
## (band/songbook.gd, made into notes by band/songwriter.gd, heard in the workshop through band/preview.gd) and how it looks
## (band/painter.gd, band/shapes.gd). Runs buildings of class "music_spot", params {players, radius}: how many
## can play, and how many cells away others sit down to listen.
##
## People take part through jobs handed out with crew.work.claim(); the steps "band" of those jobs come back here
## through work(). Everything a session does for the crew happens in the simulation; the sound is only a view of it.

signal session_started(kind: String)
signal session_ended(kind: String, done: bool)

const Owners := preload("res://src/systems/band/owners.gd")
const Sessions := preload("res://src/systems/band/sessions.gd")
const Orbit := preload("res://src/systems/band/orbit.gd")
const Songbook := preload("res://src/systems/band/songbook.gd")
const Preview := preload("res://src/systems/band/preview.gd")
const Painter := preload("res://src/systems/band/painter.gd")
const Instruments := preload("res://src/data/instruments.gd")
const Music := preload("res://src/data/band_music.gd")
const Beds := preload("res://src/systems/audio/beds.gd")

const SPOT := "music_spot"
## Cells beyond the edge of the screen over which the music fades out.
const FADE := 12.0
## A circle where this is chosen, or nothing, plays all tunes and songs in turn.
const IN_TURN := -2

var owners := Owners.new(self)
var sessions := Sessions.new(self)
var orbit := Orbit.new(self)
var painter := Painter.new(self)
var songs := Songbook.new(self)
var preview := Preview.new(self)
## Id -> Building, the built places to play.
var spots: Dictionary = {}
## What happened once: "own", "session", "radio", "record".
var told: Dictionary = {}
var seen_items: Dictionary = {}
## Names of newcomers who have been to an evening.
var welcomed: Dictionary = {}
## Tiers in which there was a concert.
var concerts: Dictionary = {}


func _ready() -> void:
	World.building_added.connect(_index)
	World.building_changed.connect(_index)
	World.building_removed.connect(_removed)
	World.world_reset.connect(_clear)
	World.world_loaded.connect(_index_all)
	_listen.call_deferred()


func _listen() -> void:
	var c := crew()
	if c != null:
		c.astronaut_died.connect(_on_died)
	var progress := Sim.sys("progress")
	if progress != null and progress.has_signal("shipment_sent"):
		progress.connect("shipment_sent", _on_shipment)


func _clear() -> void:
	sessions.clear()
	owners.clear()
	songs.clear()
	preview.stop()
	spots.clear()
	orbit.record_until = 0.0
	for d in [told, seen_items, welcomed, concerts]:
		d.clear()


func _exit_tree() -> void:
	_clear()


func _index(b: Building) -> void:
	if b.cls() == SPOT and b.built:
		spots[b.id] = b
		if not b.data.has("name"):
			_name(b, spots.size() * 5 + World.seed_value % 40, 0)


func _index_all() -> void:
	for id in World.buildings:
		_index(World.buildings[id])


func _removed(b: Building) -> void:
	spots.erase(b.id)
	owners.removed(b)


func _on_died(a: Object) -> void:
	sessions.died(a)
	owners.died(a)


func _on_shipment(index: int) -> void:
	sessions.shipped = index
	sessions.ship_at = Sim.time + Sessions.AFTER_SHIPMENT


func tick(dt: float) -> void:
	if crew() == null:
		return
	owners.tick()
	sessions.tick(dt)
	if World.tick % 10 == 0:
		orbit.tick()
	if sessions.playing():
		var audio := Sim.sys("audio")
		if audio != null:
			audio.session_near = near(sessions.now["b"].centre())


# ---------------------------------------------------------------- what others call

static func crew() -> Object:
	return Sim.sys("crew")


static func today() -> int:
	return int(Sim.time / Sim.DAY) + 1


## One tick of a step "band" of someone's job, once they are where it happens. Returns true when it is done.
func work(a: Object, s: Dictionary, _dt: float) -> bool:
	if s["what"] == "sit":
		return sessions.sit(a)
	owners.collect(a, s)
	return true


## What someone with such a step is doing, for their card.
func words(a: Object, s: Dictionary) -> String:
	return sessions.words(a) if s["what"] == "sit" else "Fetching %s to keep" % Instruments.with_a(s["item"])


## [text, whether it is a wish]: their instrument, or the one they long for.
func about(a: Object, newcomer: bool = false) -> Array:
	return owners.about(a, newcomer)


func can_give(a: Object) -> bool:
	return owners.can_give(a)


func give_label(a: Object) -> String:
	return "Give %s" % Instruments.with_a(Owners.favourite(a))


func give(a: Object) -> bool:
	return owners.gift(a)


## "Plays the trumpet: steady. 12 evenings with the band."
func playing_text(a: Object) -> String:
	if a.sessions <= 0:
		return ""
	var item := Owners.item_of(a)
	var how := "%s: %s." % ["Plays the " + Instruments.word(item) if item != "" else "In the band", Music.word(a.music)]
	return "%s %d evening%s with the band." % [how, a.sessions, "" if a.sessions == 1 else "s"]


## The place an evening happens at: the one with room for the most players.
func best_spot() -> Building:
	var best: Building = null
	for id in spots:
		var b: Building = spots[id]
		if not b.remove_marked and (best == null or int(b.def["params"].get("players", 0)) > int(best.def["params"].get("players", 0))):
			best = b
	return best


static func tier() -> int:
	var progress := Sim.sys("progress")
	var out := 0
	if progress != null and progress.has_method("tier_open"):
		for t in Defs.tiers.size():
			if progress.tier_open(t):
				out = t
	return out


# ---------------------------------------------------------------- the card

func describe(b: Building) -> String:
	if b.data.has("instruments") and not b.data["instruments"].is_empty():
		return " ".join(b.data["instruments"].map(func(e: Dictionary) -> String: return "The %s of %s lies here." % [Instruments.word(e["item"]), e["name"]]))
	if b.cls() != SPOT or not b.built or crew() == null:
		return ""
	var lines: Array = [String(b.data.get("name", ""))]
	if sessions.on() and sessions.now["b"] == b:
		if sessions.playing():
			var who: Array = sessions.players().map(func(g: Dictionary) -> String: return "%s %s" % [g["a"].name, Instruments.word(g["item"]) if g["item"] != "" else "claps"])
			var n: int = sessions.listeners().size()
			lines.append("Playing now: %s.%s" % [", ".join(who), " %d listening." % n if n > 0 else ""])
		else:
			lines.append("People are on their way. The music starts when they sit.")
	else:
		lines.append(_band_text(b))
		lines.append(_next_text())
	var tune_now := int(b.data.get("tune", IN_TURN))
	if sessions.on() and sessions.now["b"] == b:
		tune_now = int(sessions.now["tune"])
	lines.append("Tune: %s." % tune_name(tune_now if songs.all().has(tune_now) else IN_TURN))
	if _hums():
		lines.append("Still humming: everyone works a little faster.")
	return "\n".join(lines.filter(func(l: String) -> bool: return l != ""))


func _band_text(b: Building) -> String:
	var who: Array = crew().astronauts.filter(func(a: Object) -> bool: return a.alive and Owners.item_of(a) != "")
	if who.is_empty():
		return "Nobody owns an instrument yet. " + ("Bells from storage will do." if _anything_to_play() else "Make some bells first.")
	var room := int(b.def["params"].get("players", 4))
	var names: Array = who.slice(0, room).map(func(a: Object) -> String: return "%s %s" % [a.name, Instruments.word(Owners.item_of(a))])
	return "In the band: %s%s." % [", ".join(names), " and %d more" % (who.size() - room) if who.size() > room else ""]


static func _anything_to_play() -> bool:
	return crew().astronauts.any(func(a: Object) -> bool: return a.alive and Owners.item_of(a) != "") \
		or (Defs.items.has("bell") and World.stock("bell") > 0)


func _next_text() -> String:
	var why := sessions.block()
	if why != "":
		return why
	if not _anything_to_play():
		return ""
	if sessions.wait() > 0.0:
		return "They play again on request in %d s." % ceili(sessions.wait())
	var day := today() + (1 if Sessions.phase() > Sessions.EVENING[1] else 0)
	if sessions.farewells.is_empty():
		day = maxi(day, sessions.last_evening + Sessions.EVERY)
	return "Next evening: %s." % ("tonight" if day == today() else ("tomorrow" if day == today() + 1 else "day %d" % day))


static func _hums() -> bool:
	var events := Sim.sys("events")
	return events != null and events.get("work_boosts") is Array and events.work_boosts.any(func(w: Dictionary) -> bool:
		return w.get("why", "") == Sessions.HUMMING and float(w["until"]) > Sim.time)


func actions(b: Building) -> Array:
	if b.cls() != SPOT or not b.built or b.remove_marked:
		return []
	var out: Array = []
	if not sessions.on() and _anything_to_play() and sessions.block() == "" and sessions.wait() <= 0.0:
		out.append({"id": "band_play", "label": "Play now"})
	out.append({"id": "band_name", "label": "Another name"})
	if songs.all().size() > 1:
		out.append({"id": "band_tune", "label": "Next tune"})
	return out


func do_action(b: Building, id: String) -> void:
	match id:
		"band_play":
			if not sessions.start("called", b):
				World.say("info", "Too few can come just now: they need free hands, food and water.", b.cell)
		"band_name":
			var n: int = crew().astronauts.filter(func(a: Object) -> bool: return a.alive and Owners.item_of(a) != "").size()
			_name(b, int(b.data.get("name_at", 0)) + 1, mini(n, int(b.def["params"].get("players", 4))))
		"band_tune":
			var all := [IN_TURN] + songs.all()
			b.data["tune"] = all[(all.find(int(b.data.get("tune", IN_TURN))) + 1) % all.size()]


func _name(b: Building, i: int, players: int) -> void:
	b.data["name_at"] = i
	b.data["name"] = Music.band_name(i, players)
	b.data["name_n"] = players if b.data["name"].ends_with(" " + str(Music.NAME_COUNT.get(players, "-"))) else 0


## A band called a quartet is one.
func check_name(b: Building, players: int) -> void:
	var said := int(b.data.get("name_n", 0))
	if said > 0 and said != players:
		b.data["name"] = String(b.data["name"]).trim_suffix(String(Music.NAME_COUNT[said])) + Music.NAME_LAST[0]
		b.data["name_n"] = 0


# ---------------------------------------------------------------- tunes and sound

## The tunes that come with the game: elevator entries whose phrase the band knows, and -1 for the evening tune.
## The songs of the player have ids of their own from Songbook.FIRST_ID up; songs.all() has both.
func tunes() -> Array:
	var progress := Sim.sys("progress")
	var done := int(progress.get("section")) if progress != null and progress.get("section") != null else 0
	return [-1] + Music.FROM_SHIPMENTS.keys().filter(func(i: int) -> bool: return i < done and i < Defs.elevator.size() and Defs.elevator[i].has("phrase"))


func can_play(i: int) -> bool:
	return songs.all().has(i)


func tune(i: int) -> Array:
	return Defs.elevator[i]["phrase"] if i >= 0 and tunes().has(i) else Music.EVENING


func tune_name(i: int) -> String:
	if i == IN_TURN:
		return "all in turn" if songs.all().size() > 1 else Music.EVENING_NAME
	var song := songs.find(i)
	return song["name"] if not song.is_empty() else Music.FROM_SHIPMENTS.get(i, Music.EVENING_NAME)


## 0 (cannot be heard) to 1, by where the player looks.
static func near(at: Vector2) -> float:
	var view: WorldView = Sim.main.view if Sim.main != null else null
	if view == null:
		return 0.0
	var area := Rect2(view.visible_cells)
	var out := 0.0
	if not area.has_point(at):
		out = (at - at.clamp(area.position, area.end)).length() / FADE
	return Beds.closeness(view) * clampf(1.0 - out, 0.0, 1.0)


func may_sound(b: Building) -> bool:
	var audio := Sim.sys("audio")
	return audio != null and audio.has_method("play_session") and not audio.is_muted() and near(b.centre()) > 0.0 and audio.session_waiting() == 0


func play(notes: Array) -> void:
	var audio := Sim.sys("audio")
	audio.session_near = near(sessions.now["b"].centre())
	audio.play_session(notes)


func hush() -> void:
	var audio := Sim.sys("audio")
	if audio != null and audio.has_method("stop_session"):
		audio.stop_session()


## A few notes outside of a session.
func soft(notes: Array, at: Vector2) -> void:
	var audio := Sim.sys("audio")
	if audio != null and audio.has_method("play_session") and not sessions.on() and audio.notes_waiting() == 0 and near(at) > 0.0:
		audio.session_near = near(at)
		audio.play_session(notes)


# ---------------------------------------------------------------- small helpers

## Something that lifts the mood of one person, or of all without `a`. The same reason again starts anew instead
## of counting twice.
func cheer(reason: String, amount: float, days: float, a: Object = null) -> void:
	var finds := Sim.sys("finds")
	if finds == null or not finds.has_method("add_mood"):
		return
	var who: String = a.name if a != null else ""
	for m in finds.mood_boosts:
		if m["reason"] == reason and m["who"] == who:
			m["amount"] = amount
			m["until"] = Sim.time + days * Sim.DAY
			return
	finds.add_mood(reason, amount, days, who)


func note(text: String, kind: String) -> void:
	var events := Sim.sys("events")
	if events != null and events.has_method("log"):
		events.log(text, kind)


## A speech bubble, when they are in view and allowed to speak.
func say(a: Object, text: String) -> void:
	var c := crew()
	if c.bubbles and Sim.main != null and Sim.main.view != null and Sim.main.view.is_cell_visible(a.pos):
		c.talk.current = {"who": a, "text": text, "left": 3.6, "age": 0.0}


# ---------------------------------------------------------------- drawing and saving

func collect_draw(view: WorldView, out: Array) -> void:
	painter.collect(view, out)


## How far someone who sits at the circle leans to the side just now, in map pixels.
func sway(a: Object) -> Vector2:
	return painter.sway(a)


## Called while an astronaut is drawn, before the body (`front` false) and after it.
func paint_on(ci: CanvasItem, view: WorldView, a: Object, feet: Vector2, front: bool) -> void:
	painter.paint_on(ci, view, a, feet, front)


func save_state() -> Dictionary:
	return {"sessions": sessions.save(), "told": told.duplicate(), "seen": seen_items.duplicate(), "welcomed": welcomed.duplicate(),
		"concerts": concerts.keys(), "record_until": orbit.record_until,
		"songs": songs.save()}


func load_state(d: Dictionary) -> void:
	sessions.restore(d.get("sessions", {}))
	songs.restore(d.get("songs", {}))
	told = d.get("told", {}).duplicate()
	seen_items = d.get("seen", {}).duplicate()
	welcomed = d.get("welcomed", {}).duplicate()
	concerts = {}
	for t in d.get("concerts", []):
		concerts[int(t)] = true
	orbit.record_until = float(d.get("record_until", 0.0))
	owners.clear()
	_index_all()
