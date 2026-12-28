extends RefCounted
## An evening with the band: who comes, where they sit, how long it goes on, and what it does for them.
##
## A session is a job: those who are asked let go of their work and walk to the circle, sit down, and are free
## again when it is over. Thirst, hunger, an order of the player, a storm or somebody collapsing come first.
## `now` is the one session there can be at a time, or {}:
##   {b, kind, stage: "gather" | "play", since, phrases, phrase, next, tune, stretch, number,
##    guests: [{a, role: "player" | "listener", item, own, seat, claimed, here, part}]}
## Kinds: evening, called, shipment, birthday, farewell, concert. The sound follows from it and never the other way.

const Nav := preload("res://src/systems/crew/nav.gd")
const Arranger := preload("res://src/systems/band/arranger.gd")
const Music := preload("res://src/data/band_music.gd")
const Instruments := preload("res://src/data/instruments.gd")
const Owners := preload("res://src/systems/band/owners.gd")
const Songwriter := preload("res://src/systems/band/songwriter.gd")

const PHRASE_TIME := Arranger.PHRASE * Arranger.BEAT
const PHRASES := {"evening": 2, "called": 4, "shipment": 4, "birthday": 2, "farewell": 1, "concert": 8}
## Seconds people have to get there and sit down.
const GATHER := 15.0
## Part of the day in which an evening may begin, and days between two.
const EVENING := [0.70, 0.88]
const EVERY := 2
const COOLDOWN := 120.0
const AFTER_SHIPMENT := 20.0
const GIVE_UP := 120.0
const FAMILIES := 5
## Share of the living who come at most, but never fewer than FEW: on ordinary evenings, and when there is a reason.
const SHARE := 0.4
const SHARE_BIG := 0.6
const FEW := 3
const FAR := 16.0
const FED := 0.35
const LATE := 0.97
const BORROWED := 2
## Work that can be left lying for a while.
const LEAVES := ["haul", "build", "dismantle", "stow"]

const PLAYED := ["Played with the band", 0.10, 1.5]
const HEARD := ["Heard the band play", 0.06, 1.0]
const CONCERT := ["Went to the concert", 0.15, 3.0]
const HUMMING := "Still humming"
const HUM_MOOD := 0.02
const HUM_WORK := 1.08
const HUM_DAYS := 2.0
const WELCOME := 0.05
const WELCOME_DAYS := 3
const BOND := 0.04
const BOND_PLAYERS := 0.08
const BOND_RIVALS := 0.10
const LEARN := 0.8
## Sessions for which the part of someone who died is left open.
const SILENT := 3

var band: Node
var now: Dictionary = {}
var number: int = 0
var last_evening: int = 0
var last_birthday: int = 0
## Sim.time of the last session that was called.
var called_at: float = -COOLDOWN
## Elevator entry to celebrate and when, or -1.
var shipped: int = -1
var ship_at: float = 0.0
## Names of the dead who have not been played for.
var farewells: Array = []
## [{part, left}]
var silent: Array = []
## Name -> the part they played last.
var last_part: Dictionary = {}


func _init(owner: Node) -> void:
	band = owner


func clear() -> void:
	now = {}
	number = 0
	last_evening = 0
	last_birthday = 0
	called_at = -COOLDOWN
	shipped = -1
	farewells.clear()
	silent.clear()
	last_part.clear()


func on() -> bool:
	return not now.is_empty()


func playing() -> bool:
	return on() and now["stage"] == "play"


func guest(a: Object) -> Dictionary:
	if on():
		for g in now["guests"]:
			if g["a"] == a:
				return g
	return {}


## Those who sit there with something to play.
func players() -> Array:
	return now["guests"].filter(func(g: Dictionary) -> bool: return g["role"] == "player" and g["here"]) if on() else []


func listeners() -> Array:
	return now["guests"].filter(func(g: Dictionary) -> bool: return g["role"] == "listener" and g["here"]) if on() else []


# ---------------------------------------------------------------- when

static func phase() -> float:
	return fposmod(Sim.time, Sim.DAY) / Sim.DAY


## Why there can be no music at all just now, or "".
func block() -> String:
	var crew: Object = band.crew()
	if crew == null:
		return "Nobody is here."
	if crew.is_storm():
		return "Nobody plays in a storm."
	if crew.astronauts.any(func(a: Object) -> bool: return a.state == "collapsed"):
		return "Someone needs help first."
	# The show of a shipment, in game time: what is drawn or heard must not decide this.
	if shipped >= 0 and Sim.time < ship_at:
		return "Everyone is watching the shipment."
	return ""


func tick(dt: float) -> void:
	if on():
		_go_on(dt)
	elif World.tick % 10 == 0 and not band.spots.is_empty():
		_look_at_the_clock()


func _look_at_the_clock() -> void:
	if shipped >= 0 and Sim.time >= ship_at:
		if Sim.time > ship_at + GIVE_UP or start("shipment", null, shipped):
			shipped = -1
		return
	var p := phase()
	if p < EVENING[0] or p > EVENING[1]:
		return
	var day: int = band.today()
	if not farewells.is_empty():
		if start("farewell"):
			farewells.clear()
			last_evening = day
	elif last_birthday != day and _star() != null and start("birthday"):
		last_birthday = day
		last_evening = day
	elif day >= last_evening + EVERY and start("evening"):
		last_evening = day


## Someone whose birthday is today and who plays.
func _star() -> Object:
	var crew: Object = band.crew()
	for a in crew.astronauts:
		if a.alive and crew.diary.stars.has(a.name) and Owners.item_of(a) != "":
			return a
	return null


## Seconds until the player can call for music again.
func wait() -> float:
	return maxf(0.0, called_at + COOLDOWN - Sim.time)


# ---------------------------------------------------------------- who

## Those who could come, the players first.
func _could_come(b: Building) -> Array:
	var crew: Object = band.crew()
	return crew.astronauts.filter(func(a: Object) -> bool:
		return a.able() and a.landing <= 0.0 and a.carried_by == null and a.inside == 0 and minf(a.food, a.water) >= FED \
			and a.awake < LATE * Sim.DAY and not crew.Health.needs_rest(a) and a.pos.distance_to(b.centre()) <= FAR \
			and (a.job.is_empty() or LEAVES.has(a.job.get("kind", ""))))


## Asks people to come. False when too few can. `at`: which circle; the best one without it.
func start(kind: String, at: Building = null, tune: int = -2) -> bool:
	if on() or block() != "":
		return false
	var b: Building = at if at != null else band.best_spot()
	if b == null or not b.built or b.remove_marked:
		return false
	var able := _could_come(b)
	var least := 2 if kind == "called" else (1 if kind == "farewell" else FEW)
	if able.size() < least:
		return false
	var room := int(b.def["params"].get("players", 4))
	if kind != "farewell" and room >= FAMILIES and _families(able) >= FAMILIES and not band.concerts.has(band.tier()):
		kind = "concert"
	var most: int = able.size() if kind == "concert" else mini(able.size(), maxi(FEW, roundi(band.crew().living() * (SHARE_BIG if kind == "called" or kind == "shipment" else SHARE))))
	var guests := _cast(able, kind, room)
	if guests.is_empty():
		return false
	_add_listeners(guests, able, most)
	var seats := places(b, guests.filter(func(g: Dictionary) -> bool: return g["role"] == "player").size(), most)
	guests = _seat(guests, seats)
	if guests.is_empty() or guests[0]["role"] != "player":
		return false
	number += 1
	now = {"b": b, "kind": kind, "stage": "gather", "since": Sim.time, "phrases": PHRASES[kind], "phrase": -1, "next": 0.0,
		"tune": tune if band.can_play(tune) else band.songs.choose(int(b.data.get("tune", band.IN_TURN)), number), "stretch": 1.0, "number": number, "guests": guests, "for": farewells.duplicate() if kind == "farewell" else []}
	if kind == "called":
		called_at = Sim.time
	return true


static func _families(who: Array) -> int:
	var seen := {}
	for a in who:
		var item := Owners.item_of(a)
		if item != "":
			seen[Instruments.family(item)] = true
	return seen.size()


## Picks the players: whoever owns an instrument, those with the fewest evenings behind them first. A free place
## goes to someone with a borrowed bell, and what is left to those who clap along.
func _cast(able: Array, kind: String, room: int) -> Array:
	var crew: Object = band.crew()
	var out: Array = []
	var owners := able.filter(func(a: Object) -> bool: return Owners.item_of(a) != "")
	owners.sort_custom(func(a: Object, c: Object) -> bool: return a.name < c.name if a.sessions == c.sessions else a.sessions < c.sessions)
	if kind == "farewell":
		var friend := _closest(owners, farewells[0] if not farewells.is_empty() else "")
		if friend != null:
			return [_guest(friend, Owners.item_of(friend), true)]
		return [_guest(able[0], "bell", false)] if Defs.items.has("bell") and World.stock("bell") > 0 else []
	if kind == "birthday":
		owners.sort_custom(func(a: Object, c: Object) -> bool: return crew.diary.stars.has(a.name) and not crew.diary.stars.has(c.name))
	if kind == "concert":
		# One of each family before a second of any.
		var seen := {}
		var first: Array = []
		for a in owners:
			if not seen.has(Instruments.family(Owners.item_of(a))):
				seen[Instruments.family(Owners.item_of(a))] = true
				first.append(a)
		owners = first + owners.filter(func(a: Object) -> bool: return not first.has(a))
	for a in owners.slice(0, room):
		out.append(_guest(a, Owners.item_of(a), true))
	var bells := mini(BORROWED, World.stock("bell")) if Defs.items.has("bell") else 0
	# Clapping alone is no band.
	if out.is_empty() and bells == 0:
		return []
	for a in _by_nearness(able, out):
		if out.size() >= room or (bells <= 0 and out.size() >= FEW):
			break
		out.append(_guest(a, "bell" if bells > 0 else "", false))
		bells -= 1
	return out


static func _guest(a: Object, item: String, own: bool, role: String = "player") -> Dictionary:
	return {"a": a, "role": role, "item": item, "own": own, "seat": -1, "claimed": false, "here": false, "part": ""}


## The living friend closest to someone who died, from what their friends said at the time; else whoever plays best.
func _closest(owners: Array, dead: String) -> Object:
	var crew: Object = band.crew()
	var best: Object = null
	var most := -INF
	for a in owners:
		var near: float = float(crew.bonds.all.get("|".join([a.name, dead] if a.name < dead else [dead, a.name]), 0.0)) * 10.0
		near += 20.0 if a.mourns == dead else 0.0
		near += a.music * 0.1
		if near > most:
			best = a
			most = near
	return best


## Friends of those who already come, then whoever is close.
func _by_nearness(able: Array, guests: Array) -> Array:
	var crew: Object = band.crew()
	var in_it := guests.map(func(g: Dictionary) -> Object: return g["a"])
	var left := able.filter(func(a: Object) -> bool: return not in_it.has(a))
	var rank := {}
	for a in left:
		var friend := in_it.any(func(o: Object) -> bool: return crew.bonds.are_friends(a, o))
		rank[a] = (0.0 if friend else 10.0) + (0.0 if a.job.is_empty() else 5.0) + float(able.find(a)) * 0.01
	left.sort_custom(func(a: Object, c: Object) -> bool: return rank[a] < rank[c])
	return left


func _add_listeners(guests: Array, able: Array, most: int) -> void:
	for a in _by_nearness(able, guests):
		if guests.size() >= most:
			return
		guests.append(_guest(a, "", false, "listener"))


# ---------------------------------------------------------------- where

## Free cells round a circle: {players: [node], listeners: [node]}. The players sit all round it, a little apart.
static func places(b: Building, n_players: int, most: int) -> Dictionary:
	var mid := b.centre()
	var half := Vector2(Iso.footprint(b.size(), b.facing)) * 0.5
	var ring: Array = []
	var outer: Array = []
	var far := int(b.def["params"].get("radius", 6))
	for y in range(-far, far + 1):
		for x in range(-far, far + 1):
			var c := Vector2i(mid.round()) + Vector2i(x, y)
			var away := (Vector2(c) - mid).abs() - half
			var steps := roundi(maxf(away.x, away.y) + 0.5)
			if steps < 1 or steps > far or not World.in_bounds(c) or not Nav.can_rest(Nav.node(c, b.level)) or World.at_door(c, b.level) \
					or World.object_at(c, b.level) != null:
				continue
			var corner := away.x > 0.0 and away.y > 0.0
			if steps == 1:
				ring.append([c, corner])
			else:
				outer.append(c)
	var seats: Array = []
	while seats.size() < n_players and not ring.is_empty():
		var best: Array = ring[0]
		var most_room := -INF
		for e in ring:
			var room := 100.0
			for s in seats:
				room = minf(room, (e[0] - s).length())
			room -= 1.6 if e[1] else 0.0
			if room > most_room + 0.001:
				best = e
				most_room = room
		seats.append(best[0])
		ring.erase(best)
	outer.sort_custom(func(p: Vector2i, q: Vector2i) -> bool:
		var dp := (Vector2(p) - mid).length_squared()
		var dq := (Vector2(q) - mid).length_squared()
		return dp < dq if not is_equal_approx(dp, dq) else (p.x < q.x if p.x != q.x else p.y < q.y))
	# With a cell between two of them, as long as there is room.
	var out: Array = []
	for apart in [1.9, 1.0]:
		for c in outer:
			if out.size() < most and out.all(func(o: Vector2i) -> bool: return (o - c).length() >= apart):
				out.append(c)
	var node := func(c: Vector2i) -> int: return Nav.node(c, b.level)
	return {"players": seats.map(node), "listeners": out.map(node)}


## Everyone gets the free seat closest to them; who finds none stays at work.
static func _seat(guests: Array, seats: Dictionary) -> Array:
	var out: Array = []
	for g in guests:
		var list: Array = seats["players" if g["role"] == "player" else "listeners"]
		if list.is_empty():
			continue
		var best: int = list[0]
		for n in list:
			if Vector2(Nav.cell(n)).distance_squared_to(g["a"].pos) < Vector2(Nav.cell(best)).distance_squared_to(g["a"].pos):
				best = n
		list.erase(best)
		g["seat"] = best
		out.append(g)
	return out


# ---------------------------------------------------------------- how it goes

func _go_on(dt: float) -> void:
	var b: Building = now["b"]
	if World.buildings.get(b.id) != b or b.remove_marked or block() != "":
		finish(false)
		return
	_call_guests()
	if now["stage"] == "gather":
		var all: bool = now["guests"].all(func(g: Dictionary) -> bool: return g["here"])
		if all or Sim.time - float(now["since"]) >= GATHER:
			if players().is_empty():
				finish(false)
				return
			_begin()
	elif Sim.time >= float(now["next"]) - 0.001:
		if int(now["phrase"]) + 1 >= int(now["phrases"]) or players().is_empty():
			finish(true)
			return
		_next_phrase()
	for g in now["guests"]:
		if g["here"]:
			g["a"].pose = "sit"


## Takes people from their work once their hands are empty, and notices who has left.
func _call_guests() -> void:
	var work: Object = band.crew().work
	for g in now["guests"].duplicate():
		var a: Object = g["a"]
		var kind: String = a.job.get("kind", "")
		if g["claimed"]:
			if kind != "session":
				now["guests"].erase(g)
			continue
		if Sim.time - float(now["since"]) > GATHER or not a.able():
			now["guests"].erase(g)
			continue
		if not a.carry.is_empty() or a.landing > 0.0 or a.carried_by != null or a.inside != 0:
			continue
		if LEAVES.has(kind):
			work.drop(a)
		if work.claim(a, "session", [{"do": "band", "what": "sit", "node": g["seat"]}]):
			g["claimed"] = true


## They have a seat. Returns true when they get up again.
func sit(a: Object) -> bool:
	var g := guest(a)
	var crew: Object = band.crew()
	if g.is_empty() or (a.water < crew.SEEK and crew.anything_for("thirsty")) or (a.food < crew.SEEK and crew.anything_for("hungry")):
		a.pose = ""
		return true
	if not g["here"]:
		g["here"] = true
		crew.work._face(a, now["b"].centre())
		if now["stage"] == "play":
			_enjoy(g)
	return false


func words(a: Object) -> String:
	var g := guest(a)
	if g.is_empty() or not g["here"]:
		return "On the way to the " + String(now["b"].def["name"]).to_lower() if on() else "On the way"
	if g["role"] == "listener":
		return "Listening to the band"
	if now["stage"] == "gather":
		return "Waiting for the others"
	return "Playing the %s" % Instruments.word(g["item"]) if g["item"] != "" else "Clapping along"


func _begin() -> void:
	now["stage"] = "play"
	var b: Building = now["b"]
	b.data["played"] = int(b.data.get("played", 0)) + 1
	b.data["last"] = band.today()
	band.check_name(b, now["guests"].filter(func(g: Dictionary) -> bool: return g["own"]).size())
	var here: Array = now["guests"].filter(func(g: Dictionary) -> bool: return g["here"])
	for g in here:
		_enjoy(g)
	_bring_together(here)
	_hum()
	if now["kind"] != "farewell":
		band.songs.played(int(now["tune"]))
	_next_phrase()
	band.told["session"] = true
	band.session_started.emit(now["kind"])
	_tell()
	if now["kind"] == "concert":
		band.concerts[band.tier()] = true
		var fx := Sim.sys("fx")
		if fx != null:
			fx.glide_to(b.centre(), 2.5)


## What the evening does for one of them, given at the start so that leaving early costs nobody anything.
func _enjoy(g: Dictionary) -> void:
	var a: Object = g["a"]
	var plays: bool = g["role"] == "player"
	var what: Array = CONCERT if now["kind"] == "concert" else (PLAYED if plays else HEARD)
	var more := 2.0 if a.traits.has("music_lover") else 1.0
	var extra := WELCOME if a.arrived > 0 and band.today() - a.arrived < WELCOME_DAYS else 0.0
	band.cheer(what[0], what[1] * more + extra, what[2], a)
	if extra > 0.0 and not band.welcomed.has(a.name):
		band.welcomed[a.name] = true
		band.crew().remember(a, "They made room for me in the circle.", 2)
	if not plays:
		return
	a.sessions += 1
	var friend: bool = players().any(func(o: Dictionary) -> bool: return band.crew().bonds.are_friends(a, o["a"]))
	var gain: float = LEARN * a.mod("learn") / (1.0 + 0.5 * a.music) * (2.0 if friend else 1.0) * (1.0 if g["own"] else 0.5)
	a.music = minf(10.0, a.music + gain)
	if a.sessions == 1:
		band.crew().remember(a, "First evening with the band, %s." % ("on the " + Instruments.word(g["item"]) if g["item"] != "" else "clapping along"), 3)


func _bring_together(here: Array) -> void:
	var bonds: Object = band.crew().bonds
	for i in here.size():
		for j in range(i + 1, here.size()):
			var a: Object = here[i]["a"]
			var c: Object = here[j]["a"]
			var both: bool = here[i]["role"] == "player" and here[j]["role"] == "player"
			bonds.add(a, c, BOND_RIVALS if both and bonds.are_rivals(a, c) else (BOND_PLAYERS if both else BOND))


## Everybody works a little faster for a while. Another evening makes it last, not grow.
func _hum() -> void:
	var events := Sim.sys("events")
	var until := Sim.time + HUM_DAYS * Sim.DAY
	if events != null and events.get("work_boosts") is Array:
		for w in events.work_boosts:
			if w.get("why", "") == HUMMING:
				w["until"] = until
				band.cheer(HUMMING, HUM_MOOD, HUM_DAYS)
				return
		events.work_boosts.append({"factor": HUM_WORK, "until": until, "why": HUMMING})
	band.cheer(HUMMING, HUM_MOOD, HUM_DAYS)


## Who plays, as the arranger wants it.
func line_up() -> Array:
	var bonds: Object = band.crew().bonds
	var who := players()
	var out: Array = []
	for g in who:
		var a: Object = g["a"]
		out.append({"name": a.name, "item": g["item"], "skill": a.music * (1.0 if g["own"] or g["item"] == "" else 0.5), "rival": 0, "idle": g.get("idle", false),
			"friend": who.any(func(o: Dictionary) -> bool: return bonds.are_friends(a, o["a"]))})
	for i in who.size():
		for j in range(i + 1, who.size()):
			if bonds.are_rivals(who[i]["a"], who[j]["a"]):
				out[i]["rival"] = maxi(1, out[i]["rival"])
				out[j]["rival"] = 2
	return out


func empty_parts() -> Array:
	return silent.map(func(s: Dictionary) -> String: return s["part"]) if on() and now["kind"] != "farewell" else []


func _next_phrase() -> void:
	now["phrase"] = int(now["phrase"]) + 1
	var plain: bool = now["kind"] == "farewell"
	# A song of the player that is gone or empty by now leaves them with the evening tune.
	var song: Dictionary = {} if plain or not band.can_play(int(now["tune"])) else band.songs.find(int(now["tune"]))
	var slow := 2.0 if plain else (Songwriter.stretch(song) if not song.is_empty() else 1.0)
	now["stretch"] = slow
	now["next"] = Sim.time + PHRASE_TIME * slow
	now["from"] = Sim.time
	var who := line_up()
	var empty := empty_parts()
	var parts := Arranger.parts(who, empty) if song.is_empty() else Songwriter.cast(who, Songwriter.lines_of(song), empty)
	var here := players()
	for i in here.size():
		here[i]["part"] = parts[i]
		here[i]["idle"] = parts[i] == ""
		if parts[i] != "" and here[i]["own"]:
			last_part[here[i]["a"].name] = parts[i]
	if band.may_sound(now["b"]):
		var roll := hash([World.seed_value, number, now["phrase"]])
		if not song.is_empty():
			band.play(Songwriter.build(who, song, roll, empty))
		else:
			band.play(Arranger.build(who, Music.EVENING if plain else band.tune(int(now["tune"])), roll, empty, slow, plain))


## Beats since the phrase began, for everything that moves with the music.
func beat() -> float:
	if not playing():
		return 0.0
	return (Sim.time + Sim.tick_fraction() * Sim.TICK - float(now["from"])) / Arranger.BEAT / float(now["stretch"])


func finish(done: bool) -> void:
	if not on():
		return
	var was := now
	var here := players()
	var families := _families(here.filter(func(g: Dictionary) -> bool: return g["own"]).map(func(g: Dictionary) -> Object: return g["a"]))
	now = {}
	var work: Object = band.crew().work
	for g in was["guests"]:
		var a: Object = g["a"]
		a.pose = ""
		if a.job.get("kind", "") == "session":
			work.drop(a)
	if was["stage"] == "play" and was["kind"] != "farewell":
		for s in silent:
			s["left"] = int(s["left"]) - 1
		silent = silent.filter(func(s: Dictionary) -> bool: return s["left"] > 0)
	band.hush()
	band.session_ended.emit(was["kind"], done)
	if done:
		band.orbit.heard(here.size(), families)


## Somebody died: nobody takes over their part for a while, and the next evening is for them.
func died(a: Object) -> void:
	if last_part.has(a.name):
		silent.append({"part": last_part[a.name], "left": SILENT})
		last_part.erase(a.name)
	if not band.spots.is_empty():
		farewells.append(a.name)


func _tell() -> void:
	var b: Building = now["b"]
	var who := players().map(func(g: Dictionary) -> String:
		return "%s %s" % [g["a"].name, "on the " + Instruments.word(g["item"]) if g["item"] != "" else "clapping"])
	var song: String = band.songs.find(int(now["tune"])).get("name", "")
	var text := "%s played%s: %s." % [b.data.get("name", "The band"), " \"%s\"" % song if song != "" else "", ", ".join(who)]
	match now["kind"]:
		"farewell": text = "One slow tune for %s." % ", ".join(now["for"])
		"concert": text = "%s gave a concert, all five families of instruments together." % b.data.get("name", "The band")
		"birthday": text = "A birthday tune. " + text
	band.note(text, "good")


# ---------------------------------------------------------------- saving

func save() -> Dictionary:
	return {"number": number, "last_evening": last_evening, "last_birthday": last_birthday, "called_at": called_at, "shipped": shipped,
		"ship_at": ship_at, "farewells": farewells.duplicate(), "silent": silent.duplicate(true), "last_part": last_part.duplicate()}


## A session that was going on is over after loading; what it gave, they already have.
func restore(d: Dictionary) -> void:
	clear()
	number = int(d.get("number", 0))
	last_evening = int(d.get("last_evening", 0))
	last_birthday = int(d.get("last_birthday", 0))
	called_at = float(d.get("called_at", -COOLDOWN))
	shipped = int(d.get("shipped", -1))
	ship_at = float(d.get("ship_at", 0.0))
	farewells = d.get("farewells", []).duplicate()
	silent = d.get("silent", []).map(func(s: Dictionary) -> Dictionary: return {"part": s["part"], "left": int(s["left"])})
	last_part = d.get("last_part", {}).duplicate()
