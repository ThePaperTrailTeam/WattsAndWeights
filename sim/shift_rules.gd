class_name ShiftRules
extends RefCounted
## The commands for the shifts of the hall. `ShiftPlan` has their rules.


## Why this rack of the hall cannot have a day and a night shift, or an empty text.
static func shift_problem(state: GameState, rack: int) -> String:
	return state.shift_plan.start_problem(state, rack)


## The servers of the rack serve in the day. At night they train the model of `start_night_training`.
static func start_shift(state: GameState, rack: int) -> String:
	var problem: String = shift_problem(state, rack)
	if not problem.is_empty():
		return problem
	state.shift_plan.work(state, state.shift_plan.add(rack))
	return state._done()


## Each server keeps the work that it does in the day. A training of the night that is not complete gives no model.
static func end_shift(state: GameState, rack: int) -> String:
	var problem: String = state.shift_plan.end_problem(state, rack)
	if not problem.is_empty():
		return problem
	var shift: ShiftPlan.Shift = state.shift_plan.find(rack)
	state.shift_plan.drop_run(state, shift)
	state.shift_plan.shifts.erase(shift)
	return state._done()


## Why the servers of this rack cannot train this model at night, or an empty text.
static func night_problem(state: GameState, rack: int, name: String, params_b: float, tokens_b: float,
		recipe: Recipe = null) -> String:
	return state.shift_plan.night_problem(state, rack, name, params_b, tokens_b, recipe)


## The run goes on each night until it is complete, and it waits in the day.
static func start_night_training(state: GameState, rack: int, name: String, params_b: float, tokens_b: float,
		recipe: Recipe = null) -> String:
	var problem: String = night_problem(state, rack, name, params_b, tokens_b, recipe)
	if not problem.is_empty():
		return problem
	var model: AiModel = TrainingRules._new_model(state, name, params_b, tokens_b, recipe)
	TrainingRules._pay_text(state, model)
	state.shift_plan.set_run(state, rack, model)
	return state._done()


## Ends the training of the night with no model. The shift stays, and the servers serve at night too.
static func end_night_training(state: GameState, rack: int) -> String:
	var problem: String = state.shift_plan.end_problem(state, rack)
	if not problem.is_empty():
		return problem
	if state.shift_plan.find(rack).run == null:
		return "Rack %d has no training at night." % rack
	state.shift_plan.drop_run(state, state.shift_plan.find(rack))
	return state._done()
