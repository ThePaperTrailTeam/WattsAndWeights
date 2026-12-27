extends SceneTree
## Plays seeded games and writes one hash for each day. A change of the code that keeps the behaviour gives
## the same file. Run it before and after such a change, and compare the two files:
##
##     Godot --headless --path . --script tools/state_hash.gd -- OUTPUT_FILE [DAYS] [SEED]
##
## With no seed, it plays all games, one after the other. The seeds are in `GARAGE_SEEDS` and `RANDOM_SEEDS`.
## A hash holds the full save, the events, the answer of each command, and the answers of the questions. The
## player of the last games sends random commands, also bad ones, in the garage, the office, and the hall.

## The commands with their arguments. A letter is a kind of value in `_value`. A command that stands here
## two times comes more often.
const COMMANDS: Array[String] = [
	"assemble b t", "assemble b t s", "assemble b t s", "assemble b t s", "buy p", "buy_all q", "buy_all q",
	"sell_part p", "rebuild m b t", "swap_part m", "swap_part m", "sell_machine m", "take_apart m",
	"order_line l", "order_second_line", "end_second_line", "buy_item i", "use_item i",
	"start_training m t z k", "start_training m t z k o", "start_training m t z k o", "join_training m x",
	"serve m", "serve m", "serve m", "serve m", "rent_out m", "release x", "release x", "set_price $", "stop m",
	"open_api", "open_api", "close_api", "set_api_price $",
	"take_repair", "refuse_repair", "give_back_repair", "finish_repair f", "finish_repair f",
	"reset_breaker s", "reset_breaker s r", "reset_breaker s r",
	"order_power_work w", "order_power_work w", "lower_contract", "end_power_line",
	"buy_rack s", "buy_rack s", "buy_cooling r s", "buy_cooling r s", "buy_ups r s", "buy_ups r s", "buy_switch g s",
	"save_plan b t", "rename_plan n t", "delete_plan n", "order_copies n #", "order_copies n #", "order_copies n #",
	"serve_copies n", "serve_copies n", "stop_copies n",
	"start_shift r", "start_shift r", "end_shift r", "start_night_training r t z k", "start_night_training r t z k",
	"end_night_training r", "sign_contract c", "sign_contract c", "sign_contract c", "decline_contract c",
	"take_loan a", "take_loan a", "pay_back_loan", "hire j", "hire j", "hire j", "let_go j",
]
const QUESTIONS: Array[String] = [
	"date_text", "buy_problem p", "buy_all_problem q", "next_delivery_hour", "ordered_count p", "line_problem l",
	"second_line_problem", "end_second_line_problem", "line_users", "user_limit", "ports", "ports_used",
	"item_problem i", "sell_share", "heat_change s", "machine_cut s", "temperature_without m s", "power_limit s",
	"equipment_preview i", "assemble_problem b s", "full_problem", "full_racks_problem s", "rebuild_problem m b",
	"swap_problem m", "training_problem m t z k o", "join_problem m x", "serve_problem m", "rent_problem m",
	"rent_per_hour", "release_problem x", "api_problem", "take_apart_problem m", "repair_days_left",
	"take_repair_problem", "repair_finish_problem b", "repair_wanted_type b", "fair_price", "target_users",
	"capacity", "paying_users", "net_per_second", "daily_profit", "goal", "power_watts s", "rack_watts r s",
	"temperature s", "hall_power_per_hour", "power_work_problem w", "full_hall_watts", "lower_contract_problem",
	"end_power_line_problem", "rack_problem s", "cooling_problem r s", "ups_problem r s", "switch_problem g s",
	"move_problem", "hall_problem", "save_plan_problem b t", "free_places", "order_copies_problem n #",
	"serve_copies_problem n", "stop_copies_problem n", "shift_problem r", "night_problem r t z k", "promised_users",
	"office_capacity", "contract_money_per_hour", "sign_problem c", "api_room", "api_users", "api_money_per_day",
	"loan_most", "loan_problem a", "pay_back_problem", "applicant j", "wages_per_hour", "hire_problem j",
	"office_rent_per_hour", "free_place s", "has_light s",
]
## Games in the garage with a player who has a plan, and then games with random commands.
const GARAGE_SEEDS: Array[int] = [1, 2]
const RANDOM_SEEDS: Array[int] = [3, 4, 5, 6]
const COMMANDS_PER_DAY: int = 14
const OFFICE_DAY: int = 25
const HALL_DAY: int = 60
## The player looks for new parts after this many days. The search is the slow part of this program.
const SHOP_DAYS: int = 100
const LATE_YEARS: int = 5
const RELOAD_DAYS: int = 40
## After this many days, the player takes a loan and has nearly no money for some time. This is for the
## warnings and the letters of the bank.
const RICH_DAYS: int = 90
const POOR_DAYS: int = 40
## A model of this quality comes from nowhere on the first day of the office, and the next one with the hall.
const QUALITIES: Dictionary[int, float] = {OFFICE_DAY: 55.0, HALL_DAY: 72.0, 200: 85.0}

var _file: FileAccess
var _state: GameState
var _dice: RandomNumberGenerator = RandomNumberGenerator.new()
var _heard: HashingContext
## The number of each event and of each command that succeeded. They show what the games reached.
var _counts: Dictionary[String, int] = {}
var _builds: Dictionary[String, PcBuild] = {}
var _fixes: Dictionary[String, RepairFix] = {}


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_file = null if args.is_empty() else FileAccess.open(args[0], FileAccess.WRITE)
	if _file == null:
		print("state_hash.gd needs: OUTPUT_FILE [DAYS] [SEED]")
		quit(1)
		return
	var days: int = args[1].to_int() if args.size() > 1 else 300
	var only: int = args[2].to_int() if args.size() > 2 else 0
	for seed_value: int in GARAGE_SEEDS:
		if only != 0 and only != seed_value:
			continue
		var player: GaragePlayer = GaragePlayer.new(seed_value, true, seed_value == 2)
		_watch(player.state)
		for day: int in range(1, days / 2 + 1):
			player.play(day)
			_write("garage %d" % seed_value)
	for seed_value: int in RANDOM_SEEDS:
		if only == 0 or only == seed_value:
			_play_random(seed_value, days)
	_counts.sort()
	print(JSON.stringify(_counts, "  "))
	quit()


func _watch(state: GameState) -> void:
	_state = state
	_heard = HashingContext.new()
	_heard.start(HashingContext.HASH_MD5)
	_state.happened.connect(_on_happened)


func _on_happened(event: Dictionary) -> void:
	_count(event["type"])
	_hear(event)


func _count(key: String) -> void:
	_counts[key] = _counts.get(key, 0) + 1


func _hear(value: Variant) -> void:
	_heard.update((var_to_str(value) + "\n").to_utf8_buffer())


## The hash of a day holds all that came since the last one.
func _write(game: String) -> void:
	_hear(JSON.stringify(_state.to_dict(), "", false, true))
	_file.store_line("%s day %d %s" % [game, _state.hour / 24, _heard.finish().hex_encode()])
	_heard.start(HashingContext.HASH_MD5)


func _play_random(seed_value: int, days: int) -> void:
	_dice.seed = seed_value
	_fixes.clear()
	_watch(GameState.create(Catalog.load_dir("res://data/parts"), seed_value))
	# In every second game, it is some years later, with cards that need much more power.
	if seed_value % 2 == 0:
		_state.hour = LATE_YEARS * 365 * 24
	_state.cash = 3e6 if seed_value % 2 == 1 else 4e5
	for day: int in days:
		if day == OFFICE_DAY:
			_state.is_office_offered = true
			_send("rent_office")
		if day == HALL_DAY - 3 and not _state.goals_done.has("day_2000"):
			_state.goals_done.append("day_2000")
		if day == HALL_DAY:
			_send("rent_hall")
		if QUALITIES.has(day):
			var model: AiModel = AiModel.new()
			model.id = _state._take_id()
			model.name = "Gift %d" % day
			model.params_b = 1.0
			model.tokens_b = 50.0
			model.quality = QUALITIES[day]
			_state.models.append(model)
		var of_cycle: int = day % (RICH_DAYS + POOR_DAYS)
		if of_cycle == RICH_DAYS:
			_try("take_loan", [_state.loan_most()])
		if of_cycle >= RICH_DAYS:
			_state.cash = minf(_state.cash, 50.0)
		elif of_cycle == 0:
			_state.cash = maxf(_state.cash, 1e6)
		if day % RELOAD_DAYS == RELOAD_DAYS - 1:
			_reload()
		if day % SHOP_DAYS == 0:
			_builds.clear()
		for hour: int in 24:
			for i: int in COMMANDS_PER_DAY:
				if _dice.randi() % 24 == 0:
					_send(COMMANDS[_dice.randi() % COMMANDS.size()])
			_state.step_hour()
		_help()
		for question: String in QUESTIONS:
			_ask(question)
		_write("random %d" % seed_value)


## Random commands alone leave most PCs with no work, so this helps each day.
func _help() -> void:
	for site: Site in _state.sites:
		for number: int in range(0, site.racks.size() + 1):
			if _dice.randi() % 3 == 0 and not (site.breaker_on if number == 0 else site.rack(number).breaker_on):
				_try("reset_breaker", [site.id, number])
	for machine: Machine in _state.machines.duplicate():
		if not machine.dead_part.is_empty() and _dice.randi() % 4 == 0:
			_state.inventory.append(machine.dead_part)
	var best: AiModel = null
	for model: AiModel in _state.models:
		if best == null or model.quality > best.quality:
			best = model
	if best != null and best.id != _state.live_model_id:
		for machine: Machine in _state.machines:
			if machine.job == Machine.Job.SERVE:
				_state.stop(machine.id)
		_try("release", [best.id])
		_try("set_price", [_state.fair_price()])
	# One more PC. Some of them have a power supply that is too small.
	var build: PcBuild = _build()
	_state.inventory.append_array(_ids(build))
	_try("assemble", [build, "Gift"])
	for site: Site in _state.sites:
		if site.has_racks() and _dice.randi() % 6 == 0:
			_try("buy_rack", [site.id])
			_try("buy_ups", [_dice.randi_range(1, 4), site.id])
	_train()
	for machine: Machine in _state.machines.duplicate():
		var is_weak: bool = machine.load_watts > machine.supply_watts
		if machine.job == Machine.Job.IDLE and (not is_weak or _dice.randi() % 20 == 0):
			_try(_pick(["serve", "serve", "serve", "rent_out", "stop"]), [machine.id])
	for one: Contract in _state.offers():
		_try("sign_contract", [one.id])


## Two PCs of one place start a run, and a third one joins them at once.
func _train() -> void:
	var pcs: Array[Machine] = _state.machines_in(_pick([Site.GARAGE, Site.OFFICE, Site.HALL]))
	if pcs.is_empty() or _dice.randi() % 6 != 0:
		return
	var first: int = _dice.randi() % pcs.size()
	var team: Array[int] = []
	for machine: Machine in pcs.slice(first, first + 3):
		_try("stop", [machine.id])
		team.append(machine.id)
	_try("start_training", [team[0], "Team", 0.1, 20.0, team.slice(1, 2)])
	if team.size() == 3 and not _state.runs.is_empty():
		_try("join_training", [team[2], _state.runs[-1].model.id])


func _try(command: String, values: Array) -> void:
	var answer: String = _state.callv(command, values)
	_hear([command, answer])
	if answer.is_empty():
		_count(command)


func _reload() -> void:
	var loaded: GameState = GameState.from_dict(_state.to_dict(), _state.catalog)
	_hear(loaded == null)
	_count("load failed" if loaded == null else "load")
	if loaded != null:
		_hear(loaded.load_notice)
		_state.happened.disconnect(_on_happened)
		_state = loaded
		_state.happened.connect(_on_happened)


func _send(line: String) -> void:
	var answer: String = _ask(line)
	if answer.is_empty():
		_count(line.get_slice(" ", 0))


func _ask(line: String) -> Variant:
	var words: PackedStringArray = line.split(" ")
	var values: Array = []
	for i: int in range(1, words.size()):
		values.append(_value(words[i]))
	var answer: Variant = _state.callv(words[0], values)
	_hear([words[0], answer])
	return answer


func _pick(list: Array) -> Variant:
	return null if list.is_empty() else list[_dice.randi() % list.size()]


func _value(kind: String) -> Variant:
	match kind:
		"m":
			var machine: Machine = _pick(_state.machines)
			return 0 if machine == null else machine.id
		"o":
			var first: Machine = _pick(_state.machines)
			var mates: Array[int] = []
			if first != null:
				mates = _state.team_mates(first.id).slice(0, 3)
			return mates
		"x":
			var ids: Array = _state.models.map(func(one: AiModel) -> int: return one.id)
			ids.append_array(_state.runs.map(func(one: TrainingRun) -> int: return one.model.id))
			return 0 if ids.is_empty() else _pick(ids)
		"c":
			return 0 if _state.contracts.is_empty() else (_pick(_state.contracts) as Contract).id
		"n":
			return 0 if _state.plan_book.plans.is_empty() else (_pick(_state.plan_book.plans) as ServerPlan).id
		"p":
			var ids: Array[String] = _ids(_build())
			return "none" if ids.is_empty() else _pick(ids)
		"q":
			return _ids(_build())
		"b":
			return _build()
		"f":
			return PcBuild.new() if _state.repair == null else _fixed(_state.repair)
		"l":
			return _pick(_state.internet.plans.all().map(func(one: LinePlan) -> String: return one.id))
		"i":
			return _pick(_state.item_catalog.all().map(func(one: StoreItem) -> String: return one.id))
		"j":
			return _pick(Staff.all_jobs())
		"w":
			return _pick(HallPower.WORKS)
		"s":
			return _pick([Site.GARAGE, Site.OFFICE, Site.HALL, Site.HALL])
		"r":
			return _dice.randi_range(1, 4)
		"g":
			return _pick(Site.SWITCH_SPEEDS)
		"#":
			return _dice.randi_range(1, 5)
		"t":
			return "Name %d" % _dice.randi_range(0, 999)
		"z":
			return _pick([0.1, 0.3, 0.6, 1.0, 3.0])
		"k":
			return _pick([1.0, 5.0, 20.0, 60.0])
		"$":
			return _dice.randf_range(0.5, 30.0)
		"a":
			return Bank.STEP * float(_dice.randi_range(1, 6))
	return null


static func _ids(build: PcBuild) -> Array[String]:
	var ids: Array[String] = []
	for part: Part in build.all_parts():
		ids.append(part.id)
	return ids


## The cheapest PC of today for one of the three places.
func _build() -> PcBuild:
	var kind: String = _pick(["shelf", "rack", "server"] if _state.has_office() else ["shelf"])
	if not _builds.has(kind):
		var shop: Catalog = CaseShop.new()
		for type: String in PcBuild.SLOTS:
			for part: Part in _state.catalog.of_type(type, true):
				var fits: bool = part.is_server() == (kind == "server") and part.is_rack() == (kind != "shelf")
				if part.is_on_sale(_state.iso_date()) and (type != "case" or fits) and (type == "case" or kind == "server" or not part.is_server()):
					shop.add(part)
		# In the late games, the PCs need so much power that breakers trip.
		var ids: Array[String] = _hungry(shop) if _state.rng.seed % 2 == 0 else GaragePlayer.best_pc(shop)
		_builds[kind] = GaragePlayer.build_of(ids, _state.catalog)
		_builds[kind + " weak"] = _weak(_builds[kind])
	return _builds[kind if _dice.randi() % 10 > 0 else kind + " weak"]


## A PC with four or two of the cards that draw the most power.
func _hungry(shop: Catalog) -> Array[String]:
	var cards: Array[Part] = shop.of_type("gpu")
	cards.sort_custom(func(a: Part, b: Part) -> bool: return a.num("watts") > b.num("watts"))
	for count: int in [4, 2]:
		for card: Part in cards.slice(0, 4):
			var same: Array[Part] = []
			for i: int in count:
				same.append(card)
			var found: Array[String] = GaragePlayer.pc_with(same, shop)
			if not found.is_empty():
				return found
	return []


## The same PC with the smallest power supply of the shop.
func _weak(build: PcBuild) -> PcBuild:
	var ids: Array[String] = []
	var smallest: Part = GaragePlayer.cheapest(_state.catalog, "psu", func(part: Part) -> bool:
		return part.num("capacity_w") <= 450.0 and part.is_on_sale(_state.iso_date()))
	for part: Part in build.all_parts():
		ids.append(smallest.id if part.type == "psu" and smallest != null else part.id)
	return GaragePlayer.build_of(ids, _state.catalog)


func _fixed(job: RepairJob) -> PcBuild:
	if not _fixes.has(job.id):
		_fixes[job.id] = RepairFix.cheapest(job, GaragePlayer.on_sale(_state.catalog, _state.iso_date()))
	var fix: RepairFix = _fixes[job.id]
	for id: String in fix.new_parts:
		_state.inventory.append(id)
	return fix.build


## A shop that also shows its cases for racks.
class CaseShop:
	extends Catalog

	func of_type(type: String, _with_rack: bool = true) -> Array[Part]:
		return super.of_type(type, true)
