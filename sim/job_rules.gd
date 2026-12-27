class_name JobRules
extends RefCounted
## The jobs of a PC: to serve the live model and to rent its card out. Also the model that is on sale and its price.
## Its event is `supply_overload`: `machine`, `watts`, `capacity`.


## Why this machine cannot serve, or an empty text.
static func serve_problem(state: GameState, machine_id: int) -> String:
	var problem: String = _job_problem(state, machine_id)
	if not problem.is_empty():
		return problem
	var model: AiModel = state.live_model()
	if model == null:
		return "You must release a model first."
	problem = _port_problem(state, state.find_machine(machine_id))
	return problem if not problem.is_empty() else fit_problem(state, model, state.find_machine(machine_id))


static func _port_problem(state: GameState, machine: Machine) -> String:
	if machine.site_id == Site.GARAGE and state.ports_used() >= state.ports():
		return "The router has no free port. Buy a network switch in the store, or stop a PC that serves."
	return ""


## If the power supply is too small, the command succeeds, but the machine turns off at once
## with the event `supply_overload`.
static func serve(state: GameState, machine_id: int) -> String:
	var problem: String = serve_problem(state, machine_id)
	if not problem.is_empty():
		return problem
	_start_job(state, state.find_machine(machine_id), Machine.Job.SERVE)
	return state._done()


## Why this machine cannot rent its card out, or an empty text.
static func rent_problem(state: GameState, machine_id: int) -> String:
	var machine: Machine = state.find_machine(machine_id)
	if machine != null and not machine.has_card():
		return "%s has no graphics card to rent out." % machine.name
	return _job_problem(state, machine_id)


## A company uses the card until `stop`. If the power supply is too small, the command succeeds,
## but the machine turns off at once with the event `supply_overload`.
static func rent_out(state: GameState, machine_id: int) -> String:
	var problem: String = rent_problem(state, machine_id)
	if not problem.is_empty():
		return problem
	_start_job(state, state.find_machine(machine_id), Machine.Job.RENT)
	return state._done()


## The money that all rentals give in one hour now. A hot machine gives less.
static func rent_per_hour(state: GameState) -> float:
	state._read_rooms()
	return _rent_now(state)


static func _rent_now(state: GameState) -> float:
	var total: float = 0.0
	for machine: Machine in state.machines:
		if machine.is_on and machine.job == Machine.Job.RENT:
			total += Market.rent(machine.work_tflops()) \
					* RoomPower.speed_factor(machine.temperature(state.find_site(machine.site_id).room_c))
	return total


## Why this model cannot go on sale, or an empty text.
static func release_problem(state: GameState, model_id: int) -> String:
	var model: AiModel = state.find_model(model_id)
	if model == null:
		return "There is no model with the number %d." % model_id
	if model.recipe.type != ModelType.CHAT:
		return state.products().release_problem(state, model)
	if model_id == state.live_model_id:
		return "%s is already released." % model.name
	for machine: Machine in state.machines:
		# A server that trains at night serves again in the morning.
		if machine.job == Machine.Job.SERVE or state.find_run(machine.id) != null and state.shift_plan.is_on_shift(state, machine):
			var problem: String = fit_problem(state, model, machine)
			if not problem.is_empty():
				return problem + " You must stop this machine first."
	for one: Contract in state.signed_contracts():
		if roundf(model.quality) < float(one.quality):
			return "%s has the quality %d. A contract needs %d." % [model.name, roundi(model.quality), one.quality]
	return ""


## Puts a model on sale in place of the old one. The machines that serve continue.
static func release(state: GameState, model_id: int) -> String:
	var problem: String = release_problem(state, model_id)
	if not problem.is_empty():
		return problem
	if state.find_model(model_id).recipe.type != ModelType.CHAT:
		return state.products().release(state, state.find_model(model_id))
	state.live_model_id = model_id
	return state._done()


static func set_price(state: GameState, value: float) -> String:
	if not (is_finite(value) and value >= GameState.PRICE_MIN and value <= GameState.PRICE_MAX):
		return "The price must be a number from %s to %s." % [
			Money.text(GameState.PRICE_MIN), Money.text(GameState.PRICE_MAX)]
	if value != state.price:
		state.crew().did(Crew.PRICE, state.hour)
	state.price = value
	return state._done()


## Ends the job of a machine. A run that is not complete gives no model.
static func stop(state: GameState, machine_id: int) -> String:
	var machine: Machine = state.find_machine(machine_id)
	if machine == null:
		return MachineRules._no_machine(state, machine_id)
	if machine.job == Machine.Job.IDLE:
		return "%s has no job to stop." % machine.name
	_end_job(state, machine)
	return state._done()


## Why this machine cannot start a job, or an empty text.
static func _job_problem(state: GameState, machine_id: int) -> String:
	var machine: Machine = state.find_machine(machine_id)
	if machine == null:
		return MachineRules._no_machine(state, machine_id)
	if machine.job != Machine.Job.IDLE:
		return "%s is busy. You must stop it first." % machine.name
	if not machine.has_card():
		return "%s has no graphics card, so it cannot train or serve a model." % machine.name
	if not machine.dead_part.is_empty():
		return "A part of %s is dead: %s. Change it first." % [machine.name, state.catalog.find(machine.dead_part).name]
	if not state.has_power(machine):
		if state.find_site(machine.site_id).is_cut():
			return "The street has no power now."
		return "The breaker is off. Reset it first."
	return ""


## Why the machine cannot hold the model to serve it, or an empty text.
static func fit_problem(state: GameState, model: AiModel, machine: Machine) -> String:
	return _memory_problem(model.name, "serve", state.serve_memory_gb(model), machine)


static func _start_job(state: GameState, machine: Machine, job: Machine.Job) -> void:
	machine.is_on = true
	machine.job = job
	_check_supply(state, machine)


## A run goes on with its other machines. With no machine, it ends.
static func _end_job(state: GameState, machine: Machine) -> void:
	machine.job = Machine.Job.IDLE
	machine.product = ""
	var run: TrainingRun = state.find_run(machine.id)
	if run == null:
		return
	run.machine_ids.erase(machine.id)
	if run.machine_ids.is_empty():
		state.runs.erase(run)
	else:
		TrainingRules._read_run(state, run)


static func _check_supply(state: GameState, machine: Machine) -> void:
	if not machine.is_overloaded():
		return
	_end_job(state, machine)
	machine.is_on = false
	state._events.append({
		"type": "supply_overload", "machine": machine.name,
		"watts": ceili(machine.load_watts), "capacity": floori(machine.supply_watts),
	})


## The need of each memory that is too small for the work, or an empty text. A need is rounded
## up, so it never looks equal to the memory of the machine.
static func _memory_problem(model_name: String, work: String, needed: float,
		machine: Machine) -> String:
	var needs: PackedStringArray = PackedStringArray()
	var has: PackedStringArray = PackedStringArray()
	if needed > machine.memory_gb:
		needs.append("%.1f GB of card memory" % _rounded_up(needed))
		has.append("%.1f GB" % machine.memory_gb)
	var pc_needed: float = needed * ModelMath.PC_GB_FOR_CARD_GB
	if pc_needed > machine.pc_memory_gb:
		needs.append("%.1f GB of PC memory" % _rounded_up(pc_needed))
		has.append("%.1f GB" % machine.pc_memory_gb)
	if needs.is_empty():
		return ""
	return "%s needs %s to %s, but %s has %s." % [
		model_name, " and ".join(needs), work, machine.name, " and ".join(has)]


static func _rounded_up(gigabytes: float) -> float:
	return ceilf(gigabytes * 10.0 - 0.0001) / 10.0
