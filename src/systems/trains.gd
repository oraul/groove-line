extends Node
## System "trains": track, stations, trains and rovers.
##
## TRACK has no direction: a piece joins every piece next to it on the same level. Loops run one way,
## the same way for every train; track outside a loop is a single line with room for one train at a time
## (trains/network.gd). How trains wait for each other is in trains/driver.gd.
##
## STATIONS stand next to track. Trains stop at the track cell beside them, on a side without belt or pipe
## ports when there is one. Kept in Building.data:
##   mode   "load" (default): trains take from it; "unload": trains bring to it and it offers the goods at
##          its out ports
##   stop   false when trains pass by
##   item   unloading: the only goods it takes, set by the first delivery
## Goods wait in b.inv while loading and in b.outbuf while unloading.
##
## A TRAIN serves all stations of its kind (cargo or tank) that the track reaches, one after the other.
## New stations join its round by themselves.

const Network := preload("res://src/systems/trains/network.gd")
const Train := preload("res://src/systems/trains/train.gd")
const Driver := preload("res://src/systems/trains/driver.gd")
const Rovers := preload("res://src/systems/trains/rovers.gd")
const Painter := preload("res://src/systems/trains/painter.gd")
const Words := preload("res://src/systems/production/words.gd")

## What a new train costs. Items that do not exist are left out.
var train_cost: Dictionary = {"motor": 2, "iron_plate": 10}
var trains: Array = []
var net := Network.new()
var driver := Driver.new(net, trains)
var rovers := Rovers.new()
var painter := Painter.new()

var _next_id: int = 1
## Seconds until the track is worked out again, below zero when nothing changed.
var _refresh_in: float = -1.0
var _sort_in: float = 1.0


func _ready() -> void:
	World.building_added.connect(_on_added)
	World.building_changed.connect(_on_changed)
	World.building_removed.connect(_on_removed)
	World.building_moved.connect(_on_moved)
	World.world_reset.connect(_clear)
	World.world_loaded.connect(_on_loaded)


func new_game() -> void:
	_clear()
	_index()


func _clear() -> void:
	trains.clear()
	net.clear()
	driver.clear()
	rovers.clear()
	painter.clear()
	_next_id = 1
	_refresh_in = -1.0


func _index() -> void:
	net.clear()
	for id in World.buildings:
		_enlist(World.buildings[id])


## A game saved without this system has no state to load; its track still counts.
func _on_loaded() -> void:
	if trains.is_empty():
		_index()
		_refresh_in = 0.0


func _enlist(b: Building) -> void:
	if not b.built:
		return
	match b.cls():
		"track": net.track[Network.key_of(b.cell, b.level)] = true
		"station": net.stations[b.id] = b
		"rover_bay": rovers.index(b)


func _on_added(b: Building) -> void:
	if b.cls() == "track":
		painter.touched(b)


func _on_changed(b: Building) -> void:
	var c := b.cls()
	if c != "track" and c != "station" and c != "rover_bay":
		return
	var known: bool = net.track.has(Network.key_of(b.cell, b.level)) if c == "track" else net.stations.has(b.id)
	_enlist(b)
	if b.built and not known and c != "rover_bay" and _refresh_in < 0.0:
		# While a crew lays track piece by piece, look at it about once a second.
		_refresh_in = 1.0


## A turned station may stand next to other track, and trains stop on another side of it.
func _on_moved(b: Building) -> void:
	if b.cls() == "track":
		painter.touched(b)
	elif b.cls() == "station" and b.built:
		_refresh_in = 0.0


func _on_removed(b: Building) -> void:
	match b.cls():
		"track":
			painter.touched(b)
			if b.built:
				net.track.erase(Network.key_of(b.cell, b.level))
				_refresh_in = 0.0
		"station":
			net.stations.erase(b.id)
			_refresh_in = 0.0
		"rover_bay":
			rovers.forget(b)


## Works out the track now if it changed.
func _refresh() -> void:
	if _refresh_in < 0.0:
		return
	_refresh_in = -1.0
	net.build()
	driver.track_changed()
	for t in trains.duplicate():
		if not net.stations.values().any(func(b: Building) -> bool:
				return Network.cargo_of(b) == t.cargo and (t.stops.has(b.id) or b.id == t.at or b.id == t.next or _on_net(t, b))):
			World.say("info", "A train without stations was packed up.", Network.cell_of(t.lead()))
			_pack_up(t)


func _on_net(t: Train, b: Building) -> bool:
	for k in t.body():
		if net.net_of.has(k):
			return net.nets[net.net_of[k]]["stations"].has(b)
	return false


func tick(dt: float) -> void:
	if _refresh_in >= 0.0:
		_refresh_in -= dt
		if _refresh_in <= 0.0:
			_refresh_in = 0.0
			_refresh()
	for t in trains:
		driver.tick(t, dt)
	rovers.tick(dt)
	_sort_in -= dt
	if _sort_in <= 0.0:
		_sort_in = 1.0
		for id in net.stations:
			_put_out(net.stations[id])


## Goods that reached an unloading station by belt pass through it.
func _put_out(b: Building) -> void:
	if b.inv.is_empty() or b.data.get("mode", "load") != "unload":
		return
	for item in b.inv.keys():
		b.outbuf[item] = int(b.outbuf.get(item, 0)) + int(b.inv[item])
	b.inv.clear()


# ---------------------------------------------------------------- trains

## Trains that visit a station.
func trains_of(b: Building) -> Array:
	_refresh()
	return trains.filter(func(t: Train) -> bool: return t.stops.has(b.id))


## Whether a train can be added at a station: {ok, reason}.
func can_add(b: Building) -> Dictionary:
	_refresh()
	var nets := net.nets_of(b)
	if nets.is_empty():
		return {"ok": false, "reason": "Lay track next to the station first."}
	for n in nets:
		var here := 0
		for t in trains:
			if t.body().any(func(k: int) -> bool: return net.net_of.get(k, -1) == n):
				here += 1
		if here >= net.nets[n]["room"]:
			if net.nets[n]["ring"] == 0:
				return {"ok": false, "reason": "Without a loop there is room for one train only."}
			return {"ok": false, "reason": "This track is full. Lay more to add trains."}
	if driver.find_place(b).is_empty():
		var length: int = nets.map(func(n: int) -> int: return net.net_of.values().count(n)).max()
		if length < Train.LENGTH:
			return {"ok": false, "reason": "A train needs at least %d pieces of track." % Train.LENGTH}
		return {"ok": false, "reason": "Another train is in the way."}
	return {"ok": true, "reason": ""}


## Puts a new train on the track beside a station and pays for it. Returns the train or null.
func add_train(b: Building, free: bool = false) -> Train:
	var check := can_add(b)
	if not check["ok"]:
		World.say("info", check["reason"], b.cell)
		return null
	if not free and not World.stock_take(_cost()):
		World.say("stock", "A train takes %s." % _cost_text(), b.cell)
		return null
	var t := Train.new()
	t.id = _next_id
	_next_id += 1
	t.cargo = Network.cargo_of(b)
	t.trail = driver.find_place(b)
	t.at = b.id
	trains.append(t)
	driver.hold(t)
	driver.update_stops(t)
	return t


## Takes a train off the track; its price and solid cargo go back to storage.
func _pack_up(t: Train) -> void:
	driver.release(t)
	trains.erase(t)
	var back := _cost()
	for car in t.cars:
		if car["n"] > 0 and t.cargo == "solid":
			back[car["item"]] = int(back.get(car["item"], 0)) + car["n"]
	for item in back:
		World.stock_add(item, back[item])


func _cost() -> Dictionary:
	var out := {}
	for item in train_cost:
		if Defs.items.has(item):
			out[item] = train_cost[item]
	return out


func _cost_text() -> String:
	var cost := _cost()
	return Words.list(cost.keys().map(func(k: String) -> String: return "%d %s" % [cost[k], Words.many(k)]))


## Whether a train stands on or drives over a cell.
func train_at(cell: Vector2i, level: int = 0) -> bool:
	var k := Network.key_of(cell, level)
	for t in trains:
		if t.body().has(k) or (t.progress > 0.0 and t.path[0] == k):
			return true
	return false


## Whether a train is on a cell or will be within the next few cells of its way.
func train_near(cell: Vector2i, cells_ahead: int) -> bool:
	var k := Network.key_of(cell)
	for t in trains:
		if t.body().has(k) or t.path.slice(0, mini(cells_ahead, t.claimed)).has(k):
			return true
	return false


# ---------------------------------------------------------------- what the HUD shows

func describe(b: Building) -> String:
	if not b.built:
		return ""
	if b.cls() == "rover_bay":
		return rovers.describe(b)
	if b.cls() != "station":
		return ""
	var loading: bool = b.data.get("mode", "load") == "load"
	var goods := {}
	for buf in [b.inv, b.outbuf]:
		for k in buf:
			goods[k] = int(goods.get(k, 0)) + int(buf[k])
	var names: Array = goods.keys().map(func(k: String) -> String: return Words.many(k))
	if names.size() > 3:
		names = names.slice(0, 2) + ["more"]
	if names.is_empty() and not loading and b.data.has("item"):
		names = [Words.many(b.data["item"])]
	var text := "%s %s: %d of %d." % ["Loading" if loading else "Unloading",
		"goods" if names.is_empty() else Words.list(names), b.count(goods), int(b.def.get("capacity", 0))]
	var n := trains_of(b).size()
	if net.nets_of(b).is_empty():
		return text + "\nNo track next to it."
	if not b.data.get("stop", true):
		return text + "\nTrains pass by."
	if n == 0:
		return text + "\nNo train stops here yet."
	if trains_of(b).any(func(t: Train) -> bool: return t.stops.size() < 2):
		return text + "\nThe train needs a second station."
	return text + ("\nOne train stops here." if n == 1 else "\n%d trains stop here." % n)


func actions(b: Building) -> Array:
	if not b.built:
		return []
	if b.cls() == "rover_bay":
		return rovers.actions(b)
	if b.cls() != "station":
		return []
	var loading: bool = b.data.get("mode", "load") == "load"
	var cost := _cost_text()
	var out: Array = [
		{"id": "mode", "label": "Switch to unloading" if loading else "Switch to loading"},
		{"id": "stop", "label": "Trains stop here: " + ("yes" if b.data.get("stop", true) else "no")},
		{"id": "add_train", "label": "Add a train" + ("" if cost == "" else ": " + cost)}]
	if not trains_of(b).is_empty():
		out.append({"id": "remove_train", "label": "Take a train off"})
	if not loading and b.data.has("item"):
		out.append({"id": "any_item", "label": "Take any goods"})
	return out


func do_action(b: Building, id: String) -> void:
	if not b.built:
		return
	if b.cls() == "rover_bay":
		if id.begins_with("scout_"):
			rovers.send(b, id.trim_prefix("scout_"))
		return
	if b.cls() != "station":
		return
	match id:
		"mode": set_mode(b, "unload" if b.data.get("mode", "load") == "load" else "load")
		"stop":
			b.data["stop"] = not b.data.get("stop", true)
			_refresh_in = 0.0
			_refresh()
		"add_train": add_train(b)
		"remove_train":
			var here := trains_of(b)
			if not here.is_empty():
				# Rather one standing here than one far away.
				here.sort_custom(func(x: Train, y: Train) -> bool: return int(x.at == b.id) > int(y.at == b.id))
				_pack_up(here[0])
		"any_item": b.data.erase("item")


## "load" or "unload". What the station holds changes sides with it.
func set_mode(b: Building, mode: String) -> void:
	b.data["mode"] = mode
	b.data.erase("item")
	if mode == "unload":
		_put_out(b)
	else:
		for item in b.outbuf:
			b.inv[item] = int(b.inv.get(item, 0)) + int(b.outbuf[item])
		b.outbuf.clear()


# ---------------------------------------------------------------- drawing and saving

func collect_draw(view: WorldView, out: Array) -> void:
	painter.collect(view, out, trains, net, rovers.active)


func save_state() -> Dictionary:
	return {"next_id": _next_id, "trains": trains.map(func(t: Train) -> Dictionary: return t.save())}


func load_state(d: Dictionary) -> void:
	_clear()
	_index()
	_next_id = int(d.get("next_id", 1))
	for e in d.get("trains", []):
		var t := Train.new()
		t.restore(e)
		trains.append(t)
	_refresh_in = 0.0
	_refresh()
