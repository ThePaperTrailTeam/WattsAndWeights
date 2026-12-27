class_name StylePlayer
extends RefCounted
## Plays one game in one style, and writes down what happens. It uses only the commands of
## `GameState`, so it can do nothing that a person cannot do.

## The equipment that can pay for itself. The circuit and the switch come with the thing that
## needs them.
const CIRCUIT: String = "garage_circuit"
const SWITCH: String = "garage_switch"
## The report counts a thing as useful if it pays for itself in this many days. It is the limit of
## `test_pacing`, and it is the same for each style.
const USEFUL_DAYS: float = 90.0
## Below this many dollars, a player has no cash.
const NO_CASH: float = 50.0
const SIZES: Array[float] = [0.1, 0.15, 0.2, 0.25, 0.3, 0.37, 0.45, 0.52, 0.6, 0.7, 0.85, 1.0]
const TOKENS: Array[float] = [2.0, 3.0, 5.0, 7.0, 10.0, 12.0, 14.0, 17.0, 20.0, 25.0, 35.0, 50.0]
## The quality of the goal `quality_50`. The screens and the goal use whole numbers.
const GOAL_QUALITY: float = 49.5
## The report compares the income of the users and of the rent in this number of days at the end.
const LAST_DAYS: int = 30
const MONEY_DAYS: Array[int] = [30, 60, 90, 120, 180, 240, 300, 364]

var state: GameState
var style: PlayStyle
var problems: PackedStringArray = PackedStringArray()
## The numbers for the report. `BalanceReport` reads them.
var log: Dictionary = {}

var _search: PcSearch
## The thing that is on its way: `parts` of a PC, and the `machine` that gets them, or 0.
var _project: Dictionary = {}
## The new parts that the player paid for the repair on the workbench, or null.
var _paid_fix: RepairFix = null
var _next_look: int = 0
var _idle_row: int = 0

## The cheapest fix of each repair for each shop. All games of a process share it.
static var _fixes: Dictionary[String, RepairFix] = {}
static var _fix_parts: Catalog = null


func _init(style_name: String, seed_value: int, parts: Catalog, shop: ItemCatalog = null,
		lines: LineCatalog = null) -> void:
	state = GameState.create(parts, seed_value, shop, lines)
	style = PlayStyle.make(style_name, seed_value)
	log = {
		"style": style_name, "seed": seed_value, "goals": {}, "first_pc": -1, "second_pc": -1,
		"days": 0, "nothing": 0, "longest_nothing": 0, "longest_early": 0, "waiting": 0, "no_cash": 0, "debt": 0,
		"dead_end": -1, "stuck": 0, "trips": 0, "profit": {}, "cash": {}, "money": {}, "last_money": {},
		"parts": {}, "items": {}, "lines": {}, "line_days": {}, "best_line_days": {},
		"limit_days": {}, "second_line": -1, "second_line_best_days": 0, "switch_best_days": 0,
		"most_serving": 0, "models": [], "repairs": {}, "pcs": 0, "swaps": 0, "grown": 0, "paybacks": [],
	}
	state.happened.connect(_on_happened)


## The parts of the game, and the parts of one more file if the path is not empty. Null after an error.
static func parts_with(more: String) -> Catalog:
	var parts: Catalog = Catalog.load_dir("res://data/parts")
	if not more.is_empty():
		var extra: Catalog = Catalog.from_text(FileAccess.get_file_as_string(more))
		parts.errors.append_array(extra.errors)
		for type: String in PcBuild.SLOTS:
			for part: Part in extra.of_type(type):
				parts.add(part)
	if parts.errors.is_empty():
		return parts
	print("\n".join(parts.errors))
	return null


func today() -> int:
	return state.hour / 24


func play(last_day: int) -> void:
	while today() < last_day:
		_decide()
		_look()
		for hour: int in 24:
			state.step_hour()
		_count_money()
	for kind: String in Ledger.KINDS:
		log["last_money"][kind] = 0.0
		for day: int in range(maxi(today() - LAST_DAYS, 0), today()):
			log["last_money"][kind] += state.ledger.day_total(day, kind)
	log["problems"] = problems


func must(problem: String) -> bool:
	if not problem.is_empty():
		problems.append("day %d: %s" % [today(), problem])
	return problem.is_empty()


func _on_happened(event: Dictionary) -> void:
	match event["type"]:
		"goal_done":
			log["goals"][event["goal"]] = today()
		"breaker_tripped", "supply_overload":
			log["trips"] += 1
		"training_done":
			var model: AiModel = state.find_model(event["model_id"])
			(log["models"] as Array).append({
				"day": today(), "size": model.params_b, "tokens": model.tokens_b,
				"quality": model.quality,
			})


func _decide() -> void:
	_search = PcSearch.on(state.iso_date(), state.catalog)
	if not state.breaker_on:
		must(state.reset_breaker())
	for site: Site in state.sites:
		if state.dust().of(site.id) >= Dust.TO_CLEAN and state.dust().clean_problem(state, site.id).is_empty():
			must(state.dust().clean(state, site.id))
	if state.machines.is_empty():
		_first_pc()
		return
	if style.does_repair:
		_repair()
	if log["second_pc"] < 0 and state.machines.size() == 1 \
			and state.cash >= PcSearch.price_of(GaragePlayer.cheapest_pc(_search.shop), state.catalog):
		log["second_pc"] = today()
	_finish_project()
	if today() < _next_look:
		return
	_next_look = today() + style.pause
	_release()
	_train()
	_give_jobs()
	_buy()


func _sum() -> GarageSum:
	var sum: GarageSum = GarageSum.of(state)
	sum.can_rent = style.does_rent and today() >= style.rent_day
	sum.is_price_exact = style.is_price_exact
	sum.price_share = style.price_share
	return sum


# The first PC

func _first_pc() -> void:
	if not state.orders.is_empty():
		return
	if state.inventory.is_empty():
		_order(_first_parts())
	else:
		_build_first()


func _first_parts() -> Array[String]:
	if style.follows_notes:
		return _beginner_parts()
	var best: Array[String] = GaragePlayer.cheapest_pc(_search.shop)
	var best_share: float = 0.0
	if style.name == "repairs":
		return best
	for ids: Array[String] in _search.pcs:
		var price: float = PcSearch.price_of(ids, state.catalog)
		if price > state.cash - style.reserve:
			continue
		var sum: GarageSum = GarageSum.of(state)
		sum.add_pc(_machine_of(ids))
		if sum.net() / price > best_share:
			best_share = sum.net() / price
			best = ids
	return best


## The notes say "Buy one part of each type". Many players take the part that the shop shows
## first, and the others take one that they like. The cash must hold the other types.
func _beginner_parts() -> Array[String]:
	var starters: Dictionary[String, Part] = {}
	var left: float = state.cash
	for type: String in PcBuild.SLOTS:
		for part: Part in _search.shop.of_type(type):
			if part.is_starter or not starters.has(type):
				starters[type] = part
		left -= starters[type].price
	var ids: Array[String] = []
	for type: String in PcBuild.SLOTS:
		var first: Part = starters[type]
		var picked: Part = first
		if style.rng.randf() < 0.4:
			var others: Array[Part] = _search.shop.of_type(type).filter(func(part: Part) -> bool:
				return part.price - first.price <= left)
			picked = others[style.rng.randi_range(0, others.size() - 1)]
		left -= picked.price - first.price
		ids.append(picked.id)
	return ids


## Builds the first PC. A player with a part that does not fit sells some parts and buys the
## cheapest ones that fit. This way must cost the least of all ways. With no such way, the game is at
## a dead end, because no customer brings a repair to a garage with no PC.
func _build_first() -> void:
	var best: Dictionary = {}
	for sold: Array[String] in _first_sales():
		var plan: Dictionary = _first_plan(sold)
		if not plan.is_empty() and (best.is_empty() or plan["cost"] < best["cost"] - 0.01):
			best = plan
	if best.is_empty():
		if log["dead_end"] < 0:
			log["dead_end"] = today()
		return
	for id: String in best["sold"]:
		must(state.sell_part(id))
	if not (best["new"] as Array).is_empty():
		_order(best["new"])
	elif must(state.assemble(best["build"], "Rig 1")):
		log["pcs"] += 1
		log["first_pc"] = today()


## Each group of parts that the player can sell, also no part and all parts.
func _first_sales() -> Array[Array]:
	var found: Array[Array] = []
	for bits: int in 1 << state.inventory.size():
		var group: Array[String] = []
		for i: int in state.inventory.size():
			if bits >> i & 1 == 1:
				group.append(state.inventory[i])
		found.append(group)
	return found


## The first PC without the `sold` parts, or an empty dictionary if the player cannot get it.
func _first_plan(sold: Array[String]) -> Dictionary:
	var build: PcBuild = PcBuild.new()
	var back: float = 0.0
	for id: String in sold:
		back += state.catalog.find(id).price * state.sell_share()
	for id: String in PcSearch.without(state.inventory, sold):
		if build.place(state.catalog.find(id)) != null:
			return {}
	var wanted: Array[String] = []
	for type: String in PcBuild.SLOTS:
		if not build.parts_in(type).is_empty():
			continue
		var part: Part = GaragePlayer.cheapest(_search.shop, type, _fits.bind(build))
		if part == null or build.place(part) != null:
			return {}
		wanted.append(part.id)
	var price: float = PcSearch.price_of(wanted, state.catalog)
	if build.load_watts() > build.parts_in("psu")[0].num("capacity_w") or price > state.cash + back:
		return {}
	return {"sold": sold, "new": wanted, "build": build, "cost": price - back}


func _fits(part: Part, build: PcBuild) -> bool:
	var trial: PcBuild = PcBuild.new()
	for old: Part in build.all_parts():
		trial.place(old)
	if trial.place(part) != null:
		return false
	return part.type != "psu" or part.num("capacity_w") >= trial.load_watts()


# The work

func _release() -> void:
	var best: AiModel = state.live_model()
	var sum: GarageSum = _sum()
	var best_net: float = sum.net()
	for model: AiModel in state.models:
		sum.quality = model.quality
		sum.params_b = model.params_b
		var net: float = sum.net()
		if best == null or net > best_net:
			best = model
			best_net = net
	if best == null or best.id == state.live_model_id:
		return
	for machine: Machine in state.machines:
		if machine.job == Machine.Job.SERVE:
			must(state.stop(machine.id))
	must(state.release(best.id))


func _give_jobs() -> void:
	var sum: GarageSum = _sum()
	if sum.net() == GarageSum.TRIPS:
		log["trips"] += 1
		return
	for turn: int in 2:
		for i: int in state.machines.size():
			var machine: Machine = state.machines[i]
			if machine.job == sum.jobs[i] or machine.job == Machine.Job.TRAIN:
				continue
			if turn == 0 and machine.job != Machine.Job.IDLE:
				must(state.stop(machine.id))
			elif turn == 1 and sum.jobs[i] == Machine.Job.SERVE:
				must(state.serve(machine.id))
			elif turn == 1 and sum.jobs[i] == Machine.Job.RENT:
				must(state.rent_out(machine.id))
	if sum.price > 0.0:
		must(state.set_price(sum.price))


func _train() -> void:
	# A PC that waits for parts must not start a long run.
	if not style.does_train or not state.runs.is_empty() or _project.get("machine", 0) != 0:
		return
	var run: Dictionary = _note_run() if style.follows_notes and state.models.size() < 2 else _best_run()
	if run.is_empty() and state.models.size() > 1:
		run = _goal_run()
	if run.is_empty():
		return
	var machine: Machine = state.find_machine(run["machine"])
	if run.has("parts"):
		if not _project.is_empty():
			return
		log["grown"] += 1
		_take({"kind": "swap", "id": "", "parts": run["parts"], "machine": machine.id, "circuit": false})
		return
	if machine.job != Machine.Job.IDLE:
		must(state.stop(machine.id))
	must(state.start_training(machine.id, "Model %d" % state.models.size(), run["size"], run["tokens"]))


## The values that the form shows first.
func _note_run() -> Dictionary:
	# The notes tell the player to get a second PC before the second model.
	if state.models.size() == 1 and state.machines.size() < 2:
		return {}
	var machine: Machine = state.machines[-1]
	var values: Vector2 = TrainForm.first_values(machine,
			TrainForm.FIRST_HOURS if state.models.is_empty() else TrainForm.LATER_HOURS)
	return {"machine": machine.id, "size": values.x, "tokens": values.y}


## Each PC that can train, and what the player can buy for it. One entry has the `machine`, its
## place, the `speed`, and the `cost` of the processor. `memory` and `drives` have one bill for each
## of `SIZES` and `TOKENS`, as `_size_bills` gives them. Equal PCs have the entries of the first one.
func _trainers() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var known: Dictionary[String, bool] = {}
	for i: int in state.machines.size():
		var machine: Machine = state.machines[i]
		var old: Array[String] = PcSearch.ids_of(machine.build)
		if known.has(str(old)) or not machine.has_card() or machine.job == Machine.Job.TRAIN:
			continue
		known[str(old)] = true
		var memory: Array[float] = []
		for size: float in SIZES:
			memory.append(ModelMath.train_memory_gb(size) * ModelMath.PC_GB_FOR_CARD_GB)
		var drives: Array[float] = []
		for tokens: float in TOKENS:
			drives.append(ModelMath.drive_gb_for(tokens))
		var entry: Dictionary = {
			"machine": machine, "place": i, "parts": old, "speed": machine.work_tflops(),
			"bill": Vector2.ZERO, "memory": _size_bills(machine, "memory", memory),
			"drives": _size_bills(machine, "storage", drives)}
		found.append(entry)
		for ids: Array[String] in _search.faster(machine.build):
			var faster: Dictionary = entry.duplicate()
			faster.merge({"parts": ids, "speed": _machine_of(ids).work_tflops(), "bill": _bill(old, ids)}, true)
			found.append(faster)
	return found


## The bill for each size. It is zero if the PC has the size, and infinite if no part fits.
func _size_bills(machine: Machine, type: String, sizes: Array[float]) -> Array[Vector2]:
	var bills: Array[Vector2] = []
	var old: Array[String] = PcSearch.ids_of(machine.build)
	for size_gb: float in sizes:
		var ids: Array[String] = old
		if PcSearch.size_of(machine.build, type) < size_gb:
			ids = _search.with_size(machine.build, type, size_gb, state.sell_share())
		bills.append(Vector2(INF, INF) if ids.is_empty() else _bill(old, ids))
	return bills


## The run of a trainer, with the parts that the PC needs before it. It is empty if they do not fit
## together, or if the player cannot pay them.
func _run_of(trainer: Dictionary, size: float, tokens: float, free: float) -> Dictionary:
	var machine: Machine = trainer["machine"]
	var run: Dictionary = {"machine": machine.id, "size": size, "tokens": tokens}
	var old: Array[String] = PcSearch.ids_of(machine.build)
	var ids: Array[String] = trainer["parts"]
	for need: Array in [
			["memory", ModelMath.train_memory_gb(size) * ModelMath.PC_GB_FOR_CARD_GB],
			["storage", ModelMath.drive_gb_for(tokens)]]:
		var build: PcBuild = GaragePlayer.build_of(ids, state.catalog)
		if PcSearch.size_of(build, need[0]) < need[1]:
			ids = _search.with_size(build, need[0], need[1], state.sell_share())
			if ids.is_empty():
				return {}
	if ids == old:
		return run
	run["price"] = _bill(old, ids).x
	if run["price"] > free:
		return {}
	run["parts"] = ids
	return run


## The run that brings the most money until the end of the horizon, or an empty dictionary.
func _best_run() -> Dictionary:
	var sum: GarageSum = _sum()
	return _richest_run(sum, style.horizon, maxf(state.cash - style.reserve, 0.0))


## The run that brings the most money in this number of days, when the player has `free` dollars for
## parts. The parts that it needs are a cost. It is empty if no run brings real money.
func _richest_run(sum: GarageSum, horizon: float, free: float) -> Dictionary:
	var now: float = sum.net()
	var room_c: float = state.temperature()
	var best: Dictionary = {}
	var best_worth: float = 0.0
	var gains: Dictionary[Vector2, float] = {}
	for trainer: Dictionary in _trainers():
		var machine: Machine = trainer["machine"]
		var busy: int = sum.training
		sum.training = trainer["place"]
		var lost: float = now - sum.net()
		sum.training = busy
		var speed: float = trainer["speed"] * state.training_speed(machine.busy_temperature(room_c))
		for i: int in SIZES.size():
			var size: float = SIZES[i]
			if ModelMath.train_memory_gb(size) > machine.memory_gb:
				break
			for j: int in TOKENS.size():
				var tokens: float = TOKENS[j]
				var days: float = ModelMath.train_hours(size, tokens, speed) / 24.0
				if days >= horizon:
					break
				var bill: Vector2 = trainer["bill"] + trainer["memory"][i] + trainer["drives"][j]
				if bill.x > free or is_inf(bill.x):
					continue
				var kind: Vector2 = Vector2(size, tokens)
				if not gains.has(kind):
					var trial: GarageSum = sum.copy()
					trial.quality = ModelMath.quality(ModelMath.loss(size, tokens, 1.0))
					trial.params_b = size
					gains[kind] = trial.net() - now
				var worth: float = gains[kind] * (horizon - days) - lost * days - bill.y
				# A run for a few dollars is not worth the time of a person.
				if worth > maxf(best_worth, 0.05 * horizon * maxf(now, 0.0)):
					var run: Dictionary = _run_of(trainer, size, tokens, free)
					if not run.is_empty():
						best = run
						best_worth = worth
	return best


## The shortest run that reaches the last quality goal, when no run brings more money. The player
## gives it no more than half of the horizon, and buys parts for it if the garage brings their cost
## back in the days that they save. It is empty if the goal is done or too far.
func _goal_run() -> Dictionary:
	var best: Dictionary = {}
	var least: float = INF
	if state.goals_done.has("quality_50"):
		return best
	var room_c: float = state.temperature()
	var day_money: float = maxf(_sum().net(), 1.0)
	var free: float = maxf(state.cash - style.reserve, 0.0)
	for trainer: Dictionary in _trainers():
		var machine: Machine = trainer["machine"]
		var speed: float = trainer["speed"] * state.training_speed(machine.busy_temperature(room_c))
		for i: int in SIZES.size():
			if ModelMath.train_memory_gb(SIZES[i]) > machine.memory_gb:
				break
			for j: int in TOKENS.size():
				var days: float = ModelMath.train_hours(SIZES[i], TOKENS[j], speed) / 24.0
				var bill: Vector2 = trainer["bill"] + trainer["memory"][i] + trainer["drives"][j]
				var time: float = days + maxf(bill.y, 0.0) / day_money
				if days < style.horizon / 2.0 and time < least and bill.x <= free \
						and ModelMath.quality(ModelMath.loss(SIZES[i], TOKENS[j], 1.0)) >= GOAL_QUALITY:
					var run: Dictionary = _run_of(trainer, SIZES[i], TOKENS[j], free)
					if not run.is_empty():
						best = run
						least = time
	return best


func _repair() -> void:
	if state.repair == null:
		if state.repair_offer() == null:
			return
		if style.follows_notes and style.rng.randf() < 0.3:
			must(state.refuse_repair())
			return
		must(state.take_repair())
	# A part that goes on sale later does not change a fix that is paid.
	var fix: RepairFix = _fix(state.repair) if _paid_fix == null else _paid_fix
	var note: Dictionary = (log["repairs"] as Dictionary).get_or_add(state.repair.id, {"done": 0, "profit": 0.0, "bad": 0})
	if _paid_fix == null:
		if fix.price >= state.repair.pay:
			note["bad"] += 1
			must(state.give_back_repair())
		elif state.cash >= fix.price:
			if fix.new_parts.is_empty() or must(state.buy_all(fix.new_parts)):
				_paid_fix = fix
		else:
			log["stuck"] += 1
	elif state.orders.is_empty():
		var profit: float = state.repair.pay - fix.price
		_paid_fix = null
		if must(state.finish_repair(fix.build)):
			note["done"] += 1
			note["profit"] += profit


func _fix(job: RepairJob) -> RepairFix:
	if state.catalog != _fix_parts:
		_fixes.clear()
		_fix_parts = state.catalog
	var key: String = "%s %d" % [job.id, _search.get_instance_id()]
	if not _fixes.has(key):
		_fixes[key] = RepairFix.cheapest(job, _search.shop)
	return _fixes[key]


# The purchases

## Each thing that the player can buy now or later. An option has `kind`, `id`, `price` (the cash
## that it needs), `cost` (without the old parts that the player sells), and `gain` for each day.
func options(sum: GarageSum) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var now: float = sum.net()
	if state.machines.size() < GameState.MAX_MACHINES:
		for ids: Array[String] in _search.pcs:
			var trial: GarageSum = sum.copy()
			trial.add_pc(_machine_of(ids))
			_add_option(found, trial, now, {
				"kind": "pc", "id": _card_text(ids), "parts": ids, "machine": 0,
				"price": PcSearch.price_of(ids, state.catalog)})
	var known: Dictionary[String, bool] = {}
	for i: int in state.machines.size():
		var machine: Machine = state.machines[i]
		var old: Array[String] = PcSearch.ids_of(machine.build)
		if machine.job == Machine.Job.TRAIN or known.has(str(old)):
			continue
		known[str(old)] = true
		for card: Part in _search.cards:
			for count: int in range(1, PcSearch.MOST_CARDS + 1):
				for ids: Array[String] in _search.changes(machine.build, card, count):
					var trial: GarageSum = sum.copy()
					trial.change_pc(i, _machine_of(ids))
					var bill: Vector2 = _bill(old, ids)
					_add_option(found, trial, now, {
						"kind": "swap", "id": _card_text(ids), "parts": ids, "machine": machine.id,
						"price": bill.x, "cost": bill.y})
	for item: StoreItem in state.item_catalog.all():
		if item.kind != "garage" or state.items.has(item.id) or item.id == CIRCUIT:
			continue
		var trial: GarageSum = sum.copy()
		trial.equipment = GarageSum.equipment_of(state.items + ([item.id] as Array[String]), state.item_catalog)
		_add_option(found, trial, now, {"kind": "item", "id": item.id, "price": item.price})
	for plan: LinePlan in state.internet.plans.all():
		if plan.is_second or plan.id == state.internet.plan_id or not state.internet.ordered_id.is_empty():
			continue
		var trial: GarageSum = sum.copy()
		trial.line = plan
		_add_option(found, trial, now, {"kind": "line", "id": plan.id, "price": plan.install})
	if not state.internet.has_second and not state.internet.changes_second:
		var trial: GarageSum = sum.copy()
		trial.second = state.internet.plans.second()
		_add_option(found, trial, now, {"kind": "second", "id": trial.second.id, "price": trial.second.install})
	return found


## The price of the new parts of a change, and its cost after the sale of the old parts.
func _bill(old: Array[String], ids: Array[String]) -> Vector2:
	var fresh: float = PcSearch.price_of(PcSearch.without(ids, old), state.catalog)
	return Vector2(fresh, fresh - state.sell_share() \
			* PcSearch.price_of(PcSearch.without(old, ids), state.catalog))


## Adds the option if it brings money. An option that trips the breaker needs the circuit too.
func _add_option(found: Array[Dictionary], trial: GarageSum, now: float, option: Dictionary) -> void:
	var net: float = trial.net()
	option["circuit"] = false
	if net == GarageSum.TRIPS and not state.items.has(CIRCUIT) and state.item_catalog.find(CIRCUIT) != null:
		trial.equipment = GarageSum.equipment_of(
				state.items + ([CIRCUIT] as Array[String]), state.item_catalog)
		net = trial.net()
		option["circuit"] = true
		option["price"] += state.item_catalog.find(CIRCUIT).price
		if option.has("cost"):
			option["cost"] += state.item_catalog.find(CIRCUIT).price
	option["gain"] = net - now
	option.get_or_add("cost", option["price"])
	if option["gain"] > 0.01:
		found.append(option)


## The days until the option has paid for itself. A change that gives cash back costs nothing.
static func payback(option: Dictionary) -> float:
	return maxf(option["cost"], 0.0) / option["gain"]


func _buy() -> void:
	if not _project.is_empty():
		return
	var best: Dictionary = {}
	var best_days: float = style.patience
	var free: float = state.cash - style.reserve
	for option: Dictionary in options(_sum()):
		var days: float = payback(option)
		if style.error > 0.0:
			days *= exp(style.rng.randfn(0.0, style.error))
		if days < best_days and (style.waits or option["price"] <= free):
			best = option
			best_days = days
	if best.is_empty():
		best = _goal_option()
	if best.is_empty() or best["price"] > maxf(free, 0.0):
		return
	_take(best)


## The things that a player buys only to reach a goal, when nothing brings money.
func _goal_option() -> Dictionary:
	var free: float = state.cash - style.reserve
	for goal: String in ["second_pc", "circuit", "full_shelf"]:
		if not Goals.LIST.has(goal) or state.goals_done.has(goal):
			continue
		if goal == "circuit":
			var item: StoreItem = state.item_catalog.find(CIRCUIT)
			if item != null and item.price <= free:
				return {"kind": "item", "id": CIRCUIT, "price": item.price, "circuit": false}
			continue
		var pc: Array[String] = GaragePlayer.cheapest_pc(_search.shop)
		if PcSearch.price_of(pc, state.catalog) <= free and not GaragePlayer.needs_circuit(state, pc):
			return {
				"kind": "pc", "id": _card_text(pc), "parts": pc, "machine": 0, "circuit": false,
				"price": PcSearch.price_of(pc, state.catalog)}
	return {}


func _take(option: Dictionary) -> void:
	if option["circuit"]:
		_buy_item(CIRCUIT)
	match option["kind"]:
		"item":
			_buy_item(option["id"])
		"line":
			if must(state.order_line(option["id"])):
				(log["lines"] as Dictionary).get_or_add(option["id"], today())
		"second":
			if must(state.order_second_line()):
				log["second_line"] = today()
		_:
			var old: Array[String] = []
			if option["machine"] != 0:
				old = PcSearch.ids_of(state.find_machine(option["machine"]).build)
			_project = option
			var fresh: Array[String] = PcSearch.without(option["parts"], old)
			if fresh.is_empty():
				_finish_project()
			else:
				_order(fresh)
	if option.has("gain"):
		(log["paybacks"] as Array).append([today(), option["kind"], option["id"], snappedf(payback(option), 0.1)])


func _buy_item(id: String) -> void:
	if must(state.buy_item(id)):
		log["items"][id] = today()


func _order(ids: Array[String]) -> void:
	if ids.is_empty() or not must(state.buy_all(ids)):
		return
	for id: String in ids:
		log["parts"][id] = log["parts"].get(id, 0) + 1


## Builds the PC, or changes the cards, when the parts are here.
func _finish_project() -> void:
	if _project.is_empty() or not PcSearch.without(_project["parts"], _free_parts()).is_empty():
		return
	var project: Dictionary = _project
	_project = {}
	var build: PcBuild = GaragePlayer.build_of(project["parts"], state.catalog)
	if project["machine"] == 0:
		if must(state.assemble(build, "Rig %d" % (state.machines.size() + 1))):
			log["pcs"] += 1
			_next_look = today()
		return
	var machine: Machine = state.find_machine(project["machine"])
	var old: Array[String] = PcSearch.ids_of(machine.build)
	if machine.job == Machine.Job.TRAIN:
		# The player waits for the end of the run.
		_project = project
		return
	if machine.job != Machine.Job.IDLE:
		must(state.stop(machine.id))
	if must(state.rebuild(machine.id, build, machine.name)):
		log["swaps"] += 1
		_next_look = today()
		for id: String in PcSearch.without(old, project["parts"]):
			must(state.sell_part(id))


## The free parts, and the parts of the PC that the project changes.
func _free_parts() -> Array[String]:
	var ids: Array[String] = state.inventory.duplicate()
	var machine: Machine = state.find_machine(_project["machine"])
	if machine != null:
		ids.append_array(PcSearch.ids_of(machine.build))
	return ids


## Two cards of one kind give the text "id+id".
static func _card_text(ids: Array[String]) -> String:
	return ids.filter(func(id: String) -> bool: return _card_ids.has(id)).reduce(
			func(text: String, id: String) -> String: return id if text.is_empty() else text + "+" + id, "")


static var _card_ids: Dictionary[String, bool] = {}
static var _machines: Dictionary[String, Machine] = {}
static var _machine_parts: Catalog = null


## The numbers of a PC with these parts. All games of a process share them.
func _machine_of(ids: Array[String]) -> Machine:
	if state.catalog != _machine_parts:
		_machines.clear()
		_card_ids.clear()
		_machine_parts = state.catalog
		for card: Part in state.catalog.of_type("gpu"):
			_card_ids[card.id] = true
	var key: String = ",".join(PackedStringArray(ids))
	if not _machines.has(key):
		var machine: Machine = Machine.new()
		machine.build = GaragePlayer.build_of(ids, state.catalog)
		_machines[key] = machine
	return _machines[key]


# The numbers for the report

## Looks at the garage of today with the eyes of a good player who has the same PCs and jobs.
func _look() -> void:
	log["days"] += 1
	if state.cash < NO_CASH:
		log["no_cash"] += 1
	if state.cash < 0.0:
		log["debt"] += 1
	if state.machines.is_empty():
		return
	log["most_serving"] = maxi(log["most_serving"], state.ports_used())
	var sum: GarageSum = _sum()
	sum.is_price_exact = true
	var is_useful: bool = false
	var can_pay: bool = false
	for option: Dictionary in options(sum):
		if payback(option) <= USEFUL_DAYS:
			is_useful = true
			can_pay = can_pay or option["price"] <= state.cash
	if not can_pay:
		var price: float = _price_of_better_run(sum)
		is_useful = is_useful or price < INF
		can_pay = price <= state.cash
	if not is_useful:
		log["nothing"] += 1
		_idle_row += 1
		log["longest_nothing"] = maxi(log["longest_nothing"], _idle_row)
		if state.full_garage_problem().is_empty():
			log["longest_early"] = maxi(log["longest_early"], _idle_row)
	else:
		_idle_row = 0
		if not can_pay:
			log["waiting"] += 1
	_look_at_lines(sum)
	if log["dead_end"] < 0 and _is_dead_end():
		log["dead_end"] = today()


## The price of the parts for the best next run, when they pay for themselves as each useful thing
## does. It is infinite if the PCs of now can do that run, or if no run brings money.
func _price_of_better_run(sum: GarageSum) -> float:
	if not style.does_train:
		return INF
	var next: GarageSum = sum.copy()
	for run: TrainingRun in state.runs:
		var quality: float = ModelMath.quality(ModelMath.loss(run.model.params_b, run.model.tokens_b, 1.0))
		if quality > next.quality:
			next.quality = quality
			next.params_b = run.model.params_b
	return _richest_run(next, USEFUL_DAYS, INF).get("price", INF)


## The line that is the best for this day, if the technician costs nothing.
func _look_at_lines(sum: GarageSum) -> void:
	_count_day("line_days", state.internet.plan_id)
	if state.live_model() == null:
		return
	_count_day("limit_days", state.user_limit())
	var trial: GarageSum = sum.copy()
	trial.second = null
	var best: LinePlan = null
	var best_net: float = -INF
	for plan: LinePlan in state.internet.plans.all():
		if plan.is_second:
			continue
		trial.line = plan
		var net: float = trial.net()
		if net > best_net + 0.01:
			best = plan
			best_net = net
	_count_day("best_line_days", best.id)
	trial.line = state.internet.plan()
	var alone: float = trial.net()
	trial.second = state.internet.plans.second()
	if trial.net() > alone:
		log["second_line_best_days"] += 1
	trial.second = null
	var few: Equipment = Equipment.new()
	var more: Equipment = Equipment.new()
	for field: String in ["room_cut", "machine_cut", "watts", "limit_w"]:
		few.set(field, trial.equipment.get(field))
		more.set(field, trial.equipment.get(field))
	more.ports = 8
	trial.equipment = few
	var small: float = trial.net()
	trial.equipment = more
	if trial.net() > small + 0.01:
		log["switch_best_days"] += 1


func _count_day(key: String, name: String) -> void:
	log[key][name] = log[key].get(name, 0) + 1


## No cash, and no way to get it: each PC with a card can rent it out, and a repair brings money.
func _is_dead_end() -> bool:
	if state.cash >= NO_CASH or not state.orders.is_empty() or state.repair != null or _has_repair_to_do():
		return false
	var sum: GarageSum = GarageSum.of(state)
	return sum.training < 0 and sum.net() <= 0.0


## True if a repair brings money and the cash is enough for its parts.
func _has_repair_to_do() -> bool:
	return state.repair_book.all().any(func(job: RepairJob) -> bool:
		return _fix(job).price <= state.cash and _fix(job).price < job.pay)


func _count_money() -> void:
	var day: int = today() - 1
	for kind: String in Ledger.KINDS:
		log["money"][kind] = log["money"].get(kind, 0.0) + state.ledger.day_total(day, kind)
	if MONEY_DAYS.has(day):
		log["profit"][str(day)] = state.daily_profit()
		log["cash"][str(day)] = state.cash
