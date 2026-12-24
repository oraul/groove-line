extends RefCounted
## What events do to the colony. An effect is a list, the verb first:
##   ["drop", {item: n}]                 a capsule lands near the hub; the crew unpacks it
##   ["candidate", {item: n}]            a new astronaut lands if there is a bed; otherwise the drop
##   ["mood", amount, reason, days, who] who is "a", "b" or left out for everyone
##   ["work", factor, seconds]           everyone works faster or slower for a while
##   ["request", item, n, seconds, [effects]]   orbit waits for a delivery and then the effects happen
##   ["beacon"]                          marks a far place where somebody is waiting
##   ["jam"], ["clog"]                   a working machine stops, or runs at half speed
##   ["fix"]                             {a} walks to that machine and puts it right
##   ["knock"]                           it runs again, at half speed for a while
##   ["squeak"]                          a belt squeaks for a day; only for the ear and the eye
##   ["forget"]                          the event may come back later
## `ctx` is the running event: {id, names, building}.

const Checks := preload("res://src/systems/events/checks.gd")
const Troubles := preload("res://src/systems/events/troubles.gd")
const FORGET_FOR := 600.0

var events: Node


func _init(owner: Node) -> void:
	events = owner


func run(list: Array, ctx: Dictionary) -> void:
	for e in list:
		match e[0]:
			"drop": events.drops.send(e[1])
			"candidate": _candidate(e[1])
			"mood": _mood(e, ctx)
			"work": events.work_boosts.append({"factor": float(e[1]), "until": Sim.time + float(e[2])})
			"request": events.open_request(e[1], int(e[2]), float(e[3]), e[4])
			"beacon": _beacon()
			"jam": _pick_machine(ctx, "busy_machine", 0.0, Troubles.FOREVER)
			"clog": _pick_machine(ctx, "still", 0.5, Troubles.SLOW_TIME)
			"fix": events.troubles.send(int(ctx.get("building", 0)), ctx["names"].get("a", ""))
			"knock": events.troubles.start(int(ctx.get("building", 0)), 0.5, Troubles.SLOW_TIME)
			"squeak":
				var belt := Checks.building("belt", World.tick)
				if belt != null:
					events.squeak = {"cell": World.pack(belt.cell), "until": Sim.time + Sim.DAY}
			"forget": events.not_before[ctx["id"]] = Sim.time + FORGET_FOR
			_: push_warning("Unknown effect: %s" % e[0])


func _mood(e: Array, ctx: Dictionary) -> void:
	var finds := Sim.sys("finds")
	if finds != null:
		var who: String = ctx["names"].get(e[4], "") if e.size() > 4 else ""
		if e.size() <= 4 or who != "":
			finds.add_mood(String(e[2]).format(ctx["names"]), float(e[1]), float(e[3]), who)


func _candidate(instead: Dictionary) -> void:
	if not Checks.free_bed():
		events.drops.send(instead)
		events.log("There was no free bed, so orbit sent a crate instead.", "info")
		return
	var pads: Array = World.of_class("landing_pad")
	var a := land(Vector2i(pads[0].centre().round()) if not pads.is_empty() else World.start_cell, true)
	if a != null:
		World.say("good", "%s has come down from Lantern station to join us." % a.name, a.cell())


## Adds an astronaut on the ground near a cell, or coming down from the sky. `found` is how their story begins
## when they were already here.
static func land(near: Vector2i, from_sky: bool = false, given_name: String = "", found: String = "") -> Object:
	var crew := Sim.sys("crew")
	if crew != null and crew.has_method("join"):
		return crew.join(near, given_name, from_sky, found)
	if crew == null or not crew.has_method("spawn"):
		return null
	var a: Object = crew.spawn(near, given_name) if given_name != "" and crew.get_method_argument_count("spawn") > 1 else crew.spawn(near)
	if a != null:
		if from_sky and "landing" in a:
			a.landing = 1.5
		if crew.has_signal("astronaut_arrived"):
			crew.emit_signal("astronaut_arrived", a)
	return a


func _beacon() -> void:
	var finds := Sim.sys("finds")
	if finds == null or not finds.add_beacon():
		events.log("The signal faded before we could find it.", "info")


func _pick_machine(ctx: Dictionary, what: String, speed: float, seconds: float) -> void:
	var b := Checks.building(what, events.roll())
	if b != null:
		ctx["building"] = b.id
		ctx["names"]["m"] = String(b.def["name"]).to_lower()
		events.troubles.start(b.id, speed, seconds)
