extends Node
## Tickets: what the crusher pays for goods the colony has too many of, and what they buy.
##
##   count, total                 tickets in hand, and ever earned
##   value(item) -> float         points one item is worth: the raw goods in it, made the cheapest way
##   next_cost() -> int           points the next ticket costs; each costs more than the one before, up to MOST
##   progress() -> float          0..1 towards the next ticket
##   owned(id) -> int             how many of an offer have been bought (src/data/ticket_offers.gd)
##   offers() -> Array            {id, name, text, cost, owned, most, gives, ok, reason} for the page; `gives` is
##                                {item: n} for a load of goods, which lands at the hub and has no limit
##   can_buy(id) -> {ok, reason}, buy(id) -> bool
##   add(n)                       hands out tickets (tests, rewards)
##   signal changed               tickets or purchases changed
##   signal earned(n)             new tickets came in

signal changed
signal earned(n: int)

const Offers := preload("res://src/data/ticket_offers.gd")
## Points for the first ticket, how many more each later one costs, and the most one ever costs. A ticket never buys goods
## worth more than FIRST, so crushing and buying cannot make goods out of nothing.
const FIRST := 60
const MORE := 10
const MOST := 200

var count: int = 0
var total: int = 0
var points: float = 0.0
var _bought: Dictionary = {}
var _values: Dictionary = {}


func _ready() -> void:
	World.world_reset.connect(_clear)
	World.item_crushed.connect(_on_crushed)


func _clear() -> void:
	count = 0
	total = 0
	points = 0.0
	_bought.clear()
	_values.clear()
	changed.emit()


func value(item: String) -> float:
	if not _values.has(item):
		_values[item] = _worth(item, {})
	return _values[item]


## The cheapest way to make it, in raw goods: so nothing is ever worth more than what went into it.
func _worth(item: String, above: Dictionary) -> float:
	var best := INF
	above[item] = true
	for id in Defs.recipes:
		var r: Dictionary = Defs.recipes[id]
		var out: Dictionary = r.get("out", {})
		if not out.has(item) or r.get("in", {}).is_empty() or r["in"].keys().any(func(k: String) -> bool: return above.has(k)):
			continue
		var sum := 0.0
		for k in r["in"]:
			sum += _worth(k, above) * float(r["in"][k])
		var made := 0.0
		for k in out:
			made += float(out[k])
		best = minf(best, sum / maxf(1.0, made))
	above.erase(item)
	return 1.0 if best == INF else best


func next_cost() -> int:
	return cost_at(total)


## Points for the ticket after `had` others.
static func cost_at(had: int) -> int:
	return mini(FIRST + MORE * had, MOST)


func progress() -> float:
	return clampf(points / float(next_cost()), 0.0, 1.0)


func _on_crushed(b: Building, item: String) -> void:
	points += value(item)
	var got := 0
	while points >= float(next_cost()):
		points -= float(next_cost())
		total += 1
		count += 1
		got += 1
	if got > 0:
		earned.emit(got)
		changed.emit()
		World.say("good", "The crusher earned a ticket." if got == 1 else "The crusher earned %d tickets." % got, b.cell)


func add(n: int) -> void:
	count += n
	total += n
	changed.emit()


func owned(id: String) -> int:
	return int(_bought.get(id, 0))


func can_buy(id: String) -> Dictionary:
	if not Offers.ALL.has(id):
		return {"ok": false, "reason": ""}
	var o: Dictionary = Offers.ALL[id]
	if not o.has("gives") and owned(id) >= int(o["most"]):
		return {"ok": false, "reason": "You have it."}
	if count < int(o["cost"]):
		var short := int(o["cost"]) - count
		return {"ok": false, "reason": "1 ticket short." if short == 1 else "%d tickets short." % short}
	return {"ok": true, "reason": ""}


func buy(id: String) -> bool:
	if not can_buy(id)["ok"]:
		return false
	var o: Dictionary = Offers.ALL[id]
	count -= int(o["cost"])
	_bought[id] = owned(id) + 1
	if o.has("gives"):
		var hubs: Array = World.of_class("hub")
		var at: Vector2i = hubs[0].cell if not hubs.is_empty() else World.start_cell
		for item in o["gives"]:
			World.refund(item, int(o["gives"][item]), at)
	changed.emit()
	return true


func offers() -> Array:
	var out: Array = []
	for id in Offers.ALL:
		var o: Dictionary = Offers.ALL[id]
		var can := can_buy(id)
		out.append({"id": id, "name": o["name"], "text": o["text"], "cost": int(o["cost"]), "owned": owned(id), "most": int(o.get("most", 0)),
			"gives": o.get("gives", {}), "ok": can["ok"], "reason": can["reason"]})
	return out


func save_state() -> Dictionary:
	return {"count": count, "total": total, "points": points, "bought": _bought.duplicate()}


func load_state(d: Dictionary) -> void:
	count = int(d.get("count", 0))
	total = int(d.get("total", 0))
	points = float(d.get("points", 0.0))
	_bought.clear()
	var was: Dictionary = d.get("bought", {})
	for id in was:
		_bought[id] = int(was[id])
	changed.emit()
