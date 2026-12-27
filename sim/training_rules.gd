class_name TrainingRules
extends RefCounted
## The runs that train a model, on one PC or on a team of PCs in racks.
## Its event is `training_done`: `name`, `quality`, `model_id`.


## What the items and the areas multiply the speed of each run by.
static func speed_bonus(state: GameState) -> float:
	return (1.0 + state.buff("training_speed")) * state.effect("train_speed")


## The hours of training work that a machine of this temperature does in one hour.
static func training_speed(state: GameState, machine_c: float) -> float:
	return RoomPower.speed_factor(machine_c) * speed_bonus(state)


## Why this run cannot start, or an empty text. `others` are more PCs in the same place
## for the same run. The garage has no team.
static func training_problem(state: GameState, machine_id: int, name: String, params_b: float, tokens_b: float,
		others: Array[int] = [], recipe: Recipe = null) -> String:
	var ids: Array[int] = _with(state, machine_id, others)
	var problem: String = _team_problem(state, ids)
	for id: int in ids:
		if problem.is_empty():
			problem = JobRules._job_problem(state, id)
	if not problem.is_empty():
		return problem
	problem = _model_problem(name, params_b, tokens_b)
	if not problem.is_empty():
		return problem
	var size: AiModel = LabRules.prepare(state, recipe if recipe != null else Recipe.new(), params_b, tokens_b)
	problem = LabRules.recipe_problem(state, size.recipe, size.tokens_b)
	if not problem.is_empty():
		return problem
	for id: int in ids:
		problem = _runfit_problem(state, name.strip_edges(), size.params_b, size.tokens_b, state.find_machine(id), recipe)
		if not problem.is_empty():
			return problem
	return _hours_problem(state, size.params_b, size.tokens_b, ids)


## Why no machine at all can train such a model, or an empty text.
static func _model_problem(name: String, params_b: float, tokens_b: float) -> String:
	if name.strip_edges().is_empty():
		return "Give the model a name."
	if not (is_finite(params_b) and params_b > 0.0):
		return "The size of the model must be a number above zero."
	if not (is_finite(tokens_b) and tokens_b > 0.0):
		return "The number of tokens must be above zero."
	return ""


static func _hours_problem(state: GameState, params_b: float, tokens_b: float, ids: Array[int]) -> String:
	var hours: float = ModelMath.train_hours(params_b, tokens_b, team_tflops(state, ids))
	return "" if is_finite(hours) and hours > 0.0 else "This run is too long or too short to calculate."


## Why the memory or the drives of this machine are too small for a run. Each PC of a run holds the
## full model and all of its text.
static func _runfit_problem(state: GameState, name: String, params_b: float, tokens_b: float, machine: Machine,
		recipe: Recipe = null) -> String:
	var need: float = ModelMath.train_memory_gb(params_b) if recipe == null else recipe.train_memory_gb(params_b)
	var problem: String = JobRules._memory_problem(name, "train", need, machine)
	if not problem.is_empty():
		return problem
	if tokens_b > machine.most_tokens_b():
		return "%.1f billion tokens need %d GB of drives, but %s has %d GB. They hold %.1f billion tokens." % [
			tokens_b, ceili(ModelMath.drive_gb_for(tokens_b)), machine.name, floori(machine.drive_gb),
			floorf(machine.most_tokens_b() * 10.0 + 0.0001) / 10.0]
	return ""


## Why these machines cannot work on one run, or an empty text.
static func _team_problem(state: GameState, ids: Array[int]) -> String:
	for index: int in ids.size():
		var machine: Machine = state.find_machine(ids[index])
		if machine == null:
			return MachineRules._no_machine(state, ids[index])
		if ids.size() > 1 and not state.find_site(machine.site_id).has_racks():
			return "%s is in the garage. Only PCs in racks can train one model together." % machine.name
		var first: Machine = state.find_machine(ids[0])
		if machine.site_id != first.site_id:
			return "%s is in the %s, but %s is in the %s. All PCs of a run stand in one place." % [
				machine.name, state.find_site(machine.site_id).kind.title, first.name, state.find_site(first.site_id).kind.title]
		if ids.find(ids[index]) != index:
			return "%s is in this run already." % machine.name
	return ""


static func _with(state: GameState, machine_id: int, others: Array[int]) -> Array[int]:
	var ids: Array[int] = [machine_id]
	ids.append_array(others)
	return ids


## The speed of these machines on one run, with no heat. The network of their place takes a part.
static func team_tflops(state: GameState, ids: Array[int]) -> float:
	var speeds: Array[float] = []
	for id: int in ids:
		speeds.append(state.find_machine(id).work_tflops())
	return ModelMath.joint_tflops(speeds, _network_gbit(state, ids))


## The speed of the network between these machines, which stand in one place. The garage has none.
static func _network_gbit(state: GameState, ids: Array[int]) -> float:
	var site: Site = null if ids.is_empty() else state.find_site(state.find_machine(ids[0]).site_id)
	return float(site.switch_gb) if site != null and site.has_racks() else 0.0


## What a run of these PCs in one place with racks is like, with all of them at work:
## `speed`: the hours of work in one hour, with the heat and the items. `watts` of the PCs of the run.
## `hottest_c`, `rack`: the first rack above its limit, or 0. `room_watts`: the place with its cooling.
static func team_outlook(state: GameState, ids: Array[int]) -> Dictionary:
	var site: Site = state.find_site(state.find_machine(ids[0]).site_id)
	var pc_watts: float = state._pc_watts(site.id)
	var of_racks: Array[float] = []
	for number: int in range(1, site.racks.size() + 1):
		of_racks.append(state.rack_watts(number, site.id))
	var watts: float = 0.0
	for id: int in ids:
		var machine: Machine = state.find_machine(id)
		var more: float = machine.load_watts - machine.watts()
		watts += machine.load_watts
		pc_watts += more
		of_racks[machine.rack - 1] += more
	var room_c: float = site.temperature_at(pc_watts)
	var hottest: float = room_c
	var speeds: Array[float] = []
	for id: int in ids:
		var machine: Machine = state.find_machine(id)
		var celsius: float = machine.busy_temperature(room_c)
		hottest = maxf(hottest, celsius)
		speeds.append(machine.work_tflops() * RoomPower.speed_factor(celsius))
	var over: int = 0
	for index: int in of_racks.size():
		if over == 0 and of_racks[index] > site.kind.rack_limit_w:
			over = index + 1
	return {
		"speed": ModelMath.joint_tflops(speeds, _network_gbit(state, ids)) / team_tflops(state, ids) * speed_bonus(state),
		"watts": watts, "hottest_c": hottest, "rack": over,
		"room_watts": pc_watts + site.cooling_watts(pc_watts),
	}


## The free PCs in the same place that can work with this one, in the order of the player.
static func team_mates(state: GameState, machine_id: int) -> Array[int]:
	var ids: Array[int] = []
	var site: Site = state.find_site(state.find_machine(machine_id).site_id)
	if site.has_racks():
		for machine: Machine in state.machines_in(site.id):
			if machine.id != machine_id and JobRules._job_problem(state, machine.id).is_empty():
				ids.append(machine.id)
	return ids


## Why this machine cannot join the run of this model, or an empty text.
static func join_problem(state: GameState, machine_id: int, model_id: int) -> String:
	var problem: String = JobRules._job_problem(state, machine_id)
	if not problem.is_empty():
		return problem
	var run: TrainingRun = _run_of(state, model_id)
	if run == null:
		return "There is no training of a model with the number %d." % model_id
	var shift: ShiftPlan.Shift = state.shift_plan.of_model(model_id)
	if shift != null and state.find_machine(machine_id).rack != shift.rack:
		return "%s is the night job of rack %d. Only its servers train it." % [run.model.name, shift.rack]
	problem = _team_problem(state, _with(state, machine_id, run.machine_ids))
	if not problem.is_empty():
		return problem
	return _runfit_problem(state, run.model.name, run.model.params_b, run.model.tokens_b, state.find_machine(machine_id),
			run.model.recipe)


## One more machine works on a run. The run keeps its progress.
static func join_training(state: GameState, machine_id: int, model_id: int) -> String:
	var problem: String = join_problem(state, machine_id, model_id)
	if not problem.is_empty():
		return problem
	var run: TrainingRun = _run_of(state, model_id)
	run.machine_ids.append(machine_id)
	_read_run(state, run)
	JobRules._start_job(state, state.find_machine(machine_id), Machine.Job.TRAIN)
	return state._done()


static func _run_of(state: GameState, model_id: int) -> TrainingRun:
	for run: TrainingRun in state.runs:
		if run.model.id == model_id:
			return run
	return null


## The machines of a run or the network changed, so its hours change.
static func _read_run(state: GameState, run: TrainingRun) -> void:
	run.set_hours(ModelMath.train_hours(run.model.params_b, run.model.tokens_b, team_tflops(state, run.machine_ids)))


## If the power supply is too small, the command succeeds, but the machine turns off at once
## with the event `supply_overload`, and there is no run.
static func start_training(state: GameState, machine_id: int, name: String, params_b: float, tokens_b: float,
		others: Array[int] = [], recipe: Recipe = null) -> String:
	var problem: String = training_problem(state, machine_id, name, params_b, tokens_b, others, recipe)
	if not problem.is_empty():
		return problem
	var run: TrainingRun = TrainingRun.new()
	run.model = _new_model(state, name, params_b, tokens_b, recipe)
	_pay_text(state, run.model)
	run.machine_ids = _with(state, machine_id, others)
	run.total_hours = ModelMath.train_hours(run.model.params_b, run.model.tokens_b, team_tflops(state, run.machine_ids))
	state.runs.append(run)
	# A machine with a weak supply leaves the run at once, so the loop reads a copy.
	for id: int in run.machine_ids.duplicate():
		JobRules._start_job(state, state.find_machine(id), Machine.Job.TRAIN)
	return state._done()


static func _new_model(state: GameState, name: String, params_b: float, tokens_b: float, recipe: Recipe = null) -> AiModel:
	var model: AiModel = LabRules.prepare(state, recipe if recipe != null else Recipe.new(), params_b, tokens_b)
	model.id = state._take_id()
	model.name = name.strip_edges()
	return model


## The company pays for the text at the start. A run that stops gives no money back.
static func _pay_text(state: GameState, model: AiModel) -> void:
	var price: float = model.recipe.price(model.tokens_b)
	if price > 0.0:
		state._pay("data", -price)


static func _step_training(state: GameState) -> void:
	if state.runs.is_empty():
		return
	# A run that ends leaves the list, so the loop reads a copy.
	for run: TrainingRun in state.runs.duplicate():
		run.done_hours += _speed_now(state, run)
		if run.done_hours >= run.total_hours:
			_finish_run(state, run)


## The hours of work that a run does in one hour now. It is 0 if no machine of it has power. The
## machines that have power go on without the others.
static func run_speed(state: GameState, run: TrainingRun) -> float:
	state._read_rooms()
	return _speed_now(state, run)


static func _speed_now(state: GameState, run: TrainingRun) -> float:
	if run.machine_ids.size() == 1:
		var machine: Machine = state.find_machine(run.machine_id)
		return training_speed(state, machine.temperature(state.find_site(machine.site_id).room_c)) if machine.is_on else 0.0
	# All PCs of a run stand in one place. `full` is the same as `team_tflops`, with no second search.
	var room_c: float = state.find_site(state.find_machine(run.machine_id).site_id).room_c
	var speeds: Array[float] = []
	var full: Array[float] = []
	for id: int in run.machine_ids:
		var machine: Machine = state.find_machine(id)
		full.append(machine.work_tflops())
		if machine.is_on:
			speeds.append(full[-1] * RoomPower.speed_factor(machine.temperature(room_c)))
	var gbit: float = _network_gbit(state, run.machine_ids)
	return ModelMath.joint_tflops(speeds, gbit) / ModelMath.joint_tflops(full, gbit) \
			* speed_bonus(state)


static func _finish_run(state: GameState, run: TrainingRun) -> void:
	var model: AiModel = run.model
	LabRules.finish(state, model)
	state.models.append(model)
	state.runs.erase(run)
	for id: int in run.machine_ids:
		JobRules._end_job(state, state.find_machine(id))
	state._events.append({
		"type": "training_done", "name": model.name, "quality": roundi(model.quality),
		"model_id": model.id,
	})
