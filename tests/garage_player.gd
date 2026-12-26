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
## The day of each order of a line, and of the switch.
var line_days: Dictionary[String, int] = {}
var problems: PackedStringArray = PackedStringArray()
var _fixes: Dictionary[String, RepairFix] = {}
var _fix_is_paid: bool = false
## The parts that are in the shop today, and the two PCs that the strategy selects from them.
var _shop: Catalog
var _shop_size: int = -1
var _cheapest_pc: Array[String] = []
var _best_pc: Array[String] = []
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


## New parts change the plan of the strategy.
func _look_at_shop() -> void:
	var size: int = 0
	for type: String in PcBuild.SLOTS:
		for part: Part in state.catalog.of_type(type):
			size += int(part.is_on_sale(state.iso_date()))
	if size == _shop_size:
		return
	_shop_size = size
	_shop = on_sale(state.catalog, state.iso_date())
	_cheapest_pc = cheapest_pc(_shop)
	_best_pc = best_pc(_shop)


func _decide() -> void:
	_look_at_shop()
	if repairs:
		_repair()
	if second_pc_day < 0 and state.machines.size() == 1 \
			and state.cash >= price_of(_cheapest_pc, state.catalog):
		second_pc_day = state.hour / 24
	_connect()
	_grow()
	_work()


func _repair() -> void:
	if state.repair == null and state.repair_offer() != null:
		must(state.take_repair())
		_fix_is_paid = false
	if state.repair == null:
		return
	if not _fixes.has(state.repair.id):
		_fixes[state.repair.id] = RepairFix.cheapest(state.repair, _shop)
	var fix: RepairFix = _fixes[state.repair.id]
	if not _fix_is_paid:
		if state.cash >= fix.price:
			must(state.buy_all(fix.new_parts))
			_fix_is_paid = true
	elif state.orders.is_empty():
		must(state.finish_repair(fix.build))


## Orders the line that gives the most money, and buys a switch when a PC has no port.
func _connect() -> void:
	if not state.internet.ordered_id.is_empty() or state.live_model() == null:
		return
	var best: LinePlan = state.internet.plan()
	for plan: LinePlan in state.internet.plans.all():
		if _line_worth(plan) > _line_worth(best):
			best = plan
	if best.id != state.internet.plan_id and state.line_problem(best.id).is_empty():
		must(state.order_line(best.id))
		line_days[best.id] = state.hour / 24
	if state.ports_used() >= state.ports() and _wants_server() and not state.items.has("garage_switch") \
			and state.item_problem("garage_switch").is_empty():
		must(state.buy_item("garage_switch"))
		line_days["garage_switch"] = state.hour / 24


## The dollars of one month that a line brings with the users and the PCs of now.
func _line_worth(plan: LinePlan) -> float:
	return minf(minf(state.target_users(), state.capacity()), plan.users()) * state.price - plan.fee


## True if one more PC that serves brings more users.
func _wants_server() -> bool:
	return state.capacity() < minf(state.target_users(), state.internet.plan().users())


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
	var pc: Array[String] = _cheapest_pc if state.machines.size() < 2 else _best_pc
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
		elif machine.work_tflops() > 5.0 and state.runs.is_empty() and state.models.size() < 2:
			_train(machine, 0.3, NEXT_DAYS)
		elif state.live_model() != null and state.ports_used() < state.ports() and (not rental or _wants_server()):
			must(state.serve(machine.id))
		elif rental:
			must(state.rent_out(machine.id))


## Trains a model of this size for these days, or the largest one that the memory and the drives of
## the PC hold.
func _train(machine: Machine, size: float, days: float) -> void:
	size = minf(size, machine.usable_memory_gb() / ModelMath.train_memory_gb(1.0))
	var tokens: float = days * 24.0 / ModelMath.train_hours(size, 1.0, machine.work_tflops())
	must(state.start_training(machine.id, "Model %d" % state.models.size(), size,
			minf(tokens, machine.most_tokens_b())))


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
			sum += Market.rent(machine.work_tflops()) \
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


## The parts that are in the shop on this day.
static func on_sale(parts: Catalog, date: String) -> Catalog:
	var found: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		for part: Part in parts.of_type(type):
			if part.is_on_sale(date):
				found.add(part)
	return found


## The cheapest PC with one card.
static func cheapest_pc(parts: Catalog) -> Array[String]:
	var best: Array[String] = []
	var best_price: float = INF
	for card: Part in parts.of_type("gpu"):
		if card.price < best_price:
			var pc: Array[String] = pc_with([card], parts)
			if not pc.is_empty() and price_of(pc, parts) < best_price:
				best = pc
				best_price = price_of(pc, parts)
	return best


## The PC with one or two cards that gives the most rent for its price, in a cool room. It has the
## cheapest processor, or the cheapest one that feeds the cards.
static func best_pc(parts: Catalog) -> Array[String]:
	var best: Array[String] = []
	var best_share: float = 0.0
	for card: Part in parts.of_type("gpu"):
		for count: int in [1, 2]:
			var cards: Array[Part] = []
			for i: int in count:
				cards.append(card)
			var speed: float = card.num("tflops") * card.num("efficiency") * float(count)
			for cores: int in [0, ModelMath.cores_for(speed)]:
				var pc: Array[String] = pc_with(cards, parts, cores)
				if pc.is_empty():
					continue
				var machine: Machine = Machine.new()
				machine.build = build_of(pc, parts)
				var gain: float = Market.rent(machine.work_tflops()) - Market.electricity(machine.load_watts)
				if gain / machine.build.price() > best_share:
					best_share = gain / machine.build.price()
					best = pc
	return best


## These cards with the cheapest other parts that fit each other, with this number of cores or
## more, and with a power supply that holds them. It is empty if no PC takes the cards.
static func pc_with(cards: Array[Part], parts: Catalog, cores: int = 0) -> Array[String]:
	var best: Array[Part] = []
	var best_price: float = INF
	for board: Part in parts.of_type("motherboard"):
		var cpu: Part = cheapest(parts, "cpu", func(part: Part) -> bool:
			return part.text("socket") == board.text("socket") and part.num("cores") >= cores)
		var kit: Part = cheapest(parts, "memory", func(part: Part) -> bool:
			return part.num("ddr") == board.num("ddr") and part.num("sticks") <= board.num("memory_slots"))
		if cpu == null or kit == null or cards.size() > board.num("pcie_slots"):
			continue
		for cooler: Part in parts.of_type("cooler"):
			if not (cooler.specs["sockets"] as Array).has(cpu.text("socket")) \
					or board.price + cpu.price + kit.price + cooler.price >= best_price:
				continue
			var box: Part = cheapest(parts, "case", func(part: Part) -> bool:
				return (part.specs["forms"] as Array).has(board.text("form")) \
						and part.num("cooler_max_mm") >= cooler.num("height_mm") \
						and part.num("gpu_max_mm") >= cards[0].num("length_mm"))
			if box == null:
				continue
			var price: float = board.price + cpu.price + kit.price + cooler.price + box.price
			if price < best_price:
				best = [box, board, cpu, cooler, kit]
				best_price = price
	if best.is_empty():
		return []
	best.append(cheapest(parts, "storage", func(_part: Part) -> bool: return true))
	best.append_array(cards)
	var pc: Array[String] = []
	for part: Part in best:
		pc.append(part.id)
	var watts: float = build_of(pc, parts).load_watts()
	var supply: Part = cheapest(parts, "psu", func(part: Part) -> bool:
		return part.num("capacity_w") >= watts)
	if supply == null:
		return []
	pc.append(supply.id)
	return pc


## Null if no part of the type is good.
static func cheapest(parts: Catalog, type: String, is_good: Callable) -> Part:
	var best: Part = null
	for part: Part in parts.of_type(type):
		if (best == null or part.price < best.price) and is_good.call(part):
			best = part
	return best
