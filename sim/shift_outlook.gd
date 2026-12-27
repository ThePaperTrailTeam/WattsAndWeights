class_name ShiftOutlook
extends RefCounted
## What the racks can serve in the day and at night with the shifts of now, or with one more training at
## night. The player sees these numbers before the choice.

## The users that the PCs in all racks can serve in the day and at night, before the contracts.
var day_users: float = 0.0
var night_users: float = 0.0
## The users of the API that the hall can serve in the day and at night, after the contracts.
var day_api: float = 0.0
var night_api: float = 0.0
## The servers that train at night.
var trainers: int = 0
## The contracts with a signature that get no service at night, but get one in the day.
var short: Array[Contract] = []


## The racks as they are. With a `rack` and its `team`, these servers train at night too, and the rack has
## a shift.
static func of(state: GameState, rack: int = 0, team: Array[int] = []) -> ShiftOutlook:
	var made: ShiftOutlook = ShiftOutlook.new()
	var model: AiModel = state.live_model()
	if model == null:
		return made
	var asleep: Array[int] = team.duplicate()
	for shift: ShiftPlan.Shift in state.shift_plan.shifts:
		if shift.run != null and shift.rack != rack:
			asleep.append_array(state.shift_plan.crew(state, shift.rack, shift.run.model.params_b, shift.run.model.tokens_b, shift.run.model.recipe))
	made.trainers = asleep.size()
	# The first number is for the office, and the second one is for the hall.
	var day: Array[float] = [0.0, 0.0]
	var night: Array[float] = [0.0, 0.0]
	for machine: Machine in state.machines:
		if machine.site_id == Site.GARAGE or not machine.is_on or not _serves(state, machine, model, rack):
			continue
		var place: int = int(machine.site_id == Site.HALL)
		var celsius: float = machine.busy_temperature(state.room_of(machine))
		var users: float = Market.capacity(machine.bandwidth_gbs * RoomPower.speed_factor(celsius), model.params_b)
		day[place] += users
		if not asleep.has(machine.id):
			night[place] += users
	made.day_users = day[0] + day[1]
	made.night_users = night[0] + night[1]
	var held_day: Array[Contract] = _held(state, made.day_users)
	var held_night: Array[Contract] = _held(state, made.night_users)
	made.short = held_day.filter(func(one: Contract) -> bool: return not held_night.has(one))
	made.day_api = day[1] - maxf(_sum(held_day) - day[0], 0.0)
	made.night_api = night[1] - maxf(_sum(held_night) - night[0], 0.0)
	return made


## True if this PC serves in the day.
static func _serves(state: GameState, machine: Machine, model: AiModel, rack: int) -> bool:
	if machine.job == Machine.Job.SERVE:
		return true
	if not state.shift_plan.is_on_shift(state, machine) or not state.fit_problem(model, machine).is_empty():
		return false
	return machine.job == Machine.Job.TRAIN or machine.rack == rack or state.shift_plan.find(machine.rack) != null


## The contracts that get their service from racks with this room. They come in their order, as in the game.
static func _held(state: GameState, room: float) -> Array[Contract]:
	var held: Array[Contract] = []
	for one: Contract in state.signed_contracts():
		if float(one.users) <= room:
			room -= float(one.users)
			held.append(one)
	return held


static func _sum(list: Array[Contract]) -> float:
	var total: float = 0.0
	for one: Contract in list:
		total += float(one.users)
	return total


## The room for the API in an hour of the day.
func api_room(hour: int) -> float:
	return night_api if ShiftPlan.is_night(hour) else day_api


## The part of the requests of a full day that gets an answer. 1 with no request.
func answered(api: ApiDesk) -> float:
	var all: float = 0.0
	var served: float = 0.0
	for hour: int in ApiDesk.DAY:
		all += api.demand(hour)
		served += minf(api.demand(hour), api_room(hour))
	return served / all if all > 0.0 else 1.0


## The dollars that the contracts with no service at night cost in one hour, after the free hours.
func penalty_per_hour() -> float:
	var total: float = 0.0
	for one: Contract in short:
		total += one.penalty_per_hour()
	return total


## The night in which a company leaves that gets no service in each night of a month.
static func last_night() -> int:
	return ceili(float(Contract.LEAVE_HOURS) / float(ShiftPlan.night_hours()))


## The users that the servers of the night take from the racks now. 0 in the day.
static func missing_now(state: GameState) -> float:
	if not ShiftPlan.is_night(state.hour) or state.shift_plan.shifts.is_empty():
		return 0.0
	var now: ShiftOutlook = of(state)
	return now.day_users - now.night_users


## What goes wrong if these servers of a rack train at night. These do not stop the choice.
static func warnings(state: GameState, rack: int, team: Array[int]) -> Array[String]:
	var made: Array[String] = []
	var now: ShiftOutlook = of(state)
	var then: ShiftOutlook = of(state, rack, team)
	if not then.short.is_empty():
		var is_one: bool = then.short.size() == 1
		made.append("At night, your racks then serve %s users, but your contracts promise %s. %s no service for %d hours each night. After %d hours in a month, this costs %s an hour, and in night %d the %s." % [
			Money.count(floori(then.night_users)), Money.count(state.promised_users()), "1 contract gets" if is_one else "%d contracts get" % then.short.size(),
			ShiftPlan.night_hours(), Contract.FREE_HOURS, Money.text(then.penalty_per_hour()), last_night(),
			"company leaves" if is_one else "companies leave"])
	var part: float = then.answered(state.api)
	if part < ApiDesk.GOOD and part < now.answered(state.api) - 0.005:
		made.append("The API then answers %d percent of its requests in a day. Below %d percent, %s." % [
			floori(part * 100.0), roundi((ApiDesk.BAD if part < ApiDesk.BAD else ApiDesk.GOOD) * 100.0),
			"customers leave" if part < ApiDesk.BAD else "nobody new comes"])
	return made
