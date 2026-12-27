class_name ContractRules
extends RefCounted
## The contracts with companies: the offers, the signature, and the money of each hour.
## Its events are:
## `contract_offer`: `customer` as a key, `users`, `quality`. `contract_down`: `customer`, `free` as
## the free hours of this month. `contract_penalty`: `customer`, `cost` of each hour, one time in a
## month. `contract_left` and `contract_done`: `customer`.


# ---------------------------------------------------------------- the contracts

static func offers(state: GameState) -> Array[Contract]:
	return state.contracts.filter(func(one: Contract) -> bool: return one.start == 0)


## The contracts with a signature, also before their service starts.
static func signed_contracts(state: GameState) -> Array[Contract]:
	return state.contracts.filter(func(one: Contract) -> bool: return one.start > 0)


## Null if there is none.
static func find_contract(state: GameState, id: int) -> Contract:
	for one: Contract in state.contracts:
		if one.id == id:
			return one
	return null


## The users of all contracts with a signature.
static func promised_users(state: GameState) -> int:
	var total: int = 0
	for one: Contract in signed_contracts(state):
		total += one.users
	return total


## The users that the PCs in the racks of the office and of the hall can serve now. A contract counts
## only these PCs.
static func office_capacity(state: GameState) -> float:
	if state.live_model() == null:
		return 0.0
	state._read_rooms()
	return state._racks_capacity()


## The money that the contracts bring or cost in one hour, as they are now.
static func contract_money_per_hour(state: GameState) -> float:
	var total: float = 0.0
	for one: Contract in state.contracts:
		if one.is_running(state.hour):
			total += contract_pay(state, one) if not one.is_down else one.money_now()
	return total


## The money that this contract, or this offer, pays for one hour with the live model.
static func contract_pay(state: GameState, one: Contract) -> float:
	return one.pay_per_hour(state._live_quality()) * state.effect("contract_pay")


## Why the player cannot sign this offer, or an empty text.
static func sign_problem(state: GameState, id: int) -> String:
	var one: Contract = find_contract(state, id)
	if one == null or one.start > 0:
		return "There is no offer with the number %d." % id
	var model: AiModel = state.live_model()
	if model == null:
		return "The company wants a model that is on sale. Release one first."
	if roundf(model.quality) < float(one.quality):
		return "The company wants the quality %d. %s has %d." % [one.quality, model.name, roundi(model.quality)]
	return ""


## The service starts some days later, so the player has time to get the PCs ready.
static func sign_contract(state: GameState, id: int) -> String:
	var problem: String = sign_problem(state, id)
	if not problem.is_empty():
		return problem
	var one: Contract = find_contract(state, id)
	one.until = 0
	one.start = ShopRules._next_morning(state) + (ContractBook.SETUP_DAYS - 1) * 24
	one.end = one.start + Contract.TERM_DAYS * 24
	return state._done()


static func decline_contract(state: GameState, id: int) -> String:
	var one: Contract = find_contract(state, id)
	if one == null or one.start > 0:
		return "There is no offer with the number %d." % id
	state.contracts.erase(one)
	return state._done()


static func _offer_contract(state: GameState) -> void:
	for one: Contract in offers(state):
		if one.until > 0 and state.hour >= one.until:
			state.contracts.erase(one)
	if not state.has_office() or state.hour < state._next_offer:
		return
	var best: float = 0.0
	for model: AiModel in state.models:
		best = maxf(best, roundf(model.quality))
	var made: Contract = ContractBook.offer(state.rng.seed, state._offer_count, best)
	made.id = state._take_id()
	made.until = 0 if state._offer_count == 0 else state.hour + ContractBook.OPEN_DAYS * 24
	state.contracts.append(made)
	state._next_offer = state.hour + ContractBook.days_to_next(state.rng.seed, state._offer_count, StaffRules._offer_days(state)) * 24
	state._offer_count += 1
	state._events.append({
		"type": "contract_offer", "customer": made.customer, "users": made.users, "quality": made.quality})


## The users of the contracts that the racks serve now. `room` is the answer of `_racks_capacity`. The
## contracts come in their order, and one that does not fit leaves its room to the next one.
static func _contract_users_now(state: GameState, room: float) -> float:
	var total: float = 0.0
	for one: Contract in state.contracts:
		if one.is_running(state.hour) and not one.is_down:
			total += float(one.users)
	return minf(total, room)


## One hour of all contracts: which ones are up, their money, and their end.
static func _step_contracts(state: GameState) -> void:
	if state.contracts.is_empty():
		return
	var room: float = 0.0 if state.live_model() == null else state._racks_capacity()
	for one: Contract in state.contracts.duplicate():
		if one.start == 0 or state.hour < one.start:
			continue
		if state.hour >= one.end:
			state.contracts.erase(one)
			state._events.append({"type": "contract_done", "customer": one.customer})
			continue
		if (state.hour - one.start) % Contract.MONTH == 0:
			one.down_hours = 0
		var was_down: bool = one.is_down
		one.is_down = float(one.users) > room
		if not one.is_down:
			room -= float(one.users)
			state._pay("contracts", contract_pay(state, one))
			continue
		one.down_hours += 1
		if not was_down and state.shift_plan.is_news(state, one):
			state._events.append({"type": "contract_down", "customer": one.customer, "free": one.free_hours()})
		if one.down_hours <= Contract.FREE_HOURS:
			continue
		state._pay("penalties", -one.penalty_per_hour())
		if one.down_hours == Contract.FREE_HOURS + 1:
			state._events.append({
				"type": "contract_penalty", "customer": one.customer, "cost": roundi(one.penalty_per_hour())})
		if one.down_hours >= Contract.LEAVE_HOURS:
			state.contracts.erase(one)
			state._events.append({"type": "contract_left", "customer": one.customer})
