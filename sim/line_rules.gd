class_name LineRules
extends RefCounted
## The commands for the internet lines, and the ports of the router. `Internet` has the lines and their outages.
## Its events come from `Internet`:
## `line_out`: `provider`, `hours`, `until` as a time of the day. With a second line, it is
## `line_second`, also with the provider `second`.
## `line_back`, `second_ready`, `second_ended`: `provider`.
## `line_changed`: `provider`, `users`.


## Why the player cannot order this internet plan now, or an empty text.
static func line_problem(state: GameState, id: String) -> String:
	var plan: LinePlan = state.internet.plans.find(id)
	if plan == null:
		return "There is no internet plan with the id %s." % id
	if not state.internet.ordered_id.is_empty():
		return "The line of %s starts at %02d:00. You can order a new one after that." % [
			state.internet.plans.find(state.internet.ordered_id).provider, GameState.DELIVERY_HOUR]
	if id == state.internet.plan_id:
		return "You already have the line of %s." % plan.provider
	return _install_problem(state, plan)


## The new line works from the next morning. The technician costs money now.
static func order_line(state: GameState, id: String) -> String:
	var problem: String = line_problem(state, id)
	if not problem.is_empty():
		return problem
	state._pay("internet", -state.internet.plans.find(id).install)
	state.internet.ordered_id = id
	return state._done()


## Why the player cannot order the second line now, or an empty text.
static func second_line_problem(state: GameState) -> String:
	var plan: LinePlan = state.internet.plans.second()
	if state.internet.changes_second:
		return "The change of the second line starts at %02d:00." % GameState.DELIVERY_HOUR
	if state.internet.has_second:
		return "You already have the line of %s." % plan.provider
	return _install_problem(state, plan)


## The second line works from the next morning. It carries the users while the first line is out.
static func order_second_line(state: GameState) -> String:
	var problem: String = second_line_problem(state)
	if not problem.is_empty():
		return problem
	state._pay("internet", -state.internet.plans.second().install)
	state.internet.changes_second = true
	return state._done()


## Why the player cannot end the second line now, or an empty text.
static func end_second_line_problem(state: GameState) -> String:
	if state.internet.changes_second:
		return "The change of the second line starts at %02d:00." % GameState.DELIVERY_HOUR
	return "" if state.internet.has_second else "You have no second line."


## The second line works, and costs money, until the next morning.
static func end_second_line(state: GameState) -> String:
	var problem: String = end_second_line_problem(state)
	if not problem.is_empty():
		return problem
	state.internet.changes_second = true
	return state._done()


static func _install_problem(state: GameState, plan: LinePlan) -> String:
	# A line with no price for the technician is also there for a player with a debt.
	if plan.install <= maxf(state.cash, 0.0):
		return ""
	return "The technician of %s costs %s. You need %s more." % [
		plan.provider, Money.text(plan.install), Money.missing(plan.install, state.cash)]


## The users that the internet can carry now. 0 if the line is out and there is no second one.
static func line_users(state: GameState) -> float:
	return state.internet.users()


## What stops more users from paying: `demand`, `pcs`, or `line`.
static func user_limit(state: GameState) -> String:
	var demand: float = state.target_users()
	var pcs: float = state.capacity()
	if demand <= minf(pcs, line_users(state)):
		return "demand"
	return "pcs" if pcs < line_users(state) else "line"


## The PCs of the garage that can serve at the same time. A rack in the office has its own switch.
static func ports(state: GameState) -> int:
	return Internet.ROUTER_PORTS + state._equipment.ports


static func ports_used(state: GameState) -> int:
	var used: int = 0
	for machine: Machine in state.machines:
		if machine.job in [Machine.Job.SERVE, Machine.Job.HOST] and machine.site_id == Site.GARAGE:
			used += 1
	return used


static func _step_internet(state: GameState) -> void:
	var events: Array[Dictionary] = state.internet.step(state.hour, state.rng.seed, GameState.DELIVERY_HOUR)
	if events.is_empty():
		return
	state._events.append_array(events)
	state._set_rates(state._all_watts(), state._user_limit())
	state._check_goals()
