class_name PlanRules
extends RefCounted
## The server plans, and the copies that the hall gets. `PlanBook` has the plans and the orders.
## Its event is `copies_here`: `site`, `name` of the plan, `count`, `rack` of the first copy, and `machine_ids`.


## Why the player cannot save these parts as a plan, or an empty text.
static func save_plan_problem(state: GameState, build: PcBuild, name: String) -> String:
	return state._no_site(Site.HALL) if not state.has_hall() else state.plan_book.save_problem(build, name)


## Saves the parts of a PC as a plan. The plan stays as it is when the PC changes later.
static func save_plan(state: GameState, build: PcBuild, name: String) -> String:
	var problem: String = save_plan_problem(state, build, name)
	if not problem.is_empty():
		return problem
	var plan: ServerPlan = ServerPlan.new()
	plan.id = state._take_id()
	plan.name = ServerPlan.clean(name)
	plan.part_ids = ServerPlan.ids_of(build)
	state.plan_book.plans.append(plan)
	return state._done()


## The copies that exist keep their names.
static func rename_plan(state: GameState, plan_id: int, name: String) -> String:
	var plan: ServerPlan = state.plan_book.find(plan_id)
	if plan == null:
		return _no_plan(state, plan_id)
	var problem: String = state.plan_book.name_problem(name, plan)
	if not problem.is_empty():
		return problem
	plan.name = ServerPlan.clean(name)
	return state._done()


## The copies stay, and an order that is on its way still comes.
static func delete_plan(state: GameState, plan_id: int) -> String:
	var plan: ServerPlan = state.plan_book.find(plan_id)
	if plan == null:
		return _no_plan(state, plan_id)
	state.plan_book.plans.erase(plan)
	return state._done()


static func _no_plan(state: GameState, plan_id: int) -> String:
	return "There is no plan with the number %d." % plan_id


## A new PC with the parts of a plan, as it would stand in the hall. It is not one of `machines`.
## Null if the game does not have a part of the plan.
static func sample_of(state: GameState, plan: ServerPlan) -> Machine:
	var build: PcBuild = MachineRules._build_from(plan.part_ids, state.catalog)
	if build == null:
		return null
	var machine: Machine = Machine.new()
	machine.name = plan.name
	machine.build = build
	machine.site_id = Site.HALL
	machine.idle_buff = state.buff("idle_watts")
	ItemRules._set_heat_cut(state, machine)
	return machine


## The free places of the hall for copies: the rack and the slot, both from 1.
static func free_places(state: GameState) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var hall: Site = state.find_site(Site.HALL)
	for rack: int in (0 if hall == null else hall.racks.size()):
		for slot: int in hall.kind.rack_places:
			if state.machine_at(rack + 1, slot + 1, Site.HALL) == null and not state.plan_book.holds(rack + 1, slot + 1):
				found.append(Vector2i(rack + 1, slot + 1))
	return found


## Why the player cannot order this many copies of a plan now, or an empty text.
static func order_copies_problem(state: GameState, plan_id: int, count: int) -> String:
	var plan: ServerPlan = state.plan_book.find(plan_id)
	if plan == null:
		return _no_plan(state, plan_id)
	if count < 1:
		return "Order one copy or more."
	var build: PcBuild = MachineRules._build_from(plan.part_ids, state.catalog)
	if build == null:
		return "The shop does not have all parts of %s any more." % plan.name
	for part: Part in build.all_parts():
		if not part.is_on_sale(state.iso_date()):
			return "%s goes on sale on %s." % [part.name, GameState._long_date(part.launch)]
	var free: int = free_places(state).size()
	if count > free:
		var full: String = state.full_racks_problem(Site.HALL)
		return full if not full.is_empty() else "The hall has %d free %s. Order fewer copies, or buy a rack." % [
			free, "place" if free == 1 else "places"]
	var sum: float = PlanBook.copy_price(build) * float(count)
	return state._price_text("One copy" if count == 1 else "The order of %d copies" % count, sum) if sum > state.cash else ""


## The money leaves now. The copies come in two days, and until then they hold their places.
static func order_copies(state: GameState, plan_id: int, count: int) -> String:
	var problem: String = order_copies_problem(state, plan_id, count)
	if not problem.is_empty():
		return problem
	var plan: ServerPlan = state.plan_book.find(plan_id)
	var order: CopyOrder = CopyOrder.new()
	order.plan_name = plan.name
	order.part_ids = plan.part_ids.duplicate()
	order.places = free_places(state).slice(0, count)
	order.first_number = plan.ordered + 1
	order.hour = PlanBook.delivery_hour(state.hour)
	order.paid = PlanBook.copy_price(MachineRules._build_from(plan.part_ids, state.catalog)) * float(count)
	plan.ordered += count
	state.plan_book.orders.append(order)
	state._pay("parts", -order.paid)
	return state._done()


## Puts the copies that arrive in this hour into their places. They are on, with no job.
static func _take_copies(state: GameState) -> void:
	var has_new: bool = false
	while not state.plan_book.orders.is_empty() and state.plan_book.orders[0].hour <= state.hour:
		var order: CopyOrder = state.plan_book.orders.pop_front()
		var ids: Array[int] = []
		for index: int in order.places.size():
			var machine: Machine = Machine.new()
			machine.id = state._take_id()
			machine.name = order.name_of(index)
			machine.build = MachineRules._build_from(order.part_ids, state.catalog)
			machine.site_id = Site.HALL
			machine.rack = order.places[index].x
			machine.slot = order.places[index].y
			machine.is_on = state.has_power(machine)
			machine.idle_buff = state.buff("idle_watts")
			ItemRules._set_heat_cut(state, machine)
			state.machines.append(machine)
			ids.append(machine.id)
		state._events.append({
			"type": "copies_here", "site": Site.HALL, "name": order.plan_name, "count": ids.size(),
			"rack": order.places[0].x, "machine_ids": ids})
		has_new = true
	if has_new:
		state._set_rates(state._all_watts(), state._user_limit())
		state._check_goals()


## The servers of the hall with exactly the parts of a plan: its copies, and the server that it came from.
## A server that the player changed is not one of them.
static func copies_of(state: GameState, plan: ServerPlan) -> Array[Machine]:
	var key: String = plan.key()
	return state.machines_in(Site.HALL).filter(func(machine: Machine) -> bool:
		return ServerPlan.key_of(ServerPlan.ids_of(machine.build)) == key)


## Why no free copy of a plan can serve now, or an empty text if at least one can.
static func serve_copies_problem(state: GameState, plan_id: int) -> String:
	var plan: ServerPlan = state.plan_book.find(plan_id)
	if plan == null:
		return _no_plan(state, plan_id)
	var reason: String = ""
	for machine: Machine in copies_of(state, plan):
		if machine.job != Machine.Job.IDLE:
			continue
		var problem: String = state.serve_problem(machine.id)
		if problem.is_empty():
			return ""
		if reason.is_empty():
			reason = problem
	return reason if not reason.is_empty() else "No copy of %s is free." % plan.name


## Lets each free copy of a plan serve the model. A copy that cannot do it stays free.
static func serve_copies(state: GameState, plan_id: int) -> String:
	var problem: String = serve_copies_problem(state, plan_id)
	if not problem.is_empty():
		return problem
	for machine: Machine in copies_of(state, state.plan_book.find(plan_id)):
		if machine.job == Machine.Job.IDLE and state.serve_problem(machine.id).is_empty():
			JobRules._start_job(state, machine, Machine.Job.SERVE)
	return state._done()


## Why there is nothing to stop, or an empty text.
static func stop_copies_problem(state: GameState, plan_id: int) -> String:
	var plan: ServerPlan = state.plan_book.find(plan_id)
	if plan == null:
		return _no_plan(state, plan_id)
	if copies_of(state, plan).any(func(machine: Machine) -> bool: return machine.job == Machine.Job.SERVE):
		return ""
	return "No copy of %s serves a model." % plan.name


## Stops each copy of a plan that serves. A copy that trains or that somebody rents goes on.
static func stop_copies(state: GameState, plan_id: int) -> String:
	var problem: String = stop_copies_problem(state, plan_id)
	if not problem.is_empty():
		return problem
	for machine: Machine in copies_of(state, state.plan_book.find(plan_id)):
		if machine.job == Machine.Job.SERVE:
			JobRules._end_job(state, machine)
	return state._done()
