extends RefCounted
## Whether an event may happen now. Every key of `when` has to hold:
##   crew: n, deaths: n      living and lost members of the crew, at least
##   day: n                  day of the colony, counting from 1
##   night: true             it is dark
##   sent: n, sent_max: n    elevator shipments sent, at least and at most
##   tower: n                tower sections standing, at least
##   milestone: id, flag: id
##   stock: {item: n}        the colony holds this much
##   building: what          "machine", "busy_machine", "still", or any building class
##   finds: true             there are discoveries on this map
##   harp: true              the harp has been brought home


static func ok(when: Dictionary) -> bool:
	for key in when:
		if not _holds(key, when[key]):
			return false
	return true


static func _holds(key: String, want: Variant) -> bool:
	match key:
		"crew": return living().size() >= int(want)
		"deaths": return lost().size() >= int(want)
		"day": return int(Sim.time / Sim.DAY) + 1 >= int(want)
		"night": return is_night() == bool(want)
		"sent": return sent() >= int(want)
		"sent_max": return sent() <= int(want)
		"tower": return tower() >= int(want)
		"milestone": return World.milestones_done.has(want)
		"flag": return World.flags.get(want, false)
		"stock": return World.has_stock(want)
		"building": return building(want) != null
		"finds": return Sim.sys("finds") != null
		"harp":
			var finds := Sim.sys("finds")
			return finds != null and finds.harp.x >= 0
	return false


static func living() -> Array:
	return _people(true)


static func lost() -> Array:
	return _people(false)


static func _people(alive: bool) -> Array:
	var crew := Sim.sys("crew")
	if crew == null or not crew.get("astronauts") is Array:
		return []
	return crew.astronauts.filter(func(a: Object) -> bool: return a.alive == alive)


static func free_bed() -> bool:
	var crew := Sim.sys("crew")
	if crew == null or not crew.has_method("beds") or not crew.has_method("spawn"):
		return false
	var n := living().size()
	var cap: Variant = crew.get("CREW_CAP")
	return n < crew.beds() and (cap == null or n < int(cap))


static func is_night() -> bool:
	var weather := Sim.sys("weather")
	if weather != null and weather.has_method("is_night"):
		return weather.is_night()
	return fmod(Sim.time / Sim.DAY, 1.0) > 0.72


static func sent() -> int:
	var p := Sim.sys("progress")
	return int(p.section) if p != null and p.get("section") != null else 0


static func tower() -> int:
	var p := Sim.sys("progress")
	return p.sections_standing() if p != null and p.has_method("sections_standing") else 0


## The first building that fits, starting from a place in the list that `pick` chooses, or null.
static func building(what: String, pick: int = 0) -> Building:
	var fit: Array = []
	for b in World.of_class("machine" if what in ["machine", "busy_machine", "still"] else what):
		if what in ["busy_machine", "still"]:
			if not b.data.get("working", false) or b.remove_marked or (what == "still") != makes_water(b):
				continue
		fit.append(b)
	return fit[pick % fit.size()] if not fit.is_empty() else null


static func makes_water(b: Building) -> bool:
	return Defs.recipes.get(b.recipe, {}).get("out", {}).has("drinking_water")
