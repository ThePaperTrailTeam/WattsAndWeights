class_name OfficePlayer
extends RefCounted
## Plays the office after a garage game, and writes down what happens. It uses only the commands of
## `GameState`, and it looks at the game one time each day, as a person who is not at the screen
## all the time.

## What a player does in the office. Each plan leaves out one thing, so the report shows its worth.
const PLANS: Dictionary[String, Array] = {
	"all": [],
	"no_technician": ["technician"],
	"no_sales": ["sales"],
	"no_people": ["technician", "sales"],
	"no_ups": ["ups"],
	"no_spares": ["spares"],
	"no_contracts": ["contracts", "sales"],
	"no_training": ["training"],
	"rental": ["contracts", "sales", "training", "ups"],
}
const SIZES: Array[float] = [0.3, 0.45, 0.6, 0.85, 1.0, 1.2]
const TOKENS: Array[float] = [10.0, 20.0, 35.0, 50.0, 80.0, 120.0, 170.0]
## The longest run that this player starts.
const RUN_DAYS: float = 45.0
## A new model must be better by this much.
const BETTER: float = 3.0
const PATIENCE: float = 150.0
const RESERVE: float = 600.0
const LOOK_DAYS: Array[int] = [30, 60, 90, 120, 180, 240, 300, 360]

var state: GameState
var plan: String
var problems: PackedStringArray = PackedStringArray()
var log: Dictionary = {}

var _without: Array = []
var _start: int = 0
## The parts of a PC that are on their way.
var _parts: Array[String] = []

static var _best: Dictionary[String, Array] = {}


func _init(game: GameState, plan_name: String) -> void:
	state = game
	plan = plan_name
	_without = PLANS[plan]
	log = {
		"plan": plan, "offer_day": today(), "move_day": -1, "pcs": {}, "full_day": -1, "profit": {}, "cash": {},
		"signed": 0, "left": 0, "done": 0, "offers": 0, "penalties": 0.0, "faults": 0, "dead_hours": 0, "cuts": 0,
		"trips": 0, "best_quality": 0, "money": {}, "goals": {},
	}
	state.happened.connect(_on_happened)


func today() -> int:
	return state.hour / 24


func does(thing: String) -> bool:
	return not _without.has(thing)


func must(problem: String) -> bool:
	if not problem.is_empty():
		problems.append("day %d: %s" % [today(), problem])
	return problem.is_empty()


func _on_happened(event: Dictionary) -> void:
	match event["type"]:
		"goal_done":
			log["goals"][event["goal"]] = today() - _start
		"contract_offer":
			log["offers"] += 1
		"contract_left":
			log["left"] += 1
		"contract_done":
			log["done"] += 1
		"pc_fault":
			log["faults"] += 1
		"power_cut":
			log["cuts"] += 1
		"office_tripped", "supply_overload", "breaker_tripped":
			log["trips"] += 1


## Plays this many days from the offer of the office.
func play(days: int) -> void:
	_start = today()
	var last: int = _start + days
	while today() < last:
		_decide()
		for hour: int in 24:
			for machine: Machine in state.machines:
				log["dead_hours"] += int(not machine.dead_part.is_empty())
			state.step_hour()
		if log["move_day"] >= 0 and LOOK_DAYS.has(today() - int(log["move_day"])):
			var key: String = str(today() - int(log["move_day"]))
			log["profit"][key] = snappedf(state.daily_profit(), 0.1)
			log["cash"][key] = snappedf(state.cash, 0.1)
			log["pcs"][key] = state.machines_in(Site.OFFICE).size()
	for kind: String in Ledger.KINDS:
		var sum: float = 0.0
		for day: int in range(today() - 30, today()):
			sum += state.ledger.day_total(day, kind)
		log["money"][kind] = snappedf(sum / 30.0, 0.1)
	log["problems"] = problems


func _clean() -> void:
	for site: Site in state.sites:
		if state.dust().of(site.id) >= Dust.TO_CLEAN and state.dust().clean_problem(state, site.id).is_empty():
			must(state.dust().clean(state, site.id))


func _decide() -> void:
	if not state.has_office():
		if state.cash >= Site.MOVE_PRICE + RESERVE:
			if must(state.rent_office()):
				log["move_day"] = today()
				_start = today()
		return
	_clean()
	var office: Site = state.find_site(Site.OFFICE)
	if not state.breaker_on:
		must(state.reset_breaker())
	for number: int in range(0, office.racks.size() + 1):
		if not office.is_cut() and not (office.breaker_on if number == 0 else office.rack(number).breaker_on):
			must(state.reset_breaker(Site.OFFICE, number))
	_repair(office)
	_hire()
	_build()
	_release()
	_sign()
	_give_jobs()
	_train()
	_buy(office)


func _mine() -> Array[Machine]:
	return state.machines_in(Site.OFFICE)


func _repair(_office: Site) -> void:
	for machine: Machine in _mine():
		if machine.dead_part.is_empty():
			continue
		if state.inventory.has(machine.dead_part):
			must(state.swap_part(machine.id))
		elif state.ordered_count(machine.dead_part) == 0 and state.buy_problem(machine.dead_part).is_empty():
			must(state.buy(machine.dead_part))
	if not does("spares") or _mine().size() < 4 or state.cash < RESERVE * 3.0:
		return
	# One spare part of each kind that can die, for the PCs of the office.
	var known: Dictionary[String, bool] = {}
	for machine: Machine in _mine():
		for part: Part in machine.build.all_parts():
			if known.has(part.id) or not FaultBook.WEIGHTS.has(part.type):
				continue
			known[part.id] = true
			if not state.inventory.has(part.id) and state.ordered_count(part.id) == 0 and not _parts.has(part.id) \
					and state.buy_problem(part.id).is_empty():
				must(state.buy(part.id))


func _hire() -> void:
	if does("technician") and state.person(Staff.TECHNICIAN) == null and _mine().size() >= 12:
		must(state.hire(Staff.TECHNICIAN))
	if does("sales") and state.person(Staff.SALES) == null and _mine().size() >= 6:
		must(state.hire(Staff.SALES))


# The PCs

## The parts of the PC for a rack that this player buys today, or an empty list. There are 18
## places only, so of all PCs that pay for themselves nearly as fast, it is the one with the most money.
func _wanted() -> Array[String]:
	var search: PcSearch = PcSearch.on(state.iso_date(), state.catalog)
	var racks: int = state.catalog.of_type("case", true).filter(func(part: Part) -> bool:
		return part.is_rack() and part.is_on_sale(state.iso_date())).size()
	var key: String = "%d %d" % [search.get_instance_id(), racks]
	if not _best.has(key):
		_best[key] = _find_pc(search)
	return _best[key]


func _find_pc(search: PcSearch) -> Array[String]:
	var shop: RackShop = RackShop.new()
	for type: String in PcBuild.SLOTS:
		for part: Part in state.catalog.of_type(type, true):
			if part.is_on_sale(state.iso_date()) and (type != "case" or part.is_rack()):
				shop.add(part)
	var found: Array[Dictionary] = []
	var least: float = INF
	for card: Part in search.cards:
		for count: int in [1, 2]:
			var cards: Array[Part] = []
			for i: int in count:
				cards.append(card)
			var cores: int = ModelMath.cores_for(card.num("tflops") * card.num("efficiency") * float(count))
			var ids: Array[String] = GaragePlayer.pc_with(cards, shop, cores)
			if ids.is_empty() or card.num("vram_gb") * float(count) < 12.0:
				continue
			for need: Array in [["memory", 48.0], ["storage", 1000.0]]:
				var more: Array[String] = search.with_size(GaragePlayer.build_of(ids, state.catalog), need[0], need[1], 0.0)
				if not more.is_empty():
					ids = more
			var machine: Machine = Machine.new()
			machine.build = GaragePlayer.build_of(ids, state.catalog)
			var gain: float = 24.0 * (Market.rent(machine.work_tflops()) - Market.electricity(machine.load_watts * 1.4))
			if gain <= 0.0 or machine.load_watts * 6.0 > Site.RACK_LIMIT_W:
				continue
			var days: float = machine.build.price() / gain
			least = minf(least, days)
			found.append({"ids": ids, "gain": gain, "days": days})
	var best: Dictionary = {}
	for one: Dictionary in found:
		if one["days"] <= minf(least * 1.5, PATIENCE) and (best.is_empty() or one["gain"] > best["gain"]):
			best = one
	var ids: Array[String] = []
	if not best.is_empty():
		ids = best["ids"]
	return ids


func _build() -> void:
	if _parts.is_empty() or not PcSearch.without(_parts, state.inventory).is_empty():
		return
	var build: PcBuild = GaragePlayer.build_of(_parts, state.catalog)
	_parts = []
	must(state.assemble(build, "Rack %d" % (_mine().size() + 1)))


func _buy(office: Site) -> void:
	var count: int = _mine().size()
	var need: int = clampi(ceili(float(count + 1) / 3.0) / 2 + 1, 1, office.racks.size())
	for number: int in range(1, need + 1):
		if not office.rack(number).has_cooling and count > number * 6 - 4 and state.cash > Site.COOLING_PRICE + RESERVE:
			must(state.buy_cooling(number))
	if does("training") and count >= 4 and office.switch_gb == 1 and state.cash > office.switch_price(10) + RESERVE:
		must(state.buy_switch(10))
	for number: int in range(1, office.racks.size() + 1):
		if does("ups") and not office.rack(number).has_ups and count >= number * 6 and state.cash > Site.UPS_PRICE + RESERVE:
			must(state.buy_ups(number))
	if not _parts.is_empty():
		_order_again()
		return
	if count >= office.racks.size() * Site.RACK_PLACES:
		if office.racks.size() == Site.MAX_RACKS:
			if log["full_day"] < 0:
				log["full_day"] = today() - int(log["move_day"])
			return
		if state.cash > office.rack_price() + RESERVE:
			must(state.buy_rack())
		return
	var ids: Array[String] = _wanted()
	if ids.is_empty() or PcSearch.price_of(ids, state.catalog) > state.cash - RESERVE:
		return
	if must(state.buy_all(ids)):
		_parts = ids.duplicate()


## A repair can take a part of the next PC. Then this orders one more.
func _order_again() -> void:
	for id: String in PcSearch.without(_parts, state.inventory):
		if state.ordered_count(id) == 0 and state.buy_problem(id).is_empty():
			must(state.buy(id))


# The models and the work

func _best_model() -> AiModel:
	var best: AiModel = null
	for model: AiModel in state.models:
		if best == null or model.quality > best.quality:
			best = model
	return best


func _release() -> void:
	var best: AiModel = _best_model()
	log["best_quality"] = 0.0 if best == null else snappedf(best.quality, 0.1)
	if best == null or best.id == state.live_model_id or (state.live_model() != null and not does("training")):
		return
	for machine: Machine in state.machines:
		if machine.job == Machine.Job.SERVE:
			must(state.stop(machine.id))
	if must(state.release(best.id)):
		must(state.set_price(state.fair_price()))


## The users that one PC serves with the live model when it is warm.
func _users_of(machine: Machine) -> float:
	return Market.capacity(machine.bandwidth_gbs, state.live_model().params_b) * 0.95


func _sign() -> void:
	if not does("contracts") or state.live_model() == null:
		return
	for one: Contract in state.offers():
		if not state.sign_problem(one.id).is_empty():
			continue
		var pcs: Array[Machine] = _mine()
		if pcs.size() < 2:
			return
		var room: float = 0.0
		for machine: Machine in pcs:
			room += _users_of(machine)
		# One PC more than the contracts need.
		if room - _users_of(pcs[0]) >= float(state.promised_users() + one.users) and must(state.sign_contract(one.id)):
			log["signed"] += 1


## The PCs of the office that must serve, for the contracts of now and one more PC.
func _servers() -> int:
	if state.live_model() == null or state.promised_users() == 0:
		return 0
	var room: float = 0.0
	var count: int = 0
	for machine: Machine in _mine():
		if room >= float(state.promised_users()):
			return count + 1
		room += _users_of(machine)
		count += 1
	return count


func _give_jobs() -> void:
	var servers: int = _servers()
	var serving: int = 0
	for machine: Machine in _mine():
		serving += int(machine.job == Machine.Job.SERVE and machine.dead_part.is_empty())
	for machine: Machine in _mine():
		if serving >= servers or not machine.dead_part.is_empty() or machine.job == Machine.Job.SERVE:
			continue
		if machine.job != Machine.Job.IDLE:
			must(state.stop(machine.id))
		if state.serve_problem(machine.id).is_empty() and must(state.serve(machine.id)):
			serving += 1
	for machine: Machine in state.machines:
		if machine.job != Machine.Job.IDLE or not machine.dead_part.is_empty() or not state.has_power(machine):
			continue
		# In the garage, a PC serves the users of the player while they want more.
		if machine.site_id == Site.GARAGE and state.live_model() != null \
				and state.capacity() < state.target_users() * 0.5 and state.serve_problem(machine.id).is_empty():
			must(state.serve(machine.id))
		elif state.rent_problem(machine.id).is_empty():
			must(state.rent_out(machine.id))


## All free PCs of the office train one model when a much better one is possible.
func _train() -> void:
	if not does("training") or not state.runs.is_empty() or _mine().size() < 4:
		return
	var team: Array[int] = []
	var most: float = INF
	var card_gb: float = INF
	var pc_gb: float = INF
	for machine: Machine in _mine():
		if machine.job != Machine.Job.SERVE and machine.dead_part.is_empty() and state.has_power(machine):
			team.append(machine.id)
			most = minf(most, machine.most_tokens_b())
			card_gb = minf(card_gb, machine.memory_gb)
			pc_gb = minf(pc_gb, machine.pc_memory_gb)
	if team.size() < 2:
		return
	var speed: float = state.team_tflops(team) * 0.97
	var best: Vector2 = Vector2.ZERO
	var old: AiModel = _best_model()
	var least: float = BETTER + (0.0 if old == null else old.quality)
	for size: float in SIZES:
		var memory: float = ModelMath.train_memory_gb(size)
		if memory > card_gb or memory * ModelMath.PC_GB_FOR_CARD_GB > pc_gb:
			continue
		for tokens: float in TOKENS:
			var quality: float = ModelMath.quality(ModelMath.loss(size, tokens, 1.0))
			if tokens <= most and ModelMath.train_hours(size, tokens, speed) <= RUN_DAYS * 24.0 and quality > least:
				least = quality
				best = Vector2(size, tokens)
	if best == Vector2.ZERO:
		return
	for id: int in team:
		if state.find_machine(id).job != Machine.Job.IDLE:
			must(state.stop(id))
	var others: Array[int] = team.slice(1)
	must(state.start_training(team[0], "Office %d" % state.models.size(), best.x, best.y, others))


## A shop whose only cases are rack cases. A `Catalog` leaves them out if the caller does not ask.
class RackShop:
	extends Catalog

	func of_type(type: String, _with_rack: bool = true) -> Array[Part]:
		return super.of_type(type, true)
