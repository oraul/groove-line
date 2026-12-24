extends Node
## Pictures of every item on one texture, drawn once with Art.draw_item. A busy factory shows thousands of
## items; taking them from a single texture lets the renderer draw them together.

const TILE := 64
const COLS := 12
const DRAWN := 40.0

var _view: SubViewport = null
var _canvas: Node2D = null
var _index: Dictionary = {}
var _ids: Array = []


## Rebuilds the sheet when items were added. Call once a frame.
func refresh() -> void:
	if _ids.size() == Defs.items.size():
		return
	_ids = Defs.items.keys()
	_index.clear()
	for i in _ids.size():
		_index[_ids[i]] = Rect2((i % COLS) * TILE, (i / COLS) * TILE, TILE, TILE)
	if _view == null:
		_view = SubViewport.new()
		_view.transparent_bg = true
		_view.disable_3d = true
		add_child(_view)
		_canvas = Node2D.new()
		_canvas.draw.connect(_draw_all)
		_view.add_child(_canvas)
	_view.size = Vector2i(COLS * TILE, (_ids.size() / COLS + 1) * TILE)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_canvas.queue_redraw()


func texture() -> Texture2D:
	return _view.get_texture()


func region(item: String) -> Rect2:
	return _index.get(item, Rect2(0, 0, 1, 1))


func _draw_all() -> void:
	for id in _ids:
		Art.draw_item(_canvas, id, _index[id].get_center(), DRAWN)
