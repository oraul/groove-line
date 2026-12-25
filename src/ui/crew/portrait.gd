extends Control
## A small picture of an astronaut in the colours they wear on the map. The frame says how they are, and a red
## badge that they are hurt or sick.

const Kit := preload("res://src/ui/kit.gd")
const Suit := preload("res://src/systems/crew/suit.gd")
const BACK := Color("5a4650")
const GONE := Color(0.62, 0.62, 0.66)

var who: Object = null
var _drawn: String = ""
var look: String = "astronautA"
var trim: int = 0
## No longer with us: grey, without a frame.
var gone: bool = false
var hurt: bool = false:
	set(v):
		if hurt != v:
			hurt = v
			queue_redraw()
var color: Color = Kit.GOOD:
	set(v):
		if color != v:
			color = v
			queue_redraw()


func _init(person: Object, px: float = 64.0) -> void:
	# Stand-ins have no hair and no role.
	who = person if person.get("role") != null else null
	if person.get("look") != null:
		look = person.look
	if person.get("trim") != null:
		trim = person.trim
	gone = not person.alive
	custom_minimum_size = Vector2(px, px)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Draws again when their hat has changed.
func refresh() -> void:
	if who != null and _drawn != who.role:
		queue_redraw()


func _draw() -> void:
	_drawn = who.role if who != null else ""
	var px := minf(size.x, size.y)
	var r := Rect2((size - Vector2(px, px)) * 0.5, Vector2(px, px))
	var edge := maxf(3.0, px * 0.05)
	var frame := Kit.box(BACK.darkened(0.35) if gone else BACK, int(px * 0.24), 0)
	frame.set_border_width_all(int(edge))
	frame.border_color = Color(Kit.FAINT, 0.6) if gone else color
	draw_style_box(frame, r)
	Suit.bust(self, look, trim, r.grow_individual(-edge, -edge * 1.6, -edge, -edge), GONE if gone else Color.WHITE, who)
	if hurt and not gone:
		var c := r.end - Vector2(px, px) * 0.15
		draw_circle(c, px * 0.19, Kit.PANEL, true, -1.0, true)
		Kit.Icon.paint(self, "hurt", c, px * 0.34, Kit.BAD)
