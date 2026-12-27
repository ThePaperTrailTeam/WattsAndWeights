class_name Records
extends GameArea
## The achievements of one game. An event gives some of them at once, and a look at the state on each midnight gives
## the others. A free game has none. `RecordStore` keeps the achievements of all games in one file.
##
## The event `record` has `records`, the new ids, and `count`, their number.

const DAY: int = 24
## The achievements in the order in which they show. The texts are in `data/text/records.json`.
const ALL: Array[String] = [
	"first_pc", "first_dollar", "first_model", "confident", "lights_out", "often_dark", "hot", "dust", "second_life",
	"attic", "fix_10", "full_shelf", "users_100", "users_10000", "users_100000", "profit_100", "profit_1000",
	"profit_10000", "cash_million", "one_year", "three_years", "many_models", "quality_50", "quality_70",
	"best_model", "cheat", "court", "gift", "friend", "rival_down", "office", "contracts_5", "staff_5", "research_10",
	"hall", "old_pc", "noise", "full_hall", "generator", "leak", "ups", "debt_free", "shareholder", "mom", "rescued",
	"loved", "hated", "world_20", "robin", "front_page", "challenge",
]
## The events that give an achievement at once.
const AT_ONCE: Dictionary[String, String] = {
	"first_dollar": "first_dollar", "breaker_tripped": "lights_out", "test_cheat": "cheat", "data_case": "court",
	"generator_on": "generator", "water_leak": "leak", "ups_empty": "ups", "loan_done": "debt_free", "rescue_mom": "mom",
	"rescue_done": "rescued", "ending": "front_page",
}
## The events that count: the achievement, and the number for it.
const COUNTED: Dictionary[String, Array] = {
	"breaker_tripped": ["often_dark", 10], "training_done": ["many_models", 25], "contract_done": ["contracts_5", 5],
	"world_answer": ["world_20", 20],
}
const HOT_C: float = 90.0

var done: Array[String] = []
## How many times each event of `COUNTED` came.
var counts: Dictionary[String, int] = {}


func key() -> String:
	return "records"


func step(state: GameState) -> void:
	if state.hour % DAY != 0 or not is_open(state):
		return
	var found: Array[String] = []
	for id: String in ALL:
		if not done.has(id) and is_true(state, id):
			found.append(id)
	_give(state, found)


func mail(state: GameState, event: Dictionary) -> void:
	if not is_open(state):
		return
	var type: String = event["type"]
	var found: Array[String] = []
	if AT_ONCE.has(type):
		found.append(AT_ONCE[type])
	if type == "ending" and event["ending"] == "challenge_won":
		found.append("challenge")
	if type == "ending" and event["ending"] == "challenge_lost":
		found.clear()
	if COUNTED.has(type):
		counts[type] = counts.get(type, 0) + 1
		if counts[type] >= int(COUNTED[type][1]):
			found.append(COUNTED[type][0])
	_give(state, found.filter(func(id: String) -> bool: return not done.has(id)))


static func is_open(state: GameState) -> bool:
	return state.rules().kind != GameSetup.SANDBOX


func _give(state: GameState, ids: Array) -> void:
	if ids.is_empty():
		return
	done.append_array(ids)
	state._events.append({"type": "record", "records": ids, "count": ids.size()})


## True if the state of now gives the achievement. The ones from events are never true here.
static func is_true(state: GameState, id: String) -> bool:
	match id:
		"first_pc":
			return not state.machines.is_empty()
		"first_model":
			return not state.models.is_empty()
		"confident":
			return state.live_model() != null and state.live_model().quality < 10.0
		"hot":
			return state.machines.any(func(machine: Machine) -> bool:
				return machine.is_on and state.has_power(machine) and machine.temperature(state.room_of(machine)) >= HOT_C)
		"dust":
			return state.sites.any(func(site: Site) -> bool: return state.dust().of(site.id) >= 1.0)
		"second_life":
			return state.machines.any(func(machine: Machine) -> bool: return machine.is_on and machine.used_parts.size() >= 4)
		"attic":
			return state.inventory.size() >= 30
		"fix_10":
			return state.repairs_done >= 10
		"full_shelf":
			return state.machines_in(Site.GARAGE).size() >= GameState.MAX_MACHINES
		"users_100", "users_10000", "users_100000":
			return state.users >= id.get_slice("_", 1).to_float()
		"profit_100", "profit_1000", "profit_10000":
			return state.daily_profit() >= id.get_slice("_", 1).to_float()
		"cash_million":
			return state.cash >= 1e6
		"one_year", "three_years":
			return state.hour - _first_hour(state) >= (1 if id == "one_year" else 3) * 365 * DAY
		"quality_50", "quality_70":
			return Rivals.best_quality(state) >= id.get_slice("_", 1).to_float()
		"best_model":
			return state.live_model() != null and state.rivals().table(state)[0] == null
		"gift":
			return not state.rivals().opened.is_empty()
		"friend":
			return not state.rivals().partner_id.is_empty()
		"rival_down":
			return state.rivals().list.any(func(rival: Rival) -> bool: return rival.is_closed and rival.closed_hour > _first_hour(state))
		"office":
			return state.has_office()
		"hall":
			return state.has_hall()
		"staff_5":
			return state.staff.size() >= 5
		"research_10":
			return state.lab().done.size() >= 10
		"old_pc":
			return state.has_hall() and state.machines_in(Site.GARAGE).any(func(machine: Machine) -> bool: return machine.is_on)
		"noise", "full_hall":
			return state.has_hall() and state.machines_in(Site.HALL).size() >= (8 if id == "noise" else 32)
		"shareholder":
			return not state.investors().shares.is_empty()
		"loved":
			return state.standing().trust >= 85.0
		"hated":
			return state.standing().trust <= 15.0
		"robin":
			return state.story().choice == "partner"
	return false


## The first hour of this game. A challenge can start in a later year.
static func _first_hour(state: GameState) -> int:
	var id: String = state.rules().challenge
	return 0 if id.is_empty() else int(HouseRules.CHALLENGES[id]["start"]) * DAY


func to_dict() -> Dictionary:
	return {"done": done.duplicate(), "counts": counts.duplicate()}


func read(data: Dictionary, _state: GameState) -> void:
	if data.get("done") is Array:
		for id: Variant in data["done"]:
			if id is String and ALL.has(id) and not done.has(id):
				done.append(id)
	if data.get("counts") is Dictionary:
		for type: Variant in data["counts"]:
			var count: Variant = data["counts"][type]
			if type is String and COUNTED.has(type) and (count is int or count is float) and count >= 0 and count < GameState.MAX_COUNT:
				counts[type] = int(count)
