class_name HallPlayer
extends OfficePlayer
## Plays the hall after an office game. The office and the garage go on. It uses only the commands of
## `GameState`, and it looks at the game one time each day.

## What a player does in the hall: the group of its cards, the work of its servers, and the `without` list of
## the things that it never does. `careless` looks at the game only sometimes and reads no warning.
const STYLES: Dictionary[String, Dictionary] = {
	"consumer_serve": {"cards": "consumer", "work": "serve"},
	"consumer_group": {"cards": "consumer", "work": "group"},
	"consumer_shift": {"cards": "consumer", "work": "shift"},
	"workstation_serve": {"cards": "workstation", "work": "serve"},
	"workstation_group": {"cards": "workstation", "work": "group"},
	"workstation_shift": {"cards": "workstation", "work": "shift"},
	"server_serve": {"cards": "server", "work": "serve"},
	"server_group": {"cards": "server", "work": "group"},
	"server_shift": {"cards": "server", "work": "shift"},
	"consumer_loan": {"cards": "consumer", "work": "group", "loan": true},
	"workstation_loan": {"cards": "workstation", "work": "group", "loan": true},
	"server_loan": {"cards": "server", "work": "group", "loan": true},
	"server_shift_loan": {"cards": "server", "work": "shift", "loan": true},
	"largest_model": {"cards": "server", "work": "group", "largest": true},
	"no_contracts": {"cards": "server", "work": "group", "without": ["contracts"]},
	"careless": {"cards": "consumer", "work": "serve", "loan": true, "careless": true},
}
const HALL_SIZES: Array[float] = [0.1, 0.15, 0.2, 0.3, 0.45, 0.6, 0.85, 1.2, 1.7, 2.4, 3.4, 4.8, 6.8, 9.6, 13.6]
const HALL_TOKENS: Array[float] = [20.0, 35.0, 50.0, 80.0, 120.0, 170.0, 240.0, 330.0, 390.0]
const STEPS: Array[int] = [1, 8, 16, 24, 32]
const DAY_GOALS: Array[float] = [3000.0, 5000.0, 10000.0]
## A new model must earn this many times as much as the old one.
const MODEL_GAIN: float = 1.08
## The drives of a server for a style that trains, in GB.
const DRIVE_GB: float = 8000.0
const HALL_RESERVE: float = 2500.0
## A plan must pay for itself in this many days, and a full hall changes its servers for this.
const HALL_PATIENCE: float = 330.0
const CARELESS_DAYS: int = 6
## The player reads the shop again after this many days.
const SEARCH_DAYS: int = 7
## The speed of the switch from this many servers, for a style that trains.
const SWITCHES: Dictionary[int, int] = {8: 100, 3: 10}
const LOOKS: Array[int] = [30, 60, 90, 120, 180, 240, 300, 360, 400]

var style: Dictionary = {}
var style_name: String = ""

var _hall_start: int = 0
var _search: ServerSearch = null
var _search_day: int = 0


func _init(game: GameState, name: String) -> void:
	super(game, "all")
	style_name = name
	style = STYLES[name]
	_without = style.get("without", []).duplicate()
	log = {
		"plan": name, "servers": {}, "profit": {}, "worth": {}, "first": {}, "day_goal": {}, "goals": {}, "money": {},
		"signed": 0, "left": 0, "done": 0, "offers": 0, "faults": 0, "cuts": 0, "trips": 0, "leaks": 0, "penalties": 0.0,
		"dead_hours": 0, "best_quality": 0.0, "models": [], "cards": {}, "works": {}, "spent": {}, "late": 0,
		"hall_day": today(), "least_cash": INF, "contracts_down": 0,
	}


func _on_happened(event: Dictionary) -> void:
	super(event)
	match event["type"]:
		"water_leak":
			log["leaks"] += 1
		"loan_late":
			log["late"] += 1
		"contract_down":
			log["contracts_down"] += 1
		"power_work_done":
			log["works"][event["work"]] = today() - _hall_start
		"training_done":
			var model: AiModel = state.find_model(event["model_id"])
			(log["models"] as Array).append([today() - _hall_start, model.params_b, model.tokens_b, snappedf(model.quality, 0.1)])


## Plays this many days from the day of the move. The company must have the money for it.
func play(days: int) -> void:
	_start = today()
	_hall_start = _start
	log["start_cash"] = roundi(state.cash)
	log["start_profit"] = roundi(state.daily_profit())
	must(state.rent_hall())
	for day: int in days:
		if not is_careless() or day % CARELESS_DAYS == 0:
			_decide()
		for hour: int in 24:
			for machine: Machine in state.machines:
				log["dead_hours"] += int(not machine.dead_part.is_empty())
			state.step_hour()
		_look(day + 1)
	for kind: String in Ledger.KINDS:
		var sum: float = 0.0
		for day: int in range(today() - 30, today()):
			sum += state.ledger.day_total(day, kind)
		log["money"][kind] = roundi(sum / 30.0)
	for machine: Machine in _hall():
		var cards: Array[Part] = machine.build.parts_in("gpu")
		var key: String = "%dx %s" % [cards.size(), cards[0].id]
		log["cards"][key] = log["cards"].get(key, 0) + 1
	log["best_quality"] = snappedf(state._live_quality(), 0.1)
	log["live_size"] = 0.0 if state.live_model() == null else state.live_model().params_b
	log["reach"] = roundi(state.api.reach)
	log["price"] = snappedf(state.api.price / maxf(ApiDesk.market_price(state._live_quality()), 0.01), 0.01)
	log["problems"] = problems


func _look(day: int) -> void:
	var count: int = _hall().size()
	log["least_cash"] = minf(log["least_cash"], roundf(state.cash))
	for step: int in STEPS:
		if count >= step and not log["first"].has(str(step)):
			log["first"][str(step)] = day
	var profit: float = state.daily_profit()
	for goal: float in DAY_GOALS:
		if profit >= goal and not log["day_goal"].has(str(roundi(goal))):
			log["day_goal"][str(roundi(goal))] = day
	if LOOKS.has(day):
		log["servers"][str(day)] = count
		log["profit"][str(day)] = roundi(profit)
		log["worth"][str(day)] = roundi(worth())


## The cash and what the machines bring in the shop, minus the debt.
func worth() -> float:
	var sum: float = state.cash - state.bank.debt
	for machine: Machine in state.machines:
		sum += state.machine_value(machine)
	return sum


func is_careless() -> bool:
	return style.get("careless", false)


func _hall() -> Array[Machine]:
	return state.machines_in(Site.HALL)


func _decide() -> void:
	var hall: Site = state.find_site(Site.HALL)
	if not state.breaker_on:
		must(state.reset_breaker())
	for site: Site in [state.find_site(Site.OFFICE), hall]:
		for number: int in range(0, site.racks.size() + 1):
			if not site.is_cut() and not (site.breaker_on if number == 0 else site.rack(number).breaker_on):
				must(state.reset_breaker(site.id, number))
	_clean()
	_repair(state.find_site(Site.OFFICE))
	_repair_hall()
	_hire()
	if style.get("loan", false) and state.bank.is_offered and not log.has("loan"):
		var most: float = state.loan_most()
		if most >= 50000.0 and must(state.take_loan(most)):
			log["loan"] = most
	_release()
	_sign()
	_grow(hall)
	_give_jobs()
	_train()
	_give_hall_jobs()
	_train_hall()
	_sell_api()


## One day of a hall that stays as it is: the work and the API. The technicians do the repairs.
func keep() -> void:
	_sign()
	_give_jobs()
	_give_hall_jobs()
	_sell_api()


## Orders this many of the servers that are the best ones for this player today.
func buy_servers(count: int) -> void:
	var best: Dictionary = _wanted_server()
	if not best.is_empty():
		_order(_plan_of(best["server"]["ids"]), count, best["server"]["price"])


func _repair_hall() -> void:
	var wanted: Dictionary[String, int] = {}
	for machine: Machine in _hall():
		if machine.dead_part.is_empty():
			continue
		if state.inventory.has(machine.dead_part):
			must(state.swap_part(machine.id))
		else:
			wanted[machine.dead_part] = wanted.get(machine.dead_part, 0) + 1
	for id: String in wanted:
		while state.ordered_count(id) < wanted[id] and state.buy_problem(id).is_empty():
			must(state.buy(id))
	if is_careless() or not does("spares") or _hall().size() < 8 or state.cash < 10000.0:
		return
	# One spare part of each cheap kind that can die.
	var known: Dictionary[String, bool] = {}
	for machine: Machine in _hall():
		for part: Part in machine.build.all_parts():
			if not known.has(part.id) and FaultBook.WEIGHTS.has(part.type) and part.price < 1000.0:
				known[part.id] = true
				if not state.inventory.has(part.id) and state.ordered_count(part.id) == 0:
					must(state.buy(part.id))


func _hire() -> void:
	super()
	if does("night") and not is_careless() and state.person(Staff.NIGHT) == null and _hall().size() >= 16:
		must(state.hire(Staff.NIGHT))


# The servers

## The dollars of a day that a server with these values brings with the company of now, after its electricity.
func _gain(work: float, bandwidth: float, watts: float) -> float:
	var draw: float = HallPower.WATER_DRAW if state.hall_power().has_water else Site.COOLING_DRAW
	var power: float = 24.0 * Market.electricity(watts * (1.0 + draw))
	var gain: float = 24.0 * Market.rent(work)
	var model: AiModel = state.live_model()
	if model != null and roundf(model.quality) >= ApiDesk.MIN_QUALITY:
		# The room for the API that the hall needs soon and does not have now.
		var room: float = 0.0
		for machine: Machine in _hall():
			room += Market.capacity(machine.bandwidth_gbs, model.params_b)
		var free: float = minf(ApiDesk.goal(model.quality, ApiDesk.market_price(model.quality)), state.api.reach * 1.5 + 300.0) - room
		var users: float = minf(Market.capacity(bandwidth, model.params_b), maxf(free, 0.0)) * ApiDesk.MIDDLE
		gain = maxf(gain, ApiDesk.income(users, ApiDesk.market_price(model.quality)) * 24.0)
	return gain - power


## The server that this player buys today, or an empty dictionary. There are 32 places only, so of all that
## pay for themselves nearly as fast, it is the one with the most money.
func _wanted_server() -> Dictionary:
	var drives: float = 500.0 if style["work"] == "serve" else DRIVE_GB
	if _search == null or today() >= _search_day + SEARCH_DAYS:
		_search = ServerSearch.on(state.iso_date(), state.catalog, style["cards"], drives)
		_search_day = today()
	var least: float = INF
	var good: Array[Dictionary] = []
	for one: Dictionary in _search.servers:
		if not is_careless() and one["watts"] * float(SiteKind.HALL_RACK_PLACES) > SiteKind.HALL_RACK_LIMIT_W:
			continue
		var gain: float = _gain(one["work"], one["bandwidth"], one["watts"])
		if gain <= 0.0:
			continue
		var days: float = one["price"] / gain
		least = minf(least, days)
		good.append({"server": one, "gain": gain, "days": days})
	var best: Dictionary = {}
	for one: Dictionary in good:
		if one["days"] <= minf(least * 1.6, HALL_PATIENCE) and (best.is_empty() or one["gain"] > best["gain"]):
			best = one
	return best


func _grow(hall: Site) -> void:
	_cool(hall)
	_protect(hall)
	if style["work"] != "serve":
		_buy_switch(hall)
	var best: Dictionary = _wanted_server()
	if best.is_empty():
		return
	var count: int = _hall().size() + state.plan_book.waiting()
	if count >= SiteKind.HALL_RACKS * SiteKind.HALL_RACK_PLACES:
		_renew(best)
		return
	var price: float = best["server"]["price"]
	if state.free_places().is_empty():
		# A new rack has its own rent.
		if best["gain"] * float(SiteKind.HALL_RACK_PLACES) <= hall.kind.rack_rent_per_day:
			return
		if state.cash < price + hall.rack_price() + _reserve():
			return
		if hall.racks.size() >= SiteKind.HALL_RACKS or not must(state.buy_rack(Site.HALL)):
			return
	var plan: ServerPlan = _plan_of(best["server"]["ids"])
	var number: int = mini(floori((state.cash - _reserve()) / price), state.free_places().size())
	if number < 1 or plan == null or not is_careless() and not _has_power(hall, plan, number):
		return
	_order(plan, number, price)


## Servers that train together need a fast switch.
func _buy_switch(hall: Site) -> void:
	for count: int in SWITCHES:
		var gbit: int = SWITCHES[count]
		if _hall().size() >= count and hall.switch_gb < gbit and state.cash > hall.switch_price(gbit) + _reserve():
			must(state.buy_switch(gbit, Site.HALL))
			return


func _order(plan: ServerPlan, number: int, price: float) -> void:
	if must(state.order_copies(plan.id, number)):
		log["spent"]["servers"] = log["spent"].get("servers", 0.0) + price * float(number)


func _reserve() -> float:
	return HALL_RESERVE + (state.bank.payment if state.bank.has_loan() else 0.0)


func _plan_of(ids: Array[String]) -> ServerPlan:
	var plan: ServerPlan = state.plan_book.find_parts(ids)
	if plan != null:
		return plan
	if state.plan_book.plans.size() >= PlanBook.MAX_PLANS:
		must(state.delete_plan(state.plan_book.plans[0].id))
	must(state.save_plan(GaragePlayer.build_of(ids, state.catalog), state.plan_book.free_name("Plan")))
	return state.plan_book.find_parts(ids)


## True if the hall has the power for the order. If not, the player orders the work that is missing.
func _has_power(hall: Site, plan: ServerPlan, number: int) -> bool:
	var after: PlanFacts.Outlook = PlanFacts.outlook(state, plan, number)
	if after.hall_watts <= after.hall_limit_w * 0.98:
		return true
	var power: HallPower = hall.power
	if not power.works.is_empty():
		return false
	var work: String = HallPower.CONTRACT
	if does("water") and not power.has_water:
		work = HallPower.WATER
	if state.power_work_problem(work).is_empty() and state.cash > HallPower.PRICES[work] + _reserve():
		must(state.order_power_work(work))
	return false


func _cool(hall: Site) -> void:
	if is_careless() or hall.power.has_water:
		return
	for number: int in range(1, hall.racks.size() + 1):
		if not hall.rack(number).has_cooling and state.rack_watts(number, Site.HALL) > 3000.0 \
				and state.cash > Site.COOLING_PRICE + _reserve():
			must(state.buy_cooling(number, Site.HALL))


## The UPS, the second line, and the generator, each one from the number of servers at which it is right.
func _protect(hall: Site) -> void:
	if is_careless():
		return
	var count: int = _hall().size()
	for number: int in range(1, hall.racks.size() + 1):
		if does("ups") and not hall.rack(number).has_ups and count >= number * SiteKind.HALL_RACK_PLACES \
				and state.cash > Site.UPS_PRICE + _reserve():
			must(state.buy_ups(number, Site.HALL))
	for one: Array in [[HallPower.LINE, 12], [HallPower.GENERATOR, 24]]:
		if does(one[0]) and count >= one[1] and state.power_work_problem(one[0]).is_empty() \
				and state.cash > HallPower.PRICES[one[0]] + _reserve():
			must(state.order_power_work(one[0]))


## A full hall changes its weakest servers for better ones, one at a time, if this pays.
func _renew(best: Dictionary) -> void:
	if is_careless() or state.plan_book.waiting() > 0 or not does("renew"):
		return
	var worst: Machine = null
	var least: float = INF
	for machine: Machine in _hall():
		if not machine.dead_part.is_empty() or machine.job == Machine.Job.TRAIN:
			continue
		var gain: float = _gain(machine.work_tflops(), machine.bandwidth_gbs, machine.load_watts)
		if gain < least:
			worst = machine
			least = gain
	if worst == null:
		return
	var price: float = best["server"]["price"]
	var more: float = _value(best["server"]) - _value({"work": worst.work_tflops(), "bandwidth": worst.bandwidth_gbs, "watts": worst.load_watts})
	if more <= 0.0 or (price - state.machine_value(worst)) / more > HALL_PATIENCE \
			or state.cash + state.machine_value(worst) < price + _reserve():
		return
	var plan: ServerPlan = _plan_of(best["server"]["ids"])
	if plan == null:
		return
	var after: float = state.full_hall_watts() + (best["server"]["watts"] - worst.load_watts) * 1.4
	if after > state.power_limit(Site.HALL) * 0.98:
		_has_power(state.find_site(Site.HALL), plan, 1)
		return
	if worst.job != Machine.Job.IDLE:
		must(state.stop(worst.id))
	if must(state.sell_machine(worst.id)):
		log["renewed"] = log.get("renewed", 0) + 1
		_order(plan, 1, price)


## What a server is worth in a day in a hall with no free places: the mean of the API and of the rent.
func _value(server: Dictionary) -> float:
	var model: AiModel = state.live_model()
	var rent: float = 24.0 * Market.rent(server["work"])
	var api: float = 0.0
	if model != null and state.api.is_open and state.api_room() < state.api.reach * 1.1:
		api = 24.0 * ApiDesk.income(Market.capacity(server["bandwidth"], model.params_b) * ApiDesk.MIDDLE, state.api.price)
	return maxf(rent, api) - 24.0 * Market.electricity(server["watts"] * 1.2)


# The models

## The dollars of a day that a model brings with all PCs of the racks: the contracts, the API, and the subscribers.
func _worth_of(size: float, quality: float) -> float:
	var bandwidth: float = 0.0
	for machine: Machine in state.machines:
		if machine.site_id != Site.GARAGE and machine.has_card():
			bandwidth += machine.bandwidth_gbs
	var room: float = Market.capacity(bandwidth, size) * 0.85
	var market: float = ApiDesk.market_price(quality)
	var low: float = 24.0 * ApiDesk.income(1.0, market)
	var held: float = minf(room, float(state.promised_users()))
	var api: float = 0.0
	if quality >= ApiDesk.MIN_QUALITY:
		api = minf((room - held) * 0.85, minf(ApiDesk.goal(quality, market), maxf(state.api.reach, 300.0) * 1.6) * ApiDesk.MIDDLE)
	var rest: float = minf(maxf(room - held - api, 0.0), Market.target_users(quality, Market.fair_price(quality)))
	return (held + api) * low + rest * Market.fair_price(quality) / 30.0


func _model_worth(model: AiModel) -> float:
	return model.quality if style.get("largest", false) or is_careless() else _worth_of(model.params_b, roundf(model.quality))


func _release() -> void:
	var best: AiModel = null
	for model: AiModel in state.models:
		if (best == null or _model_worth(model) > _model_worth(best)) \
				and (model.id == state.live_model_id or state.release_problem(model.id).is_empty()):
			best = model
	if best == null or best.id == state.live_model_id:
		return
	if state.live_model() != null and _model_worth(best) < _model_worth(state.live_model()) * 1.02:
		return
	if must(state.release(best.id)):
		must(state.set_price(state.fair_price()))


## The best run for these machines, as (size, tokens), or zero.
func _best_run(team: Array[int], hours_of_day: float) -> Vector2:
	var most: float = INF
	var memory: float = INF
	for id: int in team:
		var machine: Machine = state.find_machine(id)
		most = minf(most, machine.most_tokens_b())
		memory = minf(memory, machine.usable_memory_gb())
	var speed: float = state.team_tflops(team) * 0.97
	var least: float = 0.0
	for model: AiModel in state.models:
		least = maxf(least, _model_worth(model))
	for run: TrainingRun in state.runs + state.shift_plan.waiting_runs(state):
		var made: AiModel = AiModel.new()
		made.params_b = run.model.params_b
		made.quality = ModelMath.quality(run.final_loss())
		least = maxf(least, _model_worth(made))
	least *= MODEL_GAIN if not style.get("largest", false) else 1.03
	var best: Vector2 = Vector2.ZERO
	for size: float in HALL_SIZES:
		if ModelMath.train_memory_gb(size) > memory:
			continue
		var tokens_list: Array[float] = HALL_TOKENS.duplicate()
		tokens_list.append(floorf(most))
		for tokens: float in tokens_list:
			if tokens > most or tokens <= 0.0 or ModelMath.train_hours(size, tokens, speed) > RUN_DAYS * hours_of_day:
				continue
			var made: AiModel = AiModel.new()
			made.params_b = size
			made.quality = ModelMath.quality(ModelMath.loss(size, tokens, 1.0))
			var worth_now: float = _model_worth(made)
			# A company with a contract cannot release a weaker model.
			if worth_now > least and roundf(made.quality) >= _promised_quality():
				least = worth_now
				best = Vector2(size, tokens)
	return best


func _promised_quality() -> float:
	var most: float = 0.0
	for one: Contract in state.signed_contracts():
		most = maxf(most, float(one.quality))
	return most


## The PCs of the office that are free or rented train together, as in the office alone.
func _train() -> void:
	if not does("training"):
		return
	var team: Array[int] = []
	for machine: Machine in _mine():
		if machine.job == Machine.Job.TRAIN:
			return
		if machine.job != Machine.Job.SERVE and machine.dead_part.is_empty() and state.has_power(machine):
			team.append(machine.id)
	_start_run(team)


func _start_run(team: Array[int]) -> void:
	if team.is_empty():
		return
	var run: Vector2 = _best_run(team, 24.0)
	if run == Vector2.ZERO:
		return
	for id: int in team:
		if state.find_machine(id).job != Machine.Job.IDLE:
			must(state.stop(id))
	must(state.start_training(team[0], "Model %d" % (state.models.size() + state.runs.size()), run.x, run.y, team.slice(1)))


## The servers of the hall that train together in the style `group`: one of four.
func _trainers() -> Array[Machine]:
	var found: Array[Machine] = []
	if style["work"] != "group" or _hall().size() < 2:
		return found
	var all: Array[Machine] = _hall().filter(func(machine: Machine) -> bool: return machine.most_tokens_b() > 20.0)
	return all.slice(0, maxi(ceili(float(_hall().size()) / 4.0), 1))


func _train_hall() -> void:
	if style["work"] == "group":
		var team: Array[int] = []
		for machine: Machine in _trainers():
			if machine.job == Machine.Job.TRAIN:
				return
			if machine.dead_part.is_empty() and state.has_power(machine):
				team.append(machine.id)
		_start_run(team)
	elif style["work"] == "shift" and state.live_model() != null:
		# One rack of four has a shift, and two of them in a hall with more than half of its servers.
		for number: int in range(1, 3 if _hall().size() >= 16 else 2):
			if ShiftPlan.servers(state, number).size() < SiteKind.HALL_RACK_PLACES:
				continue
			if state.shift_plan.find(number) == null:
				for machine: Machine in ShiftPlan.servers(state, number):
					if machine.job == Machine.Job.RENT:
						must(state.stop(machine.id))
				must(state.start_shift(number))
			if state.shift_plan.find(number).run != null:
				continue
			var team: Array[int] = state.shift_plan.crew(state, number, 0.1, 1.0)
			if team.is_empty():
				continue
			var run: Vector2 = _best_run(team, float(ShiftPlan.night_hours()))
			if run != Vector2.ZERO:
				must(state.start_night_training(number, "Night %d" % state.models.size(), run.x, run.y))


# The work

## The hall serves the contracts that the office cannot hold, and the API. The other servers earn rent.
func _give_hall_jobs() -> void:
	if state.live_model() == null:
		_rent_all()
		return
	var office: float = 0.0
	for machine: Machine in _mine():
		if machine.job == Machine.Job.SERVE and machine.is_on:
			office += _users_of(machine)
	var need: float = maxf(float(state.promised_users()) - office, 0.0) * 1.1 + maxf(state.api.reach, 300.0) * 1.15
	var trainers: Array[Machine] = _trainers()
	var room: float = 0.0
	# The last servers of the hall come first, because the first ones train.
	var all: Array[Machine] = _hall()
	all.reverse()
	for machine: Machine in all:
		if not machine.dead_part.is_empty() or not state.has_power(machine):
			continue
		var is_trainer: bool = trainers.has(machine)
		if machine.job == Machine.Job.TRAIN:
			continue
		if state.shift_plan.find(machine.rack) != null:
			room += _users_of(machine)
			continue
		var fits: bool = state.fit_problem(state.live_model(), machine).is_empty()
		var wants: Machine.Job = Machine.Job.SERVE if room < need and fits and not is_trainer else Machine.Job.RENT
		if wants == Machine.Job.SERVE:
			room += _users_of(machine)
		if machine.job == wants:
			continue
		if machine.job != Machine.Job.IDLE:
			must(state.stop(machine.id))
		must(state.serve(machine.id) if wants == Machine.Job.SERVE else state.rent_out(machine.id))


func _rent_all() -> void:
	for machine: Machine in _hall():
		if machine.job == Machine.Job.IDLE and state.rent_problem(machine.id).is_empty():
			must(state.rent_out(machine.id))


## The player signs a contract if the racks can hold it with one server more, in the day and at night.
func _sign() -> void:
	if not does("contracts") or state.live_model() == null:
		return
	for one: Contract in state.offers():
		if not state.sign_problem(one.id).is_empty():
			continue
		var room: float = 0.0
		var largest: float = 0.0
		for machine: Machine in _mine() + _hall():
			if _trainers().has(machine) or state.shift_plan.find(machine.rack) != null and machine.site_id == Site.HALL \
					or not state.fit_problem(state.live_model(), machine).is_empty():
				continue
			room += _users_of(machine)
			largest = maxf(largest, _users_of(machine))
		if (is_careless() or room - largest >= float(state.promised_users() + one.users)) and must(state.sign_contract(one.id)):
			log["signed"] += 1


## A hall with much free room asks a low price, so that customers come. A full hall asks a high one.
func _sell_api() -> void:
	if not state.api.is_open:
		if not state.api_problem().is_empty():
			return
		must(state.open_api())
	var market: float = ApiDesk.market_price(state._live_quality())
	if is_careless():
		must(state.set_api_price(market * 1.6))
		return
	var room: float = state.api_room()
	var peak: float = maxf(state.api.reach, 1.0)
	var part: float = 1.0
	if room > peak * 2.0:
		part = 0.75
	elif room > peak * 1.3:
		part = 0.9
	elif room < peak:
		part = 1.0 + minf((peak / maxf(room, 1.0) - 1.0) * 0.5, 0.4)
	must(state.set_api_price(market * part))
