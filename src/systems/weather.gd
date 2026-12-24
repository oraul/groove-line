extends Node
## System "weather": day and night, dust storms, frost and meteor showers.
##
## TIME comes from Sim.time alone: a day lasts Sim.DAY, starts at dawn, and its last 30% is night.
## The schedule (weather/calendar.gd) comes from the world seed. What it looks like is weather/sky.gd and
## weather/lamps.gd, which this system adds to the map view; the pill under the status line is
## ui/weather/pill.gd.
##
## FOR OTHER SYSTEMS (all cheap enough to ask every tick):
##   is_night(), daylight() 0..1, time_text(), weather_text()
##   solar_factor()   what a solar panel gives: 0 at night, 0.3 in a storm, else 1
##   walk_factor()    walking speed: 0.75 in a storm
##   sight_factor()   how far astronauts lift the shadow: 0.6 in a storm
##   cold_at(cell)    0..1; only the frost flats are cold, more so at night and in storms
##   storm_strength() 0..1, swelling and fading with the storm
## Signals for effects: storm_warned, storm_started, storm_ended, lightning, meteor_falling, meteor_fell.
##
## Saved: how far events have been handled, storms that were called up by hand, meteors in the air and
## craters whose deposit nobody has seen yet.

signal storm_warned(from: Vector2i)
signal storm_started(from: Vector2i)
signal storm_ended()
signal lightning()
## `seconds` until it hits.
signal meteor_falling(cell: Vector2i, seconds: float)
signal meteor_fell(cell: Vector2i, item: String)

const Light := preload("res://src/systems/weather/light.gd")
const Calendar := preload("res://src/systems/weather/calendar.gd")
const Meteors := preload("res://src/systems/weather/meteors.gd")
const SkyLayers := preload("res://src/systems/weather/sky.gd")
const Pill := preload("res://src/ui/weather/pill.gd")

const FROST := 3
## Seconds a storm takes to swell and to fade.
const SWELL := 9.0
const FADE := 11.0
## Seconds dust hangs in the air afterwards.
const SETTLE := 15.0
## Seconds a meteor can be seen falling.
const FALL := 1.5
## Events older than this when the clock jumps are skipped.
const LATE := 5.0
const EMBER_TIME := 45.0
## Cells from the landing site that still count as near.
const CLOSE := 26.0
const STORM_DIM := Color(0.88, 0.74, 0.50)

## Meteors in the air: the target from meteors.gd and `at`, the time they hit.
## 0..1: how much milder everything is drawn while a show has the camera.
var calm: float = 0.0
var falling: Array = []
## Recent impacts for the glow: { cell: Vector2i, at: float }.
var impacts: Array = []

var _calendar: Calendar = null
## Storms called up with force_storm.
var _extra: Array = []
## Craters in the shadow whose deposit is still unknown.
var _hidden: Array = []
var _last: float = -1.0
var _asked: float = -1.0
var _storm: Dictionary = {}
var _dusty: bool = false
var _shower: bool = false
var _sky: SkyLayers = null
var _pill: Pill = null


func _ready() -> void:
	World.world_reset.connect(_forget)
	World.revealed.connect(_on_revealed)


func _forget() -> void:
	_calendar = null
	_extra.clear()
	_hidden.clear()
	falling.clear()
	impacts.clear()
	_last = -1.0
	_asked = -1.0


func new_game() -> void:
	_forget()


# ---------------------------------------------------------------- questions

func is_night() -> bool:
	return Light.is_night(Light.part_of_day(Sim.time))


func daylight() -> float:
	return Light.daylight(Light.part_of_day(Sim.time))


func time_text() -> String:
	return Light.words(Light.part_of_day(Sim.time))


## "Clear", "Dusty", "Storm" or "Meteor shower".
func weather_text() -> String:
	_look_up()
	if not _storm.is_empty():
		return "Storm"
	if _shower or not falling.is_empty():
		return "Meteor shower"
	return "Dusty" if _dusty else "Clear"


func is_storm() -> bool:
	_look_up()
	return not _storm.is_empty()


## The storm of this moment (see calendar.gd), or {}.
func storm() -> Dictionary:
	_look_up()
	return _storm


func storm_strength() -> float:
	_look_up()
	if _storm.is_empty():
		return 0.0
	return smoothstep(0.0, SWELL, Sim.time - _storm["start"]) * smoothstep(0.0, FADE, _storm["end"] - Sim.time)


func solar_factor() -> float:
	if is_night():
		return 0.0
	return 0.3 if is_storm() else 1.0


func walk_factor() -> float:
	return 0.75 if is_storm() else 1.0


func sight_factor() -> float:
	return 0.6 if is_storm() else 1.0


func cold_at(cell: Vector2i) -> float:
	if World.biome_at(cell) != FROST:
		return 0.0
	return clampf(0.3 + 0.45 * (1.0 - daylight()) + 0.25 * storm_strength(), 0.0, 1.0)


## Storms and showers near a time: { storms: Array, showers: Array }, see calendar.gd.
func schedule(until: float) -> Dictionary:
	_plan(until)
	return {"storms": _calendar.storms, "showers": _calendar.showers}


# ---------------------------------------------------------------- calling it up (tests, screenshots, stories)

## Starts a storm in `after` seconds. `way` indexes calendar.gd WAYS (2 = from the east).
func force_storm(after: float = 0.0, length: float = 75.0, way: int = 2, big: bool = true) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 1
	_extra.append(Calendar.make_storm(Sim.time + after, length, way, big, dice))
	_asked = -1.0


## Sends one meteor now. Returns its target cell, or (-1, -1) when there is no room for one.
func force_meteor(key: int) -> Vector2i:
	return _launch(key, Sim.time + FALL)


# ---------------------------------------------------------------- the clock

func _plan(time: float) -> void:
	if _calendar == null:
		_calendar = Calendar.new(World.seed_value)
	_calendar.plan_to(time)


## Works out what is going on at this moment, once per moment.
func _look_up() -> void:
	if _asked == Sim.time and _calendar != null:
		return
	_asked = Sim.time
	_plan(Sim.time)
	_storm = {}
	_dusty = false
	_shower = false
	for list in [_calendar.storms, _extra]:
		for i in range(list.size() - 1, -1, -1):
			var s: Dictionary = list[i]
			if Sim.time >= s["start"] and Sim.time < s["end"]:
				_storm = s
			elif Sim.time >= s["start"] - Calendar.WARNING and Sim.time < s["end"] + SETTLE:
				_dusty = true
	for i in range(_calendar.showers.size() - 1, -1, -1):
		var s: Dictionary = _calendar.showers[i]
		if Sim.time >= s["start"]:
			_shower = Sim.time < s["end"]
			break


func tick(dt: float) -> void:
	var now := Sim.time
	if _last < 0.0 or _last > now or now - _last > LATE:
		_last = now - dt
	var before := _last
	_last = now
	_plan(now)
	for list in [_calendar.storms, _extra]:
		for i in range(list.size() - 1, -1, -1):
			var s: Dictionary = list[i]
			if s["end"] < before:
				continue
			_run_storm(s, before, now)
	_extra = _extra.filter(func(s: Dictionary) -> bool: return s["end"] + SETTLE > now)
	for i in range(_calendar.showers.size() - 1, -1, -1):
		var s: Dictionary = _calendar.showers[i]
		if s["end"] < before:
			break
		_run_shower(s, before, now)
	while not falling.is_empty() and falling[0]["at"] <= now:
		_hit(falling.pop_front())
	while not impacts.is_empty() and now - impacts[0]["at"] > EMBER_TIME:
		impacts.pop_front()


func _run_storm(s: Dictionary, before: float, now: float) -> void:
	var passed := func(t: float) -> bool: return before < t and t <= now
	if passed.call(s["start"] - Calendar.WARNING):
		World.say("info", "A dust storm is on its way.")
		storm_warned.emit(s["dir"])
	if passed.call(s["start"]):
		_sound("storm")
		storm_started.emit(s["dir"])
	for t in s["flashes"]:
		if passed.call(t):
			if _sky != null:
				_sky.flash()
			_sound("thunder")
			lightning.emit()
	if passed.call(s["end"]):
		World.say("info", "The storm has passed.")
		storm_ended.emit()


func _run_shower(s: Dictionary, before: float, now: float) -> void:
	if before < s["start"] and s["start"] <= now:
		World.say("info", "Meteors are lighting up the sky.")
	for k in s["impacts"].size():
		var at: float = s["impacts"][k]
		if before < at - FALL and at - FALL <= now:
			_launch(hash("meteor %d %d %d" % [World.seed_value, s["key"], k]), at)


# ---------------------------------------------------------------- meteors

func _launch(key: int, at: float) -> Vector2i:
	var plan := Meteors.pick(key)
	if plan.is_empty():
		return Vector2i(-1, -1)
	plan["at"] = at
	falling.append(plan)
	falling.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])
	_sound("meteor")
	meteor_falling.emit(plan["cell"], at - Sim.time)
	return plan["cell"]


func _hit(plan: Dictionary) -> void:
	# It burns up when somebody has walked or built there in the meantime.
	if not Meteors.still_free(plan):
		return
	Meteors.land(plan)
	var c: Vector2i = plan["cell"]
	impacts.append({"cell": c, "at": Sim.time})
	if _sky != null:
		_sky.impact(c)
	_tell_view(c, plan["cells"])
	var where := "near the base" if Vector2(c - World.start_cell).length() < CLOSE else "far from the base"
	if World.is_seen(c):
		_point_at(c, plan)
		World.say("good", "A meteor fell %s and left %s. Tap to look." % [where, Defs.item_name(plan["item"]).to_lower()], c)
	else:
		_hidden.append(c)
		World.say("info", "A meteor fell %s, out in the dark. Tap to look." % where, c)
	meteor_fell.emit(c, plan["item"])


## Lets the HUD point at a deposit, and tells whoever keeps track of deposits.
func _point_at(c: Vector2i, plan: Dictionary) -> void:
	var explore := Sim.sys("explore")
	if explore == null:
		return
	if explore.get("pings") is Array:
		explore.pings.append({"cell": plan["cells"][0], "item": plan["item"], "born": Sim.time})
	if explore.has_signal("deposits_found"):
		explore.emit_signal("deposits_found", plan["item"], plan["cells"])


func _tell_view(c: Vector2i, cells: Array) -> void:
	if Sim.main != null and Sim.main.get("view") != null:
		Sim.main.view.things_changed([c] + cells)


## A crater in the shadow gives up its secret when somebody lifts it.
func _on_revealed(_cells: Array) -> void:
	for i in range(_hidden.size() - 1, -1, -1):
		var c: Vector2i = _hidden[i]
		if not World.is_seen(c):
			continue
		_hidden.remove_at(i)
		var item := ""
		var cells: Array = []
		for d in Meteors.AROUND:
			if World.deposits.has(c + d):
				World.deposits[c + d]["found"] = true
				item = World.deposits[c + d]["item"]
				cells.append(c + d)
		if item != "":
			_tell_view(c, cells)
			_point_at(c, {"cells": cells, "item": item})
			World.say("good", "The crater of a meteor. It left %s." % Defs.item_name(item).to_lower(), c)


func _sound(what: String) -> void:
	var audio := Sim.sys("audio")
	if audio != null and audio.has_method("sfx"):
		audio.sfx(what)


# ---------------------------------------------------------------- on the screen

func _process(delta: float) -> void:
	var main := Sim.main
	if main == null or main.get("view") == null:
		return
	var fx := Sim.sys("fx")
	calm = move_toward(calm, 1.0 if fx != null and fx.has_method("busy") and fx.busy() else 0.0, delta / 1.5)
	var here := Sim.sys("weather") == self
	if here and _sky == null:
		_sky = SkyLayers.new(self, main.view)
		main.view.add_child(_sky)
	if _sky != null:
		_sky.visible = here
	if _pill != null:
		_pill.visible = here
	if not here:
		# Some tests run without systems; leave the map alone then.
		main.view.ambient = Color.WHITE
		return
	main.view.ambient = ambient()
	if _pill == null and main.get("hud") != null and main.hud.is_inside_tree():
		_pill = Pill.new(self, main.hud)


## The light on the map right now, without lightning (sky.gd adds that).
func ambient() -> Color:
	var c := Light.colour(Light.part_of_day(Sim.time))
	var s := storm_strength()
	if s > 0.0:
		c = c.lerp(c * STORM_DIM, s)
	c = c.lerp(Color(0.8, 0.78, 0.86), 0.65 * calm * (1.0 - daylight()) + 0.3 * calm * s)
	if _sky != null and _sky.flash_now > 0.0:
		c = c.lerp(Color(1.25, 1.25, 1.4), _sky.flash_now)
	c.a = 1.0
	return c


# ---------------------------------------------------------------- saving

func save_state() -> Dictionary:
	return {"last": _last,
		"storms": _extra.map(func(s: Dictionary) -> Dictionary:
			var d := s.duplicate()
			d["dir"] = World.pack(s["dir"])
			return d),
		"falling": falling.map(func(f: Dictionary) -> Dictionary:
			var d := f.duplicate()
			d["cell"] = World.pack(f["cell"])
			d["cells"] = f["cells"].map(func(c: Vector2i) -> String: return World.pack(c))
			return d),
		"hidden": _hidden.map(func(c: Vector2i) -> String: return World.pack(c))}


func load_state(d: Dictionary) -> void:
	_forget()
	_last = float(d.get("last", -1.0))
	for s in d.get("storms", []):
		_extra.append({"start": float(s["start"]), "end": float(s["end"]), "dir": World.unpack(s["dir"]), "big": s["big"], "flashes": s["flashes"]})
	for f in d.get("falling", []):
		falling.append({"cell": World.unpack(f["cell"]), "cells": f["cells"].map(func(c: String) -> Vector2i: return World.unpack(c)),
			"item": f["item"], "quality": int(f["quality"]), "at": float(f["at"])})
	for c in d.get("hidden", []):
		_hidden.append(World.unpack(c))
