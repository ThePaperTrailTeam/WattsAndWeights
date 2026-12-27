class_name StaffRules
extends RefCounted
## The people of the office and of the hall, their wages, and the repairs of the technicians. `RepairCrew` knows who
## can start which PC.
## Its event is `pc_fixed`: the technician changed the dead part. `machine`, `machine_id`, `part`, and `person` as a key.

## A person never works for less than the first part of the usual wage, and more than the second one is only a gift.
const LEAST_WAGE: float = 0.5
const MOST_WAGE: float = 3.0


## The person with this job. Null if the desk is free.
static func person(state: GameState, job: String) -> Staff.Person:
	for one: Staff.Person in state.staff:
		if one.job == job:
			return one
	return null


## The key of the person who wants this job now.
static func applicant(state: GameState, job: String) -> String:
	return Staff.applicant(state.rng.seed, job, state._left_count)


## The keys of all people who want this job, in the order of their letters.
static func applicants(state: GameState, job: String) -> Array[String]:
	return Staff.applicants(state.rng.seed, job, state._left_count)


static func wages_per_hour(state: GameState) -> float:
	var total: float = 0.0
	for one: Staff.Person in state.staff:
		total += one.wage_per_hour()
	return total


## Why nobody can start in this job, or an empty text.
static func hire_problem(state: GameState, job: String) -> String:
	if not Staff.all_jobs().has(job):
		return "There is no job with the name %s." % job
	if not state.has_office():
		return "The garage has no desk for another person."
	if Staff.HALL_JOBS.has(job) and not state.has_hall():
		return "This job is in a hall, and you have no hall."
	if person(state, job) != null:
		return "This desk is not free."
	return ""


## The days between two offers of contracts, before the spread.
static func _offer_days(state: GameState) -> int:
	return ContractBook.EVERY_DAYS if person(state, Staff.SALES) == null else Staff.OFFER_DAYS


## The person starts at once. The wages are a part of the costs of each hour.
static func hire(state: GameState, job: String, key: String = "") -> String:
	var problem: String = hire_problem(state, job)
	if not problem.is_empty():
		return problem
	if not key.is_empty() and not applicants(state, job).has(key):
		return "This person did not write to you."
	var made: Staff.Person = Staff.Person.new()
	made.job = job
	made.key = applicant(state, job) if key.is_empty() else key
	made.since = state.hour
	made.grown = state.hour
	made.skill = Staff.first_skill(state.rng.seed, job, made.key)
	made.wage = made.fair_wage()
	state.staff.append(made)
	state.crew().count(state)
	if job == Staff.SALES and state._offer_count > 0:
		state._next_offer = mini(state._next_offer, state.hour + ContractBook.days_to_next(state.rng.seed, state._offer_count - 1, _offer_days(state)) * 24)
	return state._done()


## The player pays the last wages also with no cash, because a person who stays costs more.
static func let_go(state: GameState, job: String) -> String:
	var one: Staff.Person = person(state, job)
	if one == null:
		return "This desk is free."
	state.staff.erase(one)
	state._left_count += 1
	state.crew().count(state)
	state._pay("wages", -one.wage * Staff.NOTICE_DAYS)
	return state._done()


## Pays a person more or less from now on. A person never works for less than half of the usual wage.
static func set_wage(state: GameState, job: String, wage: float) -> String:
	var one: Staff.Person = person(state, job)
	if one == null:
		return "This desk is free."
	if not is_finite(wage) or wage < one.fair_wage() * LEAST_WAGE or wage > one.fair_wage() * MOST_WAGE:
		return "The wage must be from %s to %s a day." % [Money.text(one.fair_wage() * LEAST_WAGE), Money.text(one.fair_wage() * MOST_WAGE)]
	one.wage = wage
	return state._done()


## One hour of the repairs. `RepairCrew` knows who can start which PC.
static func _step_repairs(state: GameState) -> void:
	for id: String in RepairCrew.missing(state):
		if state.buy_problem(id).is_empty():
			ShopRules._order(state, id)
	for one: Staff.Person in state.staff:
		_step_repair(state, one)


## The work on one PC goes on until it is complete, if the spare part stays.
static func _step_repair(state: GameState, one: Staff.Person) -> void:
	if not RepairCrew.can_go_on(state, one):
		var next: Machine = RepairCrew.next_repair(state, one)
		one.machine_id = 0 if next == null else next.id
		one.work_hours = 0
	var machine: Machine = state.find_machine(one.machine_id)
	if machine == null:
		return
	one.work_hours += 1
	if one.work_hours < Staff.REPAIR_HOURS:
		return
	var part: Part = state.catalog.find(machine.dead_part)
	MachineRules._swap(state, machine)
	one.machine_id = 0
	one.work_hours = 0
	state._events.append({
		"type": "pc_fixed", "machine": machine.name, "machine_id": machine.id, "part": part.name, "person": one.key})
	state._set_rates(state._all_watts(), state._user_limit())
