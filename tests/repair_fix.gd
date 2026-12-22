class_name RepairFix
extends RefCounted
## Finds the cheapest new parts that make the PC of a customer complete.

## The dollars for the new parts. INF if no fix exists.
var price: float = INF
## The ids of the new parts.
var new_parts: Array[String] = []
## The complete PC.
var build: PcBuild


## Tries each mix of the old parts and of up to two new parts in each open slot.
static func cheapest(job: RepairJob, parts: Catalog) -> RepairFix:
	var s: GameState = GameState.create(parts, 1)
	s.repair = job
	for type: String in PcBuild.SLOTS:
		for part: Part in parts.of_type(type):
			s.inventory.append_array([part.id, part.id] as Array[String])
	var mixes: Array[Array] = [[]]
	for slot: String in job.open:
		var more: Array[Array] = []
		for mix: Array in mixes:
			for choice: Array in _choices(job.build(parts).parts_in(slot), parts.of_type(slot), slot):
				more.append(mix + choice)
		mixes = more
	var best: RepairFix = RepairFix.new()
	for mix: Array in mixes:
		var fix: RepairFix = _try(job, parts, mix)
		if fix != null and fix.price < best.price \
				and s.repair_finish_problem(fix.build).is_empty():
			best = fix
	return best


## Null if the parts do not fit. Each entry of `mix` is a part, and true if it is new.
static func _try(job: RepairJob, parts: Catalog, mix: Array) -> RepairFix:
	var fix: RepairFix = RepairFix.new()
	fix.price = 0.0
	fix.build = job.build(parts)
	for slot: String in job.open:
		while fix.build.remove(slot, 0) != null:
			pass
	for pair: Array in mix:
		var part: Part = pair[0]
		if fix.build.place(part) != null:
			return null
		if pair[1]:
			fix.price += part.price
			fix.new_parts.append(part.id)
	return fix


static func _choices(old: Array[Part], fresh: Array[Part], slot: String) -> Array[Array]:
	var pairs: Array[Array] = []
	for part: Part in old:
		pairs.append([part, false])
	for part: Part in fresh:
		pairs.append([part, true])
		if PcBuild.MANY.has(slot):
			pairs.append([part, true])
	var found: Array[Array] = [[]]
	for a: int in pairs.size():
		found.append([pairs[a]])
		if PcBuild.MANY.has(slot):
			for b: int in range(a + 1, pairs.size()):
				found.append([pairs[a], pairs[b]])
	return found
