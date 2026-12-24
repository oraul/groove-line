extends RefCounted
## A store large enough for whatever a test wants the colony to have. The hub takes no goods, so tests that hand
## out parts put one of these up first.


## Places it on the nearest free spot to `near` (the hub when not given), out of the way of belts.
static func put(near: Vector2i = World.NOWHERE) -> Building:
	if not Defs.buildings.has("t_depot"):
		Defs.add_building("t_depot", {"name": "Depot", "class": "storage", "category": "storage", "height": "low", "sprite": "barrels", "capacity": 1000000})
	var at := near if near != World.NOWHERE else World.start_cell
	for r in range(5, 24):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var c := at + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == r and not World.deposits.has(c) and World.can_place("t_depot", c)["ok"]:
					return World.place("t_depot", c, 0, 0, true)
	return null


## Puts goods straight into the hub, as if they had come with the landing.
static func give(item: String, n: int) -> void:
	var hub: Building = World.of_class("hub")[0]
	hub.inv[item] = int(hub.inv.get(item, 0)) + n
