extends Node
## Belts and everything items ride through: belt, splitter, merger, smart_splitter, belt_bridge,
## underground and belt_lift.
##
## HOW IT WORKS
## Every built piece has one lane (a bridge has two), see logistics/lane.gd. Items keep GAP cells between
## them. Each tick the lanes are worked through from the end of a line to its start, so a whole queue
## moves up at once. A full lane simply does not let the next item in; nothing is ever dropped.
## A belt of speed 1 carries 1 / GAP = 2 items a second.
##
## Saved with each building in Building.data:
##   items, items2   the items on it (items2: the lower lane of a bridge)
##   served          whose turn it is where several belts join
##   next, seen      splitters: the output to try first; smart splitters: items that passed lately
##   front, left, right   smart splitters: "any", "none", "overflow" or an item id
##   dir             lifts: "up" or "down" when the player chose one
##
## BELT LIFT: one low or tall piece placed at level 0. Going up it takes items from the level 0 belt behind
## it and puts them on the level 1 belt in front of it; going down it takes from level 1 behind and gives
## to level 0 in front. It goes down by itself when the only belt leading into it is on level 1.
##
## UNDERGROUND: pieces of the same kind and facing in one line pair up in order: entrance, exit, entrance, exit.

const Lane := preload("res://src/systems/logistics/lane.gd")
const Shapes := preload("res://src/systems/logistics/shapes.gd")
const Palette := preload("res://src/view/palette.gd")
const Sheet := preload("res://src/systems/logistics/item_sheet.gd")
const Router := preload("res://src/systems/logistics/router.gd")

const CLASSES := ["belt", "splitter", "merger", "smart_splitter", "belt_bridge", "underground", "belt_lift"]
## Distance between items, in cells.
const GAP := 0.5
## Where the first item waits when it cannot go on, measured back from the end of the lane.
const REST := 0.125
const FAR := 99.0
const OUTPUTS := ["front", "left", "right"]
## Turn from the facing to each splitter output.
const OUTPUT_TURN := [0, 3, 1]
const ITEM_SIZE := 25.0
## Below this zoom the chevrons stand still and items move once a tick; at that size it cannot be seen.
const FAR_ZOOM := 0.42
## Steps after which the chevrons of belts of any half or whole speed are back where they began.
const CYCLE := Shapes.FRAMES * 2


## What the system knows about one belt piece, built or not.
class Piece extends RefCounted:
	var b: Building
	var cls: String
	var built: bool = false
	var lanes: Array = []
	## [direction, level, lane, output slot] for every way out.
	var outs: Array = []
	## Sides it is fed from, for drawing: bit 0 behind, bits 1 and 3 the sides.
	var mask: int = 0
	## Bridge: direction items travel in the lower lane, or -1.
	var under: int = -1
	## Lift: going down.
	var down: bool = false
	## Underground: the entrance or exit it is paired with, and which of the two it is.
	var partner: Piece = null
	var is_exit: bool = false
	var looks_exit: bool = false


var _pieces: Dictionary = {}      # building id -> Piece
var _others: Dictionary = {}      # building id -> built, for other buildings with belt ports
var _full: bool = true
var _dirty: Dictionary = {}       # building id -> true
## What port_connected found out about lanes; dropped whenever links change.
var _leads: Dictionary = {}
var _fed: Dictionary = {}
var _order: Array = []
var _order_stale: bool = true
var _order_wait: int = 0
var _shapes := Shapes.new()
var _sheet: Node = null
var _item_rows: Dictionary = {}
var _glide := Glide.new()
var _rows_tick: int = -1
## Chevron step -> finished drawing of all belts in view.
var _frames: Dictionary = {}
var _drawn_pieces: Array = []
var _drawn_rot: int = -1
var _drawn_focus := Vector2.ZERO
var _drawn_zoom: float = 1.0
var _drawn_count: int = -1


func _ready() -> void:
	_sheet = Sheet.new()
	add_child(_sheet)
	World.building_added.connect(_on_changed)
	World.building_changed.connect(_on_changed)
	World.building_removed.connect(_on_removed)
	World.building_moved.connect(_on_moved)
	World.world_reset.connect(_forget)


func _exit_tree() -> void:
	_forget()


func new_game() -> void:
	_forget()


func load_state(_d: Dictionary) -> void:
	_forget()


func save_state() -> Dictionary:
	return {}


# ---------------------------------------------------------------- keeping track of pieces

func _forget() -> void:
	for id in _pieces:
		for lane: Lane in _pieces[id].lanes:
			lane.cut()
		_pieces[id].partner = null
	_pieces.clear()
	_others.clear()
	_dirty.clear()
	_order.clear()
	_leads.clear()
	_fed.clear()
	_order_stale = true
	_full = true
	_redraw()


func _on_changed(b: Building) -> void:
	if _full:
		return
	if CLASSES.has(b.cls()):
		_redraw()
		var p: Piece = _pieces.get(b.id)
		if p != null and p.built == b.built:
			return
		if b.cls() == "underground":
			_full = true
		else:
			_dirty[b.id] = true
	elif _has_belt_port(b) and _others.get(b.id) != b.built:
		_others[b.id] = b.built
		for p in b.ports():
			if p["kind"] == "belt":
				_touch(p["to"])


func _on_removed(b: Building) -> void:
	_unhook(b)
	if CLASSES.has(b.cls()):
		# Whatever was riding on it goes to storage with the rest of its parts.
		for key: String in ["items", "items2"]:
			var riding: Array = b.data.get(key, [])
			b.data.erase(key)
			for it: Array in riding:
				World.refund(it[0], 1, b.cell)


func _unhook(b: Building) -> void:
	if _full:
		return
	if CLASSES.has(b.cls()):
		if b.cls() == "underground":
			_full = true
			return
		var p: Piece = _pieces.get(b.id)
		if p != null:
			for lane: Lane in p.lanes:
				lane.cut()
			_pieces.erase(b.id)
			_redraw()
			_order_stale = true
			_order_wait = 0
		_dirty.erase(b.id)
		for d in Iso.DIRS:
			_touch(b.cell + d)
	elif _others.has(b.id):
		_others.erase(b.id)
		for p in b.ports():
			if p["kind"] == "belt":
				_touch(p["to"])


## A turned building may meet other belts than before. It happens rarely, so all links are made again.
func _on_moved(b: Building) -> void:
	if CLASSES.has(b.cls()) or _has_belt_port(b):
		_full = true
		_redraw()


func _has_belt_port(b: Building) -> bool:
	for p in b.def.get("ports", []):
		if p["kind"] == "belt":
			return true
	return false


func _touch(c: Vector2i) -> void:
	for l in 2:
		var o := World.object_at(c, l)
		if o != null and CLASSES.has(o.cls()):
			_dirty[o.id] = true


## Brings the cached links up to date. Cheap when nothing changed.
func _sync() -> void:
	if _full:
		_forget()
		_full = false
		for id in World.buildings:
			var b: Building = World.buildings[id]
			if CLASSES.has(b.cls()):
				_pieces[id] = _new_piece(b)
				_dirty[id] = true
			elif _has_belt_port(b):
				_others[id] = b.built
		_pair_undergrounds()
	elif _dirty.is_empty():
		return
	# A change around a new piece reaches its neighbours, and a piece whose ways out changed reaches its own.
	var touched := {}
	var work: Array = _dirty.keys()
	_dirty.clear()
	for id in work.duplicate():
		if not _pieces.has(id) or _pieces[id].built != World.buildings[id].built:
			if _pieces.has(id):
				for lane: Lane in _pieces[id].lanes:
					lane.cut()
			_pieces[id] = _new_piece(World.buildings[id])
			work.append_array(_neighbours(_pieces[id]))
	var guard := work.size() * 8 + 4000
	while not work.is_empty() and guard > 0:
		guard -= 1
		var p: Piece = _pieces.get(work.pop_back())
		if p == null:
			continue
		var before := p.outs
		_survey(p)
		touched[p.b.id] = p
		if before != p.outs:
			work.append_array(_neighbours(p))
	for id in touched:
		_link(touched[id])
	_leads.clear()
	_fed.clear()
	_order_stale = true
	_redraw()


func _new_piece(b: Building) -> Piece:
	var p := Piece.new()
	p.b = b
	p.cls = b.cls()
	p.built = b.built
	if b.built:
		var n := 2 if p.cls == "belt_bridge" else 1
		for i in n:
			var key := "items" if i == 0 else "items2"
			if not b.data.has(key):
				b.data[key] = []
			var lane := Lane.new()
			lane.b = b
			lane.items = b.data[key]
			lane.step = float(b.def["params"].get("speed", 1.0)) * Sim.TICK
			lane.splits = p.cls == "splitter" or p.cls == "smart_splitter"
			if lane.splits:
				lane.to_lane = [null, null, null]
				lane.to_building = [null, null, null]
				lane.to_side = [0, 0, 0]
			p.lanes.append(lane)
	return p


func _neighbours(p: Piece) -> Array:
	var out: Array = []
	for d in Iso.DIRS:
		for l in 2:
			var o := World.object_at(p.b.cell + d, l)
			if o != null and _pieces.has(o.id):
				out.append(o.id)
	return out


func _pair_undergrounds() -> void:
	var lines := {}
	for id in _pieces:
		var p: Piece = _pieces[id]
		if p.cls == "underground":
			var b := p.b
			var key := [b.def_id, b.facing, b.level, b.cell.y if (b.facing & 1) == 0 else b.cell.x]
			if not lines.has(key):
				lines[key] = []
			lines[key].append(p)
	for key in lines:
		var line: Array = lines[key]
		var dir: Vector2i = Iso.DIRS[key[1]]
		line.sort_custom(func(m: Piece, n: Piece) -> bool:
			return m.b.cell.x * dir.x + m.b.cell.y * dir.y < n.b.cell.x * dir.x + n.b.cell.y * dir.y)
		_pair_line(line.filter(func(p: Piece) -> bool: return p.built), true)
		# Blueprints only take part in how things look.
		_pair_line(line.filter(func(p: Piece) -> bool: return p.partner == null), false)


func _pair_line(line: Array, real: bool) -> void:
	var i := 0
	while i + 1 < line.size():
		var a: Piece = line[i]
		var z: Piece = line[i + 1]
		var dist := absi(z.b.cell.x - a.b.cell.x) + absi(z.b.cell.y - a.b.cell.y)
		if dist > int(a.b.def["params"].get("range", 5)):
			i += 1
			continue
		z.looks_exit = true
		if real:
			a.partner = z
			z.partner = a
			z.is_exit = true
		i += 2


## Works out the ways out of a piece and which sides feed it.
func _survey(p: Piece) -> void:
	var b := p.b
	var f := b.facing
	match p.cls:
		"splitter", "smart_splitter":
			p.outs = [[f, b.level, 0, 0], [(f + 3) & 3, b.level, 0, 1], [(f + 1) & 3, b.level, 0, 2]]
		"belt_bridge":
			p.under = -1
			for d: int in [(f + 1) & 3, (f + 3) & 3]:
				if not _feeder(b.cell, b.level, d).is_empty():
					p.under = d
					break
			p.outs = [[f, b.level, 0, 0]]
			if p.under >= 0:
				p.outs.append([p.under, b.level, 1, 0])
		"underground":
			p.outs = [[f, b.level, 0, 0]] if p.is_exit or p.looks_exit else []
		"belt_lift":
			match b.data.get("dir", ""):
				"up": p.down = false
				"down": p.down = true
				_: p.down = _feeder(b.cell, 0, f).is_empty() and not _feeder(b.cell, 1, f).is_empty()
			p.outs = [[f, 0 if p.down else 1, 0, 0]]
		_:
			p.outs = [[f, b.level, 0, 0]]
	p.mask = 0
	if p.cls == "belt":
		for s: int in [0, 1, 3]:
			if not _feeder(b.cell, b.level, (f + s) & 3).is_empty():
				p.mask |= 1 << s


## The belt piece on a cell as met by an item on `level`: a lift can be met on both levels.
func _piece_at(c: Vector2i, level: int) -> Piece:
	var o := World.object_at(c, level)
	if o == null and level == 1:
		o = World.object_at(c, 0)
		if o != null and o.cls() != "belt_lift":
			return null
	return _pieces.get(o.id) if o != null else null


## What sends items into `cell` heading `dir`: [Piece, lane index] or [Building], or [] for nothing.
func _feeder(cell: Vector2i, level: int, dir: int) -> Array:
	var from := cell - Iso.DIRS[dir]
	var p := _piece_at(from, level)
	if p != null:
		for o: Array in p.outs:
			if o[0] == dir and o[1] == level:
				return [p, o[2]]
		return []
	var b := World.object_at(from, level)
	if b != null and _others.has(b.id):
		for port in b.ports():
			if port["kind"] == "belt" and port["io"] == "out" and port["cell"] == from and port["dir"] == dir:
				return [b]
	return []


## Which lane of a piece takes an item arriving on `level` heading `dir`; -1 for none.
func _entry(p: Piece, level: int, dir: int) -> int:
	var side := (dir - p.b.facing) & 3
	if p.cls == "belt_lift":
		return 0 if side == 0 and level == (1 if p.down else 0) else -1
	if level != p.b.level:
		return -1
	match p.cls:
		"belt", "merger":
			return 0 if side != 2 else -1
		"belt_bridge":
			if side == 0:
				return 0
			return 1 if side != 2 and (p.under < 0 or p.under == dir) else -1
		"underground":
			return 0 if side == 0 and not (p.is_exit or (not p.built and p.looks_exit)) else -1
	return 0 if side == 0 else -1


func _link(p: Piece) -> void:
	if not p.built:
		return
	var b := p.b
	for lane: Lane in p.lanes:
		for i in lane.to_lane.size():
			lane.to_lane[i] = null
			lane.to_building[i] = null
		lane.from_lane = [null, null, null, null]
		lane.from_building = [null, null, null, null]
		lane.feeders = 0
		lane.sources = 0
		lane.length = 1.0
		lane.still = false
		lane.stuck = false
	if p.cls == "underground" and p.partner != null and not p.is_exit:
		var gap := p.partner.b.cell - b.cell
		p.lanes[0].length = float(absi(gap.x) + absi(gap.y))
		p.lanes[0].to_lane[0] = p.partner.lanes[0]
	elif p.is_exit:
		p.lanes[0].from_lane[0] = p.partner.lanes[0]
		p.lanes[0].feeders = 1
	if p.cls != "underground" or p.is_exit:
		for o: Array in p.outs:
			_link_out(p.lanes[o[2]], o[3], b.cell, o[0], o[1])
	var level := b.level
	if p.cls == "belt_lift":
		level = 1 if p.down else 0
	for s: int in [0, 1, 3]:
		var d := (b.facing + s) & 3
		var i := _entry(p, level, d)
		if i < 0 or (i == 1 and d != p.under):
			continue
		var f := _feeder(b.cell, level, d)
		if f.is_empty():
			continue
		var lane: Lane = p.lanes[i]
		if f[0] is Piece:
			if not f[0].built:
				continue
			lane.from_lane[s] = f[0].lanes[f[1]]
		else:
			if not f[0].built:
				continue
			lane.from_building[s] = f[0]
			lane.sources += 1
		lane.feeders += 1
	# Goods leave storage only on a belt that starts there. Other belts may run past it without picking anything up,
	# or every store beside a line would spill its goods onto it.
	for lane: Lane in p.lanes:
		if lane.from_lane.any(func(l: Lane) -> bool: return l != null):
			for s: int in [0, 1, 3]:
				if lane.from_building[s] != null and lane.from_building[s].cls() == "storage":
					lane.from_building[s] = null
					lane.sources -= 1
					lane.feeders -= 1
	if p.lanes[0].feeders > 1:
		if not b.data.has("served"):
			b.data["served"] = [0, 0, 0, 0]
		p.lanes[0].served = b.data["served"]


func _link_out(lane: Lane, slot: int, cell: Vector2i, dir: int, level: int) -> void:
	var to := cell + Iso.DIRS[dir]
	var q := _piece_at(to, level)
	if q != null:
		var i := _entry(q, level, dir)
		if i >= 0 and q.built:
			lane.to_lane[slot] = q.lanes[i]
			lane.to_side[slot] = (dir - q.b.facing) & 3
		return
	var b := World.object_at(to, level)
	if b == null or not b.built or not _others.has(b.id):
		return
	for port in b.ports():
		if port["kind"] == "belt" and port["io"] == "in" and port["cell"] == to and port["to"] == cell:
			lane.to_building[slot] = b
			return


## Sorts the lanes so that each comes after the ones it leads into. Rings are cut at an arbitrary place.
func _sort_lanes() -> void:
	_order_stale = false
	_order_wait = 10
	var all: Array = []
	var queue: Array = []
	for id in _pieces:
		for lane: Lane in _pieces[id].lanes:
			lane.pending = 0
			for t in lane.to_lane:
				if t != null:
					lane.pending += 1
			if lane.pending == 0:
				queue.append(lane)
			else:
				all.append(lane)
	var i := 0
	var j := 0
	while true:
		while i < queue.size():
			var lane: Lane = queue[i]
			i += 1
			for f in lane.from_lane:
				if f != null and f.pending > 0:
					f.pending -= 1
					if f.pending == 0:
						queue.append(f)
		while j < all.size() and all[j].pending <= 0:
			j += 1
		if j >= all.size():
			break
		all[j].pending = 0
		queue.append(all[j])
	_order = queue


# ---------------------------------------------------------------- moving items

func tick(_dt: float) -> void:
	_sync()
	# Any order is safe, the sorted one is just smoother, so while a line is being built it is
	# renewed only once a second.
	_order_wait -= 1
	if _order_stale and _order_wait <= 0:
		_sort_lanes()
	for lane: Lane in _order:
		if not lane.items.is_empty():
			# A queue stands until the lane it leads into moves.
			if lane.still:
				var t: Lane = lane.to_lane[0]
				if t != null and t.still and t.feeders < 2 and not lane.splits:
					if lane.sources > 0:
						_pull(lane)
					continue
			_advance(lane)
		if lane.sources > 0:
			_pull(lane)


func _advance(lane: Lane) -> void:
	var items := lane.items
	var step := lane.step
	var length := lane.length
	var slot := 0
	var moved := false
	while not items.is_empty():
		var it: Array = items[0]
		var at: float = it[1]
		var want := at + step
		var limit := length - REST
		var out := false
		if lane.splits:
			if want > limit:
				slot = _choose(lane, it[0])
				lane.stuck = slot < 0
				if slot >= 0:
					out = true
					limit = FAR
		elif lane.to_lane[0] != null:
			var t: Lane = lane.to_lane[0]
			var room := (float(t.items[-1][1]) if not t.items.is_empty() else FAR) - GAP
			if want > limit and t.feeders > 1 and not _my_turn(t, lane.to_side[0]):
				limit = minf(limit, length + room)
			else:
				limit = length + room
				out = room >= 0.0
		elif lane.to_building[0] != null and want > limit and World.accepts(lane.to_building[0], it[0]):
			out = true
			limit = FAR
		var now := maxf(at, minf(want, limit))
		if out and now >= length:
			if lane.to_building[slot] != null:
				if World.insert(lane.to_building[slot], it[0], 1) != 1:
					break
				items.pop_front()
			else:
				items.pop_front()
				var t: Lane = lane.to_lane[slot]
				var room := (float(t.items[-1][1]) if not t.items.is_empty() else FAR) - GAP
				it[1] = clampf(now - length, 0.0, minf(room, 0.99))
				it[2] = lane.to_side[slot]
				it[3] = step
				_let_in(t, it[2])
				t.items.append(it)
				t.still = false
			if lane.splits:
				lane.b.data["next"] = (slot + 1) % 3
				if lane.b.cls() == "smart_splitter":
					_remember(lane.b, it[0])
			moved = true
			continue
		if now > at:
			moved = true
		elif lane.still and not moved:
			return
		it[1] = now
		it[3] = now - at
		limit = now - GAP
		var free := now - at >= step
		for i in range(1, items.size()):
			it = items[i]
			if free:
				# The one ahead made a full step, so there is room for a full step behind it.
				it[1] += step
				it[3] = step
				continue
			at = it[1]
			now = maxf(at, minf(at + step, limit))
			if now > at:
				moved = true
			it[1] = now
			it[3] = now - at
			limit = now - GAP
		break
	lane.still = not moved


## Takes items from machines and stores whose output faces this lane.
func _pull(lane: Lane) -> void:
	for s: int in [0, 1, 3]:
		var src: Building = lane.from_building[s]
		if src == null:
			continue
		while true:
			var room := (float(lane.items[-1][1]) if not lane.items.is_empty() else GAP) - GAP
			if room < 0.0 or (lane.feeders > 1 and not _my_turn(lane, s)):
				break
			var item := World.output_item(src, "belt")
			if item == "" or World.take(src, item, 1) != 1:
				break
			lane.items.append([item, minf(room, lane.step), s, 0.0])
			lane.still = false
			_let_in(lane, s)


func _let_in(lane: Lane, side: int) -> void:
	if lane.feeders > 1:
		var top := 0
		for v in lane.served:
			top = maxi(top, int(v))
		# Only the order matters, so keep the numbers small.
		if top > 1000000:
			for i in 4:
				lane.served[i] = 0
			top = 0
		lane.served[side] = top + 1


## Where belts join, whoever has waited longest goes first; sides with nothing ready are passed over.
func _my_turn(lane: Lane, side: int) -> bool:
	var mine := int(lane.served[side])
	for s: int in [0, 1, 3]:
		if s == side:
			continue
		var theirs := int(lane.served[s])
		if theirs > mine or (theirs == mine and s > side):
			continue
		var f: Lane = lane.from_lane[s]
		if f != null:
			if f.items.is_empty():
				continue
			if f.stuck if f.splits else float(f.items[0][1]) >= f.length - GAP - 0.01:
				return false
		elif lane.from_building[s] != null and World.output_item(lane.from_building[s], "belt") != "":
			return false
	return true


func _slot_open(lane: Lane, slot: int, item: String) -> bool:
	var t: Lane = lane.to_lane[slot]
	if t != null:
		if not t.items.is_empty() and float(t.items[-1][1]) < GAP:
			return false
		return t.feeders < 2 or _my_turn(t, lane.to_side[slot])
	var b: Building = lane.to_building[slot]
	return b != null and World.accepts(b, item)


## The output a splitter sends an item to, or -1.
func _choose(lane: Lane, item: String) -> int:
	var data := lane.b.data
	var first := int(data.get("next", 0))
	var smart := lane.b.cls() == "smart_splitter"
	for i in 3:
		var slot := (first + i) % 3
		if smart:
			var want: String = data.get(OUTPUTS[slot], "any")
			if want != "any" and want != item:
				continue
		if _slot_open(lane, slot, item):
			return slot
	if smart:
		for i in 3:
			var slot := (first + i) % 3
			if data.get(OUTPUTS[slot], "any") == "overflow" and _slot_open(lane, slot, item):
				return slot
	return -1


func _remember(b: Building, item: String) -> void:
	var seen: Array = b.data.get("seen", [])
	if not seen.has(item):
		seen.append(item)
		if seen.size() > 6:
			seen.pop_front()
		b.data["seen"] = seen


# ---------------------------------------------------------------- for other systems

## Ways out of a belt piece as [direction, level, lane, slot]; [] for anything else.
func outlets(b: Building) -> Array:
	_sync()
	var p: Piece = _pieces.get(b.id)
	return p.outs if p != null else []


## Whether a belt piece would take items arriving on `level` heading `dir`.
func takes_from(b: Building, level: int, dir: int) -> bool:
	_sync()
	var p: Piece = _pieces.get(b.id)
	return p != null and _entry(p, level, dir) >= 0


## The directions in which goods come into a belt piece.
func fed_from(b: Building) -> Array:
	_sync()
	var p: Piece = _pieces.get(b.id)
	if p == null or p.cls == "belt_lift":
		return []
	return [0, 1, 2, 3].filter(func(d: int) -> bool: return _entry(p, b.level, d) >= 0 and not _feeder(b.cell, b.level, d).is_empty())


## Where the belt at an output leads: the first building at its end, or null when it ends in the open. At a splitter it
## follows the way straight on.
func leads_to(b: Building, port_index: int) -> Building:
	_sync()
	var c: Vector2i = b.ports()[port_index]["to"]
	var passed := {}
	while true:
		var there := World.object_at(c, b.level)
		if there == null or not there.built:
			return null
		if not _pieces.has(there.id):
			return there
		if passed.has(there.id) or there.cls() in ["belt_bridge", "underground", "belt_lift"]:
			return null
		passed[there.id] = true
		c = there.cell + Iso.DIRS[there.facing]
	return null


## The plain belts that carry goods from `a` to `z`, in order, or [] when no single line joins them. Both may be
## belts or buildings with belt ports.
func line_between(a: Building, z: Building) -> Array:
	_sync()
	var starts: Array = []
	if a.cls() == "belt":
		starts.append(_pieces.get(a.id))
	else:
		for port in a.ports():
			if port["kind"] == "belt" and port["io"] == "out":
				var p := _piece_at(port["to"], a.level)
				if p != null and _entry(p, a.level, port["dir"]) >= 0:
					starts.append(p)
	for p: Piece in starts:
		var out: Array = []
		var passed := {}
		while p != null and p.cls == "belt" and not passed.has(p.b.id):
			passed[p.b.id] = true
			out.append(p.b)
			if p.b == z:
				return out
			var to := p.b.cell + Iso.DIRS[p.b.facing]
			if z.cls() != "belt" and World.object_at(to, p.b.level) == z:
				return out
			p = _piece_at(to, p.b.level)
	return []


## `from_dir` is the direction goods enter the first cell in and `to_dir` the one they must leave the last
## cell in, for a line that starts or ends at one particular port; -1 leaves it open.
func plan_route(def_id: String, from: Vector2i, to: Vector2i, level: int, from_dir: int = -1, to_dir: int = -1) -> Array:
	_sync()
	var r := Router.new()
	r.belts = self
	return r.plan(def_id, from, to, level, from_dir, to_dir)


func port_connected(b: Building, port_index: int) -> bool:
	var ports := b.ports()
	if port_index < 0 or port_index >= ports.size():
		return false
	var port: Dictionary = ports[port_index]
	if port["kind"] == "pipe":
		var pipes := Sim.sys("pipes")
		return pipes != null and pipes.port_connected(b, port_index)
	_sync()
	if port["io"] == "in":
		var f := _feeder(port["cell"], b.level, (int(port["dir"]) + 2) & 3)
		return not f.is_empty() and f[0] is Piece and f[0].built and _is_fed(f[0].lanes[f[1]])
	var p := _piece_at(port["to"], b.level)
	if p == null or not p.built:
		return false
	var i := _entry(p, b.level, port["dir"])
	var lane: Lane = p.lanes[mini(i, p.lanes.size() - 1)] if i >= 0 else null
	return lane != null and (b.cls() != "storage" or lane.from_building.has(b)) and _leads_on(lane)


## Whether the finished belts from here on reach a building (or a splitter). A line that is still being
## built does not count, so the crew keeps carrying until it is done.
func _leads_on(first: Lane) -> bool:
	if _leads.has(first):
		return _leads[first]
	var passed := {}
	var lane := first
	var good := false
	while lane != null and not passed.has(lane):
		passed[lane] = true
		if lane.splits or lane.to_building[0] != null or _leads.get(lane, false):
			good = true
			break
		lane = lane.to_lane[0]
	for l in passed:
		_leads[l] = good
	return good


## Whether anything puts goods on the finished belts that end in this lane.
func _is_fed(last: Lane) -> bool:
	if _fed.has(last):
		return _fed[last]
	var passed := {last: true}
	var work: Array = [last]
	var good := false
	while not work.is_empty() and not good:
		var lane: Lane = work.pop_back()
		good = lane.sources > 0 or _fed.get(lane, false)
		for f in lane.from_lane:
			if f != null and not passed.has(f):
				passed[f] = true
				work.append(f)
	_fed[last] = good
	return good


func describe(b: Building) -> String:
	_sync()
	var p: Piece = _pieces.get(b.id)
	if p == null:
		return ""
	var rate := "Up to %d items a minute." % roundi(float(b.def["params"].get("speed", 1.0)) / GAP * 60.0)
	match p.cls:
		"splitter":
			return "Shares items between front, left and right.\n" + rate
		"merger":
			return "Joins up to three belts into one.\n" + rate
		"smart_splitter":
			var parts: Array = []
			for o: String in OUTPUTS:
				parts.append("%s: %s" % [o.capitalize(), _filter_name(b.data.get(o, "any"))])
			return ", ".join(parts) + "."
		"belt_bridge":
			return "Carries a belt over another belt or a pipe.\n" + rate
		"underground":
			if not p.built:
				return "Goes under whatever is in between."
			if p.partner == null:
				return "No other end yet. Place one within %d cells ahead, facing the same way." % int(b.def["params"].get("range", 5))
			var gap := p.partner.b.cell - b.cell
			return "%s, %d cells to the other end." % ["Exit" if p.is_exit else "Entrance", absi(gap.x) + absi(gap.y)]
		"belt_lift":
			if p.down:
				return "Going down: takes from the raised belt behind, gives to the ground belt in front."
			return "Going up: takes from the ground belt behind, gives to the raised belt in front."
	return rate


func actions(b: Building) -> Array:
	_sync()
	var p: Piece = _pieces.get(b.id)
	if p == null:
		return []
	if p.cls == "belt_lift":
		return [{"id": "flip", "label": "Carry up" if p.down else "Carry down"}]
	if p.cls != "smart_splitter":
		return []
	var out: Array = []
	for o: String in OUTPUTS:
		out.append({"id": o, "label": "%s: %s" % [o.capitalize(), _filter_name(b.data.get(o, "any"))]})
	return out


## Smart splitter: each press moves that output on to its next setting. Lift: turns it round.
func do_action(b: Building, id: String) -> void:
	_sync()
	var p: Piece = _pieces.get(b.id)
	if p == null:
		return
	if p.cls == "belt_lift" and id == "flip":
		b.data["dir"] = "up" if p.down else "down"
		_dirty[b.id] = true
		for n in _neighbours(p):
			_dirty[n] = true
		_sync()
	elif p.cls == "smart_splitter" and OUTPUTS.has(id):
		var choices: Array = ["any", "none", "overflow"]
		for it: Array in b.data.get("items", []):
			if not choices.has(it[0]):
				choices.append(it[0])
		for item in b.data.get("seen", []):
			if not choices.has(item):
				choices.append(item)
		b.data[id] = choices[(choices.find(b.data.get(id, "any")) + 1) % choices.size()]
		_redraw()


func _filter_name(f: String) -> String:
	match f:
		"any": return "anything"
		"none": return "closed"
		"overflow": return "overflow"
	return Defs.item_name(f)


# ---------------------------------------------------------------- drawing

## Items of one depth, drawn together.
## The part of the last tick that still lies ahead of what is on the screen, shared by all rows.
class Glide extends RefCounted:
	var back: float = 0.0


class ItemRow extends RefCounted:
	var cell: Vector2
	var bias: float
	var sheet: Node
	var ids: Array = []
	var at := PackedVector2Array()
	## How far each one came in the last tick.
	var moved := PackedVector2Array()
	var glide: Glide
	func paint(ci: CanvasItem) -> void:
		var tex: Texture2D = sheet.texture()
		var side := ITEM_SIZE * float(Sheet.TILE) / Sheet.DRAWN
		var box := Vector2(side, side)
		for i in ids.size():
			ci.draw_texture_rect_region(tex, Rect2(at[i] - moved[i] * glide.back - box * 0.5, box), sheet.region(ids[i]))


## The belts themselves look the same for as long as the view stands still, so each step of the chevrons is
## put together once and kept. Items are laid out once a tick and glide between their last two places.
func collect_draw(view: WorldView, out: Array) -> void:
	_sync()
	if _pieces.is_empty():
		return
	_sheet.refresh()
	var far := view.zoom < FAR_ZOOM
	var clock := Sim.time + Sim._acc
	if _drawn_rot != view.rot or view.focus.distance_squared_to(_drawn_focus) > 1.0 or view.zoom < _drawn_zoom * 0.94 \
			or view.zoom > _drawn_zoom * 1.5 or _drawn_count != view.visible_buildings.size():
		_drawn_rot = view.rot
		_drawn_focus = view.focus
		_drawn_zoom = view.zoom
		_drawn_count = view.visible_buildings.size()
		_redraw()
	if _drawn_pieces.is_empty():
		for b: Building in view.visible_buildings:
			var p: Piece = _pieces.get(b.id)
			if p != null and view.is_cell_visible(Vector2(b.cell)):
				_drawn_pieces.append(p)
	var frame := 0 if far else int(clock * Shapes.FRAMES / Shapes.CHEVRON_GAP) % CYCLE
	if not _frames.has(frame):
		_shapes.begin()
		for p: Piece in _drawn_pieces:
			_draw_piece(p, Vector2(p.b.cell), view.rot, frame)
		_frames[frame] = _shapes.finish()
	Shapes.show(view, out, _frames[frame])
	_glide.back = 0.0 if far else 1.0 - clampf(Sim._acc / Sim.TICK, 0.0, 1.0)
	if _rows_tick != World.tick:
		_rows_tick = World.tick
		_item_rows = {}
		for p: Piece in _drawn_pieces:
			for i in p.lanes.size():
				if not p.lanes[i].items.is_empty():
					_draw_items(p, i, Vector2(p.b.cell), view.rot)
	for key in _item_rows:
		var row: ItemRow = _item_rows[key]
		view.add_custom(out, row.cell, 0.0, row.paint, row.bias)


## Drops everything kept for drawing.
func _redraw() -> void:
	_frames.clear()
	_drawn_pieces = []
	_rows_tick = -1


func _draw_piece(p: Piece, cell: Vector2, rot: int, step: int) -> void:
	var b := p.b
	var def := b.def
	if def["sprite"] != "":
		return
	var look := Shapes.Look.BUILT
	if not b.built:
		look = Shapes.Look.BLUEPRINT
	elif b.remove_marked:
		look = Shapes.Look.REMOVING
	var sd := (b.facing + rot) & 3
	var frame := 0
	if b.built and not p.lanes[0].splits:
		frame = int(step * float(def["params"].get("speed", 1.0))) % Shapes.FRAMES
	var rail: Color = def.get("tint", Shapes.RAIL)
	var parts: Array
	var level := b.level
	match p.cls:
		"belt":
			parts = _shapes.belt(sd, p.mask, frame, rail, look)
		"splitter":
			parts = _shapes.junction(sd, [Shapes.CHEVRON, Shapes.CHEVRON, Shapes.CHEVRON], def.get("tint", Palette.of("splitter")), look)
		"merger":
			parts = _shapes.junction(sd, [], def.get("tint", Palette.of("merger")), look)
		"smart_splitter":
			var cols: Array = []
			for o: String in OUTPUTS:
				match b.data.get(o, "any"):
					"any": cols.append(Shapes.CHEVRON)
					"none": cols.append(Color(0, 0, 0, 0))
					"overflow": cols.append(Color("b98cff"))
					var item: cols.append(Defs.items.get(item, {}).get("color", Color.WHITE).lightened(0.15))
			parts = _shapes.junction(sd, cols, def.get("tint", Palette.of("smart_splitter")), look)
		"belt_bridge":
			parts = _shapes.bridge(sd, 0 if p.under < 0 else (p.under - b.facing) & 3, frame, rail, look)
		"underground":
			parts = _shapes.underground(sd, p.is_exit or p.looks_exit, frame, rail, look)
		"belt_lift":
			parts = _shapes.lift(sd, not p.down, frame, rail, look)
			level = 0
	_shapes.put(cell, rot, level, parts)


func _draw_items(p: Piece, index: int, cell: Vector2, rot: int) -> void:
	var b := p.b
	var cls := p.cls
	if cls == "splitter" or cls == "merger" or cls == "smart_splitter":
		return
	var facing := b.facing if index == 0 else p.under
	if facing < 0:
		return
	var ground := Iso.to_screen(cell, rot)
	var depth := Iso.depth(cell, rot)
	var dx := Iso.rot_vec(Vector2(Iso.DIRS[facing]), rot)
	var dy := Vector2(-dx.y, dx.x)
	var plain := cls == "belt"
	# Along a straight lane both the place on screen and the depth change evenly.
	var along := Vector2((dx.x - dx.y) * Iso.HALF_W, (dx.x + dx.y) * Iso.HALF_H)
	var start := ground - along * 0.5 - Vector2(0, 11.0 + b.level * Iso.LEVEL_H)
	var dd := dx.x + dx.y
	var d0 := depth - dd * 0.5 + 0.2 + b.level * 1.5
	for it: Array in p.lanes[index].items:
		if plain and it[2] == 0:
			var s: float = it[1]
			_put_item(roundi((d0 + dd * s) * 4.0), cell, depth, it[0], start + along * s, along * it[3])
			continue
		var t: float = it[1]
		var level := b.level
		var h := 11.0
		var climb := 0.0
		var side: int = it[2] if plain else 0
		if not plain:
			if cls == "belt_bridge":
				if index == 0:
					h += Shapes.deck(clampf(t, 0.0, 1.0))
					climb = h - 11.0 - Shapes.deck(clampf(t - it[3], 0.0, 1.0))
				elif t > 0.1 and t < 0.9:
					continue
			elif cls == "underground":
				if t < 0.5 if p.is_exit else t > 0.5:
					continue
			else:
				level = 1 if (t > 0.5) != p.down else 0
				if absf(t - 0.5) < 0.2:
					continue
		var at := Vector2(t - 0.5, 0.0) if side == 0 else Shapes.path(t, side)
		var r := dx * at.x + dy * at.y
		var key := roundi((depth + r.x + r.y + 0.2 + level * 1.5) * 4.0)
		var was := Vector2(t - it[3] - 0.5, 0.0) if side == 0 else Shapes.path(t - it[3], side)
		var d := dx * (at.x - was.x) + dy * (at.y - was.y)
		_put_item(key, cell, depth, it[0], ground + Vector2((r.x - r.y) * Iso.HALF_W, (r.x + r.y) * Iso.HALF_H - h - level * Iso.LEVEL_H),
			Vector2((d.x - d.y) * Iso.HALF_W, (d.x + d.y) * Iso.HALF_H - climb))


func _put_item(key: int, cell: Vector2, depth: float, item: String, at: Vector2, moved: Vector2) -> void:
	var row: ItemRow = _item_rows.get(key)
	if row == null:
		row = ItemRow.new()
		row.cell = cell
		row.bias = key * 0.25 - depth
		row.sheet = _sheet
		row.glide = _glide
		_item_rows[key] = row
	row.ids.append(item)
	row.at.append(at)
	row.moved.append(moved)
