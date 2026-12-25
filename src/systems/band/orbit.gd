extends RefCounted
## The station hears the band: a call after the first evening with four players, and later a request for a recording.

const CONTROL := "Control"
const FOUR := 4
const FAMILIES := 3
const RECORD_DAYS := 2.0
const REWARD := {"meal": 20}

var band: Node
## Sim.time until which orbit waits for a recording, 0 when it does not.
var record_until: float = 0.0


func _init(owner: Node) -> void:
	band = owner


## An evening went to its end with so many players, and instruments of so many families they own.
func heard(players: int, families: int) -> void:
	var events := Sim.sys("events")
	if events == null or not events.has_method("say_radio"):
		return
	if record_until > 0.0:
		if families >= FAMILIES:
			record_until = 0.0
			events.say_radio(CONTROL, "We have it, all of it, even the cough at the end. A capsule with something good to eat is on its way.")
			_send_meals(events)
		return
	if players >= FOUR and not band.told.has("radio"):
		band.told["radio"] = true
		events.say_radio(CONTROL, "Is that ... music? Leave the channel open.")
	elif families >= FAMILIES and not band.told.has("record"):
		band.told["record"] = true
		record_until = Sim.time + RECORD_DAYS * Sim.DAY
		events.say_radio(CONTROL, "Would you record a tune for the crew up here? Play again within two days, with three families of instruments, and we send 20 meals.")


func tick() -> void:
	if record_until > 0.0 and Sim.time > record_until:
		record_until = 0.0
		band.note("The two days for the recording are over. Orbit hums what it remembers.", "info")


func _send_meals(events: Object) -> void:
	var items := {}
	for item in REWARD:
		if Defs.items.has(item):
			items[item] = REWARD[item]
	if events.get("drops") != null:
		events.drops.send(items)
	else:
		for item in items:
			World.refund(item, items[item], World.start_cell)
