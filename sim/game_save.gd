class_name GameSave
extends RefCounted
## All state of a game as a dictionary, and the way back. `SaveStore` writes it into a file.
## A save of an older version loads too.


## All state as numbers, texts, lists, and dictionaries. It shares nothing with the game.
static func to_dict(state: GameState) -> Dictionary:
	var d: Dictionary = {
		"seed": str(state.rng.seed), "rng_state": str(state.rng.state), "next_id": state._next_id,
		"hour": state.hour, "cash": state.cash, "price": state.price, "users": state.users, "earned": state.earned,
		"income_per_hour": state.income_per_hour, "cost_per_hour": state.cost_per_hour,
		"can_warn": state._can_warn, "breaker_on": state.breaker_on, "live_model_id": state.live_model_id,
		"sites": state.sites.slice(1).map(func(site: Site) -> Dictionary: return site.to_dict()),
		"inventory": state.inventory.duplicate(), "orders": state.orders.duplicate(true),
		"ledger": state.ledger.to_list(), "internet": state.internet.to_dict(),
		"items": state.items.map(func(id: String) -> Dictionary: return _item_to_dict(state, id)), "active": state.active.duplicate(),
		"mailbox": state.mailbox.to_dict(), "story": state._story, "bills": state._bills,
		"repair": {} if state.repair == null else state.repair.to_dict(), "repair_day": state._repair_day,
		"repairs_done": state.repairs_done, "goals_done": state.goals_done.duplicate(),
		"office_offered": state.is_office_offered, "hall_offered": state.is_hall_offered,
		"contracts": state.contracts.map(func(one: Contract) -> Dictionary: return one.to_dict()),
		"next_offer": state._next_offer, "offer_count": state._offer_count,
		"staff": state.staff.map(func(one: Staff.Person) -> Dictionary: return one.to_dict()),
		"left_count": state._left_count,
		"plans": state.plan_book.plans_to_list(), "copy_orders": state.plan_book.orders_to_list(), "api": state.api.to_dict(),
		"bank": state.bank.to_dict(), "shifts": state.shift_plan.to_list(state),
		"machines": state.machines.map(_machine_to_dict),
		"models": state.models.map(_model_to_dict),
		"runs": state.runs.map(_run_to_dict),
		"text_memory": state.text_memory.duplicate(true),
	}
	for area: GameArea in state.areas:
		d[area.key()] = area.to_dict()
	return d


## Null if a value is absent, has the wrong type, or does not agree with the other values.
## An item that does not exist any more gives its price back, and `load_notice` says so.
static func from_dict(d: Dictionary, parts: Catalog, shop: ItemCatalog = null,
		lines: LineCatalog = null) -> GameState:
	var state: GameState = GameState.new()
	state.catalog = parts
	state.item_catalog = ItemCatalog.standard() if shop == null else shop
	var read: SaveReader = SaveReader.new()
	state.rng.seed = read.big_integer(d, "seed")
	state.rng.state = read.big_integer(d, "rng_state")
	state._next_id = read.integer(d, "next_id", 1, GameState.MAX_COUNT)
	state.hour = read.integer(d, "hour", 0, GameState.MAX_COUNT)
	state.cash = read.number(d, "cash", -GameState.MAX_MONEY, GameState.MAX_MONEY)
	state.price = read.number(d, "price", GameState.PRICE_MIN, GameState.PRICE_MAX)
	state.users = read.number(d, "users", 0.0, GameState.MAX_MONEY)
	state.earned = read.number(d, "earned", 0.0, GameState.MAX_MONEY)
	state.income_per_hour = read.number(d, "income_per_hour", 0.0, GameState.MAX_MONEY)
	state.cost_per_hour = read.number(d, "cost_per_hour", 0.0, GameState.MAX_MONEY)
	state._can_warn = read.flag(d, "can_warn")
	state.breaker_on = read.flag(d, "breaker_on")
	state.is_office_offered = read.flag(d, "office_offered")
	state.is_hall_offered = read.flag(d, "hall_offered")
	for entry: Dictionary in read.dictionaries(d, "contracts"):
		state.contracts.append(Contract.from_dict(entry, read))
	state._next_offer = read.integer(d, "next_offer", 0, GameState.MAX_COUNT)
	state._offer_count = read.integer(d, "offer_count", 0, GameState.MAX_COUNT)
	for entry: Dictionary in read.dictionaries(d, "staff"):
		state.staff.append(Staff.person_from_dict(entry, state.hour, read))
	state._left_count = read.integer(d, "left_count", 0, GameState.MAX_COUNT)
	for entry: Dictionary in read.dictionaries(d, "sites"):
		state.sites.append(Site.from_dict(entry, state.hour, read))
	state.live_model_id = read.integer(d, "live_model_id", 0, GameState.MAX_COUNT)
	state.inventory = read.texts(d, "inventory")
	for entry: Dictionary in read.dictionaries(d, "orders"):
		state.orders.append({
			"part_id": read.text(entry, "part_id"),
			"hour": read.integer(entry, "hour", 0, GameState.MAX_COUNT),
		})
	state.ledger = _ledger_from_list(read.dictionaries(d, "ledger"), state.hour / 24, read)
	for entry: Dictionary in read.dictionaries(d, "machines"):
		state.machines.append(_machine_from_dict(entry, parts, read))
	for entry: Dictionary in read.dictionaries(d, "models"):
		state.models.append(_model_from_dict(entry, read))
	for entry: Dictionary in read.dictionaries(d, "runs"):
		state.runs.append(_run_from_dict(entry, read))
	state.text_memory = read.dictionary(d, "text_memory").duplicate(true)
	_read_items(state, d, read)
	state.mailbox = Mailbox.from_dict(read.dictionary(d, "mailbox"), state.hour, read)
	state._story = read.integer(d, "story", 0, GameState.STORY_DAYS.size())
	_read_repair(state, read.dictionary(d, "repair"), read)
	var line: Dictionary = read.dictionary(d, "internet")
	var plans: LineCatalog = LineCatalog.standard() if lines == null else lines
	state.internet = Internet.create(plans) if line.is_empty() \
			else Internet.from_dict(line, state.hour, read, plans)
	state._repair_day = read.integer(d, "repair_day", 0, state.hour / 24)
	state.repairs_done = read.integer(d, "repairs_done", 0, GameState.MAX_COUNT)
	if d.has("goals_done"):
		state.goals_done = read.texts(d, "goals_done")
	if d.has("bills"):
		state._bills = read.integer(d, "bills", 0, GameState.MAX_COUNT)
	else:
		# The first saves of version 3 have the bills in the mailbox only.
		state._bills = state.mailbox.mails().filter(
				func(mail: Dictionary) -> bool: return mail["key"] == "power_bill").size()
	if not read.ok or not _is_consistent(state):
		return null
	_remove_lost_items(state)
	_read_plans(state, d)
	if state.has_hall():
		state.api = ApiDesk.from_dict(d.get("api"))
		state.bank = Bank.from_dict(d.get("bank"), state.hour)
		state.shift_plan = ShiftPlan.from_list(d.get("shifts"), state)
	_read_areas(state, d)
	if line.is_empty():
		_give_line(state)
	elif state.internet.plan_id.is_empty():
		_replace_line(state)
	var gift: String = _give_switch(state)
	if not gift.is_empty():
		state.load_notice = (state.load_notice + " Your router now has %d free ports. You get this for nothing: %s."
				% [Internet.ROUTER_PORTS, gift]).strip_edges()
	if not d.has("goals_done"):
		# A save before version 4. A mail for each goal that is already done would be too much.
		state.goals_done = state._new_goals()
	elif line.is_empty() and Goals.is_done("fast_line", state):
		# The line is a gift, so there is no mail for its goal.
		state.goals_done.append("fast_line")
	MailRules._send_story(state)
	PriceCurve.update(state)
	return state


static func _item_to_dict(state: GameState, id: String) -> Dictionary:
	return {"id": id, "name": state._receipts[id]["name"], "price": state._receipts[id]["price"]}


static func _machine_to_dict(machine: Machine) -> Dictionary:
	var entry: Dictionary = {
		"id": machine.id, "name": machine.name, "job": int(machine.job), "is_on": machine.is_on,
		"site": machine.site_id, "rack": machine.rack, "slot": machine.slot,
		"dead": machine.dead_part,
		"parts": machine.build.all_parts().map(func(part: Part) -> String: return part.id),
	}
	if not machine.product.is_empty():
		entry["product"] = machine.product
	return entry


static func _model_to_dict(model: AiModel) -> Dictionary:
	return {
		"id": model.id, "name": model.name, "params_b": model.params_b,
		"tokens_b": model.tokens_b, "quality": model.quality, "recipe": model.recipe.to_dict(),
		"scores": model.scores.duplicate(), "text_quality": model.text_quality, "tuned": model.tuned, "copies": model.copies,
		"card": model.card.to_dict(),
	}


static func _run_to_dict(run: TrainingRun) -> Dictionary:
	return {
		"model": _model_to_dict(run.model), "machines": run.machine_ids.duplicate(),
		"total_hours": run.total_hours, "done_hours": run.done_hours,
	}


static func _run_from_dict(entry: Dictionary, read: SaveReader) -> TrainingRun:
	var run: TrainingRun = TrainingRun.new()
	run.model = _model_from_dict(read.dictionary(entry, "model"), read)
	run.machine_ids = read.integers(entry, "machines", 1, GameState.MAX_COUNT)
	run.total_hours = read.number(entry, "total_hours", 0.0, INF)
	run.done_hours = read.number(entry, "done_hours", 0.0, INF)
	return run


static func _machine_from_dict(d: Dictionary, parts: Catalog, read: SaveReader) -> Machine:
	var machine: Machine = Machine.new()
	machine.id = read.integer(d, "id", 1, GameState.MAX_COUNT)
	machine.name = read.text(d, "name")
	machine.job = read.integer(d, "job", 0, Machine.Job.size() - 1) as Machine.Job
	machine.product = read.text(d, "product") if d.has("product") else ""
	machine.is_on = read.flag(d, "is_on")
	machine.site_id = read.text(d, "site")
	machine.rack = read.integer(d, "rack", 0, GameState.MAX_COUNT)
	machine.slot = read.integer(d, "slot", 0, GameState.MAX_COUNT)
	machine.dead_part = read.text(d, "dead")
	var build: PcBuild = MachineRules._build_from(read.texts(d, "parts"), parts)
	if build == null or not build.can_start():
		read.ok = false
		build = PcBuild.new()
	machine.build = build
	return machine


static func _ledger_from_list(list: Array[Dictionary], today: int, read: SaveReader) -> Ledger:
	var loaded: Ledger = Ledger.new()
	var last: int = -1
	for entry: Dictionary in list:
		var day: int = read.integer(entry, "day", last + 1, today)
		for key: String in entry:
			if Ledger.KINDS.has(key):
				loaded.add(day, key, read.number(entry, key, -GameState.MAX_MONEY, GameState.MAX_MONEY))
			elif key != "day":
				read.ok = false
		# A day with no money has no key, but it is also a day.
		loaded.add(day, "income", 0.0)
		last = day
	return loaded


static func _model_from_dict(d: Dictionary, read: SaveReader) -> AiModel:
	var model: AiModel = AiModel.new()
	model.id = read.integer(d, "id", 1, GameState.MAX_COUNT)
	model.name = read.text(d, "name")
	model.params_b = read.number(d, "params_b", 0.0, INF)
	model.tokens_b = read.number(d, "tokens_b", 0.0, INF)
	model.quality = read.number(d, "quality", 0.0, 100.0)
	if model.params_b == 0.0 or model.tokens_b == 0.0:
		read.ok = false
	_read_recipe(model, d)
	return model


## A model from before the recipes has none, and it is a usual one. The same is true for damaged values.
static func _read_recipe(model: AiModel, d: Dictionary) -> void:
	var read: SaveReader = SaveReader.new()
	model.card = ModelCard.from_dict(d["card"] if d.get("card") is Dictionary else {})
	var recipe: Recipe = Recipe.from_dict(read.dictionary(d, "recipe"))
	var entries: Dictionary = read.dictionary(d, "scores")
	var scores: Dictionary[String, float] = {}
	for score: Variant in entries:
		if score is String and Scores.ALL.has(score):
			scores[score] = read.number(entries, score, 0.0, 100.0)
	var text_quality: float = read.number(d, "text_quality", 0.001, 1000.0)
	var tuned: int = read.integer(d, "tuned", 0, 1000)
	var copies: int = read.integer(d, "copies", 0, 1000)
	if not read.ok or not scores.size() in [0, Scores.ALL.size()] or recipe.is_tune() and scores.is_empty():
		return
	model.recipe = recipe
	model.scores = scores
	model.text_quality = text_quality
	model.tuned = tuned
	model.copies = copies


static func _read_repair(state: GameState, d: Dictionary, read: SaveReader) -> void:
	if d.is_empty():
		return
	if not RepairBook.problem(d).is_empty():
		read.ok = false
		return
	state.repair = RepairJob.from_dict(d)
	if state.repair.build(state.catalog) == null:
		read.ok = false


static func _read_items(state: GameState, d: Dictionary, read: SaveReader) -> void:
	for entry: Dictionary in read.dictionaries(d, "items"):
		var id: String = read.text(entry, "id")
		if state.items.has(id):
			read.ok = false
			continue
		state.items.append(id)
		state._receipts[id] = {
			"name": read.text(entry, "name"),
			"price": read.number(entry, "price", 0.0, GameState.MAX_MONEY),
		}
	var looks: Dictionary = read.dictionary(d, "active")
	for kind: String in ItemCatalog.STANDARD_LOOKS:
		state.active[kind] = read.text(looks, kind)


## The plans and the orders of a save. An order that cannot come gives its money back.
static func _read_plans(state: GameState, d: Dictionary) -> void:
	state.plan_book = PlanBook.from_lists(d.get("plans"), d.get("copy_orders"), state)
	if state.plan_book.lost_text.is_empty():
		return
	if state.plan_book.lost_money > 0.0:
		state._pay("parts", state.plan_book.lost_money)
	state.load_notice = (state.load_notice + " " + state.plan_book.lost_text).strip_edges()


## Gives each area its data. A save from before the area has no data for it.
static func _read_areas(state: GameState, d: Dictionary) -> void:
	for area: GameArea in state.areas:
		var data: Variant = d.get(area.key())
		area.read(data if data is Dictionary else {}, state)


## Takes the items out that the game does not have any more, and gives their price back.
static func _remove_lost_items(state: GameState) -> void:
	var names: PackedStringArray = PackedStringArray()
	var sum: float = 0.0
	for id: String in state.items.duplicate():
		if state.item_catalog.find(id) == null:
			names.append(state._receipts[id]["name"])
			sum += state._receipts[id]["price"]
			state.items.erase(id)
			state._receipts.erase(id)
	if not names.is_empty():
		state._pay("items", sum)
		state.load_notice = "The game does not have this any more: %s. You get %s back." % [
			", ".join(names), Money.text(sum)]
	for kind: String in ItemCatalog.STANDARD_LOOKS:
		if ItemRules._look_kind(state, state.active[kind]) != kind:
			state.active[kind] = ItemCatalog.STANDARD_LOOKS[kind]
	ItemRules._update_buffs(state)


## A save from before the internet gets the smallest line, and the switch, that keep its users.
## One mail says so.
static func _give_line(state: GameState) -> void:
	state.internet.since = state.hour
	state.internet.plan_id = state.internet.plans.smallest_for(_needed_users(state)).id
	var key: String = "line_start" if state.internet.plan_id == state.internet.plans.first().id else "line_gift"
	if not _give_switch(state).is_empty():
		key = "line_gift_switch"
	state.mailbox.add(key, {
		"provider": state.internet.plan().provider, "users": floori(state.internet.plan().users()),
	}, state.hour)


## A save with more PCs that serve than ports gets the switch as a gift. The answer is its name, or an
## empty text.
static func _give_switch(state: GameState) -> String:
	if state.ports_used() <= state.ports():
		return ""
	for item: StoreItem in state.item_catalog.all():
		if item.ports > 0 and not state.items.has(item.id):
			state.items.append(item.id)
			state._receipts[item.id] = {"name": item.name, "price": 0.0}
			ItemRules._update_buffs(state)
			return item.name
	return ""


## The game does not have the plan of this save any more.
static func _replace_line(state: GameState) -> void:
	state.internet.plan_id = state.internet.plans.smallest_for(_needed_users(state)).id
	state.load_notice = (state.load_notice + " Your internet plan is gone. You now have the line of %s."
			% state.internet.plan().provider).strip_edges()


## The users that a loaded garage has, or can get when all its PCs that serve are on.
static func _needed_users(state: GameState) -> float:
	var model: AiModel = state.live_model()
	if model == null:
		return state.users
	var bandwidth: float = 0.0
	for machine: Machine in state.machines:
		if machine.job == Machine.Job.SERVE:
			bandwidth += machine.bandwidth_gbs
	return maxf(state.users, minf(state.target_users(), Market.capacity(bandwidth, model.work_b())))


## True if the parts of a loaded state agree. The step depends on each of these rules.
static func _is_consistent(state: GameState) -> bool:
	if not _is_placed(state):
		return false
	for index: int in state.goals_done.size():
		if not Goals.is_known(state.goals_done[index]) or state.goals_done.find(state.goals_done[index]) != index:
			return false
	var ids: Dictionary[int, bool] = {}
	for machine: Machine in state.machines:
		ids[machine.id] = true
	for model: AiModel in state.models:
		ids[model.id] = true
	for run: TrainingRun in state.runs:
		ids[run.model.id] = true
	for one: Contract in state.contracts:
		ids[one.id] = true
	if not state.has_office() and not (state.contracts.is_empty() and state.staff.is_empty()):
		return false
	for one: Staff.Person in state.staff:
		if state.person(one.job) != one or (Staff.HALL_JOBS.has(one.job) and not state.has_hall()):
			return false
	if ids.size() != state.machines.size() + state.models.size() + state.runs.size() + state.contracts.size():
		return false
	for id: int in ids:
		if id >= state._next_id:
			return false
	for part_id: String in state.inventory:
		if state.catalog.find(part_id) == null:
			return false
	for order: Dictionary in state.orders:
		if state.catalog.find(order["part_id"]) == null or order["hour"] != ShopRules._next_morning(state):
			return false
	if state.live_model_id != 0 and state.live_model() == null:
		return false
	var working: Array[int] = []
	for run: TrainingRun in state.runs:
		if run.machine_ids.is_empty() or not TrainingRules._team_problem(state, run.machine_ids).is_empty():
			return false
		working.append_array(run.machine_ids)
	var training: int = 0
	for machine: Machine in state.machines:
		var has_power: bool = state.has_power(machine)
		if machine.is_on and not has_power:
			return false
		if machine.job == Machine.Job.IDLE:
			continue
		# Only a power fault or a dead part turns off a machine that keeps its job.
		if not machine.has_card() or machine.is_on != has_power:
			return false
		if machine.job == Machine.Job.TRAIN:
			training += 1
			var run: TrainingRun = state.find_run(machine.id)
			if run == null or run.done_hours >= run.total_hours:
				return false
		# An older game had no rule for the PC memory, so a server with too little of it goes on.
		# The areas are not here yet, so the check uses the smallest memory that they can ask for.
		elif machine.job == Machine.Job.SERVE and (state.live_model() == null \
				or ModelMath.serve_memory_gb(state.live_model().params_b) * GameState.LEAST_MEMORY > machine.memory_gb):
			return false
	return training == working.size()


## True if the places come in the order of the game, and each machine has its own place in one of them.
static func _is_placed(state: GameState) -> bool:
	if state.sites.size() > Site.LATER.size() + 1:
		return false
	for index: int in range(1, state.sites.size()):
		if state.sites[index].id != Site.LATER[index - 1]:
			return false
	if MachineRules._count_in(state, Site.GARAGE) > GameState.MAX_MACHINES:
		return false
	for machine: Machine in state.machines:
		if machine.site_id == Site.GARAGE:
			if GameState.needs_rack(machine.build) or machine.rack != 0 or machine.slot != 0 or not machine.dead_part.is_empty():
				return false
			continue
		if not machine.dead_part.is_empty() and not machine.build.all_parts().any(
				func(part: Part) -> bool: return part.id == machine.dead_part):
			return false
		var site: Site = state.find_site(machine.site_id)
		if site == null or not GameState.needs_rack(machine.build) or (GameState.needs_hall(machine.build) and site.id != Site.HALL):
			return false
		if site.rack(machine.rack) == null or machine.slot < 1 or machine.slot > site.kind.rack_places \
				or state.machine_at(machine.rack, machine.slot, site.id) != machine:
			return false
	return true
