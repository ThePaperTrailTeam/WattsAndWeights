class_name ShiftPlan
extends RefCounted
## The two shifts of the racks in the hall. The servers of a rack with a shift serve the live model in the day,
## and at night they train one model together. The run waits in the day and loses nothing.
## At each change of the shift, every server of the rack that is free, serves, or works on the night job gets
## its place. A server that somebody rents, or that trains a different model, comes back when it is free.
## `GameState` has the commands, and this class has their rules.

## One rack with a shift.
class Shift:
	var rack: int = 0
	## The model of the night, or null. In the day it has no machines, and it is not one of `GameState.runs`.
	var run: TrainingRun = null

## The racks with a shift, in the order of their numbers.
var shifts: Array[Shift] = []
## The servers of the night in which each contract, by its id, lost its service, as `_setup`.
var _told: Dictionary[int, int] = {}


## True in the hours in which the customers of the API want less than the mean of the day.
static func is_night(hour: int) -> bool:
	return ApiDesk.curve(hour) < ApiDesk.MIDDLE


## The hour of the day at which the night starts, and the one at which it ends.
static func night_start() -> int:
	for hour: int in range(ApiDesk.NOON, ApiDesk.NOON + ApiDesk.DAY):
		if is_night(hour):
			return hour % ApiDesk.DAY
	return 0


static func night_end() -> int:
	return (night_start() + night_hours()) % ApiDesk.DAY


## The length of one night.
static func night_hours() -> int:
	return range(ApiDesk.DAY).filter(is_night).size()


## True if a shift starts in this hour.
static func is_change(hour: int) -> bool:
	return is_night(hour) != is_night(hour + ApiDesk.DAY - 1)


## The hour of the day at which the next shift starts.
static func next_change(hour: int) -> int:
	return night_end() if is_night(hour) else night_start()


## The hours of the clock, from this one, that a training at night needs for its hours of work.
static func clock_hours(hour: int, work_hours: float) -> float:
	if not is_finite(work_hours):
		return INF
	# The last night is counted hour by hour, and the ones before it are full days.
	var nights: int = maxi(ceili(work_hours / float(night_hours())) - 1, 0)
	var left: float = work_hours - float(nights * night_hours())
	var hours: float = float(nights * ApiDesk.DAY)
	while left > 0.0:
		if is_night(hour):
			hours += minf(left, 1.0)
			left -= 1.0
		else:
			hours += 1.0
		hour += 1
	return hours


## The shift of a rack, or null.
func find(rack: int) -> Shift:
	for one: Shift in shifts:
		if one.rack == rack:
			return one
	return null


## The shift that trains this model at night, or null.
func of_model(model_id: int) -> Shift:
	for one: Shift in shifts:
		if one.run != null and one.run.model.id == model_id:
			return one
	return null


func add(rack: int) -> Shift:
	var made: Shift = Shift.new()
	made.rack = rack
	shifts.append(made)
	shifts.sort_custom(func(a: Shift, b: Shift) -> bool: return a.rack < b.rack)
	return made


## The models of the night that wait for the evening, or for a server.
func waiting_runs(state: GameState) -> Array[TrainingRun]:
	var found: Array[TrainingRun] = []
	for one: Shift in shifts:
		if one.run != null and not state.runs.has(one.run):
			found.append(one.run)
	return found


## The hours of the clock until the model of a night is ready. In the day it uses the servers that train next
## night. INF if no server can work on it.
func hours_left(state: GameState, shift: Shift) -> float:
	var model: AiModel = shift.run.model
	var ids: Array[int] = shift.run.machine_ids
	var speed: float = 0.0
	if state.runs.has(shift.run):
		speed = state.run_speed(shift.run)
	else:
		ids = crew(state, shift.rack, model.params_b, model.tokens_b, model.recipe)
		speed = 0.0 if ids.is_empty() else state.team_outlook(ids)["speed"]
	if speed <= 0.0:
		return INF
	var work_hours: float = ModelMath.train_hours(model.params_b, model.tokens_b, state.team_tflops(ids))
	return clock_hours(state.hour, work_hours * (1.0 - shift.run.progress()) / speed)


## False for a contract that has no service at night because of a shift, if the player knows it from an earlier
## night with the same servers. The player reads it one time, and again after a change.
func is_news(state: GameState, contract: Contract) -> bool:
	if not is_night(state.hour) or not shifts.any(func(one: Shift) -> bool: return state.runs.has(one.run)):
		return true
	var setup: int = _setup(state)
	if _told.get(contract.id, 0) == setup:
		return false
	_told[contract.id] = setup
	return true


## One number for everything that decides which contracts have a service at night.
func _setup(state: GameState) -> int:
	var facts: Array[int] = [state.live_model_id, state.promised_users()]
	for one: Shift in shifts:
		facts.append(-one.rack)
	for machine: Machine in state.machines:
		if machine.site_id != Site.GARAGE and (machine.job == Machine.Job.SERVE or machine.site_id == Site.HALL and find(machine.rack) != null):
			facts.append(machine.id if machine.is_on else -machine.id)
	return hash(facts)


# ---------------------------------------------------------------- the servers

static func servers(state: GameState, rack: int) -> Array[Machine]:
	return state.machines_in(Site.HALL).filter(func(machine: Machine) -> bool: return machine.rack == rack)


## True if the shift gives this server its work. A server that turns off at work gets none, because its
## supply would trip again at each change.
func is_on_shift(state: GameState, machine: Machine) -> bool:
	if machine.site_id != Site.HALL or not machine.has_card() or machine.load_watts > machine.supply_watts:
		return false
	var shift: Shift = find(machine.rack)
	if machine.job == Machine.Job.TRAIN:
		return shift != null and shift.run != null and shift.run == state.find_run(machine.id)
	return not machine.job in [Machine.Job.RENT, Machine.Job.HOST]


## The servers of a rack that can train this model at night.
func crew(state: GameState, rack: int, params_b: float, tokens_b: float, recipe: Recipe = null) -> Array[int]:
	var ids: Array[int] = []
	for machine: Machine in servers(state, rack):
		if is_on_shift(state, machine) and TrainingRules._runfit_problem(state, "", params_b, tokens_b, machine, recipe).is_empty():
			ids.append(machine.id)
	return ids


## Gives each server of one rack the work of this hour.
func work(state: GameState, shift: Shift) -> void:
	var on_shift: Array[Machine] = servers(state, shift.rack).filter(
			func(machine: Machine) -> bool: return is_on_shift(state, machine))
	var team: Array[int] = []
	if shift.run != null and is_night(state.hour):
		team = crew(state, shift.rack, shift.run.model.params_b, shift.run.model.tokens_b, shift.run.model.recipe)
	if shift.run != null:
		state.runs.erase(shift.run)
		shift.run.machine_ids = team
		if not team.is_empty():
			state.runs.append(shift.run)
			TrainingRules._read_run(state, shift.run)
	var live: AiModel = state.live_model()
	for machine: Machine in on_shift:
		machine.job = Machine.Job.IDLE
		if team.has(machine.id):
			machine.job = Machine.Job.TRAIN
		elif live != null and state.fit_problem(live, machine).is_empty():
			machine.job = Machine.Job.SERVE
		# A server with no power, or with a dead part, keeps its new job for later.
		machine.is_on = state.has_power(machine)


## The end of an hour. A shift can start now, or the model of a night is ready: then the servers serve.
## True if a server can have a different job now.
func step(state: GameState) -> bool:
	var is_new: bool = false
	for shift: Shift in shifts:
		var is_ready: bool = shift.run != null and state.find_model(shift.run.model.id) != null
		if is_ready:
			shift.run = null
		if is_ready or is_change(state.hour):
			work(state, shift)
			is_new = true
	return is_new


# ---------------------------------------------------------------- the commands

## Why this rack cannot have a shift, or an empty text.
func start_problem(state: GameState, rack: int) -> String:
	var problem: String = _rack_problem(state, rack)
	if not problem.is_empty():
		return problem
	if find(rack) != null:
		return "Rack %d has a day and a night shift already." % rack
	if state.live_model() == null:
		return "You must release a model first. The servers serve it in the day."
	return ""


## Why this rack has no shift that can end, or an empty text.
func end_problem(state: GameState, rack: int) -> String:
	var problem: String = _rack_problem(state, rack)
	if problem.is_empty() and find(rack) == null:
		return "Rack %d has no shift." % rack
	return problem


## Why the servers of this rack cannot train this model at night, or an empty text. A server that is too
## small for the model does not stop the others. It serves at night too.
func night_problem(state: GameState, rack: int, name: String, params_b: float, tokens_b: float,
		recipe: Recipe = null) -> String:
	var problem: String = end_problem(state, rack)
	if not problem.is_empty():
		return problem
	if find(rack).run != null:
		return "Rack %d trains %s at night. End this training first." % [rack, find(rack).run.model.name]
	problem = TrainingRules._model_problem(name, params_b, tokens_b)
	if not problem.is_empty():
		return problem
	var size: AiModel = LabRules.prepare(state, recipe if recipe != null else Recipe.new(), params_b, tokens_b)
	problem = LabRules.recipe_problem(state, size.recipe, size.tokens_b)
	if not problem.is_empty():
		return problem
	var ids: Array[int] = crew(state, rack, size.params_b, size.tokens_b, recipe)
	if not ids.is_empty():
		return TrainingRules._hours_problem(state, size.params_b, size.tokens_b, ids)
	for machine: Machine in servers(state, rack):
		if is_on_shift(state, machine):
			return TrainingRules._runfit_problem(state, name.strip_edges(), size.params_b, size.tokens_b, machine, recipe)
	return "Rack %d has no server that is free for the night." % rack


func _rack_problem(state: GameState, rack: int) -> String:
	var hall: Site = state.find_site(Site.HALL)
	if hall == null:
		return state._no_site(Site.HALL)
	return "" if hall.rack(rack) != null else "The hall has no rack with the number %d." % rack


## Gives the rack its model for the night. At night, the training starts at once.
func set_run(state: GameState, rack: int, model: AiModel) -> void:
	var shift: Shift = find(rack)
	shift.run = TrainingRun.new()
	shift.run.model = model
	shift.run.total_hours = ModelMath.train_hours(model.params_b, model.tokens_b,
			state.team_tflops(crew(state, rack, model.params_b, model.tokens_b, model.recipe)))
	work(state, shift)


## Ends the training of the night, and its progress is lost. The servers serve.
func drop_run(state: GameState, shift: Shift) -> void:
	if shift.run == null:
		return
	for id: int in shift.run.machine_ids:
		state.find_machine(id).job = Machine.Job.IDLE
	state.runs.erase(shift.run)
	shift.run = null
	work(state, shift)


# ---------------------------------------------------------------- the save

## A run that has servers now is in the runs of the save, so only its model has a number here.
func to_list(state: GameState) -> Array:
	return shifts.map(func(one: Shift) -> Dictionary:
		var is_waiting: bool = one.run != null and not state.runs.has(one.run)
		return {
			"rack": one.rack, "model_id": 0 if one.run == null or is_waiting else one.run.model.id,
			"waits": GameSave._run_to_dict(one.run) if is_waiting else {}})


## Reads the list of a save. An older save has none. A damaged entry goes away, and its run in `runs` goes
## on as a run with no shift. Never makes a save unreadable.
static func from_list(list: Variant, state: GameState) -> ShiftPlan:
	var plan: ShiftPlan = ShiftPlan.new()
	for entry: Variant in (list as Array if list is Array else []):
		if entry is Dictionary:
			plan._read(entry, state)
	return plan


func _read(entry: Dictionary, state: GameState) -> void:
	var read: SaveReader = SaveReader.new()
	var rack: int = read.integer(entry, "rack", 1, SiteKind.HALL_RACKS)
	var model_id: int = read.integer(entry, "model_id", 0, GameState.MAX_COUNT)
	var waits: Dictionary = read.dictionary(entry, "waits")
	if not read.ok or not _rack_problem(state, rack).is_empty() or find(rack) != null:
		return
	var run: TrainingRun = TrainingRules._run_of(state, model_id)
	if run != null:
		# All servers of the run stand in this rack, and no other rack has this run.
		if of_model(model_id) != null or run.machine_ids.any(func(id: int) -> bool:
				var machine: Machine = state.find_machine(id)
				return machine.site_id != Site.HALL or machine.rack != rack):
			run = null
	elif not waits.is_empty():
		run = GameSave._run_from_dict(waits, read)
		if not read.ok or not run.machine_ids.is_empty() or run.done_hours >= run.total_hours:
			run = null
		elif state._has_id(run.model.id) or of_model(run.model.id) != null:
			run.model.id = state._take_id()
	add(rack).run = run
