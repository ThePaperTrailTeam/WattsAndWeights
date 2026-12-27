class_name RepairRules
extends RefCounted
## The broken PCs that customers bring. `RepairBook` has the offers, and `RepairJob` is one of them.


## The broken PC that a customer offers now. Null if there is none, if the player took or
## refused it, or if the player has no PC.
static func repair_offer(state: GameState) -> RepairJob:
	var start: int = RepairBook.start_day(state.hour / 24)
	if state.machines.is_empty() or start == 0 or start <= state._repair_day:
		return null
	var job: RepairJob = state.repair_book.offer(state.rng.seed, start)
	return null if job == null or job.build(state.catalog) == null else job


## The days until the offer of now goes away, with today, or 0 with no offer.
static func repair_days_left(state: GameState) -> int:
	return 0 if repair_offer(state) == null else RepairBook.DAYS - state.hour / 24 % RepairBook.DAYS


## Why the player cannot take the offer now, or an empty text.
static func take_repair_problem(state: GameState) -> String:
	if repair_offer(state) == null:
		return "There is no repair on offer."
	if state.repair != null:
		return "The workbench has a repair. Finish it first, or give it back."
	return ""


## The repair has no limit of time.
static func take_repair(state: GameState) -> String:
	var problem: String = take_repair_problem(state)
	if not problem.is_empty():
		return problem
	state.repair = repair_offer(state)
	state._repair_day = RepairBook.start_day(state.hour / 24)
	return state._done()


static func refuse_repair(state: GameState) -> String:
	if repair_offer(state) == null:
		return "There is no repair on offer."
	state._repair_day = RepairBook.start_day(state.hour / 24)
	return state._done()


## Gives the PC back as it was. The new parts of the player stay in the inventory.
static func give_back_repair(state: GameState) -> String:
	if state.repair == null:
		return "There is no repair on the workbench."
	state.repair = null
	return state._done()


## Why the customer does not take this PC, or an empty text. `build` starts as `RepairJob.build`,
## and each new part must be in the inventory. The heat is no problem for a customer.
static func repair_finish_problem(state: GameState, build: PcBuild) -> String:
	if state.repair == null:
		return "There is no repair on the workbench."
	var old: PcBuild = state.repair.build(state.catalog)
	for slot: String in PcBuild.SLOTS:
		if not state.repair.open.has(slot):
			var problem: String = _closed_slot_problem(state, old.parts_in(slot), build.parts_in(slot))
			if not problem.is_empty():
				return problem
	var ids: Array[String] = _ids(old)
	ids.append_array(state.inventory)
	var problem: String = MachineRules._parts_problem(state, build, ids)
	if not problem.is_empty():
		return problem
	for issue: BuildIssue in BenchTest.run(build, RoomPower.ROOM_C, 0.0, 0.0, state.repair.dead_ids()):
		if issue.code == "dead_part":
			# Only the bench tells the player which part it is.
			return "The PC does not work yet. The bench finds the fault."
		if issue.code != "too_hot":
			return issue.message
	return _wish_problem(state, build)


## The type of the part that a customer needs a better one of, for a PC that has all parts, or an
## empty text. The slot must be open.
static func repair_wanted_type(state: GameState, build: PcBuild) -> String:
	if state.repair == null or build.parts_in("motherboard").is_empty():
		return ""
	var machine: Machine = Machine.new()
	machine.build = build
	var type: String = ""
	if not _wish_problem(state, build).is_empty():
		type = "gpu"
	elif build.load_watts() > machine.supply_watts:
		type = "psu"
	return type if state.repair.open.has(type) else ""


## The new parts go to the customer, who also keeps each old part.
static func finish_repair(state: GameState, build: PcBuild) -> String:
	var problem: String = repair_finish_problem(state, build)
	if not problem.is_empty():
		return problem
	var old: Array[String] = _ids(state.repair.build(state.catalog))
	for id: String in _ids(build):
		if old.has(id):
			old.erase(id)
		else:
			state.inventory.erase(id)
	state._pay("repairs", state.repair.pay)
	state.repairs_done += 1
	state.repair = null
	return state._done()


## Why the parts in a slot that the customer does not want to change are not correct.
static func _closed_slot_problem(state: GameState, old: Array[Part], now: Array[Part]) -> String:
	var left: Array[Part] = now.duplicate()
	for part: Part in old:
		var same: int = left.find_custom(func(other: Part) -> bool: return other.id == part.id)
		if same < 0:
			return "%s belongs to the customer. Put it back." % part.name
		left.remove_at(same)
	return "" if left.is_empty() else "The customer did not ask for %s. Take it out." % left[0].name


## Why the cards are not good enough for the customer, or an empty text.
static func _wish_problem(state: GameState, build: PcBuild) -> String:
	var machine: Machine = Machine.new()
	machine.build = build
	var is_slow: bool = machine.speed_tflops < state.repair.min_tflops
	if not is_slow and machine.memory_gb >= state.repair.min_vram_gb:
		return ""
	if not machine.has_card():
		return "The PC has no graphics card, but the customer needs one."
	var names: PackedStringArray = PackedStringArray()
	for card: Part in build.parts_in("gpu"):
		names.append(card.name)
	if is_slow:
		return "%s: %.1f TFLOPS in training. The customer needs %.1f.%s" % [" + ".join(names),
			floorf(machine.speed_tflops * 10.0) / 10.0, state.repair.min_tflops, _second_card(state, build, "speed")]
	return "%s: %d GB of memory. The customer needs %d GB.%s" % [" + ".join(names),
		floori(machine.memory_gb), ceili(state.repair.min_vram_gb), _second_card(state, build, "memory")]


## A new player does not know that two cards work together. Empty if the board has no free slot.
static func _second_card(state: GameState, build: PcBuild, what: String) -> String:
	var boards: Array[Part] = build.parts_in("motherboard")
	if boards.is_empty() or build.parts_in("gpu").size() >= roundi(boards[0].num("pcie_slots")) \
			or not state.repair.open.has("gpu"):
		return ""
	return " A second card adds its %s." % what


static func _ids(build: PcBuild) -> Array[String]:
	var ids: Array[String] = []
	for part: Part in build.all_parts():
		ids.append(part.id)
	return ids
