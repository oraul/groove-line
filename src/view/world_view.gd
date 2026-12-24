class_name WorldView
extends Node2D
## Draws the map: ground, everything standing on it, and tool overlays. Also owns the camera.
##
## CAMERA: `focus` is the (fractional) cell at the middle of the screen, `zoom` the scale and `rot` the
## quarter-turn of the view. Change them through set_focus / set_zoom / turn; read cell_at() to pick.
##
## DRAWING: every frame the view asks the core and each system (collect_draw) for drawables, sorts them
## back to front and draws them. Systems add drawables with add_sprite() and add_custom().

const ZOOM_MIN := 0.28
const ZOOM_MAX := 1.7
const CHUNK := 20
const SHADOW := Color(0.075, 0.06, 0.065)
const BLUEPRINT := Color(0.55, 0.8, 1.0, 0.5)
const REMOVING := Color(1.0, 0.45, 0.4, 0.75)

var rot: int = 0
var focus: Vector2 = Vector2(150, 150)
var zoom: float = 0.8
## Cells that may be on screen this frame (a bounding box, slightly generous).
var visible_cells: Rect2i = Rect2i()
## Buildings whose origin chunk is on screen this frame.
var visible_buildings: Array = []
## Callables taking a CanvasItem, drawn above everything in world space (outlines, route previews, pings).
var overlay_painters: Array = []
## Seconds since start, for animation.
var clock: float = 0.0

var _ground: Node2D
var _entities: Node2D
var _overlay: Node2D
var _chunks: Dictionary = {}       # chunk key -> MeshInstance2D
var _dirty: Dictionary = {}        # chunk key -> true
var _things: Dictionary = {}       # chunk key -> Array[Vector2i] cells with decor or deposits
var _things_ready: bool = false
var _by_chunk: Dictionary = {}     # chunk key -> Array[Building]
var _view_px: Rect2 = Rect2()


func _ready() -> void:
	_ground = Node2D.new(); add_child(_ground)
	_entities = _Layer.new(); _entities.painter = _draw_entities; add_child(_entities)
	_overlay = _Layer.new(); _overlay.painter = _draw_overlay; add_child(_overlay)
	World.building_added.connect(_on_added)
	World.building_removed.connect(_on_removed)
	World.revealed.connect(_on_revealed)
	World.world_reset.connect(reload)
	reload()


## Throws away every cache. Call after the world was generated or loaded.
func reload() -> void:
	for k in _chunks:
		_chunks[k].queue_free()
	_chunks.clear(); _dirty.clear(); _things.clear(); _by_chunk.clear()
	_things_ready = false
	for id in World.buildings:
		_on_added(World.buildings[id])


# ---------------------------------------------------------------- camera

func set_focus(cell: Vector2) -> void:
	focus = Vector2(clampf(cell.x, 0, World.W - 1), clampf(cell.y, 0, World.H - 1))


func set_zoom(z: float) -> void:
	zoom = clampf(z, ZOOM_MIN, ZOOM_MAX)


## Turns the view by quarter steps; the focus cell stays in the middle of the screen.
func turn(steps: int = 1) -> void:
	rot = (rot + steps) & 3
	for k in _chunks:
		_dirty[k] = true


## Fractional cell under a screen (viewport) position.
func cell_at(screen_pos: Vector2, level: int = 0) -> Vector2:
	return Iso.to_cell((screen_pos - position) / zoom, rot, level)


func pick(screen_pos: Vector2, level: int = 0) -> Vector2i:
	var c := cell_at(screen_pos, level)
	return Vector2i(roundi(c.x), roundi(c.y))


## World pixel position (this node's local space) of a cell. Use inside painters and custom drawables.
func cell_pos(cell: Vector2, level: float = 0.0) -> Vector2:
	return Iso.to_screen(cell, rot, level)


## Screen (viewport) position of a cell, for UI that follows something on the map.
func cell_to_screen(cell: Vector2, level: float = 0.0) -> Vector2:
	return position + Iso.to_screen(cell, rot, level) * zoom


func is_cell_visible(cell: Vector2) -> bool:
	return _view_px.has_point(Iso.to_screen(cell, rot))


# ---------------------------------------------------------------- drawables

## Queues an atlas sprite standing on `cell`. depth_bias > 0 draws it later (nearer).
func add_sprite(out: Array, cell: Vector2, level: float, base: String, facing: int = 0,
		modulate: Color = Color.WHITE, scale: float = 1.0, depth_bias: float = 0.0) -> void:
	out.append([Iso.depth(cell, rot) + level * 1.5 + depth_bias, 0, base, facing, Iso.to_screen(cell, rot, level), modulate, scale])


## Queues a custom drawing. `painter` is called with the CanvasItem to draw on, in world pixel space;
## use cell_pos() for positions.
func add_custom(out: Array, cell: Vector2, level: float, painter: Callable, depth_bias: float = 0.0) -> void:
	out.append([Iso.depth(cell, rot) + level * 1.5 + depth_bias, 1, painter])


func _process(delta: float) -> void:
	clock += delta
	var vp := get_viewport_rect().size
	scale = Vector2(zoom, zoom)
	position = (vp * 0.5 - Iso.to_screen(focus, rot) * zoom).round()
	var half := vp * 0.5 / zoom
	var centre_px := Iso.to_screen(focus, rot)
	_view_px = Rect2(centre_px - half, half * 2.0).grow(200.0)
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for corner in [_view_px.position, _view_px.end, Vector2(_view_px.position.x, _view_px.end.y), Vector2(_view_px.end.x, _view_px.position.y)]:
		var c := Iso.to_cell(corner, rot)
		lo = lo.min(c); hi = hi.max(c)
	var a := Vector2i(clampi(floori(lo.x), 0, World.W - 1), clampi(floori(lo.y), 0, World.H - 1))
	var b := Vector2i(clampi(ceili(hi.x), 0, World.W - 1), clampi(ceili(hi.y), 0, World.H - 1))
	visible_cells = Rect2i(a, b - a + Vector2i.ONE)
	_update_chunks()
	_entities.queue_redraw()
	_overlay.queue_redraw()


func _chunk_keys_in_view() -> Array:
	var keys: Array = []
	var c0 := visible_cells.position / CHUNK
	var c1 := (visible_cells.end - Vector2i.ONE) / CHUNK
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var mid := Iso.to_screen(Vector2(cx * CHUNK + CHUNK * 0.5, cy * CHUNK + CHUNK * 0.5), rot)
			if _view_px.grow(CHUNK * Iso.HALF_W).has_point(mid):
				keys.append(cy * 1000 + cx)
	return keys


func _update_chunks() -> void:
	var keys := _chunk_keys_in_view()
	var want := {}
	var built := 0
	visible_buildings = []
	for k in keys:
		want[k] = true
		if not _chunks.has(k):
			var mi := MeshInstance2D.new()
			_ground.add_child(mi)
			_chunks[k] = mi
			_dirty[k] = true
		if _dirty.has(k) and built < 3:
			_build_chunk(k)
			_dirty.erase(k)
			built += 1
		visible_buildings.append_array(_by_chunk.get(k, []))
	for k in _chunks:
		_chunks[k].visible = want.has(k) and not _dirty.has(k)


func _ground_colour(c: Vector2i) -> Color:
	var i := World.idx(c)
	if World.seen[i] == 0:
		return SHADOW
	var col: Color = Defs.biomes[World.biome[i]]["ground"]
	var h := float(hash(c.x * 73856093 ^ c.y * 19349663) % 1000) / 1000.0
	col = col.darkened(0.02 + h * 0.07)
	if ((c.x >> 1) + (c.y >> 1)) & 1 == 0:
		col = col.lightened(0.025)
	match World.terrain[i]:
		World.T.ROUGH: col = col.darkened(0.16)
		World.T.PIT: col = col.darkened(0.38)
		World.T.ROCK, World.T.CLIFF: col = col.darkened(0.24)
	# A soft edge where the shadow begins.
	for d in Iso.DIRS:
		var n := c + d
		if World.in_bounds(n) and World.seen[World.idx(n)] == 0:
			col = col.lerp(SHADOW, 0.45)
			break
	return col


func _build_chunk(k: int) -> void:
	var cx := k % 1000
	var cy := k / 1000
	var verts := PackedVector2Array()
	var cols := PackedColorArray()
	var idxs := PackedInt32Array()
	var any := false
	for y in range(cy * CHUNK, mini((cy + 1) * CHUNK, World.H)):
		for x in range(cx * CHUNK, mini((cx + 1) * CHUNK, World.W)):
			var c := Vector2i(x, y)
			if World.seen[World.idx(c)] == 0:
				continue
			any = true
			var col := _ground_colour(c)
			var base := verts.size()
			verts.append_array(Iso.diamond(Vector2(c), rot, 0.0, 0.6))
			for j in 4:
				cols.append(col)
			idxs.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
	var mi: MeshInstance2D = _chunks[k]
	if not any:
		mi.mesh = null
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idxs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mi.mesh = mesh


func _key_of(c: Vector2i) -> int:
	return (c.y / CHUNK) * 1000 + c.x / CHUNK


func _on_added(b: Building) -> void:
	var k := _key_of(b.cell)
	if not _by_chunk.has(k):
		_by_chunk[k] = []
	_by_chunk[k].append(b)


func _on_removed(b: Building) -> void:
	var k := _key_of(b.cell)
	if _by_chunk.has(k):
		_by_chunk[k].erase(b)


func _on_revealed(cells: Array) -> void:
	for c in cells:
		_dirty[_key_of(c)] = true
		# The soft edge of neighbouring chunks changes too.
		if c.x % CHUNK == 0 and c.x > 0: _dirty[_key_of(c + Vector2i(-1, 0))] = true
		if c.y % CHUNK == 0 and c.y > 0: _dirty[_key_of(c + Vector2i(0, -1))] = true
		if c.x % CHUNK == CHUNK - 1 and c.x < World.W - 1: _dirty[_key_of(c + Vector2i(1, 0))] = true
		if c.y % CHUNK == CHUNK - 1 and c.y < World.H - 1: _dirty[_key_of(c + Vector2i(0, 1))] = true


func _index_things() -> void:
	_things.clear()
	for c in World.decor:
		var k := _key_of(c)
		if not _things.has(k): _things[k] = []
		_things[k].append(c)
	for c in World.deposits:
		if not World.decor.has(c):
			var k := _key_of(c)
			if not _things.has(k): _things[k] = []
			_things[k].append(c)
	_things_ready = true


## Tell the view that decor or deposits changed (map generation, a scan that found something).
func things_changed() -> void:
	_things_ready = false


func _draw_entities(ci: CanvasItem) -> void:
	if not _things_ready:
		_index_things()
	var out: Array = []
	for k in _chunk_keys_in_view():
		for c in _things.get(k, []):
			if World.seen[World.idx(c)] == 0:
				continue
			var dep: Dictionary = World.deposits.get(c, {})
			if not dep.is_empty() and dep.get("found", false):
				add_custom(out, Vector2(c), 0.0, _paint_deposit.bind(c, dep), -0.7)
			var dec: Dictionary = World.decor.get(c, {})
			if not dec.is_empty():
				add_sprite(out, Vector2(c), 0.0, dec["sprite"], dec.get("facing", 0), dec.get("tint", Color.WHITE))
	for b in visible_buildings:
		var def: Dictionary = b.def
		var base: String = def.get("sprite", "")
		if base != "":
			var tint: Color = def.get("tint", Color.WHITE)
			if not b.built:
				tint = BLUEPRINT
			elif b.remove_marked:
				tint = REMOVING
			var bias := (-1000.0 if b.level == 0 else -0.6) if def["height"] == "floor" else 0.0
			add_sprite(out, b.centre(), float(b.level), base, b.facing + int(def.get("sprite_turn", 0)), tint,
				float(def.get("sprite_scale", 1.0)), bias)
		if not b.built and (b.progress > 0.0 or not b.delivered.is_empty()):
			add_custom(out, b.centre(), float(b.level), _paint_progress.bind(b), 0.3)
	for s in Sim.systems:
		if s["obj"].has_method("collect_draw"):
			s["obj"].collect_draw(self, out)
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for d in out:
		if d[1] == 0:
			Art.draw_sprite(ci, d[2], d[3], rot, d[4], d[5], d[6])
		else:
			d[2].call(ci)


func _paint_deposit(ci: CanvasItem, c: Vector2i, dep: Dictionary) -> void:
	var p := cell_pos(Vector2(c))
	var col: Color = Defs.items.get(dep["item"], {}).get("color", Color.GRAY)
	var n := 3 + int(dep.get("quality", 1)) * 2 if dep.get("quality_known", false) else 4
	for i in n:
		var h := hash(c.x * 31 + c.y * 977 + i * 131)
		var off := Vector2(float(h % 70) - 35.0, float((h / 70) % 30) - 15.0)
		var r := 5.0 + float((h / 2100) % 5)
		ci.draw_colored_polygon(Art._ellipse(p + off, r * 1.5, r * 0.8, 8), col.darkened(0.25))
		ci.draw_colored_polygon(Art._ellipse(p + off + Vector2(-1, -2), r * 1.1, r * 0.55, 8), col)


func _paint_progress(ci: CanvasItem, b: Building) -> void:
	var p := cell_pos(b.centre(), float(b.level)) + Vector2(-24, -70)
	var total := 0
	var got := 0
	for k in b.def["cost"]:
		total += int(b.def["cost"][k])
	for k in b.delivered:
		got += int(b.delivered[k])
	var f: float = b.progress if b.wants.is_empty() else (float(got) / maxf(1.0, float(total))) * 0.5
	if b.wants.is_empty():
		f = 0.5 + b.progress * 0.5
	ci.draw_rect(Rect2(p, Vector2(48, 7)), Color(0, 0, 0, 0.6))
	ci.draw_rect(Rect2(p + Vector2(1, 1), Vector2(46 * clampf(f, 0, 1), 5)), Color(0.5, 0.85, 1.0))


func _draw_overlay(ci: CanvasItem) -> void:
	for painter in overlay_painters:
		painter.call(ci)


class _Layer extends Node2D:
	var painter: Callable
	func _draw() -> void:
		painter.call(self)
