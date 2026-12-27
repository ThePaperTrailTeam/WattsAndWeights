class_name RepairCrew
extends RefCounted
## Who repairs which PC, and when. The office has a bed behind the coffee machine, so its work goes on
## at all hours. The hall is at Harbor Road, and the last bus goes there at 20:00. After that, only the
## night technician is there.
##
## The rules only read the game. `GameState` does the work of each hour.

## In the hall, the day has these hours. A repair that started in them goes on until it is complete.
const DAY_START: int = 8
const DAY_END: int = 20


static func is_day(hour: int) -> bool:
	var time: int = hour % 24
	return time >= DAY_START and time < DAY_END


## True if this job has work in this place at some time.
static func covers(job: String, site_id: String) -> bool:
	match job:
		Staff.TECHNICIAN:
			return site_id in [Site.OFFICE, Site.HALL]
		Staff.NIGHT:
			return site_id == Site.HALL
	return false


## True if a person with this job sees a dead part in this place now, and can start the work.
static func is_on_duty(job: String, site_id: String, hour: int) -> bool:
	return covers(job, site_id) and (site_id != Site.HALL or is_day(hour) != (job == Staff.NIGHT))


## True if this person goes on with the PC of the last hour.
static func can_go_on(state: GameState, one: Staff.Person) -> bool:
	var machine: Machine = state.find_machine(one.machine_id)
	return machine != null and covers(one.job, machine.site_id) and state.swap_problem(machine.id).is_empty()


## The first PC that this person can start now. Null if there is none.
static func next_repair(state: GameState, one: Staff.Person) -> Machine:
	for machine: Machine in state.machines:
		if not machine.dead_part.is_empty() and is_on_duty(one.job, machine.site_id, state.hour) \
				and _is_free(state, one, machine):
			return machine
	return null


## True if nobody else works on this PC, and if a spare part is there that nobody else has in the hand.
static func _is_free(state: GameState, one: Staff.Person, machine: Machine) -> bool:
	var spares: int = state.inventory.count(machine.dead_part)
	for other: Staff.Person in state.staff:
		if other == one or other.machine_id == 0:
			continue
		if other.machine_id == machine.id:
			return false
		var their: Machine = state.find_machine(other.machine_id)
		if their != null and their.dead_part == machine.dead_part:
			spares -= 1
	return spares > 0


## The spare parts that are missing for the dead parts that somebody sees now, one entry for each piece.
static func missing(state: GameState) -> Array[String]:
	var found: Array[String] = []
	var needs: Dictionary[String, int] = {}
	for machine: Machine in state.machines:
		var id: String = machine.dead_part
		if id.is_empty() or not state.staff.any(func(one: Staff.Person) -> bool:
				return is_on_duty(one.job, machine.site_id, state.hour)):
			continue
		needs[id] = needs.get(id, 0) + 1
		if state.inventory.count(id) + state.ordered_count(id) < needs[id]:
			needs[id] -= 1
			found.append(id)
	return found
