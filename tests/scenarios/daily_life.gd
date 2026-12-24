extends "res://tests/scenarios/daily_common.gd"
## The crew's day in one picture. --show=badges|step|amber|empty|card|card_empty|card_home|person|person_dry|floor|crew,
## --lack=pump,pipe,still,canteen leaves pieces out, --turn=N, --night=1, --zoom=X.

func setup(main: Node) -> void:
	var show: String = main.args.get("show", "badges")
	var lack: PackedStringArray = String(main.args.get("lack", "")).split(",")
	var with: Array = ["pump", "pipe", "still", "canteen", "habitat", "bunks", "medbay"].filter(func(w: String) -> bool: return not lack.has(w))
	var h := colony(main, 8 if show != "floor" else 5, with)
	var crew := Sim.sys("crew")
	var a: Array = crew.astronauts
	Sim.step(int(main.args.get("steps", "80")))
	if h.has("canteen"):
		h["canteen"].inv = {"ration": 4, "meal": 8, "drinking_water": 14}
	match show:
		"badges", "step", "card", "person", "amber":
			if h.has("canteen"):
				inside(h["canteen"], a[0], "drink", {"do": "consume", "item": "drinking_water"})
				inside(h["canteen"], a[1], "eat", {"do": "consume", "item": "meal"})
			if h.has("habitat"):
				inside(h["habitat"], a[2], "sleep", {"do": "sleep"})
			if h.has("medbay"):
				crew.health.afflict(a[3], "sprained_ankle", "", 0.8)
				a[3].health = 0.3
				inside(h["medbay"], a[3], "rest", {"do": "rest"})
	if show == "step":
		inside(h["hub"], a[4], "drink", {"do": "consume", "item": "drinking_water"})
		inside(h["canteen"], a[5], "drink", {"do": "consume", "item": "drinking_water"})
		inside(h["habitat"], a[6], "sleep", {"do": "sleep"})
		for i in [4, 5, 6]:
			a[i].indoor = 0.4
			a[i].prev_indoor = 0.4
			a[i].facing = 2
	if show == "badges" and h.has("bunks"):
		for i in range(4, 8):
			inside(h["bunks"], a[i], "sleep", {"do": "sleep"})
		inside(h["bunks"], a[2], "sleep", {"do": "sleep"})
	if show == "amber":
		h["hub"].inv["drinking_water"] = 0
		h["hub"].inv.erase("ration")
		h["hub"].inv.erase("meal")
		h["canteen"].inv = {"meal": 1, "drinking_water": 3}
		a[6].water = 0.1
	if show in ["empty", "card_empty", "person_dry"]:
		h["hub"].inv = {"iron_plate": 30}
		if h.has("canteen"):
			h["canteen"].inv = {}
		if h.has("still"):
			h["still"].outbuf = {}
		for i in 3:
			a[i].water = 0.12 + 0.02 * i
		a[3].food = 0.15
	if show == "floor":
		# Two beds in the hub for five people.
		for x in a:
			x.water = 1.0; x.food = 1.0
			x.awake = Sim.DAY * 1.6
		Sim.step(90)
	else:
		Sim.step(2 if show != "step" else 0)
	if main.args.has("night"):
		Sim.time = Sim.DAY * 1.85
	Sim.set_speed(0)
	quiet(main)
	main.view.turn(int(main.args.get("turn", "0")))
	main.view.set_zoom(float(main.args.get("zoom", "0.62")))
	main.view.set_focus(Vector2(O) + Vector2(1.0, 0.5))
	match show:
		"card", "card_empty": main.hud.select_building(h["canteen"] if h.has("canteen") else h["hub"])
		"card_home": main.hud.select_building(h["habitat"])
		"person", "person_dry": main.hud.select_astronaut(a[int(main.args.get("who", "0"))])
		"crew":
			main.hud.open_sheet("crew")
			if main.args.has("down"):
				await main.get_tree().create_timer(0.3).timeout
				main.hud.sheet.find_children("*", "ScrollContainer", true, false)[0].scroll_vertical = int(main.args["down"])
