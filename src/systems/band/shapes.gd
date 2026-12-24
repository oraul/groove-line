extends RefCounted
## An instrument in the hands, on the back, by the memorial and in panels: the drawing of its token
## (src/view/tokens.gd) without the shadow, turned as it is held.

const Tokens := preload("res://src/view/tokens.gd")

const RIM := Color(1.0, 0.96, 0.86)


## Draws an instrument, `px` high and wide at most, turned by `turn`. The light rim keeps it apart from what is
## behind; `lift` darkens or brightens it with the light of the map.
static func paint(ci: CanvasItem, item: String, at: Vector2, px: float, turn: float = 0.0, rim: Color = RIM,
		lift: Color = Color.WHITE) -> void:
	Tokens.paint_turned(ci, item, at, px, turn, rim * lift, lift)
