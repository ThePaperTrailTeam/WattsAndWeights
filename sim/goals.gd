class_name Goals
extends RefCounted
## The goals of the garage, in the order in which they show. They are pure checks on the state.
## All functions are static.

const LIST: Array[String] = [
	"second_pc", "repairs_3", "quality_20", "day_20", "cool_4", "day_50", "fast_line", "circuit",
	"full_shelf", "quality_50", "day_200",
]
## The PCs that must work at the same time for `cool_4`.
const COOL_PCS: int = 4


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
			return Vector2(state.machines.size(), GameState.MAX_MACHINES)
		"quality_50":
			return Vector2(_best_quality(state), 50)
		"day_200":
			return Vector2(state.daily_profit(), 200)
	return Vector2(0, 1)


static func is_done(id: String, state: GameState) -> bool:
	var now: Vector2 = progress(id, state)
	return now.x >= now.y


## The screens show the quality with no fraction, so the goal uses the same number.
static func _best_quality(state: GameState) -> float:
	var best: float = 0.0
	for model: AiModel in state.models:
		best = maxf(best, roundf(model.quality))
	return best


## The PCs that work and are not hot. While one of them is hot, the goal is never complete.
static func _cool_pcs(state: GameState) -> int:
	var room_c: float = state.temperature()
	var cool: int = 0
	var is_one_hot: bool = false
	for machine: Machine in state.machines:
		if not machine.is_on or machine.job == Machine.Job.IDLE:
			continue
		if machine.temperature(room_c) > RoomPower.HOT_C:
			is_one_hot = true
		else:
			cool += 1
	return mini(cool, COOL_PCS - 1) if is_one_hot else cool
