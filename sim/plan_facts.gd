class_name PlanFacts
extends RefCounted
## What one copy of a server plan costs, draws, and earns in the hall of now. Each number comes from the
## function that the game itself uses for it, so a real copy gives the same one.

## The price of the parts on this day with the fee of the builder.
var price: float = 0.0
var watts: float = 0.0
var memory_gb: float = 0.0
## The speed of the copy at its own heat, in the hall as it is now with this copy in it. From 0.5 to 1.
var speed: float = 1.0
var work_tflops: float = 0.0
## What limits this server, in full sentences. Empty if nothing does.
var weak_points: Array[String] = []
## The profit of a day after the electricity, for a copy that somebody rents.
var rent_day: float = 0.0
## The new users that a copy can serve, and the profit of a day after the electricity. Both are 0 if
## `serve_note` says why there is no number.
var serve_users: float = 0.0
var serve_day: float = 0.0
var serve_note: String = ""
## The profit of a day after the electricity, for a copy that answers the requests of the API that get no
## answer now. 0 if `api_note` says why there is no number.
var api_day: float = 0.0
var api_note: String = ""


## Null if the game does not have a part of the plan, or if the company has no hall.
static func of(state: GameState, plan: ServerPlan) -> PlanFacts:
	var hall: Site = state.find_site(Site.HALL)
	var copy: Machine = state.sample_of(plan)
	if hall == null or copy == null:
		return null
	var facts: PlanFacts = PlanFacts.new()
	facts.price = PlanBook.copy_price(copy.build)
	facts.watts = copy.load_watts
	facts.memory_gb = copy.memory_gb
	facts.work_tflops = copy.work_tflops()
	var now: float = state.rack_watts(0, Site.HALL)
	var room_c: float = state.site_temperature(hall, now + copy.load_watts)
	facts.speed = RoomPower.speed_factor(copy.busy_temperature(room_c))
	facts._find_weak_points(state, copy)
	if copy.load_watts > copy.supply_watts:
		facts.serve_note = "It turns off at work, so it earns nothing."
		facts.api_note = facts.serve_note
		return facts
	var power: float = 24.0 * state.electricity(
			copy.load_watts + hall.cooling_watts(now + copy.load_watts) - hall.cooling_watts(now))
	facts.rent_day = 24.0 * Market.rent(facts.work_tflops * facts.speed) - power
	facts._read_serving(state, copy, power)
	facts._read_api(state, copy, power)
	return facts


func _find_weak_points(state: GameState, copy: Machine) -> void:
	for issue: BuildIssue in BenchTest.run(copy.build, state.temperature(Site.HALL), state.heat_change(Site.HALL),
			state.machine_cut(Site.HALL)):
		weak_points.append(issue.message)
	if copy.fed_tflops < copy.speed_tflops:
		weak_points.append("The processor feeds %d percent of the cards." % floori(100.0 * copy.fed_tflops / copy.speed_tflops))
	if copy.usable_memory_gb() < copy.memory_gb:
		weak_points.append("The PC memory opens %d of the %d GB on the cards." % [floori(copy.usable_memory_gb()), roundi(copy.memory_gb)])


func _read_serving(state: GameState, copy: Machine, power: float) -> void:
	var model: AiModel = state.live_model()
	if model == null:
		serve_note = "No model is live, so there is no number."
		return
	serve_note = state.fit_problem(model, copy)
	if not serve_note.is_empty():
		return
	# The requests of the API change with the hour, and this number must not. So they are not in it.
	# The servers that train at night are not in it too, because they serve in the day.
	var room: float = state.capacity() + state.api_users() + ShiftOutlook.missing_now(state)
	var free: float = minf(state.target_users(), state.line_users()) - maxf(room, 0.0)
	if free < 1.0:
		serve_note = "The PCs of now can serve each user of %s who comes." % model.name if state.target_users() <= state.line_users() \
				else "The internet line is full, so one more server gets no users."
		return
	serve_users = minf(Market.capacity(copy.bandwidth_gbs * speed, model.work_b()), free)
	serve_day = 24.0 * Market.income(serve_users, state.price) - power


func _read_api(state: GameState, copy: Machine, power: float) -> void:
	var model: AiModel = state.live_model()
	api_note = "The API is closed." if not state.api.is_open else ""
	if api_note.is_empty():
		api_note = "No model is live, so there is no number." if model == null else state.fit_problem(model, copy)
	if not api_note.is_empty():
		return
	var rooms: PackedFloat64Array = state.api_rooms()
	var more: float = Market.capacity(copy.bandwidth_gbs * speed, model.work_b())
	var money: float = 0.0
	for hour: int in ApiDesk.DAY:
		var open_requests: float = maxf(state.api.demand(hour) - rooms[hour], 0.0)
		money += ApiDesk.income(minf(open_requests, more), state.api.price)
	if money <= 0.0:
		api_note = "Each request of the API gets an answer now."
		return
	api_day = money - power


## The hall after an order, when each server in it works under full load.
class Outlook:
	var price: float = 0.0
	## The hour of the delivery.
	var hour: int = 0
	## The racks that get a copy, and the watts of each of them.
	var racks: Array[int] = []
	var rack_watts: Array[float] = []
	var rack_limit_w: float = 0.0
	## The watts of the hall with its cooling.
	var hall_watts: float = 0.0
	var hall_limit_w: float = 0.0
	## What goes wrong when all of them work. These do not stop an order.
	var warnings: Array[String] = []


## What the hall is like after an order of `count` copies, with the orders that are on their way. Null if
## `of` is null. A count that is too large for the free places gives the values for those places only.
static func outlook(state: GameState, plan: ServerPlan, count: int) -> Outlook:
	var hall: Site = state.find_site(Site.HALL)
	var copy: Machine = state.sample_of(plan)
	if hall == null or copy == null:
		return null
	var made: Outlook = Outlook.new()
	made.price = PlanBook.copy_price(copy.build) * float(count)
	made.hour = PlanBook.delivery_hour(state.hour)
	made.rack_limit_w = hall.kind.rack_limit_w
	made.hall_limit_w = hall.limit_w()
	var watts: PackedFloat64Array = PackedFloat64Array()
	watts.resize(hall.racks.size())
	for machine: Machine in state.machines_in(Site.HALL):
		watts[machine.rack - 1] += machine.load_watts
	for order: CopyOrder in state.plan_book.orders:
		var each: float = MachineRules._build_from(order.part_ids, state.catalog).load_watts()
		for place: Vector2i in order.places:
			watts[place.x - 1] += each
	for place: Vector2i in state.free_places().slice(0, maxi(count, 0)):
		watts[place.x - 1] += copy.load_watts
		if not made.racks.has(place.x):
			made.racks.append(place.x)
	var total: float = 0.0
	for of_rack: float in watts:
		total += of_rack
	made.hall_watts = total + hall.cooling_watts(total)
	for number: int in made.racks:
		made.rack_watts.append(watts[number - 1])
		if watts[number - 1] > made.rack_limit_w:
			made.warnings.append("Rack %d trips its breaker when all its servers work." % number)
	if made.hall_watts > made.hall_limit_w:
		made.warnings.append("The main breaker of the hall trips when all servers work." \
				+ ("" if hall.power.contract_w >= HallPower.MOST_W else " The program Power has a larger contract."))
	var hot_c: float = copy.busy_temperature(state.site_temperature(hall, total))
	if hot_c > RoomPower.HOT_C:
		made.warnings.append("The hall gets %s when all servers work, and the copies slow down to %d percent. Buy a cooling unit." % [
			Units.heat(ceilf(state.site_temperature(hall, total))), floori(100.0 * RoomPower.speed_factor(hot_c))])
	return made
