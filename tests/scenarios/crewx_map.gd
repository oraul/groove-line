extends "res://tests/scenarios/crewx_common.gd"
## Injured astronauts on the map: one limping, one carrying, one recovering in the medical bay with a helper.


func setup(main: Node) -> void:
	var crew := colony(main, 5)
	var o := World.start_cell
	World.place("medbay", o + Vector2i(3, -4), 0, 0, true)
	var a: Array = crew.astronauts
	a[2].put_at(Nav.node(o + Vector2i(-3, 3)))
	crew.health.afflict(a[2], "sprained_ankle", "", 0.5)
	crew.send_to(a[2], o + Vector2i(6, 3))
	a[3].put_at(Nav.node(o + Vector2i(0, 4)))
	a[3].carry = {"iron_plate": 2}
	crew.health.afflict(a[3], "strained_back", "", 0.4)
	crew.health.afflict(a[4], "bruised_ribs", "", 0.95)
	a[4].put_at(Nav.node(o + Vector2i(4, -1)))
	main.hud.alerts.clear()
	main.view.set_zoom(1.0)
	main.view.set_focus(Vector2(o) + Vector2(3, 0))
