class_name RunSkip
extends RefCounted
## Test mode, "Run test" (the user 2026-12-06): on the map you can click any fight ahead (a mini boss, the boss), not
## just the next room. The run walks there along the paths as if you had won every fight on the way, and you get what
## those fights give: coins, a card or a marble (picked at random from the three offered), a mini boss's artifact, the
## tickets they drop. "?" rooms, campfires and the shop on the way are walked past (nothing happens in them); a
## treasure room gives one of its normal artifacts. You take no damage on the way.


## The rooms from where you stand to (f, c) along the paths, as Vector2i(floor, col), the room itself last.
## [] if it can't be reached from here (or it is not ahead of you).
static func path_to(run: RunState, f: int, c: int) -> Array:
	if f <= run.row or f >= run.map.size():
		return []
	return _search(run, run.row, run.col, f, c)


static func _search(run: RunState, row: int, col: int, f: int, c: int) -> Array:
	for nc in MapGen.reachable(run.map, row, col):
		if row + 1 == f:
			if int(nc) == c:
				return [Vector2i(f, c)]
			continue
		var rest := _search(run, row + 1, int(nc), f, c)
		if not rest.is_empty():
			return [Vector2i(row + 1, int(nc))] + rest
	return []


## The fights you can jump to from here: Vector2i(floor, col) of every fight, mini boss and boss ahead that a path reaches.
static func targets(run: RunState) -> Array:
	var out := []
	for f in range(run.row + 2, run.map.size()):  # (the next row is a normal step)
		for n in run.map[f]:
			if n != null and String(n.type) in ["fight", "elite", "boss"] and not path_to(run, f, int(n.col)).is_empty():
				out.append(Vector2i(f, int(n.col)))
	return out


## Walks the run up to the room just before (f, c), winning the fights on the way. Returns what happened, a line a
## room (for the toast). The caller then enters (f, c) itself, as a normal step.
static func walk_to(run: RunState, f: int, c: int) -> Array:
	var path := path_to(run, f, c)
	var said: Array = []
	for k in path.size() - 1:
		var at: Vector2i = path[k]
		run.move_to(at.y)
		var kind := String(run.current_node().get("type", ""))
		match kind:
			"fight", "elite", "boss":
				said.append(win_room(run, kind))
			"treasure":
				var arts := Artifacts.offer(run.unlocked_artifacts, run.artifacts, run.rng, 1)
				if not arts.is_empty():
					run.gain_artifact(String(arts[0].id))
					said.append("Treasure: %s" % String(arts[0].get("name", arts[0].id)))
			_:
				said.append("%s: walked past" % {"event": "?", "rest": "Campfire", "shop": "Merchant"}.get(kind, kind))
	return said


## One fight on the way, won without a scratch, with its rewards. Returns a line saying what you got.
static func win_room(run: RunState, kind: String) -> String:
	var ids := run.encounter_ids()
	var fi := run.make_fight(ids)
	fi.won = true
	fi.defeated = ids.duplicate()
	var coins := run.amber
	run.finish_fight(fi)
	var got: Array = ["%d coins" % (run.amber - coins)]
	if kind in ["fight", "elite"] and run.reward_kind() == "marble":
		var ms := run.marble_offer(3, RunState.ELITE_CARVED if kind == "elite" else RunState.CARVED)
		var mb: Dictionary = ms[run.rng.randi() % ms.size()]
		run.marble_bag.append(mb)
		got.append("a %s marble%s" % [{"F": "Fire", "W": "Water", "A": "Wind"}.get(mb.c, "?"), "" if String(mb.sym) == "" else " (%s)" % mb.sym])
	else:
		var offer := run.spell_offer(3, kind)
		if not offer.is_empty():
			var id := String(offer[run.rng.randi() % offer.size()].id)
			if run.has_room(id):
				run.learn_spell(id)
				got.append(String(offer.filter(func(s): return String(s.id) == id)[0].get("name", id)))
	for aid in fi.drops:
		if not (aid in run.artifacts):
			run.gain_artifact(String(aid))
			got.append(Artifacts.get_def(String(aid)).get("name", aid))
	if kind == "elite" and fi.drops.is_empty():
		var ao := run.artifact_offer(1)
		if not ao.is_empty():
			run.gain_artifact(String(ao[0].id))
			got.append(String(ao[0].get("name", ao[0].id)))
	if run.reward_ticket != "":
		if run.gain_ticket(run.reward_ticket):
			got.append("a ticket")
		run.reward_ticket = ""
	var who := ", ".join(ids.map(func(id): return String(EnemyDefs.get_def(String(id)).get("name", id))))
	return "%s won: %s" % [who, ", ".join(got)]
