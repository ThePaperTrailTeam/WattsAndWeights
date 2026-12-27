class_name PowerRules
extends RefCounted
## The breakers and the UPS of each place, and the commands for the power of the hall. `HallPower` has the works.
## Its events are:
## `breaker_tripped`: `watts`, `limit`. It is the breaker of the garage.
## `office_tripped`: `watts`, `limit`, `site`, and `rack`, which is 0 for the main breaker. It is a
## breaker of the office or of the hall, and `site` is the id of the place.
## `ups_empty`: `rack` and `site`.


## Above this many watts, the breaker of this place trips.
static func power_limit(state: GameState, site_id: String = Site.GARAGE) -> float:
	var site: Site = state.find_site(site_id)
	return (SiteKind.of(site_id).limit_w if site == null else site.limit_w()) + (state._equipment.limit_w if site_id == Site.GARAGE else 0.0)


## Turns the power on again. Each machine keeps the job that it had. `rack` is the number of a
## rack in the office, or 0 for the main breaker of the place.
static func reset_breaker(state: GameState, site_id: String = Site.GARAGE, rack: int = 0) -> String:
	var site: Site = state.find_site(site_id)
	if site == null:
		return state._no_site(site_id)
	var one: Site.Rack = site.rack(rack)
	if rack != 0 and one == null:
		return "The %s has no rack with the number %d." % [site.kind.title, rack]
	if one.breaker_on if one != null else site.breaker_on:
		return "The breaker is already on."
	_turn_on(state, site, rack)
	state.crew().did(Crew.BREAKER, state.hour)
	return state._done()


static func _turn_on(state: GameState, site: Site, rack: int) -> void:
	if site.rack(rack) != null:
		site.rack(rack).breaker_on = true
	else:
		site.breaker_on = true
	for machine: Machine in state.machines:
		if machine.site_id == site.id and (rack == 0 or machine.rack == rack):
			machine.is_on = state.has_power(machine)


## The power of the hall, or null with no hall.
static func hall_power(state: GameState) -> HallPower:
	return state.find_site(Site.HALL).power if state.has_hall() else null


## The contract, the second line, the plumber, and the fuel of one hour. The electricity is not in it.
static func hall_power_per_hour(state: GameState) -> float:
	var power: HallPower = hall_power(state)
	return 0.0 if power == null else power.fee_per_hour() + power.fuel_per_hour(state.power_watts(Site.HALL))


## Why the player cannot order this work of `HallPower.WORKS`, or an empty text.
static func power_work_problem(state: GameState, work: String) -> String:
	return hall_power(state).problem(work, state.cash) if state.has_hall() else state._no_site(Site.HALL)


## Orders one work for the power of the hall. It is ready at 08:00 after some days.
static func order_power_work(state: GameState, work: String) -> String:
	var problem: String = power_work_problem(state, work)
	if not problem.is_empty():
		return problem
	hall_power(state).works[work] = ShopRules._next_morning(state) + (HallPower.DAYS[work] - 1) * 24
	state._pay("items", -HallPower.PRICES[work])
	return state._done()


## The watts that the hall draws when each server in it works.
static func full_hall_watts(state: GameState) -> float:
	var watts: float = 0.0
	for machine: Machine in state.machines_in(Site.HALL):
		watts += machine.load_watts
	return hall_power(state).full_watts(watts, state.find_site(Site.HALL).air_watts()) if state.has_hall() else 0.0


## Why the contract of the hall cannot go down by one step, or an empty text.
static func lower_contract_problem(state: GameState) -> String:
	return hall_power(state).lower_problem(full_hall_watts(state)) if state.has_hall() else state._no_site(Site.HALL)


static func lower_contract(state: GameState) -> String:
	var problem: String = lower_contract_problem(state)
	if not problem.is_empty():
		return problem
	hall_power(state).contract_w -= HallPower.STEP_W
	return state._done()


## Why the player cannot give the second line of the hall back, or an empty text.
static func end_power_line_problem(state: GameState) -> String:
	if not state.has_hall():
		return state._no_site(Site.HALL)
	if not hall_power(state).has_line:
		return "The hall has one line."
	return "The second line carries the hall now." if hall_power(state).line_out_until > 0 else ""


static func end_power_line(state: GameState) -> String:
	var problem: String = end_power_line_problem(state)
	if not problem.is_empty():
		return problem
	hall_power(state).has_line = false
	return state._done()


## The watts of the PCs of each rack of a place. It reads each PC one time, because the step needs all racks.
static func _watts_of_racks(state: GameState, site: Site) -> PackedFloat64Array:
	var watts: PackedFloat64Array = PackedFloat64Array()
	watts.resize(site.racks.size())
	for machine: Machine in state.machines:
		if machine.site_id == site.id:
			watts[machine.rack - 1] += machine.watts()
	return watts


## The watts of this hour. A garage that needs too many of them gets none.
static func _step_power(state: GameState) -> float:
	var watts: float = state.power_watts()
	var limit: float = power_limit(state)
	state.sites[0].room_c = state.temperature_at(watts)
	if watts <= limit:
		return watts
	state.breaker_on = false
	_turn_off(state, Site.GARAGE)
	state.sites[0].room_c = state.temperature_at(0.0)
	state._events.append({
		"type": "breaker_tripped", "watts": ceili(watts), "limit": floori(limit),
	})
	return 0.0


## The watts of this hour in a place with racks. First each rack has its own breaker, then the room has one.
static func _step_racks_power(state: GameState, site: Site) -> float:
	var of_racks: PackedFloat64Array = _watts_of_racks(state, site)
	for number: int in range(1, site.racks.size() + 1):
		var of_rack: float = of_racks[number - 1]
		if site.is_cut():
			_use_ups(state, site, number, of_rack)
			of_rack = state._pc_watts(site.id, number)
		if of_rack > site.kind.rack_limit_w:
			site.rack(number).breaker_on = false
			_turn_off(state, site.id, number)
			state._events.append({
				"type": "office_tripped", "site": site.id, "rack": number,
				"watts": ceili(of_rack), "limit": floori(site.kind.rack_limit_w),
			})
	var watts: float = state.power_watts(site.id)
	if site.power != null:
		site.power.record(state.hour, state._pc_watts(site.id), watts)
	if watts > site.limit_w():
		site.breaker_on = false
		_turn_off(state, site.id)
		state._events.append({
			"type": "office_tripped", "site": site.id, "rack": 0,
			"watts": ceili(watts), "limit": floori(site.limit_w()),
		})
		watts = 0.0
	site.room_c = state.temperature(site.id)
	return watts if site.power == null or not site.power.is_running else 0.0


## A UPS that cannot hold its PCs for the full hour is empty. The electricity that it used is on
## the bill of the same hour, because the UPS takes it back from the line later.
static func _use_ups(state: GameState, site: Site, number: int, watts: float) -> void:
	var one: Site.Rack = site.rack(number)
	if one.ups_wh <= 0.0:
		return
	if one.ups_wh > watts:
		one.ups_wh -= watts
		return
	one.ups_wh = 0.0
	_turn_off(state, site.id, number)
	state._events.append({"type": "ups_empty", "site": site.id, "rack": number})


static func _turn_off(state: GameState, site_id: String, rack: int = 0) -> void:
	for machine: Machine in state.machines:
		if machine.site_id == site_id and (rack == 0 or machine.rack == rack):
			machine.is_on = false
