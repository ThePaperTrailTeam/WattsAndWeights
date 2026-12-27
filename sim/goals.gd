class_name Goals
extends RefCounted
## The goals of the garage, the office, and the hall, in the order in which they show. They are pure checks on the state.
## All functions are static.

const LIST: Array[String] = [
	"second_pc", "repairs_3", "quality_20", "day_20", "cool_4", "day_50", "fast_line", "circuit",
	"full_shelf", "quality_50", "day_200",
]
## The goals after the offer of the office.
const OFFICE: Array[String] = ["office", "first_rack", "first_contract", "first_hire", "team_run", "day_500", "day_1000", "quality_60", "day_2000"]
## The goals after the offer of the hall.
const HALL: Array[String] = ["hall", "first_server", "first_copies", "server_rack", "first_api", "day_3000", "servers_8", "more_power", "day_5000", "backup_power", "servers_32", "day_10000"]
## The PCs that must work at the same time for `cool_4`.
const COOL_PCS: int = 4


## The goals that this company has now.
static func of(state: GameState) -> Array[String]:
	var ids: Array[String] = LIST.duplicate()
	# A challenge can take a goal away.
	if state.rules() != null and not state.rules().item_problem(HouseRules.CIRCUIT).is_empty():
		ids.erase("circuit")
	if state.is_office_offered:
		ids.append_array(OFFICE)
	if state.is_hall_offered:
		ids.append_array(HALL)
	return ids


static func is_known(id: String) -> bool:
	return LIST.has(id) or OFFICE.has(id) or HALL.has(id)


## How much is done now (`x`), and how much is needed (`y`). An unknown goal gives 0 of 1.
static func progress(id: String, state: GameState) -> Vector2:
	match id:
		"second_pc":
			return Vector2(state.machines.size(), 2)
		"repairs_3":
			return Vector2(state.repairs_done, 3)
		"quality_20":
			return Vector2(_best_quality(state), 20)
		"day_20":
			return Vector2(state.daily_profit(), 20)
		"cool_4":
			return Vector2(_cool_pcs(state), COOL_PCS)
		"day_50":
			return Vector2(state.daily_profit(), 50)
		"fast_line":
			var is_faster: bool = state.internet.plan().users() > state.internet.plans.first().users()
			return Vector2(1.0 if is_faster else 0.0, 1)
		"circuit":
			return Vector2(1.0 if state.power_limit() > RoomPower.LIMIT_W else 0.0, 1)
		"full_shelf":
			return Vector2(state.machines_in(Site.GARAGE).size(), GameState.MAX_MACHINES)
		"quality_50":
			return Vector2(_best_quality(state), 50)
		"day_200":
			return Vector2(state.daily_profit(), 200)
		"office":
			return Vector2(1.0 if state.has_office() else 0.0, 1)
		"first_rack":
			return Vector2(state.machines_in(Site.OFFICE).size(), Site.RACK_PLACES)
		"first_contract":
			return Vector2(mini(state.signed_contracts().size(), 1), 1)
		"first_hire":
			return Vector2(mini(state.staff.size(), 1), 1)
		"team_run":
			var most: int = 0
			for run: TrainingRun in state.runs:
				most = maxi(most, run.machine_ids.size())
			return Vector2(most, 2)
		"quality_60":
			return Vector2(_best_quality(state), 60)
		"day_500":
			return Vector2(state.daily_profit(), 500)
		"day_1000":
			return Vector2(state.daily_profit(), 1000)
		"day_2000":
			return Vector2(state.daily_profit(), 2000)
		"hall":
			return Vector2(1.0 if state.has_hall() else 0.0, 1)
		"first_server":
			return Vector2(_servers(state), 1)
		"first_copies":
			var has_any: bool = state.plan_book.waiting() > 0 \
					or state.plan_book.plans.any(func(plan: ServerPlan) -> bool: return plan.ordered > 0)
			return Vector2(1.0 if has_any else 0.0, 1)
		"server_rack":
			return Vector2(_servers(state), SiteKind.HALL_RACK_PLACES)
		"first_api":
			return Vector2(1.0 if ApiDesk.sum(state.api.paid) > 0.0 else 0.0, 1)
		"servers_8":
			return Vector2(_servers(state), 2 * SiteKind.HALL_RACK_PLACES)
		"more_power":
			return Vector2(state.power_limit(Site.HALL) / 1000.0, (SiteKind.HALL_LIMIT_W + HallPower.STEP_W) / 1000.0)
		"backup_power":
			var power: HallPower = state.hall_power()
			return Vector2(1.0 if power != null and (power.has_line or power.has_generator) else 0.0, 1)
		"servers_32":
			return Vector2(_servers(state), SiteKind.HALL_RACKS * SiteKind.HALL_RACK_PLACES)
		"day_3000":
			return Vector2(state.daily_profit(), 3000)
		"day_5000":
			return Vector2(state.daily_profit(), 5000)
		"day_10000":
			return Vector2(state.daily_profit(), 10000)
	return Vector2(0, 1)


static func is_done(id: String, state: GameState) -> bool:
	var now: Vector2 = progress(id, state)
	return now.x >= now.y


## The PCs with a server case. A PC with a rack case can stand in the hall too, but it is no server.
static func _servers(state: GameState) -> int:
	return state.machines_in(Site.HALL).filter(
			func(machine: Machine) -> bool: return GameState.needs_hall(machine.build)).size()


## The screens show the quality with no fraction, so the goal uses the same number.
static func _best_quality(state: GameState) -> float:
	var best: float = 0.0
	for model: AiModel in state.models:
		best = maxf(best, roundf(model.quality))
	return best


## The PCs that work and are not hot. While one of them is hot, the goal is never complete.
static func _cool_pcs(state: GameState) -> int:
	var cool: int = 0
	var is_one_hot: bool = false
	for machine: Machine in state.machines:
		if not machine.is_on or machine.job == Machine.Job.IDLE:
			continue
		if machine.temperature(state.room_of(machine)) > RoomPower.HOT_C:
			is_one_hot = true
		else:
			cool += 1
	return mini(cool, COOL_PCS - 1) if is_one_hot else cool
