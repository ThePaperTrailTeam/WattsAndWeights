class_name RepairFix
extends RefCounted
## Finds the cheapest new parts that make the PC of a customer complete.

## The dollars for the new parts. INF if no fix exists.
var price: float = INF
## The ids of the new parts.
var new_parts: Array[String] = []
## The complete PC.
var build: PcBuild


## The search looks at all mixes below this price, then below two times this price, and so on.
const PRICE_STEP: float = 25.0


## The cheapest mix of the old parts and of up to two new parts in each open slot.
static func cheapest(job: RepairJob, parts: Catalog) -> RepairFix:
	var s: GameState = GameState.create(parts, 1)
	s.repair = job
	for type: String in PcBuild.SLOTS:
		for part: Part in parts.of_type(type):
			s.inventory.append_array([part.id, part.id] as Array[String])
	var choices: Array[Array] = []
	var most: float = 0.0
	for slot: String in job.open:
		var of_slot: Array[Array] = _choices(job.build(parts).parts_in(slot), parts.of_type(slot), slot)
		of_slot.sort_custom(func(a: Array, b: Array) -> bool: return _cost(a) < _cost(b))
		choices.append(of_slot)
		most += _cost(of_slot[-1])
	var best: RepairFix = RepairFix.new()
	var limit: float = PRICE_STEP
	while best.price > limit and limit < most + PRICE_STEP:
		best = _search(s, choices, 0, [], 0.0, best, limit - PRICE_STEP, limit)
		limit += PRICE_STEP
	return best


## Looks at the mixes that cost more than `low` and not more than `high`. The first step also has
## the mixes that cost nothing.
static func _search(s: GameState, choices: Array[Array], slot: int, mix: Array, cost: float,
		best: RepairFix, low: float, high: float) -> RepairFix:
	if slot == choices.size():
		if cost <= low and low > 0.0:
			return best
		var fix: RepairFix = _try(s.repair, s.catalog, mix)
		return best if fix == null or not s.repair_finish_problem(fix.build).is_empty() else fix
	for choice: Array in choices[slot]:
		var sum: float = cost + _cost(choice)
		if sum > high or sum >= best.price:
			break
		best = _search(s, choices, slot + 1, mix + choice, sum, best, low, high)
	return best


static func _cost(mix: Array) -> float:
	var sum: float = 0.0
	for pair: Array in mix:
		if pair[1]:
			sum += (pair[0] as Part).price
	return sum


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
