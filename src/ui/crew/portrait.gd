extends Control
## A small picture of an astronaut in the colours they wear on the map. The frame says how they are, and a red
## badge that they are hurt or sick.

const Kit := preload("res://src/ui/kit.gd")
const Suit := preload("res://src/systems/crew/suit.gd")
const BACK := Color("5a4650")
const GONE := Color(0.62, 0.62, 0.66)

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


func _init(who: Object, px: float = 64.0) -> void:
	if who.get("look") != null:
		look = who.look
	if who.get("trim") != null:
		trim = who.trim
	gone = not who.alive
	custom_minimum_size = Vector2(px, px)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var px := minf(size.x, size.y)
	var r := Rect2((size - Vector2(px, px)) * 0.5, Vector2(px, px))
	var edge := maxf(3.0, px * 0.05)
	var frame := Kit.box(BACK.darkened(0.35) if gone else BACK, int(px * 0.24), 0)
	frame.set_border_width_all(int(edge))
	frame.border_color = Color(Kit.FAINT, 0.6) if gone else color
	draw_style_box(frame, r)
	Suit.bust(self, look, trim, r.grow_individual(-edge, -edge * 1.6, -edge, -edge), GONE if gone else Color.WHITE)
	if hurt and not gone:
		var c := r.end - Vector2(px, px) * 0.15
		draw_circle(c, px * 0.19, Kit.PANEL, true, -1.0, true)
		Kit.Icon.paint(self, "hurt", c, px * 0.34, Kit.BAD)
