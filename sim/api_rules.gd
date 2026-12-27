class_name ApiRules
extends RefCounted
## The commands of the API, and its requests and money in each hour. `ApiDesk` has the customers.
## Its event is `api_slow`: the API answered only `part` percent of its requests of the day.


## Why the API cannot open now, or an empty text.
static func api_problem(state: GameState) -> String:
	if not state.has_hall():
		return state._no_site(Site.HALL)
	var model: AiModel = state.live_model()
	if model == null:
		return "Release a model first. The API sells its answers."
	if roundf(model.quality) < ApiDesk.MIN_QUALITY:
		return "%s has the quality %d. Other companies want %d or more." % [
				model.name, roundi(model.quality), roundi(ApiDesk.MIN_QUALITY)]
	if not state.machines_in(Site.HALL).any(func(machine: Machine) -> bool: return machine.job == Machine.Job.SERVE):
		return "No PC in the hall serves users. Give one this job first."
	return ""


static func open_api(state: GameState) -> String:
	if state.api.is_open:
		return "The API is open."
	var problem: String = api_problem(state)
	if not problem.is_empty():
		return problem
	state.api.open(state._live_quality())
	return state._done()


## The customers go away after some days, and until then the API can open again for them.
static func close_api(state: GameState) -> String:
	if not state.api.is_open:
		return "The API is closed."
	state.api.is_open = false
	return state._done()


## The price for each million tokens.
static func set_api_price(state: GameState, value: float) -> String:
	if not state.has_hall():
		return state._no_site(Site.HALL)
	if not (is_finite(value) and value >= ApiDesk.PRICE_MIN and value <= ApiDesk.PRICE_MAX):
		return "The price must be a number from %s to %s." % [
			Money.text(ApiDesk.PRICE_MIN), Money.text(ApiDesk.PRICE_MAX)]
	state.api.price = value
	return state._done()


## The users of the API that the hall can serve now. The contracts work in the office first, and the hall
## holds the ones that do not fit there.
static func api_room(state: GameState) -> float:
	if state.live_model() == null or not state.has_hall():
		return 0.0
	state._read_rooms()
	return _api_room_now(state)


## The users of the API that the hall serves now.
static func api_users(state: GameState) -> float:
	return minf(state.api.demand(state.hour), api_room(state)) if state.api.is_open else 0.0


## The money of one hour with the requests of now. It changes with the hour of the day.
static func api_money_per_hour(state: GameState) -> float:
	return ApiDesk.income(api_users(state), state.api.price)


## The money of a full day and night with the customers, the price, and the servers of now.
static func api_money_per_day(state: GameState) -> float:
	if not state.api.is_open:
		return 0.0
	var rooms: PackedFloat64Array = api_rooms(state)
	var total: float = 0.0
	for of_day: int in ApiDesk.DAY:
		total += ApiDesk.income(minf(state.api.demand(of_day), rooms[of_day]), state.api.price)
	return total


## The users of the API that the hall can serve in each hour of a day. At night, some racks can train.
static func api_rooms(state: GameState) -> PackedFloat64Array:
	var rooms: PackedFloat64Array = PackedFloat64Array()
	rooms.resize(ApiDesk.DAY)
	rooms.fill(api_room(state))
	if state.shift_plan.shifts.any(func(one: ShiftPlan.Shift) -> bool: return one.run != null):
		var outlook: ShiftOutlook = ShiftOutlook.of(state)
		for of_day: int in ApiDesk.DAY:
			rooms[of_day] = outlook.api_room(of_day)
	return rooms


static func _api_room_now(state: GameState) -> float:
	var hall: float = state._capacity_in(Site.HALL)
	var others: float = 0.0
	for site: Site in state.sites:
		if site.has_racks() and site.id != Site.HALL:
			others += state._capacity_in(site.id)
	return hall - maxf(ContractRules._contract_users_now(state, others + hall) - others, 0.0)


static func _api_users_now(state: GameState) -> float:
	return minf(state.api.demand(state.hour), _api_room_now(state)) if state.api.is_open else 0.0


## One hour of the API: its requests, and their money.
static func _step_api(state: GameState) -> void:
	if not state.has_hall():
		return
	var room: float = 0.0
	if state.api.is_open and state.live_model() != null:
		room = _api_room_now(state)
	var answered: float = minf(state.api.demand(state.hour), room)
	var money: float = ApiDesk.income(answered, state.api.price)
	state.api.record(state.hour, answered, room, money)
	if money > 0.0:
		state._pay("api", money)


static func _end_api_day(state: GameState) -> void:
	if state.api.is_open or state.api.reach > 0.0:
		var part: float = state.api.answered()
		if state.api.end_day(state._live_quality(), state.effect("api_demand")):
			state._events.append({"type": "api_slow", "part": roundi(part * 100.0)})
