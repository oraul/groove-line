class_name ItemIcon
extends Control
## A small picture of an item for use in menus and cards.

var item: String = "":
	set(v):
		item = v
		queue_redraw()


func _init(item_id: String = "", px: float = 28.0) -> void:
	item = item_id
	custom_minimum_size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if item != "":
		Art.draw_item(self, item, size * 0.5, minf(size.x, size.y) * 0.82)
