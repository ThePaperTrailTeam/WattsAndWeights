extends TestCase
## Plays the first year with a simple strategy and no window. A person with no plan must be
## able to do this. The parts have the values of real parts of 2020, but not from the files.

const DAYS: int = 365
## The largest number of machines that the strategy builds.
const MACHINES: int = 8


## The parts of one cheap PC, which costs 670 dollars.
func _catalog() -> Catalog:
	var prices: Dictionary[String, float] = {
		"case": 90.0, "motherboard": 115.0, "cpu": 105.0, "cooler": 35.0, "memory": 75.0,
		"storage": 80.0, "psu": 50.0, "gpu": 120.0,
	}
	var parts: Catalog = Catalog.new()
	for type: String in prices:
		parts.add(TestParts.make(type, {"price": prices[type], "launch": "2019-01-31"}))
	return parts


func _order_pc(state: GameState) -> void:
	for type: String in PcBuild.SLOTS:
		equal(state.buy(type), "", "buy %s" % type)


func _build_pc(state: GameState) -> void:
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		build.place(state.catalog.find(type))
	equal(state.assemble(build, "Rig %d" % (state.machines.size() + 1)), "", "assemble")


## The tokens that one machine trains in about this number of days.
func _tokens(machine: Machine, params_b: float, days: float) -> float:
	return days * 24.0 / ModelMath.train_hours(params_b, 1.0, machine.speed_tflops)


## The decisions of one day at midnight: build the PC that came in the morning, serve,
## train a better model on one machine, and grow.
func _decide(state: GameState) -> void:
	var best: AiModel = null
	for model: AiModel in state.models:
		if best == null or model.quality > best.quality:
			best = model
	if best != null and best.id != state.live_model_id and state.release(best.id).is_empty():
		state.set_price(state.fair_price())
	var pc_price: float = 0.0
	for type: String in PcBuild.SLOTS:
		pc_price += state.catalog.find(type).price
	if not state.inventory.is_empty():
		_build_pc(state)
	elif state.cash > pc_price + 50.0 and state.machines.size() < MACHINES:
		_order_pc(state)
	for machine: Machine in state.machines:
		if machine.job != Machine.Job.IDLE:
			continue
		if state.models.is_empty() and state.runs.is_empty():
			state.start_training(machine.id, "First", 0.1, _tokens(machine, 0.1, 10.0))
		elif state.runs.is_empty() and state.machines.size() > 1 and state.models.size() < 6:
			state.start_training(machine.id, "Next", 0.3,
					_tokens(machine, 0.3, 30.0 + 10.0 * state.models.size()))
		elif state.live_model() != null:
			state.serve(machine.id)


func _is_sane(state: GameState) -> bool:
	for value: float in [
			state.cash, state.users, state.earned, state.income_per_hour, state.cost_per_hour,
			state.power_watts(), state.temperature(), state.net_per_second()]:
		if not is_finite(value):
			return false
	return true


func test_first_year_with_a_simple_strategy() -> void:
	var state: GameState = GameState.create(_catalog(), 1)
	_order_pc(state)
	var first_dollar: int = -1
	var second_machine: int = -1
	var best_day: float = 0.0
	for day: int in DAYS:
		_decide(state)
		var before: float = state.earned
		var cost: float = 0.0
		for hour: int in 24:
			state.step_hour()
			cost += state.cost_per_hour
		best_day = maxf(best_day, state.earned - before - cost)
		if first_dollar < 0 and state.earned >= 1.0:
			first_dollar = day
		if second_machine < 0 and state.machines.size() >= 2:
			second_machine = day
		if not _is_sane(state):
			check(false, "a value is not a number on day %d" % day)
			return
	check(first_dollar >= 0 and first_dollar < 30, "first dollar on day %d" % first_dollar)
	check(second_machine >= 0 and second_machine < 200, "second machine on day %d" % second_machine)
	check(best_day < 1000.0, "the best day gives %.2f dollars" % best_day)
	check(state.earned > 1000.0, "the year gives %.2f dollars" % state.earned)
	print("first year: first dollar day %d, second machine day %d, best day %.2f, earned %.2f, cash %.2f, machines %d, models %d" % [
		first_dollar, second_machine, best_day, state.earned, state.cash, state.machines.size(),
		state.models.size()])
