extends Control
## The hat of a role on its own. Those without a role get a plain head.

const Kit := preload("res://src/ui/kit.gd")
const Looks := preload("res://src/systems/crew/looks.gd")

var role: String:
	set(v):
		if role != v:
			role = v
			queue_redraw()


func _init(of: String, px: float = 60.0) -> void:
	role = of
	custom_minimum_size = Vector2(px, px)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var px := minf(size.x, size.y)
	if role == "any":
		Kit.Icon.paint(self, "crew", size * 0.5, px * 0.8, Kit.DIM)
		return
	var tall: float = Looks.TALL.get(role, 0.0)
	var k := px / 46.0
	Looks.hat(self, role, size * 0.5 + Vector2(-2.0 if role in ["scout", "hauler"] else 0.0, (tall - 17.0) * 0.5) * k, Vector2(k, k))
