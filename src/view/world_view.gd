class_name WorldView
extends Node2D
## Draws the map: ground, everything standing on it, and tool overlays. Also owns the camera.
##
## CAMERA: `focus` is the (fractional) cell at the middle of the screen, `zoom` the scale and `rot` the
## quarter-turn of the view. Change them through set_focus / set_zoom / turn; read cell_at() to pick.
##
## DRAWING: the map is drawn in rows, one per unit of depth, back to front. Each row has two layers. The
## lower one holds rocks and deposits; it is drawn once and kept until the land changes (things_changed) or
## the view turns. The upper one holds what may move: every frame the view asks the core and each system
## (collect_draw) for drawables, sorts them back to front and shares them out over the rows. Systems add
## drawables with add_sprite() and add_custom(). Signs that must stay readable at night go through add_sign():
## they lie above the map and the map light does not dim them.

const PortPads := preload("res://src/view/port_pads.gd")
const WORK_LIGHT := 0.6
## Working frames of a picture shown each second.
const FRAME_RATE := 3.0
const ZOOM_MIN := 0.28
const ZOOM_MAX := 1.7
const CHUNK := 20
## Chunks of rocks kept beyond those in view before the oldest are dropped.
const SPARE_CHUNKS := 24
## Turned either way, depths lie within this many rows.
const ROWS := World.W + World.H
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
## Light on the map: multiplied into the ground and everything on it (not overlays or the HUD).
## The weather system sets it for night, storms and dusk.
## While the player builds or looks at a machine (`work_light`) the night is lifted by WORK_LIGHT.
var ambient: Color = Color.WHITE:
	set(c): ambient = c.lerp(Color.WHITE, WORK_LIGHT * _worked)
var work_light: bool = false
var _worked: float = 0.0
## Extra camera offset in screen pixels, for shakes. Whoever sets it must bring it back to zero.
var shake: Vector2 = Vector2.ZERO

var _lit: Node2D                  # everything the map light falls on
var _ground: Node2D
var _floor: _Layer
var _still: Array = []             # row -> _Still or null: rocks and deposits
var _moving: Array = []            # row -> _Layer or null: everything else
var _used: Array = []              # rows whose upper layer has something in it
var _rocks: Dictionary = {}        # chunk key -> Array of rows it is drawn in
var _stale: Dictionary = {}        # chunk key -> true: rocks to draw again
var _rocks_rot: int = 0
var _overlay: Node2D
var _chunks: Dictionary = {}       # chunk key -> MeshInstance2D
var _dirty: Dictionary = {}        # chunk key -> true
var _by_chunk: Dictionary = {}     # chunk key -> Array[Building]
var _view_px: Rect2 = Rect2()
## Painters of this frame's signs.
var _signs: Array = []
## Marks on the ground where goods go into and come out of buildings.
var pads: PortPads


func _ready() -> void:
	_lit = Node2D.new(); add_child(_lit)
	_ground = Node2D.new(); _lit.add_child(_ground)
	_floor = _Layer.new(); _floor.view = self; _floor.z_index = 1; _lit.add_child(_floor)
	_still.resize(ROWS + 1)
	_moving.resize(ROWS + 1)
	_overlay = _Overlay.new(); _overlay.painter = _draw_overlay; _overlay.z_index = 2 * ROWS + 10; add_child(_overlay)
	pads = PortPads.new(self)
	World.building_added.connect(_on_added)
	World.building_removed.connect(_on_removed)
	World.revealed.connect(_on_revealed)
	World.world_reset.connect(reload)
	reload()


## Throws away every cache. Call after the world was generated or loaded.
func reload() -> void:
	for k in _chunks:
		_chunks[k].queue_free()
	_chunks.clear(); _dirty.clear(); _by_chunk.clear()
	_drop_rocks()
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


## Queues a sign for this frame: `painter` works as for add_custom(), but it is drawn above everything on the
## map, in full light.
func add_sign(painter: Callable) -> void:
	_signs.append(painter)


## How far the night is lifted for work right now, 0..1. The sky thins its veil by the same.
func lifted() -> float:
	return WORK_LIGHT * _worked


func _process(delta: float) -> void:
	clock += delta
	var vp := get_viewport_rect().size
	scale = Vector2(zoom, zoom)
	position = (vp * 0.5 - Iso.to_screen(focus, rot) * zoom + shake).round()
	_worked = move_toward(_worked, 1.0 if work_light else 0.0, delta * 4.0)
	_lit.modulate = ambient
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
	_update_rocks()
	_share_out()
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
		_stale[_key_of(c)] = true
		# The soft edge of neighbouring chunks changes too.
		if c.x % CHUNK == 0 and c.x > 0: _dirty[_key_of(c + Vector2i(-1, 0))] = true
		if c.y % CHUNK == 0 and c.y > 0: _dirty[_key_of(c + Vector2i(0, -1))] = true
		if c.x % CHUNK == CHUNK - 1 and c.x < World.W - 1: _dirty[_key_of(c + Vector2i(1, 0))] = true
		if c.y % CHUNK == CHUNK - 1 and c.y < World.H - 1: _dirty[_key_of(c + Vector2i(0, 1))] = true


## Tell the view that the land, rocks or deposits changed (map generation, a scan that found something, a
## crater): which cells, or none for the rocks and deposits of all of them.
func things_changed(cells: Array = []) -> void:
	if cells.is_empty():
		for k in _rocks:
			_stale[k] = true
	for c in cells:
		_stale[_key_of(c)] = true
		_dirty[_key_of(c)] = true


## Row of a depth under the current turn of the view.
func _row_of(depth: float) -> int:
	var first := 0
	match rot & 3:
		1: first = 1 - World.H
		2: first = 2 - World.W - World.H
		3: first = 1 - World.W
	return clampi(floori(depth + 0.001) - first, 0, ROWS)


func _drop_rocks() -> void:
	for s in _still:
		if s != null and not s.chunks.is_empty():
			s.chunks.clear()
			s.queue_redraw()
	_rocks.clear()
	_stale.clear()
	_rocks_rot = rot


func _update_rocks() -> void:
	if _rocks_rot != rot:
		_drop_rocks()
	var want := {}
	for k in _chunk_keys_in_view():
		want[k] = true
		if not _rocks.has(k) or _stale.has(k):
			_build_rocks(k)
	if _rocks.size() > want.size() + SPARE_CHUNKS:
		for k in _rocks.keys():
			if not want.has(k):
				_clear_rocks(k)
				_rocks.erase(k)
				_stale.erase(k)


func _clear_rocks(k: int) -> void:
	for r in _rocks.get(k, []):
		_still[r].chunks.erase(k)
		_still[r].queue_redraw()


func _build_rocks(k: int) -> void:
	_clear_rocks(k)
	_stale.erase(k)
	var rows := {}
	var x0 := (k % 1000) * CHUNK
	var y0 := (k / 1000) * CHUNK
	for y in range(y0, mini(y0 + CHUNK, World.H)):
		for x in range(x0, mini(x0 + CHUNK, World.W)):
			var c := Vector2i(x, y)
			if World.seen[World.idx(c)] == 0:
				continue
			var row := _row_of(Iso.depth(Vector2(c), rot))
			var dep: Dictionary = World.deposits.get(c, {})
			if not dep.is_empty() and dep.get("found", false):
				var under := maxi(row - 1, 0)
				if not rows.has(under): rows[under] = []
				rows[under].append([_paint_deposit.bind(c, dep)])
			var dec: Dictionary = World.decor.get(c, {})
			if not dec.is_empty():
				var s: Array = Art.sprites.get(String(dec["sprite"]) + "_" + Iso.suffix(dec.get("facing", 0), rot), [])
				if not s.is_empty():
					if not rows.has(row): rows[row] = []
					rows[row].append([Rect2(Iso.to_screen(Vector2(c), rot) + Vector2(s[4], s[5]), Vector2(s[2], s[3])),
						Rect2(s[0], s[1], s[2], s[3]), dec.get("tint", Color.WHITE)])
	for r in rows:
		if _still[r] == null:
			_still[r] = _Still.new()
			_still[r].z_index = 2 + r * 2
			_lit.add_child(_still[r])
		_still[r].chunks[k] = rows[r]
		_still[r].queue_redraw()
	_rocks[k] = rows.keys()


## Collects everything that may move and hands it to the rows.
func _share_out() -> void:
	for r in _used:
		_moving[r].list = []
		_moving[r].queue_redraw()
	_used.clear()
	var floors: Array = []
	var last: _Layer = null
	var last_row := -1
	for d in _collect():
		if d[0] < -ROWS - 100.0:
			floors.append(d)
			continue
		var r := _row_of(d[0])
		if r != last_row:
			last_row = r
			if _moving[r] == null:
				_moving[r] = _Layer.new()
				_moving[r].view = self
				_moving[r].z_index = 3 + r * 2
				_lit.add_child(_moving[r])
			last = _moving[r]
			_used.append(r)
			last.queue_redraw()
		last.list.append(d)
	_floor.list = floors
	_floor.queue_redraw()


## Drawables of this frame, back to front.
func _collect() -> Array:
	_signs.clear()
	var out: Array = []
	for b: Building in visible_buildings:
		var def: Dictionary = b.def
		var base: String = def.get("sprite", "")
		if base != "":
			var tint: Color = def.get("tint", Color.WHITE)
			if not b.built:
				tint = BLUEPRINT
			elif b.remove_marked:
				tint = REMOVING
			var bias := (-2000.0 if b.level == 0 else -0.6) if def["height"] == "floor" else 0.0
			var turned: int = b.facing + int(def.get("sprite_turn", 0))
			var size := float(def.get("sprite_scale", 1.0))
			var frames := Art.frames(base) if b.built and not b.remove_marked else 0
			if frames > 0 and b.data.get("working", false):
				# One frame fades into the next, so a few pictures are enough.
				var at := clock * FRAME_RATE + float(b.id)
				var now := int(at) % frames
				add_sprite(out, b.centre(), float(b.level), "%s_w%d" % [base, now + 1], turned, tint, size, bias)
				tint.a *= smoothstep(0.0, 1.0, fmod(at, 1.0))
				base = "%s_w%d" % [base, (now + 1) % frames + 1]
			elif frames > 0 and Art.has(base + "_off"):
				base += "_off"
			add_sprite(out, b.centre(), float(b.level), base, turned, tint, size, bias)
		if not b.built and (b.progress > 0.0 or not b.delivered.is_empty()):
			add_custom(out, b.centre(), float(b.level), _paint_progress.bind(b), 0.3)
	pads.collect(out)
	for s in Sim.systems:
		if s["obj"].has_method("collect_draw"):
			s["obj"].collect_draw(self, out)
	return _sorted(out)


## By depth, in the order they came for the same depth. Sorting whole numbers that hold the depth in front and
## the place in the list behind needs no script for each comparison.
static func _sorted(list: Array) -> Array:
	var keys := PackedInt64Array()
	keys.resize(list.size())
	for i in list.size():
		keys[i] = (int((float(list[i][0]) + 4000.0) * 1024.0) << 20) + i
	keys.sort()
	var out: Array = []
	out.resize(keys.size())
	for i in keys.size():
		out[i] = list[keys[i] & 0xFFFFF]
	return out


func _paint_deposit(ci: CanvasItem, c: Vector2i, dep: Dictionary) -> void:
	var p := cell_pos(Vector2(c))
	var col: Color = Defs.items.get(dep["item"], {}).get("color", Color.GRAY)
	var n := 3 + int(dep.get("quality", 1)) * 2 if dep.get("quality_known", false) else 4
	# A dark stain sets the lumps off from ground of a similar colour, such as copper on red sand.
	ci.draw_colored_polygon(Art._ellipse(p, 52.0, 26.0, 16), Color(0.08, 0.04, 0.04, 0.3))
	for i in n:
		var h := hash(c.x * 31 + c.y * 977 + i * 131)
		var off := Vector2(float(h % 70) - 35.0, float((h / 70) % 30) - 15.0)
		var r := 6.5 + float((h / 2100) % 5)
		ci.draw_colored_polygon(Art._ellipse(p + off, r * 1.5, r * 0.8, 8), col.darkened(0.35))
		ci.draw_colored_polygon(Art._ellipse(p + off + Vector2(-1, -2), r * 1.1, r * 0.55, 8), col)
		ci.draw_colored_polygon(Art._ellipse(p + off + Vector2(-2, -4), r * 0.5, r * 0.22, 6), col.lightened(0.35))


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
	for painter in _signs:
		painter.call(ci)
	for painter in overlay_painters:
		painter.call(ci)


class _Overlay extends Node2D:
	var painter: Callable
	func _draw() -> void:
		painter.call(self)


## Drawables of one row (or all floors), redrawn every frame it is in use.
class _Layer extends Node2D:
	var view: WorldView
	var list: Array = []
	func _draw() -> void:
		for d in list:
			if d[1] == 0:
				Art.draw_sprite(self, d[2], d[3], view.rot, d[4], d[5], d[6])
			else:
				d[2].call(self)


## Rocks and deposits of one row, by chunk.
class _Still extends Node2D:
	var chunks: Dictionary = {}
	func _draw() -> void:
		for k in chunks:
			for e in chunks[k]:
				if e.size() == 1:
					e[0].call(self)
				else:
					draw_texture_rect_region(Art.texture, e[0], e[1], e[2])
