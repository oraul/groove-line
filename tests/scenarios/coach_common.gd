extends RefCounted
## Shared pieces for the coach scenarios and test: driving a real colony to a stage of the game.


static func frames(main: Node, n: int = 4) -> void:
	for i in n:
		await main.get_tree().process_frame


## Reaches milestones in order up to and including `last`, with the parts put in storage.
static func reach(last: String) -> void:
	var progress := Sim.sys("progress")
	for id in Defs.milestone_order:
		if not World.milestones_done.has(id):
			var cost: Dictionary = Defs.milestones[id]["cost"]
			for k in cost:
				preload("res://tests/play/depot.gd").give(k, int(cost[k]))
			progress.buy(id)
		if id == last:
			return


static func hub() -> Building:
	return World.of_class("hub")[0]


## Marks every explanation that is due as read, so the steps can be seen.
static func read_all(coach: Node) -> void:
	for id in coach.Explainers.TEXT:
		if id != "death" and id != "relief":
			coach.seen[id] = true
	for t in Defs.tiers.size():
		coach.seen["tier_%d" % t] = true
	coach._explain = {}


## Finishes every blueprint that stands.
static func finish_all() -> void:
	for id in World.buildings.keys():
		World.finish(World.buildings[id])
