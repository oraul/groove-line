extends "res://tests/scenarios/people_common.gd"
## Shared pieces for the scenarios about roles, looks and gear.

const Roles := preload("res://src/systems/crew/roles.gd")
const Depot := preload("res://tests/play/depot.gd")


static func gear_known() -> void:
	for id in ["carry_frame", "tool_belt", "trail_boots", "medic_kit"]:
		World.unlocked_recipes[id] = true
	World.unlocked_buildings["locker"] = true


## A colony in which everyone has a role, and with `geared` something to wear.
static func roles(main: Node, n: int = 5, geared: bool = true) -> Node:
	var crew := village(main, n)
	gear_known()
	var list: Array = crew.astronauts
	for i in n:
		var a: Object = list[i]
		a.role = Roles.ORDER[(i + 1) % 5]
		a.hair = i % 6
		a.look = "astronautA" if i % 2 == 0 else "astronautB"
		a.trim = i
		if geared:
			for slot in ["tool", "pack", "suit"]:
				var w: Array = crew.gear.wants(a.role, slot)
				if not w.is_empty() and (i + slot.length()) % 3 > 0:
					a.gear[slot] = w[-1]
		a.changed()
	crew.roles.used = true
	return crew
