class_name GaragePlayer
extends RefCounted
## A simple player for the tests of the pace. It decides one time each day.

## The days that the first model learns, and the days of the better one.
const FIRST_DAYS: float = 20.0
const NEXT_DAYS: float = 60.0
## The strategy buys equipment that pays for itself in this many days.
const PATIENCE: float = 90.0
const EQUIPMENT: Array[String] = [
	"garage_fan", "garage_vent", "garage_rackfans", "garage_ac",
]

var state: GameState
var repairs: bool
var rental: bool
## The day on which the cash is enough for the cheapest PC, after the first PC.
var second_pc_day: int = -1
## The day of each goal.
var goal_days: Dictionary[String, int] = {}
var problems: PackedStringArray = PackedStringArray()
var _fixes: Dictionary[String, RepairFix] = {}
var _fix_is_paid: bool = false
## The parts of the PC that is on its way.
var _next_pc: Array[String] = []


func _init(seed_value: int, with_repairs: bool, with_rental: bool) -> void:
	state = GameState.create(Catalog.load_dir("res://data/parts"), seed_value)
	repairs = with_repairs
	rental = with_rental
	state.happened.connect(_on_happened)


func _on_happened(event: Dictionary) -> void:
	if event["type"] == "goal_done":
		goal_days[event["goal"]] = state.hour / 24
	if event["type"] in ["breaker_tripped", "supply_overload"]:
		problems.append("%s on day %d" % [event["type"], state.hour / 24])


func play(last_day: int, until_goal: String = "") -> void:
	while state.hour / 24 < last_day and not goal_days.has(until_goal):
		_decide()
		for hour: int in 24:
			state.step_hour()


func must(problem: String) -> void:
	if not problem.is_empty():
		problems.append("day %d: %s" % [state.hour / 24, problem])


func _decide() -> void:
	if repairs:
		_repair()
	if second_pc_day < 0 and state.machines.size() == 1 \
			and state.cash >= price_of(cheapest_pc(state.catalog), state.catalog):
		second_pc_day = state.hour / 24
	_grow()
	_work()


func _repair() -> void:
	if state.repair == null and state.repair_offer() != null:
		must(state.take_repair())
		_fix_is_paid = false
	if state.repair == null:
		return
	if not _fixes.has(state.repair.id):
		_fixes[state.repair.id] = RepairFix.cheapest(state.repair, state.catalog)
	var fix: RepairFix = _fixes[state.repair.id]
	if not _fix_is_paid:
		if state.cash >= fix.price:
			must(state.buy_all(fix.new_parts))
			_fix_is_paid = true
	elif state.orders.is_empty():
		must(state.finish_repair(fix.build))


func _grow() -> void:
	if not _next_pc.is_empty():
		if state.orders.is_empty():
			must(state.assemble(build_of(_next_pc, state.catalog),
					"Rig %d" % (state.machines.size() + 1)))
			_next_pc = []
		return
	for id: String in useful_equipment(state):
		if state.cash >= state.item_catalog.find(id).price:
			must(state.buy_item(id))
	var pc: Array[String] = cheapest_pc(state.catalog)
	if state.machines.size() >= 2:
		pc = best_pc(state.catalog)
	if not state.full_garage_problem().is_empty() \
			or state.cash < price_of(pc, state.catalog) + 20.0:
		return
	if needs_circuit(state, pc):
		if state.cash < price_of(pc, state.catalog) \
				+ state.item_catalog.find("garage_circuit").price + 20.0:
			return
		must(state.buy_item("garage_circuit"))
	must(state.buy_all(pc))
	_next_pc = pc


func _work() -> void:
	var best: AiModel = null
	for model: AiModel in state.models:
		if best == null or model.quality > best.quality:
			best = model
	if best != null and best.id != state.live_model_id and state.release(best.id).is_empty():
		must(state.set_price(state.fair_price()))
	for machine: Machine in state.machines:
		if machine.job != Machine.Job.IDLE:
			continue
		if state.models.is_empty() and state.runs.is_empty():
			_train(machine, 0.1, FIRST_DAYS)
		elif machine.speed_tflops > 5.0 and state.runs.is_empty() and state.models.size() < 2:
			_train(machine, 0.3, NEXT_DAYS)
		elif state.live_model() != null and (not rental
				or state.capacity() < state.target_users()):
			must(state.serve(machine.id))
		elif rental:
			must(state.rent_out(machine.id))


func _train(machine: Machine, size: float, days: float) -> void:
	must(state.start_training(machine.id, "Model %d" % state.models.size(), size,
			days * 24.0 / ModelMath.train_hours(size, 1.0, machine.speed_tflops)))


static func net_per_day(s: GameState) -> float:
	return (s.income_per_hour + s.rent_per_hour() - s.cost_per_hour) * 24.0


## The equipment that gives more than its price in `PATIENCE` days, one after the other.
static func useful_equipment(s: GameState) -> Array[String]:
	var found: Array[String] = []
	var trial: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog)
	trial.cash = 1e6
	for id: String in EQUIPMENT:
		if trial.items.has(id):
			continue
		var plan: Dictionary = trial.equipment_preview(id)
		if plan["watts"] > plan["limit_w"]:
			continue
		var next: GameState = GameState.from_dict(trial.to_dict(), s.catalog, s.item_catalog)
		next.buy_item(id)
		if (_worth(next) - _worth(trial)) * PATIENCE > s.item_catalog.find(id).price:
			found.append(id)
			trial = next
	return found


## The value of the work of all PCs in one day, as if each busy one rents its card out.
static func _worth(s: GameState) -> float:
	var room_c: float = s.temperature()
	var sum: float = 0.0
	for machine: Machine in s.machines:
		if machine.job != Machine.Job.IDLE:
			sum += Market.rent(machine.speed_tflops) \
					* RoomPower.speed_factor(machine.temperature(room_c))
	return (sum - Market.electricity(s.power_watts())) * 24.0


## True if the garage with one more PC, and with each PC at work, needs more than the breaker holds.
static func needs_circuit(s: GameState, pc: Array[String]) -> bool:
	var watts: float = s.equipment_watts() + build_of(pc, s.catalog).load_watts()
	for machine: Machine in s.machines:
		watts += machine.load_watts
	return watts > s.power_limit()


static func price_of(pc: Array[String], parts: Catalog) -> float:
	return build_of(pc, parts).price()


static func build_of(pc: Array[String], parts: Catalog) -> PcBuild:
	var build: PcBuild = PcBuild.new()
	for id: String in pc:
		build.place(parts.find(id))
	return build


## The cheapest PC with one card.
static func cheapest_pc(parts: Catalog) -> Array[String]:
	return _pc_with([_cheapest(parts, "gpu")], parts)


## The PC with one or two cards that gives the most rent for its price, in a cool room.
static func best_pc(parts: Catalog) -> Array[String]:
	var best: Array[String] = []
	var best_share: float = 0.0
	for card: Part in parts.of_type("gpu"):
		for count: int in [1, 2]:
			var cards: Array[Part] = []
			for i: int in count:
				cards.append(card)
			var pc: Array[String] = _pc_with(cards, parts)
			var machine: Machine = Machine.new()
			machine.build = build_of(pc, parts)
			var gain: float = Market.rent(machine.speed_tflops) - Market.electricity(machine.load_watts)
			if gain / machine.build.price() > best_share:
				best_share = gain / machine.build.price()
				best = pc
	return best


## These cards with the cheapest other parts, and with a power supply that holds them.
static func _pc_with(cards: Array[Part], parts: Catalog) -> Array[String]:
	var pc: Array[String] = []
	for type: String in PcBuild.SLOTS:
		if type != "gpu" and type != "psu":
			pc.append(_cheapest(parts, type).id)
	for card: Part in cards:
		pc.append(card.id)
	pc.append(_cheapest(parts, "psu", build_of(pc, parts).load_watts()).id)
	return pc


static func _cheapest(parts: Catalog, type: String, capacity: float = 0.0) -> Part:
	var best: Part = null
	for part: Part in parts.of_type(type):
		if part.num("capacity_w") >= capacity and (best == null or part.price < best.price):
			best = part
	return best
