extends Control
## A small moving picture of a site, painted the same way as on the map.

const Painter := preload("res://src/systems/finds/painter.gd")
const FIT := {"lake": 0.92, "arch": 0.92, "geyser": 0.8, "garden": 0.85, "cave": 0.8, "lookout": 0.8}

var site: Dictionary = {}
var _clock: float = 0.0


func _init(s: Dictionary, px: Vector2) -> void:
	site = s
	custom_minimum_size = px
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_clock += delta
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	var ground: Color = Defs.biomes[World.biome_at(site["cell"])]["ground"]
	var sky := ground.darkened(0.72)
	draw_rect(Rect2(Vector2.ZERO, size), sky)
	var line := size.y * 0.5
	draw_rect(Rect2(0, line, size.x, size.y - line), ground.darkened(0.12))
	draw_rect(Rect2(0, line, size.x, 5), ground.lightened(0.08))
	for i in 9:
		draw_circle(Vector2(fmod(i * 47.0 + 13.0, size.x), fmod(i * 29.0 + 7.0, line - 6.0)), 1.6, Color(1, 1, 1, 0.55))
	var scale := size.x / 330.0 * float(FIT.get(site["type"], 1.0))
	draw_set_transform(Vector2(size.x * 0.5, size.y * 0.74), 0.0, Vector2(scale, scale))
	Painter.paint(self, site, Vector2.ZERO, 0, _clock)
	draw_set_transform(Vector2.ZERO)
