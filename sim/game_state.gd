class_name GameState
extends RefCounted
## All state of one game. The screens read it and send commands.
## A command returns an empty text on success, or a sentence that says why not.
## A refused command changes nothing.

## Comes one time after each hour, and after each command that succeeds.
signal changed
## Comes before `changed`, when the state is complete. A listener can send a command.
## An event has `type`, `hour`, and the values for its text:
## `breaker_tripped`: `watts`, `limit`. It is the breaker of the garage.
## `office_tripped`: `watts`, `limit`, `site`, and `rack`, which is 0 for the main breaker. It is a
## breaker of the office or of the hall, and `site` is the id of the place.
## `supply_overload`: `machine`, `watts`, `capacity`.
## `training_done`: `name`, `quality`, `model_id`.
## `first_dollar`: `name` of the model.
## `cash_negative`: `cash`. It comes again only after the cash was above zero.
## `pc_fault`: a part of a PC in a rack died. `machine`, `machine_id`, `part`, and `has_spare`.
## `pc_fixed`: the technician changed the dead part. `machine`, `machine_id`, `part`, and `person` as a key.
## `power_cut`: `hours`, `until` as a time of the day, and `site`. `power_back`: `site`.
## `ups_empty`: `rack` and `site`.
## The hall only: `power_line_cut`: `hours`, `until`, while the second line carries it. `generator_on`. `generator_test`:
## `cost`. `power_work_done`: `work` as an id of `HallPower.WORKS`, and its `name`. `water_leak`: `hours`, `until`, `cost`.
## `leak_fixed`. `hall_load`: `percent` of the contract of `kw`.
## `contract_offer`: `customer` as a key, `users`, `quality`. `contract_down`: `customer`, `free` as
## the free hours of this month. `contract_penalty`: `customer`, `cost` of each hour, one time in a
## month. `contract_left` and `contract_done`: `customer`.
## `office_offer`: the mail with the offer of the office is there. It has no values. `hall_offer` is the same
## for the hall.
## `goal_done`: `goal`, an id of `Goals`. It comes one time for each goal.
## `delivery`: `count` of all parts of this morning, and `names` as one text.
## `line_out`: `provider`, `hours`, `until` as a time of the day. With a second line, it is
## `line_second`, also with the provider `second`.
## `line_back`, `second_ready`, `second_ended`: `provider`.
## `line_changed`: `provider`, `users`.
## `loan_offer`: the mail with the offer of the bank is there. `loan_late`: `payment` with all fees, `fee`, `times`
## in a row, and `until` as a date. `loan_done`: `cost` of the loan that is paid back.
signal happened(event: Dictionary)

## Limits for the values in a save.
const MAX_COUNT: int = 100_000_000
const MAX_MONEY: float = 1e15
const START_CASH: float = 850.0
## The part of the price that the player gets back.
const SELL_SHARE: float = 0.6
## The places on the shelves of the garage.
const MAX_MACHINES: int = 8
## Parts arrive each day at this hour.
const DELIVERY_HOUR: int = 8
## A delivery with more types of parts than this does not name each one.
const MAX_DELIVERY_NAMES: int = 3
## The mail about new graphics cards names no more than this.
const MAX_CARD_NAMES: int = 3
## The days on which a mail of the story comes. The first day of the game is day 1.
const STORY_DAYS: Array[int] = [1, 10, 25, 45, 70, 100, 130, 165, 200, 240, 290, 350]
## The texts of the power bills tell one story in this many parts. After it, one of the last
## parts comes again.
const BILL_PARTS: int = 9
const LAST_BILL_PARTS: int = 3
## The letters of the bank about missed payments in a row.
const LOAN_LETTERS: int = 4
## `daily_profit` uses this many days and these kinds of `Ledger.KINDS`. The pay of a repair is not
## one of them, because most of it is the price of the parts.
const PROFIT_DAYS: int = 7
const PROFIT_KINDS: Array[String] = ["income", "rent", "electricity", "internet", "office", "contracts", "penalties", "wages", "api", "power"]
const PRICE_MIN: float = 1.0
const PRICE_MAX: float = 1000.0
## 1 January 2020, 00:00 UTC.
const START_UNIX: int = 1577836800
const MONTHS: Array[String] = [
	"January", "February", "March", "April", "May", "June", "July", "August",
	"September", "October", "November", "December",
]

var catalog: Catalog
var item_catalog: ItemCatalog
var cash: float = START_CASH
## The game hours since the start.
var hour: int = 0
## The ids of the parts that are not in a machine. An id can be there many times.
var inventory: Array[String] = []
## The parts that the player paid and that are not here yet. Each one has its `part_id`, and
## the `hour` in which it arrives. All of them arrive together on the next morning.
var orders: Array[Dictionary] = []
var machines: Array[Machine] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## The places of the company. The garage is always the first one.
var sites: Array[Site] = [Site.garage()]
## The breaker of the garage.
var breaker_on: bool:
	get:
		return sites[0].breaker_on
	set(value):
		sites[0].breaker_on = value
## The models that are ready.
var models: Array[AiModel] = []
var runs: Array[TrainingRun] = []
## The model that is on sale, or 0.
var live_model_id: int = 0
## Dollars for each user and month.
var price: float = 8.0
var users: float = 0.0
## The money from users, and the electricity, of the last hour. A command changes it at once, for the hour that comes.
var income_per_hour: float = 0.0
var cost_per_hour: float = 0.0
## All income from users since the start.
var earned: float = 0.0

## The money of the last 90 days. Each change of the cash has an entry.
var ledger: Ledger = Ledger.new()

## The line, its outages, and the router. Use the commands to change it.
var internet: Internet
## The ids of the items that the player owns, in the order of the purchases. Only the commands
## change this list.
var items: Array[String] = []
## The look of the computer: the id for each kind in `ItemCatalog.STANDARD_LOOKS`.
var active: Dictionary[String, String] = ItemCatalog.STANDARD_LOOKS.duplicate()
var mailbox: Mailbox
## The repairs that customers can bring.
var repair_book: RepairBook = RepairBook.standard()
## The repair on the workbench, or null. Its PC is not one of `machines`.
var repair: RepairJob = null
var repairs_done: int = 0
## The goals that were reached, in this order. A goal stays here.
var goals_done: Array[String] = []
## True from the mail with the offer of the office.
var is_office_offered: bool = false
## True after the mail with the offer of the hall.
var is_hall_offered: bool = false
## The offers and the contracts, in the order in which they came.
var contracts: Array[Contract] = []
## The people of the office, in the order in which they came.
var staff: Array[Staff.Person] = []
## The server plans, and the copies that are on their way to the hall.
var plan_book: PlanBook = PlanBook.new()
## The companies that send requests to the live model. Only the servers of the hall answer them. Use the
## commands to change it.
var api: ApiDesk = ApiDesk.new()
## The bank and its loan. Use the commands to change it.
var bank: Bank = Bank.new()
## The racks of the hall that serve in the day and train at night. Use the commands to change it.
var shift_plan: ShiftPlan = ShiftPlan.new()
## What the player must know after a load, or an empty text.
var load_notice: String = ""

## The name and the price of each item at its purchase, for the day when the game has no such
## item any more.
var _receipts: Dictionary[String, Dictionary] = {}
## Each value of `Buffs.VALUES`. The step reads it, so it must be fast.
var _buffs: Dictionary[String, float] = {}
## The garage equipment that the player owns.
var _equipment: Equipment = Equipment.new()
## The number of the last mail of the story, or 0.
var _story: int = 0
## The first day of the last offer that the player took or refused, or 0.
var _repair_day: int = 0
## The number of power bills so far.
var _bills: int = 0
## False after `cash_negative`, until the cash is above zero.
var _can_warn: bool = true
## The data of a `TextDeck`. The simulation does not read it. Use only values that JSON has,
## and texts as keys.
var text_memory: Dictionary = {}

## The events of the current command or hour.
var _events: Array[Dictionary] = []
## The hour of the next offer of a contract, and the number of offers that came.
var _next_offer: int = 0
var _offer_count: int = 0
## The number of people who left the company.
var _left_count: int = 0
var _next_id: int = 1


## `shop` has the items of the store, and `lines` has the internet lines. With null, these are the
## items and the lines of the game.
static func create(parts: Catalog, seed_value: int, shop: ItemCatalog = null,
		lines: LineCatalog = null) -> GameState:
	var state: GameState = GameState.new()
	state.catalog = parts
	state.item_catalog = ItemCatalog.standard() if shop == null else shop
	state.rng.seed = seed_value
	state.mailbox = Mailbox.create(seed_value)
	state.internet = Internet.create(LineCatalog.standard() if lines == null else lines)
	state._update_buffs()
	state._send_story()
	return state


## All state as numbers, texts, lists, and dictionaries. It shares nothing with the game.
func to_dict() -> Dictionary:
	return {
		"seed": str(rng.seed), "rng_state": str(rng.state), "next_id": _next_id,
		"hour": hour, "cash": cash, "price": price, "users": users, "earned": earned,
		"income_per_hour": income_per_hour, "cost_per_hour": cost_per_hour,
		"can_warn": _can_warn, "breaker_on": breaker_on, "live_model_id": live_model_id,
		"sites": sites.slice(1).map(func(site: Site) -> Dictionary: return site.to_dict()),
		"inventory": inventory.duplicate(), "orders": orders.duplicate(true),
		"ledger": ledger.to_list(), "internet": internet.to_dict(),
		"items": items.map(_item_to_dict), "active": active.duplicate(),
		"mailbox": mailbox.to_dict(), "story": _story, "bills": _bills,
		"repair": {} if repair == null else repair.to_dict(), "repair_day": _repair_day,
		"repairs_done": repairs_done, "goals_done": goals_done.duplicate(),
		"office_offered": is_office_offered, "hall_offered": is_hall_offered,
		"contracts": contracts.map(func(one: Contract) -> Dictionary: return one.to_dict()),
		"next_offer": _next_offer, "offer_count": _offer_count,
		"staff": staff.map(func(one: Staff.Person) -> Dictionary: return one.to_dict()),
		"left_count": _left_count,
		"plans": plan_book.plans_to_list(), "copy_orders": plan_book.orders_to_list(), "api": api.to_dict(),
		"bank": bank.to_dict(), "shifts": shift_plan.to_list(self),
		"machines": machines.map(_machine_to_dict),
		"models": models.map(_model_to_dict),
		"runs": runs.map(_run_to_dict),
		"text_memory": text_memory.duplicate(true),
	}


## Null if a value is absent, has the wrong type, or does not agree with the other values.
## An item that does not exist any more gives its price back, and `load_notice` says so.
static func from_dict(d: Dictionary, parts: Catalog, shop: ItemCatalog = null,
		lines: LineCatalog = null) -> GameState:
	var state: GameState = GameState.new()
	state.catalog = parts
	state.item_catalog = ItemCatalog.standard() if shop == null else shop
	var read: Reader = Reader.new()
	state.rng.seed = read.big_integer(d, "seed")
	state.rng.state = read.big_integer(d, "rng_state")
	state._next_id = read.integer(d, "next_id", 1, MAX_COUNT)
	state.hour = read.integer(d, "hour", 0, MAX_COUNT)
	state.cash = read.number(d, "cash", -MAX_MONEY, MAX_MONEY)
	state.price = read.number(d, "price", PRICE_MIN, PRICE_MAX)
	state.users = read.number(d, "users", 0.0, MAX_MONEY)
	state.earned = read.number(d, "earned", 0.0, MAX_MONEY)
	state.income_per_hour = read.number(d, "income_per_hour", 0.0, MAX_MONEY)
	state.cost_per_hour = read.number(d, "cost_per_hour", 0.0, MAX_MONEY)
	state._can_warn = read.flag(d, "can_warn")
	state.breaker_on = read.flag(d, "breaker_on")
	state.is_office_offered = read.flag(d, "office_offered")
	state.is_hall_offered = read.flag(d, "hall_offered")
	for entry: Dictionary in read.dictionaries(d, "contracts"):
		state.contracts.append(Contract.from_dict(entry, read))
	state._next_offer = read.integer(d, "next_offer", 0, MAX_COUNT)
	state._offer_count = read.integer(d, "offer_count", 0, MAX_COUNT)
	for entry: Dictionary in read.dictionaries(d, "staff"):
		state.staff.append(Staff.person_from_dict(entry, state.hour, read))
	state._left_count = read.integer(d, "left_count", 0, MAX_COUNT)
	for entry: Dictionary in read.dictionaries(d, "sites"):
		state.sites.append(Site.from_dict(entry, state.hour, read))
	state.live_model_id = read.integer(d, "live_model_id", 0, MAX_COUNT)
	state.inventory = read.texts(d, "inventory")
	for entry: Dictionary in read.dictionaries(d, "orders"):
		state.orders.append({
			"part_id": read.text(entry, "part_id"),
			"hour": read.integer(entry, "hour", 0, MAX_COUNT),
		})
	state.ledger = _ledger_from_list(read.dictionaries(d, "ledger"), state.hour / 24, read)
	for entry: Dictionary in read.dictionaries(d, "machines"):
		state.machines.append(_machine_from_dict(entry, parts, read))
	for entry: Dictionary in read.dictionaries(d, "models"):
		state.models.append(_model_from_dict(entry, read))
	for entry: Dictionary in read.dictionaries(d, "runs"):
		state.runs.append(_run_from_dict(entry, read))
	state.text_memory = read.dictionary(d, "text_memory").duplicate(true)
	state._read_items(d, read)
	state.mailbox = Mailbox.from_dict(read.dictionary(d, "mailbox"), state.hour, read)
	state._story = read.integer(d, "story", 0, STORY_DAYS.size())
	state._read_repair(read.dictionary(d, "repair"), read)
	var line: Dictionary = read.dictionary(d, "internet")
	var plans: LineCatalog = LineCatalog.standard() if lines == null else lines
	state.internet = Internet.create(plans) if line.is_empty() \
			else Internet.from_dict(line, state.hour, read, plans)
	state._repair_day = read.integer(d, "repair_day", 0, state.hour / 24)
	state.repairs_done = read.integer(d, "repairs_done", 0, MAX_COUNT)
	if d.has("goals_done"):
		state.goals_done = read.texts(d, "goals_done")
	if d.has("bills"):
		state._bills = read.integer(d, "bills", 0, MAX_COUNT)
	else:
		# The first saves of version 3 have the bills in the mailbox only.
		state._bills = state.mailbox.mails().filter(
				func(mail: Dictionary) -> bool: return mail["key"] == "power_bill").size()
	if not read.ok or not state._is_consistent():
		return null
	state._remove_lost_items()
	state._read_plans(d)
	if state.has_hall():
		state.api = ApiDesk.from_dict(d.get("api"))
		state.bank = Bank.from_dict(d.get("bank"), state.hour)
		state.shift_plan = ShiftPlan.from_list(d.get("shifts"), state)
	if line.is_empty():
		state._give_line()
	elif state.internet.plan_id.is_empty():
		state._replace_line()
	var gift: String = state._give_switch()
	if not gift.is_empty():
		state.load_notice = (state.load_notice + " Your router now has %d free ports. You get this for nothing: %s."
				% [Internet.ROUTER_PORTS, gift]).strip_edges()
	if not d.has("goals_done"):
		# A save before version 4. A mail for each goal that is already done would be too much.
		state.goals_done = state._new_goals()
	elif line.is_empty() and Goals.is_done("fast_line", state):
		# The line is a gift, so there is no mail for its goal.
		state.goals_done.append("fast_line")
	state._send_story()
	return state


## The date of the current hour, such as "29 February 2020".
func date_text() -> String:
	return date_of(hour)


## The date of the current hour as `YYYY-MM-DD`, the same form as `Part.launch`.
func iso_date() -> String:
	return _iso_date(hour)


## The date in the game at this hour.
static func date_of(at_hour: int) -> String:
	return _long_date(_iso_date(at_hour))


## Null if no machine has this id.
func find_machine(machine_id: int) -> Machine:
	for machine: Machine in machines:
		if machine.id == machine_id:
			return machine
	return null


## Null if no model that is ready has this id.
func find_model(model_id: int) -> AiModel:
	for model: AiModel in models:
		if model.id == model_id:
			return model
	return null


## The run that this machine works on, or null.
func find_run(machine_id: int) -> TrainingRun:
	for run: TrainingRun in runs:
		if run.machine_ids.has(machine_id):
			return run
	return null


## Why the player cannot buy this part now, or an empty text.
func buy_problem(part_id: String) -> String:
	var part: Part = catalog.find(part_id)
	if part == null:
		return "The shop has no part with the id %s." % part_id
	if not part.is_on_sale(iso_date()):
		return "%s goes on sale on %s." % [part.name, _long_date(part.launch)]
	if part.is_server() and not has_hall():
		return "%s is a part for a server, and you have no hall." % part.name
	if part.is_rack() and not has_office():
		return "%s goes in a rack, and you have no rack." % part.name
	if part.price > cash:
		return _price_text(part.name, part.price)
	return ""


## The part arrives on the next morning. The money leaves now.
func buy(part_id: String) -> String:
	var problem: String = buy_problem(part_id)
	if not problem.is_empty():
		return problem
	_order(part_id)
	return _done()


func _order(part_id: String) -> void:
	_pay("parts", -catalog.find(part_id).price)
	orders.append({"part_id": part_id, "hour": _next_morning()})


## Why the player cannot buy these parts together, or an empty text.
func buy_all_problem(part_ids: Array[String]) -> String:
	if part_ids.is_empty():
		return "There is no part to buy."
	var sum: float = 0.0
	for id: String in part_ids:
		var problem: String = buy_problem(id)
		if not problem.is_empty():
			return problem
		sum += catalog.find(id).price
	if sum > cash:
		return "The parts cost %s together. You need %s more." % [
			Money.text(sum), Money.missing(sum, cash)]
	return ""


## Buys all of these parts, or none of them. An id can be there more than one time.
func buy_all(part_ids: Array[String]) -> String:
	var problem: String = buy_all_problem(part_ids)
	if not problem.is_empty():
		return problem
	var arrival: int = _next_morning()
	for id: String in part_ids:
		_pay("parts", -catalog.find(id).price)
		orders.append({"part_id": id, "hour": arrival})
	return _done()


## The hour in which the next parts arrive, or -1 if nothing is on the way.
func next_delivery_hour() -> int:
	return -1 if orders.is_empty() else int(orders[0]["hour"])


## The number of parts with this id that are on the way.
func ordered_count(part_id: String) -> int:
	var count: int = 0
	for order: Dictionary in orders:
		if order["part_id"] == part_id:
			count += 1
	return count


func sell_part(part_id: String) -> String:
	var part: Part = catalog.find(part_id)
	if part == null:
		return "The shop has no part with the id %s." % part_id
	if not inventory.has(part_id):
		if ordered_count(part_id) > 0:
			return _way_text(part)
		return "You do not own a free %s." % part.name
	inventory.erase(part_id)
	_pay("sales", part.price * sell_share())
	return _done()


## Why the player cannot order this internet plan now, or an empty text.
func line_problem(id: String) -> String:
	var plan: LinePlan = internet.plans.find(id)
	if plan == null:
		return "There is no internet plan with the id %s." % id
	if not internet.ordered_id.is_empty():
		return "The line of %s starts at %02d:00. You can order a new one after that." % [
			internet.plans.find(internet.ordered_id).provider, DELIVERY_HOUR]
	if id == internet.plan_id:
		return "You already have the line of %s." % plan.provider
	return _install_problem(plan)


## The new line works from the next morning. The technician costs money now.
func order_line(id: String) -> String:
	var problem: String = line_problem(id)
	if not problem.is_empty():
		return problem
	_pay("internet", -internet.plans.find(id).install)
	internet.ordered_id = id
	return _done()


## Why the player cannot order the second line now, or an empty text.
func second_line_problem() -> String:
	var plan: LinePlan = internet.plans.second()
	if internet.changes_second:
		return "The change of the second line starts at %02d:00." % DELIVERY_HOUR
	if internet.has_second:
		return "You already have the line of %s." % plan.provider
	return _install_problem(plan)


## The second line works from the next morning. It carries the users while the first line is out.
func order_second_line() -> String:
	var problem: String = second_line_problem()
	if not problem.is_empty():
		return problem
	_pay("internet", -internet.plans.second().install)
	internet.changes_second = true
	return _done()


## Why the player cannot end the second line now, or an empty text.
func end_second_line_problem() -> String:
	if internet.changes_second:
		return "The change of the second line starts at %02d:00." % DELIVERY_HOUR
	return "" if internet.has_second else "You have no second line."


## The second line works, and costs money, until the next morning.
func end_second_line() -> String:
	var problem: String = end_second_line_problem()
	if not problem.is_empty():
		return problem
	internet.changes_second = true
	return _done()


func _install_problem(plan: LinePlan) -> String:
	# A line with no price for the technician is also there for a player with a debt.
	if plan.install <= maxf(cash, 0.0):
		return ""
	return "The technician of %s costs %s. You need %s more." % [
		plan.provider, Money.text(plan.install), Money.missing(plan.install, cash)]


## The users that the internet can carry now. 0 if the line is out and there is no second one.
func line_users() -> float:
	return internet.users()


## What stops more users from paying: `demand`, `pcs`, or `line`.
func user_limit() -> String:
	var demand: float = target_users()
	var pcs: float = capacity()
	if demand <= minf(pcs, line_users()):
		return "demand"
	return "pcs" if pcs < line_users() else "line"


## The PCs of the garage that can serve at the same time. A rack in the office has its own switch.
func ports() -> int:
	return Internet.ROUTER_PORTS + _equipment.ports


func ports_used() -> int:
	var used: int = 0
	for machine: Machine in machines:
		if machine.job == Machine.Job.SERVE and machine.site_id == Site.GARAGE:
			used += 1
	return used


## Why the player cannot buy this item now, or an empty text.
func item_problem(id: String) -> String:
	var item: StoreItem = item_catalog.find(id)
	if item == null:
		return "The store has no item with the id %s." % id
	if items.has(id):
		return "You already own %s." % item.name
	# A free item is also there for a player with a debt.
	if item.price > maxf(cash, 0.0):
		return _price_text(item.name, item.price)
	return ""


## The item is here at once and stays for ever. A look does not change before `use_item`.
func buy_item(id: String) -> String:
	var problem: String = item_problem(id)
	if not problem.is_empty():
		return problem
	var item: StoreItem = item_catalog.find(id)
	_pay("items", -item.price)
	items.append(id)
	_receipts[id] = {"name": item.name, "price": item.price}
	_update_buffs()
	mailbox.add("item", {"item": item.name}, hour)
	return _done()


## Changes the look of the computer to this scheme, wallpaper, cursor, or screen saver.
func use_item(id: String) -> String:
	var kind: String = _look_kind(id)
	if not kind.is_empty():
		active[kind] = id
		return _done()
	var item: StoreItem = item_catalog.find(id)
	if item == null:
		return "The store has no item with the id %s." % id
	if not items.has(id):
		return "You do not own %s." % item.name
	return "%s does not change the look of the computer." % item.name


## The share that all items add to a value of `Buffs.VALUES`, such as 0.02 for 2 percent more.
func buff(value: String) -> float:
	return _buffs.get(value, 0.0)


## The part of the price that the player gets back.
func sell_share() -> float:
	return SELL_SHARE * (1.0 + buff("sell_share"))


## The hours of training work that a machine of this temperature does in one hour.
func training_speed(machine_c: float) -> float:
	return RoomPower.speed_factor(machine_c) * (1.0 + buff("training_speed"))


## The temperature of the room if the garage draws this many watts. As in `power_watts`, this is
## the sum with the equipment, which does not heat the room.
func temperature_at(watts: float) -> float:
	return RoomPower.temperature(watts - equipment_watts(), heat_change())


## The change of the heat that the watts of the PCs add to the room, from the items and the
## equipment together. -0.325 is 32.5 percent less.
func heat_change(site_id: String = Site.GARAGE) -> float:
	var kind: SiteKind = SiteKind.of(site_id)
	if kind.has_racks():
		return kind.c_per_watt / RoomPower.C_PER_WATT - 1.0
	return (1.0 + buff("room_heat")) * (1.0 - _equipment.room_cut) - 1.0


## The share that the equipment, or a rack, takes from the heat of the watts of each PC.
func machine_cut(site_id: String = Site.GARAGE) -> float:
	var kind: SiteKind = SiteKind.of(site_id)
	return kind.rack_cut if kind.has_racks() else _equipment.machine_cut


## The temperature of a place without one of its PCs.
func temperature_without(machine_id: int, site_id: String = Site.GARAGE) -> float:
	var one: Machine = find_machine(machine_id)
	var own: float = one.watts() if one != null and one.site_id == site_id else 0.0
	var site: Site = find_site(site_id)
	if site != null and site.has_racks():
		return site.temperature_at(_pc_watts(site_id) - own)
	return temperature_at(power_watts() - own)


## The watts that the equipment draws now.
func equipment_watts() -> float:
	return _equipment.watts if breaker_on else 0.0


## Above this many watts, the breaker of this place trips.
func power_limit(site_id: String = Site.GARAGE) -> float:
	var site: Site = find_site(site_id)
	return (SiteKind.of(site_id).limit_w if site == null else site.limit_w()) + (_equipment.limit_w if site_id == Site.GARAGE else 0.0)


## What the garage is like with one more piece of equipment, and with the breaker as it is now:
## `hottest_c` of the PCs (the room, if there is no PC), `watts` of all, and `limit_w`. An empty
## id gives the garage of now.
func equipment_preview(id: String) -> Dictionary:
	var present: Equipment = _equipment
	var item: StoreItem = item_catalog.find(id)
	if item != null and not items.has(id):
		_set_equipment(Equipment.of(_owned() + ([item] as Array[StoreItem])))
	var room_c: float = temperature()
	var hottest: float = room_c
	for machine: Machine in machines_in(Site.GARAGE):
		hottest = maxf(hottest, machine.temperature(room_c))
	var result: Dictionary = {
		"hottest_c": hottest, "watts": power_watts(), "limit_w": power_limit(), "ports": ports(),
	}
	_set_equipment(present)
	return result


## Why these parts do not make a machine in this place, or an empty text. With no `site_id`, it is the
## place of `place_of`.
func assemble_problem(build: PcBuild, site_id: String = "") -> String:
	var goal: String = place_of(build) if site_id.is_empty() else site_id
	if SiteKind.of(goal) == null:
		return _no_site(goal)
	if goal != Site.GARAGE and not needs_rack(build):
		return "The PC needs a rack case for the %s." % SiteKind.of(goal).title
	if goal == Site.GARAGE and needs_rack(build):
		return "A rack case needs a rack."
	if goal != Site.HALL and needs_hall(build):
		return "A server case is too long for the racks of the %s." % SiteKind.of(goal).title
	var problem: String = full_garage_problem() if goal == Site.GARAGE else full_racks_problem(goal)
	return problem if not problem.is_empty() else _parts_problem(build, inventory)


## The place where a PC with these parts goes. The case decides it: a server case goes to the hall, and
## a rack case goes to the office.
static func place_of(build: PcBuild) -> String:
	if needs_hall(build):
		return Site.HALL
	return Site.OFFICE if needs_rack(build) else Site.GARAGE


## True for a PC in a rack case. It can stand in each place that has racks.
static func needs_rack(build: PcBuild) -> bool:
	return build.parts_in("case").any(func(part: Part) -> bool: return part.is_rack())


## True for a PC in a server case. Only the racks of the hall are deep enough for it.
static func needs_hall(build: PcBuild) -> bool:
	return build.parts_in("case").any(func(part: Part) -> bool: return part.is_server())


## Why no place of the company has space for one more PC, or an empty text.
func full_problem() -> String:
	var garage: String = full_garage_problem()
	if garage.is_empty() or not has_office():
		return garage
	for site: Site in sites:
		if site.has_racks() and full_racks_problem(site.id).is_empty():
			return ""
	return "The garage and each rack are full."


## Why there is no place for one more machine in the garage, or an empty text.
func full_garage_problem() -> String:
	if _count_in(Site.GARAGE) < MAX_MACHINES:
		return ""
	return "The garage is full. It has places for %d machines." % MAX_MACHINES


## Why the racks of this place have no space for one more machine, or an empty text.
func full_racks_problem(site_id: String = Site.OFFICE) -> String:
	var site: Site = find_site(site_id)
	if site == null:
		return _no_site(site_id)
	if free_place(site_id).x > 0:
		return ""
	var held: int = plan_book.waiting() if site_id == Site.HALL else 0
	return "Each rack is full. The %s has places for %d machines%s." % [site.kind.title, site.racks.size() * site.kind.rack_places,
			"" if held == 0 else ", and your order holds %d of them" % held]


func _no_site(site_id: String) -> String:
	var kind: SiteKind = SiteKind.of(site_id)
	return "There is no place with the name %s." % site_id if kind == null else "You do not have %s." % kind.a_title


## Why a PC cannot be made from these ids, or an empty text.
func _parts_problem(build: PcBuild, ids: Array[String]) -> String:
	for issue: BuildIssue in build.issues():
		if issue.blocks:
			return issue.message
	var left: Array[String] = ids.duplicate()
	for part: Part in build.all_parts():
		if not left.has(part.id):
			if ordered_count(part.id) > 0:
				return _way_text(part)
			return "You do not own enough of this part: %s." % part.name
		left.erase(part.id)
	return ""


## The machine gets its own copy of `build`. A PC in a rack case goes to the first free place in the
## racks. With no `site_id`, the PC goes to the place of `place_of`.
func assemble(build: PcBuild, name: String, site_id: String = "") -> String:
	var clean_name: String = name.strip_edges()
	if clean_name.is_empty():
		return "Give the PC a name."
	var problem: String = assemble_problem(build, site_id)
	if not problem.is_empty():
		return problem
	var ids: Array[String] = []
	for part: Part in build.all_parts():
		ids.append(part.id)
	var own_build: PcBuild = _build_from(ids, catalog)
	if own_build == null:
		return "The parts do not fit together."
	for id: String in ids:
		inventory.erase(id)
	var machine: Machine = Machine.new()
	machine.id = _take_id()
	machine.name = clean_name
	machine.build = own_build
	machine.site_id = place_of(own_build) if site_id.is_empty() else site_id
	if machine.site_id != Site.GARAGE:
		var place: Vector2i = free_place(machine.site_id)
		machine.rack = place.x
		machine.slot = place.y
	machine.is_on = has_power(machine)
	machine.idle_buff = buff("idle_watts")
	_set_heat_cut(machine)
	machines.append(machine)
	return _done()


## Why this machine cannot get these parts, or an empty text. The parts can come from the
## inventory and from the machine itself.
func rebuild_problem(machine_id: int, build: PcBuild) -> String:
	var machine: Machine = find_machine(machine_id)
	if machine == null:
		return _no_machine(machine_id)
	if machine.job != Machine.Job.IDLE:
		return "%s is busy. You must stop it before you change it." % machine.name
	var is_in_rack: bool = machine.site_id != Site.GARAGE
	if needs_rack(build) != is_in_rack and not build.parts_in("case").is_empty():
		return "%s stands in a rack, so it needs a rack case." % machine.name if is_in_rack \
				else "%s stands on the shelf of the garage. A rack case needs a rack." % machine.name
	if needs_hall(build) and machine.site_id != Site.HALL:
		return "%s stands in the office. A server case is too long for its racks." % machine.name
	return _parts_problem(build, _parts_for(machine))


## Changes the parts and the name of a machine in one step. It keeps its id. The parts that
## it does not use any more go to the inventory. The machine gets its own copy of `build`.
func rebuild(machine_id: int, build: PcBuild, name: String) -> String:
	var problem: String = rebuild_problem(machine_id, build)
	if not problem.is_empty():
		return problem
	var clean_name: String = name.strip_edges()
	if clean_name.is_empty():
		return "Give the PC a name."
	var ids: Array[String] = []
	for part: Part in build.all_parts():
		ids.append(part.id)
	var own_build: PcBuild = _build_from(ids, catalog)
	if own_build == null:
		return "The parts do not fit together."
	var machine: Machine = find_machine(machine_id)
	var left: Array[String] = _parts_for(machine)
	for id: String in ids:
		left.erase(id)
	inventory = left
	machine.name = clean_name
	machine.build = own_build
	machine.dead_part = ""
	machine.is_on = has_power(machine)
	return _done()


## The ids of the free parts, and then the ids of the parts in this machine. A dead part is waste.
func _parts_for(machine: Machine) -> Array[String]:
	var ids: Array[String] = inventory.duplicate()
	ids.append_array(_good_parts(machine))
	return ids


## The ids of the parts of this machine that work.
func _good_parts(machine: Machine) -> Array[String]:
	var ids: Array[String] = []
	for part: Part in machine.build.all_parts():
		ids.append(part.id)
	ids.erase(machine.dead_part)
	return ids


## Why the player cannot put a new part of the same kind in the place of the dead one, or an empty text.
func swap_problem(machine_id: int) -> String:
	var machine: Machine = find_machine(machine_id)
	if machine == null:
		return _no_machine(machine_id)
	if machine.dead_part.is_empty():
		return "%s has no dead part." % machine.name
	if inventory.has(machine.dead_part):
		return ""
	var part: Part = catalog.find(machine.dead_part)
	return _way_text(part) if ordered_count(part.id) > 0 else "You have no spare %s." % part.name


## Puts a spare part in the place of the dead one. The PC goes on with the job that it had. For a
## part of another kind, the player uses `rebuild`.
func swap_part(machine_id: int) -> String:
	var problem: String = swap_problem(machine_id)
	if not problem.is_empty():
		return problem
	_swap(find_machine(machine_id))
	return _done()


func _swap(machine: Machine) -> void:
	inventory.erase(machine.dead_part)
	machine.dead_part = ""
	machine.is_on = has_power(machine)


## The money for a machine with all of its parts. A dead part brings nothing.
func machine_value(machine: Machine) -> float:
	var dead: Part = catalog.find(machine.dead_part)
	return (machine.build.price() - (0.0 if dead == null else dead.price)) * sell_share()


func sell_machine(machine_id: int) -> String:
	var machine: Machine = find_machine(machine_id)
	if machine == null:
		return _no_machine(machine_id)
	if machine.job != Machine.Job.IDLE:
		return "%s is busy. You must stop it before you sell it." % machine.name
	machines.erase(machine)
	_pay("sales", machine_value(machine))
	return _done()


## Why this run cannot start, or an empty text. `others` are more PCs in the same place
## for the same run. The garage has no team.
func training_problem(machine_id: int, name: String, params_b: float, tokens_b: float,
		others: Array[int] = []) -> String:
	var ids: Array[int] = _with(machine_id, others)
	var problem: String = _team_problem(ids)
	for id: int in ids:
		if problem.is_empty():
			problem = _job_problem(id)
	if not problem.is_empty():
		return problem
	problem = _model_problem(name, params_b, tokens_b)
	if not problem.is_empty():
		return problem
	for id: int in ids:
		problem = _runfit_problem(name.strip_edges(), params_b, tokens_b, find_machine(id))
		if not problem.is_empty():
			return problem
	return _hours_problem(params_b, tokens_b, ids)


## Why no machine at all can train such a model, or an empty text.
static func _model_problem(name: String, params_b: float, tokens_b: float) -> String:
	if name.strip_edges().is_empty():
		return "Give the model a name."
	if not (is_finite(params_b) and params_b > 0.0):
		return "The size of the model must be a number above zero."
	if not (is_finite(tokens_b) and tokens_b > 0.0):
		return "The number of tokens must be above zero."
	return ""


func _hours_problem(params_b: float, tokens_b: float, ids: Array[int]) -> String:
	var hours: float = ModelMath.train_hours(params_b, tokens_b, team_tflops(ids))
	return "" if is_finite(hours) and hours > 0.0 else "This run is too long or too short to calculate."


## Why the memory or the drives of this machine are too small for a run. Each PC of a run holds the
## full model and all of its text.
func _runfit_problem(name: String, params_b: float, tokens_b: float, machine: Machine) -> String:
	var problem: String = _memory_problem(name, "train", ModelMath.train_memory_gb(params_b), machine)
	if not problem.is_empty():
		return problem
	if tokens_b > machine.most_tokens_b():
		return "%.1f billion tokens need %d GB of drives, but %s has %d GB. They hold %.1f billion tokens." % [
			tokens_b, ceili(ModelMath.drive_gb_for(tokens_b)), machine.name, floori(machine.drive_gb),
			floorf(machine.most_tokens_b() * 10.0 + 0.0001) / 10.0]
	return ""


## Why these machines cannot work on one run, or an empty text.
func _team_problem(ids: Array[int]) -> String:
	for index: int in ids.size():
		var machine: Machine = find_machine(ids[index])
		if machine == null:
			return _no_machine(ids[index])
		if ids.size() > 1 and not find_site(machine.site_id).has_racks():
			return "%s is in the garage. Only PCs in racks can train one model together." % machine.name
		var first: Machine = find_machine(ids[0])
		if machine.site_id != first.site_id:
			return "%s is in the %s, but %s is in the %s. All PCs of a run stand in one place." % [
				machine.name, find_site(machine.site_id).kind.title, first.name, find_site(first.site_id).kind.title]
		if ids.find(ids[index]) != index:
			return "%s is in this run already." % machine.name
	return ""


func _with(machine_id: int, others: Array[int]) -> Array[int]:
	var ids: Array[int] = [machine_id]
	ids.append_array(others)
	return ids


## The speed of these machines on one run, with no heat. The network of their place takes a part.
func team_tflops(ids: Array[int]) -> float:
	var speeds: Array[float] = []
	for id: int in ids:
		speeds.append(find_machine(id).work_tflops())
	return ModelMath.joint_tflops(speeds, _network_gbit(ids))


## The speed of the network between these machines, which stand in one place. The garage has none.
func _network_gbit(ids: Array[int]) -> float:
	var site: Site = null if ids.is_empty() else find_site(find_machine(ids[0]).site_id)
	return float(site.switch_gb) if site != null and site.has_racks() else 0.0


## What a run of these PCs in one place with racks is like, with all of them at work:
## `speed`: the hours of work in one hour, with the heat and the items. `watts` of the PCs of the run.
## `hottest_c`, `rack`: the first rack above its limit, or 0. `room_watts`: the place with its cooling.
func team_outlook(ids: Array[int]) -> Dictionary:
	var site: Site = find_site(find_machine(ids[0]).site_id)
	var pc_watts: float = _pc_watts(site.id)
	var of_racks: Array[float] = []
	for number: int in range(1, site.racks.size() + 1):
		of_racks.append(rack_watts(number, site.id))
	var watts: float = 0.0
	for id: int in ids:
		var machine: Machine = find_machine(id)
		var more: float = machine.load_watts - machine.watts()
		watts += machine.load_watts
		pc_watts += more
		of_racks[machine.rack - 1] += more
	var room_c: float = site.temperature_at(pc_watts)
	var hottest: float = room_c
	var speeds: Array[float] = []
	for id: int in ids:
		var machine: Machine = find_machine(id)
		var celsius: float = machine.busy_temperature(room_c)
		hottest = maxf(hottest, celsius)
		speeds.append(machine.work_tflops() * RoomPower.speed_factor(celsius))
	var over: int = 0
	for index: int in of_racks.size():
		if over == 0 and of_racks[index] > site.kind.rack_limit_w:
			over = index + 1
	return {
		"speed": ModelMath.joint_tflops(speeds, _network_gbit(ids)) / team_tflops(ids) * (1.0 + buff("training_speed")),
		"watts": watts, "hottest_c": hottest, "rack": over,
		"room_watts": pc_watts + site.cooling_watts(pc_watts),
	}


## The free PCs in the same place that can work with this one, in the order of the player.
func team_mates(machine_id: int) -> Array[int]:
	var ids: Array[int] = []
	var site: Site = find_site(find_machine(machine_id).site_id)
	if site.has_racks():
		for machine: Machine in machines_in(site.id):
			if machine.id != machine_id and _job_problem(machine.id).is_empty():
				ids.append(machine.id)
	return ids


## Why this machine cannot join the run of this model, or an empty text.
func join_problem(machine_id: int, model_id: int) -> String:
	var problem: String = _job_problem(machine_id)
	if not problem.is_empty():
		return problem
	var run: TrainingRun = _run_of(model_id)
	if run == null:
		return "There is no training of a model with the number %d." % model_id
	var shift: ShiftPlan.Shift = shift_plan.of_model(model_id)
	if shift != null and find_machine(machine_id).rack != shift.rack:
		return "%s is the night job of rack %d. Only its servers train it." % [run.model.name, shift.rack]
	problem = _team_problem(_with(machine_id, run.machine_ids))
	if not problem.is_empty():
		return problem
	return _runfit_problem(run.model.name, run.model.params_b, run.model.tokens_b, find_machine(machine_id))


## One more machine works on a run. The run keeps its progress.
func join_training(machine_id: int, model_id: int) -> String:
	var problem: String = join_problem(machine_id, model_id)
	if not problem.is_empty():
		return problem
	var run: TrainingRun = _run_of(model_id)
	run.machine_ids.append(machine_id)
	_read_run(run)
	_start_job(find_machine(machine_id), Machine.Job.TRAIN)
	return _done()


func _run_of(model_id: int) -> TrainingRun:
	for run: TrainingRun in runs:
		if run.model.id == model_id:
			return run
	return null


## The machines of a run or the network changed, so its hours change.
func _read_run(run: TrainingRun) -> void:
	run.set_hours(ModelMath.train_hours(run.model.params_b, run.model.tokens_b, team_tflops(run.machine_ids)))


## If the power supply is too small, the command succeeds, but the machine turns off at once
## with the event `supply_overload`, and there is no run.
func start_training(machine_id: int, name: String, params_b: float, tokens_b: float,
		others: Array[int] = []) -> String:
	var problem: String = training_problem(machine_id, name, params_b, tokens_b, others)
	if not problem.is_empty():
		return problem
	var run: TrainingRun = TrainingRun.new()
	run.model = _new_model(name, params_b, tokens_b)
	run.machine_ids = _with(machine_id, others)
	run.total_hours = ModelMath.train_hours(params_b, tokens_b, team_tflops(run.machine_ids))
	runs.append(run)
	# A machine with a weak supply leaves the run at once, so the loop reads a copy.
	for id: int in run.machine_ids.duplicate():
		_start_job(find_machine(id), Machine.Job.TRAIN)
	return _done()


func _new_model(name: String, params_b: float, tokens_b: float) -> AiModel:
	var model: AiModel = AiModel.new()
	model.id = _take_id()
	model.name = name.strip_edges()
	model.params_b = params_b
	model.tokens_b = tokens_b
	return model


## Why this machine cannot serve, or an empty text.
func serve_problem(machine_id: int) -> String:
	var problem: String = _job_problem(machine_id)
	if not problem.is_empty():
		return problem
	var model: AiModel = live_model()
	if model == null:
		return "You must release a model first."
	if find_machine(machine_id).site_id == Site.GARAGE and ports_used() >= ports():
		return "The router has no free port. Buy a network switch in the store, or stop a PC that serves."
	return fit_problem(model, find_machine(machine_id))


## If the power supply is too small, the command succeeds, but the machine turns off at once
## with the event `supply_overload`.
func serve(machine_id: int) -> String:
	var problem: String = serve_problem(machine_id)
	if not problem.is_empty():
		return problem
	_start_job(find_machine(machine_id), Machine.Job.SERVE)
	return _done()


## Why this machine cannot rent its card out, or an empty text.
func rent_problem(machine_id: int) -> String:
	var machine: Machine = find_machine(machine_id)
	if machine != null and not machine.has_card():
		return "%s has no graphics card to rent out." % machine.name
	return _job_problem(machine_id)


## A company uses the card until `stop`. If the power supply is too small, the command succeeds,
## but the machine turns off at once with the event `supply_overload`.
func rent_out(machine_id: int) -> String:
	var problem: String = rent_problem(machine_id)
	if not problem.is_empty():
		return problem
	_start_job(find_machine(machine_id), Machine.Job.RENT)
	return _done()


## The money that all rentals give in one hour now. A hot machine gives less.
func rent_per_hour() -> float:
	_read_rooms()
	return _rent_now()


func _rent_now() -> float:
	var total: float = 0.0
	for machine: Machine in machines:
		if machine.is_on and machine.job == Machine.Job.RENT:
			total += Market.rent(machine.work_tflops()) \
					* RoomPower.speed_factor(machine.temperature(find_site(machine.site_id).room_c))
	return total


## Why this model cannot go on sale, or an empty text.
func release_problem(model_id: int) -> String:
	var model: AiModel = find_model(model_id)
	if model == null:
		return "There is no model with the number %d." % model_id
	if model_id == live_model_id:
		return "%s is already released." % model.name
	for machine: Machine in machines:
		# A server that trains at night serves again in the morning.
		if machine.job == Machine.Job.SERVE or find_run(machine.id) != null and shift_plan.is_on_shift(self, machine):
			var problem: String = fit_problem(model, machine)
			if not problem.is_empty():
				return problem + " You must stop this machine first."
	for one: Contract in signed_contracts():
		if roundf(model.quality) < float(one.quality):
			return "%s has the quality %d. A contract needs %d." % [model.name, roundi(model.quality), one.quality]
	return ""


## Puts a model on sale in place of the old one. The machines that serve continue.
func release(model_id: int) -> String:
	var problem: String = release_problem(model_id)
	if not problem.is_empty():
		return problem
	live_model_id = model_id
	return _done()


func set_price(value: float) -> String:
	if not (is_finite(value) and value >= PRICE_MIN and value <= PRICE_MAX):
		return "The price must be a number from %s to %s." % [
			Money.text(PRICE_MIN), Money.text(PRICE_MAX)]
	price = value
	return _done()


## Why the API cannot open now, or an empty text.
func api_problem() -> String:
	if not has_hall():
		return _no_site(Site.HALL)
	var model: AiModel = live_model()
	if model == null:
		return "Release a model first. The API sells its answers."
	if roundf(model.quality) < ApiDesk.MIN_QUALITY:
		return "%s has the quality %d. Other companies want %d or more." % [
				model.name, roundi(model.quality), roundi(ApiDesk.MIN_QUALITY)]
	if not machines_in(Site.HALL).any(func(machine: Machine) -> bool: return machine.job == Machine.Job.SERVE):
		return "No PC in the hall serves users. Give one this job first."
	return ""


func open_api() -> String:
	if api.is_open:
		return "The API is open."
	var problem: String = api_problem()
	if not problem.is_empty():
		return problem
	api.open(_live_quality())
	return _done()


## The customers go away after some days, and until then the API can open again for them.
func close_api() -> String:
	if not api.is_open:
		return "The API is closed."
	api.is_open = false
	return _done()


## The price for each million tokens.
func set_api_price(value: float) -> String:
	if not has_hall():
		return _no_site(Site.HALL)
	if not (is_finite(value) and value >= ApiDesk.PRICE_MIN and value <= ApiDesk.PRICE_MAX):
		return "The price must be a number from %s to %s." % [
			Money.text(ApiDesk.PRICE_MIN), Money.text(ApiDesk.PRICE_MAX)]
	api.price = value
	return _done()


## Ends the job of a machine. A run that is not complete gives no model.
func stop(machine_id: int) -> String:
	var machine: Machine = find_machine(machine_id)
	if machine == null:
		return _no_machine(machine_id)
	if machine.job == Machine.Job.IDLE:
		return "%s has no job to stop." % machine.name
	_end_job(machine)
	return _done()


## Why this machine cannot come apart, or an empty text.
func take_apart_problem(machine_id: int) -> String:
	var machine: Machine = find_machine(machine_id)
	if machine == null:
		return _no_machine(machine_id)
	if machine.job != Machine.Job.IDLE:
		return "%s is busy. You must stop it before you take it apart." % machine.name
	return ""


## Moves all parts of a machine back to the inventory. A dead part goes away.
func take_apart(machine_id: int) -> String:
	var problem: String = take_apart_problem(machine_id)
	if not problem.is_empty():
		return problem
	var machine: Machine = find_machine(machine_id)
	machines.erase(machine)
	inventory.append_array(_good_parts(machine))
	return _done()


## The broken PC that a customer offers now. Null if there is none, if the player took or
## refused it, or if the player has no PC.
func repair_offer() -> RepairJob:
	var start: int = RepairBook.start_day(hour / 24)
	if machines.is_empty() or start == 0 or start <= _repair_day:
		return null
	var job: RepairJob = repair_book.offer(rng.seed, start)
	return null if job == null or job.build(catalog) == null else job


## The days until the offer of now goes away, with today, or 0 with no offer.
func repair_days_left() -> int:
	return 0 if repair_offer() == null else RepairBook.DAYS - hour / 24 % RepairBook.DAYS


## Why the player cannot take the offer now, or an empty text.
func take_repair_problem() -> String:
	if repair_offer() == null:
		return "There is no repair on offer."
	if repair != null:
		return "The workbench has a repair. Finish it first, or give it back."
	return ""


## The repair has no limit of time.
func take_repair() -> String:
	var problem: String = take_repair_problem()
	if not problem.is_empty():
		return problem
	repair = repair_offer()
	_repair_day = RepairBook.start_day(hour / 24)
	return _done()


func refuse_repair() -> String:
	if repair_offer() == null:
		return "There is no repair on offer."
	_repair_day = RepairBook.start_day(hour / 24)
	return _done()


## Gives the PC back as it was. The new parts of the player stay in the inventory.
func give_back_repair() -> String:
	if repair == null:
		return "There is no repair on the workbench."
	repair = null
	return _done()


## Why the customer does not take this PC, or an empty text. `build` starts as `RepairJob.build`,
## and each new part must be in the inventory. The heat is no problem for a customer.
func repair_finish_problem(build: PcBuild) -> String:
	if repair == null:
		return "There is no repair on the workbench."
	var old: PcBuild = repair.build(catalog)
	for slot: String in PcBuild.SLOTS:
		if not repair.open.has(slot):
			var problem: String = _closed_slot_problem(old.parts_in(slot), build.parts_in(slot))
			if not problem.is_empty():
				return problem
	var ids: Array[String] = _ids(old)
	ids.append_array(inventory)
	var problem: String = _parts_problem(build, ids)
	if not problem.is_empty():
		return problem
	for issue: BuildIssue in BenchTest.run(build, RoomPower.ROOM_C, 0.0, 0.0, repair.dead_ids()):
		if issue.code == "dead_part":
			# Only the bench tells the player which part it is.
			return "The PC does not work yet. The bench finds the fault."
		if issue.code != "too_hot":
			return issue.message
	return _wish_problem(build)


## The type of the part that a customer needs a better one of, for a PC that has all parts, or an
## empty text. The slot must be open.
func repair_wanted_type(build: PcBuild) -> String:
	if repair == null or build.parts_in("motherboard").is_empty():
		return ""
	var machine: Machine = Machine.new()
	machine.build = build
	var type: String = ""
	if not _wish_problem(build).is_empty():
		type = "gpu"
	elif build.load_watts() > machine.supply_watts:
		type = "psu"
	return type if repair.open.has(type) else ""


## The new parts go to the customer, who also keeps each old part.
func finish_repair(build: PcBuild) -> String:
	var problem: String = repair_finish_problem(build)
	if not problem.is_empty():
		return problem
	var old: Array[String] = _ids(repair.build(catalog))
	for id: String in _ids(build):
		if old.has(id):
			old.erase(id)
		else:
			inventory.erase(id)
	_pay("repairs", repair.pay)
	repairs_done += 1
	repair = null
	return _done()


## Why the parts in a slot that the customer does not want to change are not correct.
func _closed_slot_problem(old: Array[Part], now: Array[Part]) -> String:
	var left: Array[Part] = now.duplicate()
	for part: Part in old:
		var same: int = left.find_custom(func(other: Part) -> bool: return other.id == part.id)
		if same < 0:
			return "%s belongs to the customer. Put it back." % part.name
		left.remove_at(same)
	return "" if left.is_empty() else "The customer did not ask for %s. Take it out." % left[0].name


## Why the cards are not good enough for the customer, or an empty text.
func _wish_problem(build: PcBuild) -> String:
	var machine: Machine = Machine.new()
	machine.build = build
	var is_slow: bool = machine.speed_tflops < repair.min_tflops
	if not is_slow and machine.memory_gb >= repair.min_vram_gb:
		return ""
	if not machine.has_card():
		return "The PC has no graphics card, but the customer needs one."
	var names: PackedStringArray = PackedStringArray()
	for card: Part in build.parts_in("gpu"):
		names.append(card.name)
	if is_slow:
		return "%s: %.1f TFLOPS in training. The customer needs %.1f.%s" % [" + ".join(names),
			floorf(machine.speed_tflops * 10.0) / 10.0, repair.min_tflops, _second_card(build, "speed")]
	return "%s: %d GB of memory. The customer needs %d GB.%s" % [" + ".join(names),
		floori(machine.memory_gb), ceili(repair.min_vram_gb), _second_card(build, "memory")]


## A new player does not know that two cards work together. Empty if the board has no free slot.
func _second_card(build: PcBuild, what: String) -> String:
	var boards: Array[Part] = build.parts_in("motherboard")
	if boards.is_empty() or build.parts_in("gpu").size() >= roundi(boards[0].num("pcie_slots")) \
			or not repair.open.has("gpu"):
		return ""
	return " A second card adds its %s." % what


static func _ids(build: PcBuild) -> Array[String]:
	var ids: Array[String] = []
	for part: Part in build.all_parts():
		ids.append(part.id)
	return ids


## Turns the power on again. Each machine keeps the job that it had. `rack` is the number of a
## rack in the office, or 0 for the main breaker of the place.
func reset_breaker(site_id: String = Site.GARAGE, rack: int = 0) -> String:
	var site: Site = find_site(site_id)
	if site == null:
		return _no_site(site_id)
	var one: Site.Rack = site.rack(rack)
	if rack != 0 and one == null:
		return "The %s has no rack with the number %d." % [site.kind.title, rack]
	if one.breaker_on if one != null else site.breaker_on:
		return "The breaker is already on."
	if one != null:
		one.breaker_on = true
	else:
		site.breaker_on = true
	for machine: Machine in machines:
		if machine.site_id == site_id and (rack == 0 or machine.rack == rack):
			machine.is_on = has_power(machine)
	return _done()


## Moves the game by one hour.
func step_hour() -> void:
	# A run that ends in this hour used its power for the full hour.
	for machine: Machine in machines:
		_check_supply(machine)
	var watts: float = 0.0
	for site: Site in sites:
		watts += _step_racks_power(site) if site.has_racks() else _step_power()
	_step_training()
	# The rooms are the same for the users and for the rentals, so the step reads them one time.
	_read_rooms()
	_step_contracts()
	_step_api()
	var limit: float = minf(minf(target_users(), _capacity_now()), line_users())
	users = Market.next_users(users, limit, buff("user_growth"))
	_step_money(watts, limit, _rent_now())
	hour += 1
	if hour % 24 == 0:
		_send_bill()
		_send_story()
		_send_new_cards()
		_end_api_day()
		_check_goals()
	if hour % 24 == DELIVERY_HOUR:
		_offer_office()
		_offer_hall()
		_offer_contract()
		_offer_loan()
	_step_bank()
	_take_delivery()
	_take_copies()
	# After the copies, so that the new ones of a rack with a shift start with the others.
	if shift_plan.step(self):
		_set_rates(_all_watts(), _user_limit())
		_check_goals()
	_step_internet()
	_step_repairs()
	_step_faults()
	_send()


## The model that is on sale, or null.
func live_model() -> AiModel:
	return find_model(live_model_id)


## The best price for the live model if the machines can serve all users. 0 with no live model.
func fair_price() -> float:
	var model: AiModel = live_model()
	return 0.0 if model == null else Market.fair_price(model.quality)


## The users that want the model at this price.
func target_users() -> float:
	var model: AiModel = live_model()
	return 0.0 if model == null else Market.target_users(model.quality, price)


## The users that the machines can serve now, after the users of the contracts and of the API. A hot
## machine serves fewer users.
func capacity() -> float:
	_read_rooms()
	return _capacity_now()


func _capacity_now() -> float:
	var model: AiModel = live_model()
	if model == null:
		return 0.0
	var of_racks: float = _racks_capacity()
	return _capacity_in(Site.GARAGE) + of_racks - _contract_users_now(of_racks) - _api_users_now()


## The users that all PCs in racks can serve now: those of the office and of the hall together.
func _racks_capacity() -> float:
	var total: float = 0.0
	for site: Site in sites:
		if site.has_racks():
			total += _capacity_in(site.id)
	return total


## The users that the PCs of one place can serve now, with the temperature of the present step.
func _capacity_in(site_id: String) -> float:
	var bandwidth: float = 0.0
	var room_c: float = find_site(site_id).room_c
	for machine: Machine in machines:
		if machine.job == Machine.Job.SERVE and machine.is_on and machine.site_id == site_id:
			bandwidth += machine.bandwidth_gbs * RoomPower.speed_factor(machine.temperature(room_c))
	return Market.capacity(bandwidth, live_model().params_b)


## The users that pay now. A user pays only if a machine has room, the line has room, and the price
## is acceptable.
func paying_users() -> float:
	return minf(users, _user_limit())


## The profit for each real second at 1x, at each speed of the clock.
func net_per_second() -> float:
	return net_per_hour() * SimClock.HOURS_PER_SECOND


## The profit of one hour with all rates of now.
func net_per_hour() -> float:
	return income_per_hour + rent_per_hour() + contract_money_per_hour() + api_money_per_hour() - cost_per_hour \
			- internet.fee_per_hour() - office_rent_per_hour() - wages_per_hour() \
			- bank.interest_per_hour() - hall_power_per_hour()


## The mean profit of the last seven full days: users, rental, contracts, and the API, minus the
## electricity, the internet, the rent of the office, the wages, and the power of the hall. The interest
## of a loan is paid once a month, so it counts here as the interest of one day at the debt of now.
func daily_profit() -> float:
	var today: int = hour / 24
	var sum: float = 0.0
	for day: int in range(today - PROFIT_DAYS, today):
		for kind: String in PROFIT_KINDS:
			sum += ledger.day_total(day, kind)
	return sum / PROFIT_DAYS - bank.interest_per_hour() * 24.0


## The first goal that is not done, or an empty text if all of them are done.
func goal() -> String:
	for id: String in Goals.of(self):
		if not goals_done.has(id):
			return id
	return ""


## The watts that all machines of this place and its equipment draw now.
func power_watts(site_id: String = Site.GARAGE) -> float:
	if site_id != Site.GARAGE:
		var site: Site = find_site(site_id)
		var watts: float = _pc_watts(site_id)
		return watts + site.cooling_watts(watts) if site != null else 0.0
	var total: float = equipment_watts()
	for machine: Machine in machines:
		if machine.site_id == Site.GARAGE:
			total += machine.watts()
	return total


## The watts that the PCs of one rack draw now.
func rack_watts(rack: int, site_id: String = Site.OFFICE) -> float:
	return _pc_watts(site_id, rack)


## The temperature of the room in degrees Celsius.
func temperature(site_id: String = Site.GARAGE) -> float:
	if site_id != Site.GARAGE:
		var site: Site = find_site(site_id)
		return site.temperature_at(_pc_watts(site_id)) if site != null else RoomPower.ROOM_C
	return temperature_at(power_watts())


## The temperature of the room where this machine stands.
func room_of(machine: Machine) -> float:
	return temperature(machine.site_id)


## The place with this id. Null if the company does not have it.
func find_site(site_id: String) -> Site:
	for site: Site in sites:
		if site.id == site_id:
			return site
	return null


func has_office() -> bool:
	return find_site(Site.OFFICE) != null


## Opens the office with one empty rack. `rent_office` takes the money for it.
func open_office() -> String:
	if has_office():
		return "You have an office already."
	sites.append(Site.office(hour))
	_next_offer = _next_morning() + (ContractBook.FIRST_DAYS - 1) * 24
	return _done()


func has_hall() -> bool:
	return find_site(Site.HALL) != null


## Opens the hall with one empty rack. `rent_hall` takes the money for it. The hall comes after the office.
func open_hall() -> String:
	if has_hall():
		return "You have a hall already."
	if not has_office():
		return _no_site(Site.OFFICE)
	sites.append(Site.hall(hour))
	return _done()


## The power of the hall, or null with no hall.
func hall_power() -> HallPower:
	return find_site(Site.HALL).power if has_hall() else null


## The contract, the second line, the plumber, and the fuel of one hour. The electricity is not in it.
func hall_power_per_hour() -> float:
	var power: HallPower = hall_power()
	return 0.0 if power == null else power.fee_per_hour() + power.fuel_per_hour(power_watts(Site.HALL))


## Why the player cannot order this work of `HallPower.WORKS`, or an empty text.
func power_work_problem(work: String) -> String:
	return hall_power().problem(work, cash) if has_hall() else _no_site(Site.HALL)


## Orders one work for the power of the hall. It is ready at 08:00 after some days.
func order_power_work(work: String) -> String:
	var problem: String = power_work_problem(work)
	if not problem.is_empty():
		return problem
	hall_power().works[work] = _next_morning() + (HallPower.DAYS[work] - 1) * 24
	_pay("items", -HallPower.PRICES[work])
	return _done()


## The watts that the hall draws when each server in it works.
func full_hall_watts() -> float:
	var watts: float = 0.0
	for machine: Machine in machines_in(Site.HALL):
		watts += machine.load_watts
	return hall_power().full_watts(watts, find_site(Site.HALL).air_watts()) if has_hall() else 0.0


## Why the contract of the hall cannot go down by one step, or an empty text.
func lower_contract_problem() -> String:
	return hall_power().lower_problem(full_hall_watts()) if has_hall() else _no_site(Site.HALL)


func lower_contract() -> String:
	var problem: String = lower_contract_problem()
	if not problem.is_empty():
		return problem
	hall_power().contract_w -= HallPower.STEP_W
	return _done()


## Why the player cannot give the second line of the hall back, or an empty text.
func end_power_line_problem() -> String:
	if not has_hall():
		return _no_site(Site.HALL)
	if not hall_power().has_line:
		return "The hall has one line."
	return "The second line carries the hall now." if hall_power().line_out_until > 0 else ""


func end_power_line() -> String:
	var problem: String = end_power_line_problem()
	if not problem.is_empty():
		return problem
	hall_power().has_line = false
	return _done()


## Why the player cannot buy one more rack, or an empty text.
func rack_problem(site_id: String = Site.OFFICE) -> String:
	var site: Site = find_site(site_id)
	if site == null:
		return _no_site(site_id)
	if site.racks.size() >= site.kind.max_racks:
		return "The %s has space for %d racks." % [site.kind.title, site.kind.max_racks]
	return _price_problem("A rack", site.rack_price())


func buy_rack(site_id: String = Site.OFFICE) -> String:
	var problem: String = rack_problem(site_id)
	if not problem.is_empty():
		return problem
	var site: Site = find_site(site_id)
	_pay("items", -site.rack_price())
	site.racks.append(Site.Rack.new())
	return _done()


## Why this rack cannot get a cooling unit, or an empty text.
func cooling_problem(rack: int, site_id: String = Site.OFFICE) -> String:
	var site: Site = find_site(site_id)
	if site == null:
		return _no_site(site_id)
	if site.rack(rack) == null:
		return "The %s has no rack with the number %d." % [site.kind.title, rack]
	if site.rack(rack).has_cooling:
		return "Rack %d has a cooling unit." % rack
	return _price_problem("A cooling unit", Site.COOLING_PRICE)


func buy_cooling(rack: int, site_id: String = Site.OFFICE) -> String:
	var problem: String = cooling_problem(rack, site_id)
	if not problem.is_empty():
		return problem
	_pay("items", -Site.COOLING_PRICE)
	find_site(site_id).rack(rack).has_cooling = true
	return _done()


## Why the player cannot buy a UPS for this rack, or an empty text.
func ups_problem(rack: int, site_id: String = Site.OFFICE) -> String:
	var site: Site = find_site(site_id)
	if site == null:
		return _no_site(site_id)
	if site.rack(rack) == null:
		return "The %s has no rack with the number %d." % [site.kind.title, rack]
	if site.rack(rack).has_ups:
		return "Rack %d has a UPS already." % rack
	return _price_problem("A UPS", Site.UPS_PRICE)


## Buys a UPS for one rack. In a power cut, it is empty.
func buy_ups(rack: int, site_id: String = Site.OFFICE) -> String:
	var problem: String = ups_problem(rack, site_id)
	if not problem.is_empty():
		return problem
	var one: Site.Rack = find_site(site_id).rack(rack)
	one.has_ups = true
	one.ups_wh = 0.0 if find_site(site_id).is_cut() else Site.UPS_WH
	_pay("items", -Site.UPS_PRICE)
	return _done()


## Why this place cannot get a switch of this speed, or an empty text.
func switch_problem(gb: int, site_id: String = Site.OFFICE) -> String:
	var site: Site = find_site(site_id)
	if site == null:
		return _no_site(site_id)
	if not Site.SWITCH_SPEEDS.has(gb):
		return "There is no switch with %d Gbit/s." % gb
	if gb == site.switch_gb:
		return "The %s has this switch." % site.kind.title
	if gb < site.switch_gb:
		return "The %s has a faster switch." % site.kind.title
	return _price_problem("The switch", site.switch_price(gb))


func buy_switch(gb: int, site_id: String = Site.OFFICE) -> String:
	var problem: String = switch_problem(gb, site_id)
	if not problem.is_empty():
		return problem
	var site: Site = find_site(site_id)
	_pay("items", -site.switch_price(gb))
	site.switch_gb = gb
	for run: TrainingRun in runs:
		if run.machine_ids.size() > 1:
			_read_run(run)
	return _done()


func _price_problem(name: String, price: float) -> String:
	return _price_text(name, price) if price > cash else ""


## Why the player cannot rent the office, or an empty text.
func move_problem() -> String:
	if has_office():
		return "You have an office already."
	if not is_office_offered:
		return "Nobody offers you an office yet."
	return _price_problem("The move", Site.MOVE_PRICE)


## Pays for the move and opens the office. All that is in the garage stays there.
func rent_office() -> String:
	var problem: String = move_problem()
	if not problem.is_empty():
		return problem
	_pay("items", -Site.MOVE_PRICE)
	mailbox.add("office_open", {}, hour)
	return open_office()


## The offer comes on the morning after the last goal of the garage. An old save gets it too.
func _offer_office() -> void:
	if is_office_offered or not goals_done.has("day_200"):
		return
	is_office_offered = true
	mailbox.add(Mailbox.OFFICE_OFFER, {
		"price": roundi(Site.MOVE_PRICE), "rent": roundi(Site.OFFICE_RENT_PER_DAY * 30.0)}, hour)
	_events.append({"type": "office_offer"})


## Why the player cannot rent the hall, or an empty text.
func hall_problem() -> String:
	if has_hall():
		return "You have a hall already."
	if not is_hall_offered:
		return "Nobody offers you a hall yet."
	return _price_problem("The hall", SiteKind.HALL_MOVE_PRICE)


## Pays for the hall and opens it. The garage and the office stay as they are.
func rent_hall() -> String:
	var problem: String = hall_problem()
	if not problem.is_empty():
		return problem
	_pay("items", -SiteKind.HALL_MOVE_PRICE)
	mailbox.add("hall_open", {}, hour)
	return open_hall()


## The offer comes on the morning after the last goal of the office. An old save gets it too.
func _offer_hall() -> void:
	if is_hall_offered or not has_office() or not goals_done.has("day_2000"):
		return
	is_hall_offered = true
	mailbox.add(Mailbox.HALL_OFFER, {
		"price": roundi(SiteKind.HALL_MOVE_PRICE), "rent": roundi(SiteKind.HALL_RENT_PER_DAY)}, hour)
	_events.append({"type": "hall_offer"})


# ---------------------------------------------------------------- the server plans

## Why the player cannot save these parts as a plan, or an empty text.
func save_plan_problem(build: PcBuild, name: String) -> String:
	return _no_site(Site.HALL) if not has_hall() else plan_book.save_problem(build, name)


## Saves the parts of a PC as a plan. The plan stays as it is when the PC changes later.
func save_plan(build: PcBuild, name: String) -> String:
	var problem: String = save_plan_problem(build, name)
	if not problem.is_empty():
		return problem
	var plan: ServerPlan = ServerPlan.new()
	plan.id = _take_id()
	plan.name = ServerPlan.clean(name)
	plan.part_ids = ServerPlan.ids_of(build)
	plan_book.plans.append(plan)
	return _done()


## The copies that exist keep their names.
func rename_plan(plan_id: int, name: String) -> String:
	var plan: ServerPlan = plan_book.find(plan_id)
	if plan == null:
		return _no_plan(plan_id)
	var problem: String = plan_book.name_problem(name, plan)
	if not problem.is_empty():
		return problem
	plan.name = ServerPlan.clean(name)
	return _done()


## The copies stay, and an order that is on its way still comes.
func delete_plan(plan_id: int) -> String:
	var plan: ServerPlan = plan_book.find(plan_id)
	if plan == null:
		return _no_plan(plan_id)
	plan_book.plans.erase(plan)
	return _done()


func _no_plan(plan_id: int) -> String:
	return "There is no plan with the number %d." % plan_id


## A new PC with the parts of a plan, as it would stand in the hall. It is not one of `machines`.
## Null if the game does not have a part of the plan.
func sample_of(plan: ServerPlan) -> Machine:
	var build: PcBuild = _build_from(plan.part_ids, catalog)
	if build == null:
		return null
	var machine: Machine = Machine.new()
	machine.name = plan.name
	machine.build = build
	machine.site_id = Site.HALL
	machine.idle_buff = buff("idle_watts")
	_set_heat_cut(machine)
	return machine


## The free places of the hall for copies: the rack and the slot, both from 1.
func free_places() -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var hall: Site = find_site(Site.HALL)
	for rack: int in (0 if hall == null else hall.racks.size()):
		for slot: int in hall.kind.rack_places:
			if machine_at(rack + 1, slot + 1, Site.HALL) == null and not plan_book.holds(rack + 1, slot + 1):
				found.append(Vector2i(rack + 1, slot + 1))
	return found


## Why the player cannot order this many copies of a plan now, or an empty text.
func order_copies_problem(plan_id: int, count: int) -> String:
	var plan: ServerPlan = plan_book.find(plan_id)
	if plan == null:
		return _no_plan(plan_id)
	if count < 1:
		return "Order one copy or more."
	var build: PcBuild = _build_from(plan.part_ids, catalog)
	if build == null:
		return "The shop does not have all parts of %s any more." % plan.name
	for part: Part in build.all_parts():
		if not part.is_on_sale(iso_date()):
			return "%s goes on sale on %s." % [part.name, _long_date(part.launch)]
	var free: int = free_places().size()
	if count > free:
		var full: String = full_racks_problem(Site.HALL)
		return full if not full.is_empty() else "The hall has %d free %s. Order fewer copies, or buy a rack." % [
			free, "place" if free == 1 else "places"]
	var sum: float = PlanBook.copy_price(build) * float(count)
	return _price_text("One copy" if count == 1 else "The order of %d copies" % count, sum) if sum > cash else ""


## The money leaves now. The copies come in two days, and until then they hold their places.
func order_copies(plan_id: int, count: int) -> String:
	var problem: String = order_copies_problem(plan_id, count)
	if not problem.is_empty():
		return problem
	var plan: ServerPlan = plan_book.find(plan_id)
	var order: CopyOrder = CopyOrder.new()
	order.plan_name = plan.name
	order.part_ids = plan.part_ids.duplicate()
	order.places = free_places().slice(0, count)
	order.first_number = plan.ordered + 1
	order.hour = PlanBook.delivery_hour(hour)
	order.paid = PlanBook.copy_price(_build_from(plan.part_ids, catalog)) * float(count)
	plan.ordered += count
	plan_book.orders.append(order)
	_pay("parts", -order.paid)
	return _done()


## Puts the copies that arrive in this hour into their places. They are on, with no job.
func _take_copies() -> void:
	var has_new: bool = false
	while not plan_book.orders.is_empty() and plan_book.orders[0].hour <= hour:
		var order: CopyOrder = plan_book.orders.pop_front()
		var ids: Array[int] = []
		for index: int in order.places.size():
			var machine: Machine = Machine.new()
			machine.id = _take_id()
			machine.name = order.name_of(index)
			machine.build = _build_from(order.part_ids, catalog)
			machine.site_id = Site.HALL
			machine.rack = order.places[index].x
			machine.slot = order.places[index].y
			machine.is_on = has_power(machine)
			machine.idle_buff = buff("idle_watts")
			_set_heat_cut(machine)
			machines.append(machine)
			ids.append(machine.id)
		_events.append({
			"type": "copies_here", "site": Site.HALL, "name": order.plan_name, "count": ids.size(),
			"rack": order.places[0].x, "machine_ids": ids})
		has_new = true
	if has_new:
		_set_rates(_all_watts(), _user_limit())
		_check_goals()


## The servers of the hall with exactly the parts of a plan: its copies, and the server that it came from.
## A server that the player changed is not one of them.
func copies_of(plan: ServerPlan) -> Array[Machine]:
	var key: String = plan.key()
	return machines_in(Site.HALL).filter(func(machine: Machine) -> bool:
		return ServerPlan.key_of(ServerPlan.ids_of(machine.build)) == key)


## Why no free copy of a plan can serve now, or an empty text if at least one can.
func serve_copies_problem(plan_id: int) -> String:
	var plan: ServerPlan = plan_book.find(plan_id)
	if plan == null:
		return _no_plan(plan_id)
	var reason: String = ""
	for machine: Machine in copies_of(plan):
		if machine.job != Machine.Job.IDLE:
			continue
		var problem: String = serve_problem(machine.id)
		if problem.is_empty():
			return ""
		if reason.is_empty():
			reason = problem
	return reason if not reason.is_empty() else "No copy of %s is free." % plan.name


## Lets each free copy of a plan serve the model. A copy that cannot do it stays free.
func serve_copies(plan_id: int) -> String:
	var problem: String = serve_copies_problem(plan_id)
	if not problem.is_empty():
		return problem
	for machine: Machine in copies_of(plan_book.find(plan_id)):
		if machine.job == Machine.Job.IDLE and serve_problem(machine.id).is_empty():
			_start_job(machine, Machine.Job.SERVE)
	return _done()


## Why there is nothing to stop, or an empty text.
func stop_copies_problem(plan_id: int) -> String:
	var plan: ServerPlan = plan_book.find(plan_id)
	if plan == null:
		return _no_plan(plan_id)
	if copies_of(plan).any(func(machine: Machine) -> bool: return machine.job == Machine.Job.SERVE):
		return ""
	return "No copy of %s serves a model." % plan.name


## Stops each copy of a plan that serves. A copy that trains or that somebody rents goes on.
func stop_copies(plan_id: int) -> String:
	var problem: String = stop_copies_problem(plan_id)
	if not problem.is_empty():
		return problem
	for machine: Machine in copies_of(plan_book.find(plan_id)):
		if machine.job == Machine.Job.SERVE:
			_end_job(machine)
	return _done()


# ---------------------------------------------------------------- the shifts of the hall

## Why this rack of the hall cannot have a day and a night shift, or an empty text.
func shift_problem(rack: int) -> String:
	return shift_plan.start_problem(self, rack)


## The servers of the rack serve in the day. At night they train the model of `start_night_training`.
func start_shift(rack: int) -> String:
	var problem: String = shift_problem(rack)
	if not problem.is_empty():
		return problem
	shift_plan.work(self, shift_plan.add(rack))
	return _done()


## Each server keeps the work that it does in the day. A training of the night that is not complete gives no model.
func end_shift(rack: int) -> String:
	var problem: String = shift_plan.end_problem(self, rack)
	if not problem.is_empty():
		return problem
	var shift: ShiftPlan.Shift = shift_plan.find(rack)
	shift_plan.drop_run(self, shift)
	shift_plan.shifts.erase(shift)
	return _done()


## Why the servers of this rack cannot train this model at night, or an empty text.
func night_problem(rack: int, name: String, params_b: float, tokens_b: float) -> String:
	return shift_plan.night_problem(self, rack, name, params_b, tokens_b)


## The run goes on each night until it is complete, and it waits in the day.
func start_night_training(rack: int, name: String, params_b: float, tokens_b: float) -> String:
	var problem: String = night_problem(rack, name, params_b, tokens_b)
	if not problem.is_empty():
		return problem
	shift_plan.set_run(self, rack, _new_model(name, params_b, tokens_b))
	return _done()


## Ends the training of the night with no model. The shift stays, and the servers serve at night too.
func end_night_training(rack: int) -> String:
	var problem: String = shift_plan.end_problem(self, rack)
	if not problem.is_empty():
		return problem
	if shift_plan.find(rack).run == null:
		return "Rack %d has no training at night." % rack
	shift_plan.drop_run(self, shift_plan.find(rack))
	return _done()


# ---------------------------------------------------------------- the contracts

func offers() -> Array[Contract]:
	return contracts.filter(func(one: Contract) -> bool: return one.start == 0)


## The contracts with a signature, also before their service starts.
func signed_contracts() -> Array[Contract]:
	return contracts.filter(func(one: Contract) -> bool: return one.start > 0)


## Null if there is none.
func find_contract(id: int) -> Contract:
	for one: Contract in contracts:
		if one.id == id:
			return one
	return null


## The users of all contracts with a signature.
func promised_users() -> int:
	var total: int = 0
	for one: Contract in signed_contracts():
		total += one.users
	return total


## The users that the PCs in the racks of the office and of the hall can serve now. A contract counts
## only these PCs.
func office_capacity() -> float:
	if live_model() == null:
		return 0.0
	_read_rooms()
	return _racks_capacity()


## The money that the contracts bring or cost in one hour, as they are now.
func contract_money_per_hour() -> float:
	var total: float = 0.0
	for one: Contract in contracts:
		if one.is_running(hour):
			total += one.money_now(_live_quality())
	return total


## The money that this contract, or this offer, pays for one hour with the live model.
func contract_pay(one: Contract) -> float:
	return one.pay_per_hour(_live_quality())


func _live_quality() -> float:
	return 0.0 if live_model() == null else live_model().quality


## Why the player cannot sign this offer, or an empty text.
func sign_problem(id: int) -> String:
	var one: Contract = find_contract(id)
	if one == null or one.start > 0:
		return "There is no offer with the number %d." % id
	var model: AiModel = live_model()
	if model == null:
		return "The company wants a model that is on sale. Release one first."
	if roundf(model.quality) < float(one.quality):
		return "The company wants the quality %d. %s has %d." % [one.quality, model.name, roundi(model.quality)]
	return ""


## The service starts some days later, so the player has time to get the PCs ready.
func sign_contract(id: int) -> String:
	var problem: String = sign_problem(id)
	if not problem.is_empty():
		return problem
	var one: Contract = find_contract(id)
	one.until = 0
	one.start = _next_morning() + (ContractBook.SETUP_DAYS - 1) * 24
	one.end = one.start + Contract.TERM_DAYS * 24
	return _done()


func decline_contract(id: int) -> String:
	var one: Contract = find_contract(id)
	if one == null or one.start > 0:
		return "There is no offer with the number %d." % id
	contracts.erase(one)
	return _done()


func _offer_contract() -> void:
	for one: Contract in offers():
		if one.until > 0 and hour >= one.until:
			contracts.erase(one)
	if not has_office() or hour < _next_offer:
		return
	var best: float = 0.0
	for model: AiModel in models:
		best = maxf(best, roundf(model.quality))
	var made: Contract = ContractBook.offer(rng.seed, _offer_count, best)
	made.id = _take_id()
	made.until = 0 if _offer_count == 0 else hour + ContractBook.OPEN_DAYS * 24
	contracts.append(made)
	_next_offer = hour + ContractBook.days_to_next(rng.seed, _offer_count, _offer_days()) * 24
	_offer_count += 1
	_events.append({
		"type": "contract_offer", "customer": made.customer, "users": made.users, "quality": made.quality})


## The users of the contracts that the racks serve now. `room` is the answer of `_racks_capacity`. The
## contracts come in their order, and one that does not fit leaves its room to the next one.
func _contract_users_now(room: float) -> float:
	var total: float = 0.0
	for one: Contract in contracts:
		if one.is_running(hour) and not one.is_down:
			total += float(one.users)
	return minf(total, room)


## One hour of all contracts: which ones are up, their money, and their end.
func _step_contracts() -> void:
	if contracts.is_empty():
		return
	var room: float = 0.0 if live_model() == null else _racks_capacity()
	for one: Contract in contracts.duplicate():
		if one.start == 0 or hour < one.start:
			continue
		if hour >= one.end:
			contracts.erase(one)
			_events.append({"type": "contract_done", "customer": one.customer})
			continue
		if (hour - one.start) % Contract.MONTH == 0:
			one.down_hours = 0
		var was_down: bool = one.is_down
		one.is_down = float(one.users) > room
		if not one.is_down:
			room -= float(one.users)
			_pay("contracts", contract_pay(one))
			continue
		one.down_hours += 1
		if not was_down:
			_events.append({"type": "contract_down", "customer": one.customer, "free": one.free_hours()})
		if one.down_hours <= Contract.FREE_HOURS:
			continue
		_pay("penalties", -one.penalty_per_hour())
		if one.down_hours == Contract.FREE_HOURS + 1:
			_events.append({
				"type": "contract_penalty", "customer": one.customer, "cost": roundi(one.penalty_per_hour())})
		if one.down_hours >= Contract.LEAVE_HOURS:
			contracts.erase(one)
			_events.append({"type": "contract_left", "customer": one.customer})


# ---------------------------------------------------------------- the API

## The users of the API that the hall can serve now. The contracts work in the office first, and the hall
## holds the ones that do not fit there.
func api_room() -> float:
	if live_model() == null or not has_hall():
		return 0.0
	_read_rooms()
	return _api_room_now()


## The users of the API that the hall serves now.
func api_users() -> float:
	return minf(api.demand(hour), api_room()) if api.is_open else 0.0


## The money of one hour with the requests of now. It changes with the hour of the day.
func api_money_per_hour() -> float:
	return ApiDesk.income(api_users(), api.price)


## The money of a full day and night with the customers, the price, and the servers of now.
func api_money_per_day() -> float:
	if not api.is_open:
		return 0.0
	var rooms: PackedFloat64Array = api_rooms()
	var total: float = 0.0
	for of_day: int in ApiDesk.DAY:
		total += ApiDesk.income(minf(api.demand(of_day), rooms[of_day]), api.price)
	return total


## The users of the API that the hall can serve in each hour of a day. At night, some racks can train.
func api_rooms() -> PackedFloat64Array:
	var rooms: PackedFloat64Array = PackedFloat64Array()
	rooms.resize(ApiDesk.DAY)
	rooms.fill(api_room())
	if shift_plan.shifts.any(func(one: ShiftPlan.Shift) -> bool: return one.run != null):
		var outlook: ShiftOutlook = ShiftOutlook.of(self)
		for of_day: int in ApiDesk.DAY:
			rooms[of_day] = outlook.api_room(of_day)
	return rooms


func _api_room_now() -> float:
	var hall: float = _capacity_in(Site.HALL)
	var others: float = 0.0
	for site: Site in sites:
		if site.has_racks() and site.id != Site.HALL:
			others += _capacity_in(site.id)
	return hall - maxf(_contract_users_now(others + hall) - others, 0.0)


func _api_users_now() -> float:
	return minf(api.demand(hour), _api_room_now()) if api.is_open else 0.0


## One hour of the API: its requests, and their money.
func _step_api() -> void:
	if not has_hall():
		return
	var room: float = 0.0
	if api.is_open and live_model() != null:
		room = _api_room_now()
	var answered: float = minf(api.demand(hour), room)
	var money: float = ApiDesk.income(answered, api.price)
	api.record(hour, answered, room, money)
	if money > 0.0:
		_pay("api", money)


func _end_api_day() -> void:
	if api.is_open or api.reach > 0.0:
		var part: float = api.answered()
		if api.end_day(_live_quality()):
			_events.append({"type": "api_slow", "part": roundi(part * 100.0)})


# ---------------------------------------------------------------- the bank

## The bank writes on the first morning after the hall opens. A save with a hall gets the mail too.
func _offer_loan() -> void:
	if bank.is_offered or not has_hall():
		return
	bank.is_offered = true
	mailbox.add("loan_offer", {
		"most": roundi(Bank.MOST), "rate": roundi(Bank.RATE * 100.0), "months": Bank.PAYMENTS}, hour)
	_events.append({"type": "loan_offer"})


## The largest loan that the bank gives to the company of now, or 0.
func loan_most() -> float:
	return Bank.most_for(daily_profit())


## Why the player cannot take this loan, or an empty text.
func loan_problem(amount: float) -> String:
	if not has_hall():
		return _no_site(Site.HALL)
	if not bank.is_offered:
		return "The bank did not write to you yet."
	if bank.has_loan():
		return "You have a loan already. The bank gives one at a time."
	var most: float = loan_most()
	if most <= 0.0:
		return "The bank wants to see more profit before it gives you a loan."
	if not (amount >= Bank.STEP and amount <= most and fmod(amount, Bank.STEP) == 0.0):
		return "The bank gives you %s to %s, in steps of %s." % [
			Money.text(Bank.STEP), Money.text(most), Money.text(Bank.STEP)]
	return ""


## The money is here at once. It is no income.
func take_loan(amount: float) -> String:
	var problem: String = loan_problem(amount)
	if not problem.is_empty():
		return problem
	bank.sign_loan(amount, hour)
	_pay("capital", amount)
	return _done()


## Why the player cannot pay all of the loan back now, or an empty text.
func pay_back_problem() -> String:
	if not bank.has_loan():
		return "You have no loan."
	var price: float = bank.payoff(hour).total()
	return "" if price <= cash else "You owe %s with the interest of today. You need %s more." % [
			Money.text(price), Money.missing(price, cash)]


func pay_back_loan() -> String:
	var problem: String = pay_back_problem()
	if not problem.is_empty():
		return problem
	var now: Bank.Bill = bank.payoff(hour)
	bank.close(hour)
	_pay_bank(now)
	return _done()


## The bank takes its payment. With too little cash, it takes nothing, writes a letter, and comes again.
func _step_bank() -> void:
	if not bank.has_loan() or hour < bank.due:
		return
	var now: Bank.Bill = bank.bill(hour)
	if now.total() <= cash:
		bank.pay(hour)
		_pay_bank(now)
		return
	bank.miss()
	var event: Dictionary = {
		"payment": roundi(bank.bill(bank.due).total()), "fee": roundi(bank.late_fee()), "until": date_of(bank.due)}
	# The letters get less polite. After the last one, it comes again.
	mailbox.add("loan_late", event, hour, mini(bank.missed, LOAN_LETTERS) - 1)
	_events.append(event.merged({"type": "loan_late", "times": bank.missed}))


func _pay_bank(now: Bank.Bill) -> void:
	_pay("capital", -now.back)
	_pay("interest", -now.cost())
	if not bank.has_loan():
		_events.append({"type": "loan_done", "cost": roundi(bank.paid_cost)})


# ---------------------------------------------------------------- the people

## The person with this job. Null if the desk is free.
func person(job: String) -> Staff.Person:
	for one: Staff.Person in staff:
		if one.job == job:
			return one
	return null


## The key of the person who wants this job now.
func applicant(job: String) -> String:
	return Staff.applicant(rng.seed, job, _left_count)


func wages_per_hour() -> float:
	var total: float = 0.0
	for one: Staff.Person in staff:
		total += one.wage_per_hour()
	return total


## Why nobody can start in this job, or an empty text.
func hire_problem(job: String) -> String:
	if not Staff.all_jobs().has(job):
		return "There is no job with the name %s." % job
	if not has_office():
		return "The garage has no desk for another person."
	if Staff.HALL_JOBS.has(job) and not has_hall():
		return "This job is in a hall, and you have no hall."
	if person(job) != null:
		return "This desk is not free."
	return ""


## The days between two offers of contracts, before the spread.
func _offer_days() -> int:
	return ContractBook.EVERY_DAYS if person(Staff.SALES) == null else Staff.OFFER_DAYS


## The person starts at once. The wages are a part of the costs of each hour.
func hire(job: String) -> String:
	var problem: String = hire_problem(job)
	if not problem.is_empty():
		return problem
	var made: Staff.Person = Staff.Person.new()
	made.job = job
	made.key = applicant(job)
	made.since = hour
	staff.append(made)
	if job == Staff.SALES and _offer_count > 0:
		_next_offer = mini(_next_offer, hour + ContractBook.days_to_next(rng.seed, _offer_count - 1, _offer_days()) * 24)
	return _done()


## The player pays the last wages also with no cash, because a person who stays costs more.
func let_go(job: String) -> String:
	var one: Staff.Person = person(job)
	if one == null:
		return "This desk is free."
	staff.erase(one)
	_left_count += 1
	_pay("wages", -Staff.WAGES[job] * Staff.NOTICE_DAYS)
	return _done()


## One hour of the repairs. `RepairCrew` knows who can start which PC.
func _step_repairs() -> void:
	for id: String in RepairCrew.missing(self):
		if buy_problem(id).is_empty():
			_order(id)
	for one: Staff.Person in staff:
		_step_repair(one)


## The work on one PC goes on until it is complete, if the spare part stays.
func _step_repair(one: Staff.Person) -> void:
	if not RepairCrew.can_go_on(self, one):
		var next: Machine = RepairCrew.next_repair(self, one)
		one.machine_id = 0 if next == null else next.id
		one.work_hours = 0
	var machine: Machine = find_machine(one.machine_id)
	if machine == null:
		return
	one.work_hours += 1
	if one.work_hours < Staff.REPAIR_HOURS:
		return
	var part: Part = catalog.find(machine.dead_part)
	_swap(machine)
	one.machine_id = 0
	one.work_hours = 0
	_events.append({
		"type": "pc_fixed", "machine": machine.name, "machine_id": machine.id, "part": part.name, "person": one.key})
	_set_rates(_all_watts(), _user_limit())


## The rent of the office and of the hall. Both are in the kind `office` of the ledger.
func office_rent_per_hour() -> float:
	var total: float = 0.0
	for site: Site in sites:
		total += site.rent_per_hour()
	return total


## The machines of one place, in the order of the player.
func machines_in(site_id: String) -> Array[Machine]:
	return machines.filter(func(machine: Machine) -> bool: return machine.site_id == site_id)


## The machine in a place of a rack. Null if the place is empty.
func machine_at(rack: int, slot: int, site_id: String = Site.OFFICE) -> Machine:
	for machine: Machine in machines:
		if machine.site_id == site_id and machine.rack == rack and machine.slot == slot:
			return machine
	return null


## The first free place in the racks: the rack, then the slot, both from 1. (0, 0) if there is none.
func free_place(site_id: String = Site.OFFICE) -> Vector2i:
	var site: Site = find_site(site_id)
	for rack: int in (0 if site == null else site.racks.size()):
		for slot: int in site.kind.rack_places:
			if machine_at(rack + 1, slot + 1, site_id) == null \
					and not (site_id == Site.HALL and plan_book.holds(rack + 1, slot + 1)):
				return Vector2i(rack + 1, slot + 1)
	return Vector2i.ZERO


func _count_in(site_id: String) -> int:
	var count: int = 0
	for machine: Machine in machines:
		count += int(machine.site_id == site_id)
	return count


## The watts of the PCs of a place, or of one rack of it.
func _pc_watts(site_id: String, rack: int = 0) -> float:
	var total: float = 0.0
	for machine: Machine in machines:
		if machine.site_id == site_id and (rack == 0 or machine.rack == rack):
			total += machine.watts()
	return total


## The watts of the PCs of each rack of a place. It reads each PC one time, because the step needs all racks.
func _watts_of_racks(site: Site) -> PackedFloat64Array:
	var watts: PackedFloat64Array = PackedFloat64Array()
	watts.resize(site.racks.size())
	for machine: Machine in machines:
		if machine.site_id == site.id:
			watts[machine.rack - 1] += machine.watts()
	return watts


## The watts that the whole company takes from the street now.
func _all_watts() -> float:
	var total: float = 0.0
	for site: Site in sites:
		if site.power == null or not site.power.is_running:
			total += power_watts(site.id)
	return total


## True if the place and the rack give power to this machine, and no part of it is dead.
func has_power(machine: Machine) -> bool:
	var site: Site = find_site(machine.site_id)
	return site != null and machine.dead_part.is_empty() and site.has_power(machine.rack)


## True if the lamps and the work computer of this place get power. A UPS is only for the PCs of its rack.
func has_light(site_id: String = Site.GARAGE) -> bool:
	var site: Site = find_site(site_id)
	return site != null and site.has_power(0)


## The step asks for a room many times, so each place keeps its temperature.
func _read_rooms() -> void:
	for site: Site in sites:
		site.room_c = temperature(site.id)


## No more users than this can pay.
func _user_limit() -> float:
	return minf(minf(target_users(), capacity()), line_users())


## The watts of this hour. A garage that needs too many of them gets none.
func _step_power() -> float:
	var watts: float = power_watts()
	var limit: float = power_limit()
	sites[0].room_c = temperature_at(watts)
	if watts <= limit:
		return watts
	breaker_on = false
	_turn_off(Site.GARAGE)
	sites[0].room_c = temperature_at(0.0)
	_events.append({
		"type": "breaker_tripped", "watts": ceili(watts), "limit": floori(limit),
	})
	return 0.0


## The watts of this hour in a place with racks. First each rack has its own breaker, then the room has one.
func _step_racks_power(site: Site) -> float:
	var of_racks: PackedFloat64Array = _watts_of_racks(site)
	for number: int in range(1, site.racks.size() + 1):
		var of_rack: float = of_racks[number - 1]
		if site.is_cut():
			_use_ups(site, number, of_rack)
			of_rack = _pc_watts(site.id, number)
		if of_rack > site.kind.rack_limit_w:
			site.rack(number).breaker_on = false
			_turn_off(site.id, number)
			_events.append({
				"type": "office_tripped", "site": site.id, "rack": number,
				"watts": ceili(of_rack), "limit": floori(site.kind.rack_limit_w),
			})
	var watts: float = power_watts(site.id)
	if site.power != null:
		site.power.record(hour, _pc_watts(site.id), watts)
	if watts > site.limit_w():
		site.breaker_on = false
		_turn_off(site.id)
		_events.append({
			"type": "office_tripped", "site": site.id, "rack": 0,
			"watts": ceili(watts), "limit": floori(site.limit_w()),
		})
		watts = 0.0
	site.room_c = temperature(site.id)
	return watts if site.power == null or not site.power.is_running else 0.0


## A UPS that cannot hold its PCs for the full hour is empty. The electricity that it used is on
## the bill of the same hour, because the UPS takes it back from the line later.
func _use_ups(site: Site, number: int, watts: float) -> void:
	var one: Site.Rack = site.rack(number)
	if one.ups_wh <= 0.0:
		return
	if one.ups_wh > watts:
		one.ups_wh -= watts
		return
	one.ups_wh = 0.0
	_turn_off(site.id, number)
	_events.append({"type": "ups_empty", "site": site.id, "rack": number})


## The faults and the power cuts of the places with racks, at the end of the hour.
func _step_faults() -> void:
	var count: int = _events.size()
	for site: Site in sites:
		if not site.has_racks():
			continue
		if site.power != null:
			_step_hall_power(site)
		_step_cut(site)
		for machine: Machine in machines:
			if machine.site_id == site.id and machine.is_on and FaultBook.is_fault(rng.seed, machine.id, hour):
				_break_part(machine)
	if _events.size() > count:
		_set_rates(_all_watts(), _user_limit())


## The works, the leaks, and the test run of the hall.
func _step_hall_power(site: Site) -> void:
	for event: Dictionary in site.power.step(hour, rng.seed):
		_events.append(event)
		if event.has("cost"):
			_pay("power", -event["cost"])


## All batteries are full again, and each PC with a good breaker and good parts is on.
func _power_on(site: Site) -> void:
	for one: Site.Rack in site.racks:
		one.ups_wh = Site.UPS_WH if one.has_ups else 0.0
	for machine: Machine in machines_in(site.id):
		machine.is_on = has_power(machine)


func _step_cut(site: Site) -> void:
	if site.cut_until > 0 and hour >= site.cut_until:
		site.cut_until = 0
		if site.power != null:
			site.power.is_running = false
		_power_on(site)
		_events.append({"type": "power_back", "site": site.id})
	elif site.is_cut() and site.power != null and site.power.has_generator:
		# The generator needs the first hour of the cut to start.
		site.power.is_running = true
		_power_on(site)
		_events.append({"type": "generator_on"})
	if site.cut_until > 0 or hour < site.since + FaultBook.QUIET_DAYS * 24:
		return
	var time: Vector2i = FaultBook.cut(rng.seed, hour, site.id) if site.power == null else HallPower.cut(rng.seed, hour)
	if time.x != hour:
		return
	if site.power != null and site.power.has_line and not HallPower.is_harbor_cut(rng.seed, hour):
		site.power.line_out_until = time.y
		_events.append({"type": "power_line_cut", "hours": time.y - time.x, "until": "%02d:00" % (time.y % 24)})
		return
	site.cut_until = time.y
	_events.append({
		"type": "power_cut", "site": site.id, "hours": time.y - time.x, "until": "%02d:00" % (time.y % 24)})
	for machine: Machine in machines_in(site.id):
		if machine.is_on and not has_power(machine):
			machine.is_on = false
			if FaultBook.is_hurt(rng.seed, machine.id, hour):
				_break_part(machine)


## One part of this machine dies. The machine keeps its job for the time after the repair.
func _break_part(machine: Machine) -> void:
	var part: Part = FaultBook.dead_part(machine.build, rng.seed, machine.id, hour)
	if part == null:
		return
	machine.dead_part = part.id
	machine.is_on = false
	_events.append({
		"type": "pc_fault", "machine": machine.name, "machine_id": machine.id, "part": part.name,
		"has_spare": inventory.has(part.id),
	})


func _turn_off(site_id: String, rack: int = 0) -> void:
	for machine: Machine in machines:
		if machine.site_id == site_id and (rack == 0 or machine.rack == rack):
			machine.is_on = false


func _step_training() -> void:
	if runs.is_empty():
		return
	# A run that ends leaves the list, so the loop reads a copy.
	for run: TrainingRun in runs.duplicate():
		run.done_hours += _speed_now(run)
		if run.done_hours >= run.total_hours:
			_finish_run(run)


## The hours of work that a run does in one hour now. It is 0 if no machine of it has power. The
## machines that have power go on without the others.
func run_speed(run: TrainingRun) -> float:
	_read_rooms()
	return _speed_now(run)


func _speed_now(run: TrainingRun) -> float:
	if run.machine_ids.size() == 1:
		var machine: Machine = find_machine(run.machine_id)
		return training_speed(machine.temperature(find_site(machine.site_id).room_c)) if machine.is_on else 0.0
	# All PCs of a run stand in one place. `full` is the same as `team_tflops`, with no second search.
	var room_c: float = find_site(find_machine(run.machine_id).site_id).room_c
	var speeds: Array[float] = []
	var full: Array[float] = []
	for id: int in run.machine_ids:
		var machine: Machine = find_machine(id)
		full.append(machine.work_tflops())
		if machine.is_on:
			speeds.append(full[-1] * RoomPower.speed_factor(machine.temperature(room_c)))
	var gbit: float = _network_gbit(run.machine_ids)
	return ModelMath.joint_tflops(speeds, gbit) / ModelMath.joint_tflops(full, gbit) \
			* (1.0 + buff("training_speed"))


func _step_money(watts: float, limit: float, rent: float) -> void:
	_set_rates(watts, limit)
	var had_dollar: bool = earned >= 1.0
	earned += income_per_hour
	if earned >= 1.0 and not had_dollar:
		_events.append({"type": "first_dollar", "name": live_model().name})
	ledger.add(hour / 24, "income", income_per_hour)
	ledger.add(hour / 24, "rent", rent)
	ledger.add(hour / 24, "electricity", -cost_per_hour)
	var fee: float = internet.fee_per_hour()
	ledger.add(hour / 24, "internet", -fee)
	var office: float = office_rent_per_hour()
	ledger.add(hour / 24, "office", -office)
	var wages: float = wages_per_hour()
	ledger.add(hour / 24, "wages", -wages)
	var power: float = hall_power_per_hour()
	ledger.add(hour / 24, "power", -power)
	_add_cash(income_per_hour + rent - cost_per_hour - fee - office - wages - power)


func _step_internet() -> void:
	var events: Array[Dictionary] = internet.step(hour, rng.seed, DELIVERY_HOUR)
	if events.is_empty():
		return
	_events.append_array(events)
	_set_rates(_all_watts(), _user_limit())
	_check_goals()


func _set_rates(watts: float, limit: float) -> void:
	income_per_hour = Market.income(minf(users, limit), price)
	cost_per_hour = Market.electricity(watts)


func _update_buffs() -> void:
	var owned: Array[StoreItem] = _owned()
	for value: String in Buffs.VALUES:
		_buffs[value] = Buffs.total(owned, value)
	for machine: Machine in machines:
		machine.idle_buff = buff("idle_watts")
	_set_equipment(Equipment.of(owned))


func _owned() -> Array[StoreItem]:
	var owned: Array[StoreItem] = []
	for id: String in items:
		owned.append(item_catalog.find(id))
	return owned


func _set_equipment(all: Equipment) -> void:
	_equipment = all
	for machine: Machine in machines:
		_set_heat_cut(machine)


func _set_heat_cut(machine: Machine) -> void:
	machine.heat_cut = machine_cut(machine.site_id)


## The kind of a look that the player can use, or an empty text.
func _look_kind(id: String) -> String:
	for kind: String in ItemCatalog.STANDARD_LOOKS:
		if ItemCatalog.STANDARD_LOOKS[kind] == id:
			return kind
	var item: StoreItem = item_catalog.find(id)
	if item != null and items.has(id) and ItemCatalog.STANDARD_LOOKS.has(item.kind):
		return item.kind
	return ""


## A change of the cash by a command. `kind` is one of `Ledger.KINDS`.
func _pay(kind: String, amount: float) -> void:
	ledger.add(hour / 24, kind, amount)
	_add_cash(amount)


func _add_cash(amount: float) -> void:
	_can_warn = _can_warn or cash > 0.0
	cash += amount
	if cash > 0.0:
		_can_warn = true
	elif cash < 0.0 and _can_warn:
		_can_warn = false
		_events.append({"type": "cash_negative", "cash": floori(cash)})


func _finish_run(run: TrainingRun) -> void:
	var model: AiModel = run.model
	model.quality = ModelMath.quality(run.final_loss())
	models.append(model)
	runs.erase(run)
	for id: int in run.machine_ids:
		_end_job(find_machine(id))
	_events.append({
		"type": "training_done", "name": model.name, "quality": roundi(model.quality),
		"model_id": model.id,
	})


## All orders have the same hour, because each one is for the next morning.
func _take_delivery() -> void:
	if orders.is_empty() or hour < next_delivery_hour():
		return
	var counts: Dictionary[String, int] = {}
	for order: Dictionary in orders:
		var part_id: String = order["part_id"]
		inventory.append(part_id)
		counts[part_id] = counts.get(part_id, 0) + 1
	_events.append({
		"type": "delivery", "count": orders.size(), "names": _delivery_names(counts),
	})
	orders.clear()


## A text such as "2 x GTX 1060, Ryzen 5 3600". The names are in the order of the purchases.
func _delivery_names(counts: Dictionary[String, int]) -> String:
	var names: PackedStringArray = PackedStringArray()
	var rest: int = 0
	for part_id: String in counts:
		var count: int = counts[part_id]
		if names.size() == MAX_DELIVERY_NAMES:
			rest += count
			continue
		var name: String = catalog.find(part_id).name
		names.append(name if count == 1 else "%d x %s" % [count, name])
	return ", ".join(names) + ("" if rest == 0 else ", and %d more" % rest)


## The power company writes on the first day of each month. The hours of the last month are
## already paid. The ledger of an older save can start in the middle of a month, and then the
## bill has only the days that the ledger knows.
func _send_bill() -> void:
	if not _iso_date(hour).ends_with("-01"):
		return
	var yesterday: PackedStringArray = _iso_date(hour - 1).split("-")
	var today: int = hour / 24
	var amount: float = 0.0
	for day: int in range(today - yesterday[2].to_int(), today):
		amount -= ledger.day_total(day, "electricity")
	var part: int = _bills
	if part >= BILL_PARTS:
		part = mailbox.random(BILL_PARTS - LAST_BILL_PARTS, BILL_PARTS - 1)
	_bills += 1
	mailbox.add("power_bill", {
		"month": MONTHS[yesterday[1].to_int() - 1],
		"kwh": roundi(amount / Market.DOLLARS_PER_KWH), "amount": roundi(amount),
	}, hour, part)


## Sends the newest mail of the story that is due. An older one that did not come is lost.
func _send_story() -> void:
	var due: int = 0
	while due < STORY_DAYS.size() and hour / 24 + 1 >= STORY_DAYS[due]:
		due += 1
	if due > _story:
		_story = due
		mailbox.add("story_%02d" % due, {}, hour)


## One mail for all graphics cards that go on sale today, with the lowest price of them.
func _send_new_cards() -> void:
	var names: PackedStringArray = PackedStringArray()
	var price: float = INF
	for part: Part in (catalog.for_hall("gpu") if has_hall() else catalog.of_type("gpu")):
		if part.launch == iso_date():
			names.append(part.name)
			price = minf(price, part.price)
	if names.is_empty():
		return
	var rest: int = names.size() - MAX_CARD_NAMES
	var text: String = ", ".join(names.slice(0, MAX_CARD_NAMES))
	if rest > 0:
		text += ", and %d more" % rest
	mailbox.add("new_card", {"names": text, "price": roundi(price)}, hour)


## The goals that are true now and were not reached before.
func _new_goals() -> Array[String]:
	var found: Array[String] = []
	for id: String in Goals.of(self):
		if not goals_done.has(id) and Goals.is_done(id, self):
			found.append(id)
	return found


func _check_goals() -> void:
	for id: String in _new_goals():
		goals_done.append(id)
		_events.append({"type": "goal_done", "goal": id})


## Some events also give a mail.
func _mail_event(event: Dictionary) -> void:
	match event["type"]:
		"first_dollar":
			mailbox.add("first_dollar", {"name": event["name"]}, hour)
		"cash_negative":
			mailbox.add("cash_low", {"cash": event["cash"]}, hour)
		"breaker_tripped":
			mailbox.add("breaker", {"watts": event["watts"], "limit": event["limit"]}, hour)
		"line_out", "line_second":
			mailbox.add("line_out", {
				"provider": event["provider"], "hours": event["hours"], "until": event["until"],
			}, hour)
		"power_cut":
			# The letters of the power company are only about the street of the office.
			if event["site"] == Site.OFFICE:
				mailbox.add("power_cut", {"hours": event["hours"], "until": event["until"]}, hour)
		"hall_load":
			mailbox.add("hall_load", {"percent": event["percent"], "kw": event["kw"]}, hour)
		"water_leak":
			mailbox.add("water_leak", {"hours": event["hours"], "until": event["until"], "cost": event["cost"]}, hour)
		"generator_test":
			mailbox.add("generator_test", {"cost": event["cost"]}, hour)
		"goal_done":
			mailbox.add("goal_" + event["goal"], {}, hour)


## The first 08:00 after this hour.
func _next_morning() -> int:
	var today: int = hour - hour % 24 + DELIVERY_HOUR
	return today if hour < today else today + 24


## Why the player cannot use a part that is in delivery.
func _way_text(part: Part) -> String:
	return "%s is on its way. It arrives at %02d:00 on %s." % [
		part.name, DELIVERY_HOUR, _long_date(_iso_date(next_delivery_hour()))]


func _price_text(name: String, amount: float) -> String:
	return "%s costs %s. You need %s more." % [
		name, Money.text(amount), Money.missing(amount, cash)]


## Why this machine cannot start a job, or an empty text.
func _job_problem(machine_id: int) -> String:
	var machine: Machine = find_machine(machine_id)
	if machine == null:
		return _no_machine(machine_id)
	if machine.job != Machine.Job.IDLE:
		return "%s is busy. You must stop it first." % machine.name
	if not machine.has_card():
		return "%s has no graphics card, so it cannot train or serve a model." % machine.name
	if not machine.dead_part.is_empty():
		return "A part of %s is dead: %s. Change it first." % [machine.name, catalog.find(machine.dead_part).name]
	if not has_power(machine):
		if find_site(machine.site_id).is_cut():
			return "The street has no power now."
		return "The breaker is off. Reset it first."
	return ""


## Why the machine cannot hold the model to serve it, or an empty text.
func fit_problem(model: AiModel, machine: Machine) -> String:
	return _memory_problem(model.name, "serve", ModelMath.serve_memory_gb(model.params_b), machine)


func _start_job(machine: Machine, job: Machine.Job) -> void:
	machine.is_on = true
	machine.job = job
	_check_supply(machine)


## A run goes on with its other machines. With no machine, it ends.
func _end_job(machine: Machine) -> void:
	machine.job = Machine.Job.IDLE
	var run: TrainingRun = find_run(machine.id)
	if run == null:
		return
	run.machine_ids.erase(machine.id)
	if run.machine_ids.is_empty():
		runs.erase(run)
	else:
		_read_run(run)


func _check_supply(machine: Machine) -> void:
	if not machine.is_overloaded():
		return
	_end_job(machine)
	machine.is_on = false
	_events.append({
		"type": "supply_overload", "machine": machine.name,
		"watts": ceili(machine.load_watts), "capacity": floori(machine.supply_watts),
	})


## The need of each memory that is too small for the work, or an empty text. A need is rounded
## up, so it never looks equal to the memory of the machine.
static func _memory_problem(model_name: String, work: String, needed: float,
		machine: Machine) -> String:
	var needs: PackedStringArray = PackedStringArray()
	var has: PackedStringArray = PackedStringArray()
	if needed > machine.memory_gb:
		needs.append("%.1f GB of card memory" % _rounded_up(needed))
		has.append("%.1f GB" % machine.memory_gb)
	var pc_needed: float = needed * ModelMath.PC_GB_FOR_CARD_GB
	if pc_needed > machine.pc_memory_gb:
		needs.append("%.1f GB of PC memory" % _rounded_up(pc_needed))
		has.append("%.1f GB" % machine.pc_memory_gb)
	if needs.is_empty():
		return ""
	return "%s needs %s to %s, but %s has %s." % [
		model_name, " and ".join(needs), work, machine.name, " and ".join(has)]


static func _rounded_up(gigabytes: float) -> float:
	return ceilf(gigabytes * 10.0 - 0.0001) / 10.0


## The end of each command that succeeds.
func _done() -> String:
	_set_rates(_all_watts(), _user_limit())
	_check_goals()
	_send()
	return ""


## Sends the signals of a command or an hour.
func _send() -> void:
	# A listener can send a command, which has events of its own.
	var events: Array[Dictionary] = _events
	_events = []
	for event: Dictionary in events:
		event["hour"] = hour
		_mail_event(event)
	for event: Dictionary in events:
		happened.emit(event)
	changed.emit()


func _item_to_dict(id: String) -> Dictionary:
	return {"id": id, "name": _receipts[id]["name"], "price": _receipts[id]["price"]}


static func _machine_to_dict(machine: Machine) -> Dictionary:
	return {
		"id": machine.id, "name": machine.name, "job": int(machine.job), "is_on": machine.is_on,
		"site": machine.site_id, "rack": machine.rack, "slot": machine.slot,
		"dead": machine.dead_part,
		"parts": machine.build.all_parts().map(func(part: Part) -> String: return part.id),
	}


static func _model_to_dict(model: AiModel) -> Dictionary:
	return {
		"id": model.id, "name": model.name, "params_b": model.params_b,
		"tokens_b": model.tokens_b, "quality": model.quality,
	}


static func _run_to_dict(run: TrainingRun) -> Dictionary:
	return {
		"model": _model_to_dict(run.model), "machines": run.machine_ids.duplicate(),
		"total_hours": run.total_hours, "done_hours": run.done_hours,
	}


static func _run_from_dict(entry: Dictionary, read: Reader) -> TrainingRun:
	var run: TrainingRun = TrainingRun.new()
	run.model = _model_from_dict(read.dictionary(entry, "model"), read)
	run.machine_ids = read.integers(entry, "machines", 1, MAX_COUNT)
	run.total_hours = read.number(entry, "total_hours", 0.0, INF)
	run.done_hours = read.number(entry, "done_hours", 0.0, INF)
	return run


static func _machine_from_dict(d: Dictionary, parts: Catalog, read: Reader) -> Machine:
	var machine: Machine = Machine.new()
	machine.id = read.integer(d, "id", 1, MAX_COUNT)
	machine.name = read.text(d, "name")
	machine.job = read.integer(d, "job", 0, Machine.Job.size() - 1) as Machine.Job
	machine.is_on = read.flag(d, "is_on")
	machine.site_id = read.text(d, "site")
	machine.rack = read.integer(d, "rack", 0, MAX_COUNT)
	machine.slot = read.integer(d, "slot", 0, MAX_COUNT)
	machine.dead_part = read.text(d, "dead")
	var build: PcBuild = _build_from(read.texts(d, "parts"), parts)
	if build == null or not build.can_start():
		read.ok = false
		build = PcBuild.new()
	machine.build = build
	return machine


static func _ledger_from_list(list: Array[Dictionary], today: int, read: Reader) -> Ledger:
	var loaded: Ledger = Ledger.new()
	var last: int = -1
	for entry: Dictionary in list:
		var day: int = read.integer(entry, "day", last + 1, today)
		for key: String in entry:
			if Ledger.KINDS.has(key):
				loaded.add(day, key, read.number(entry, key, -MAX_MONEY, MAX_MONEY))
			elif key != "day":
				read.ok = false
		# A day with no money has no key, but it is also a day.
		loaded.add(day, "income", 0.0)
		last = day
	return loaded


static func _model_from_dict(d: Dictionary, read: Reader) -> AiModel:
	var model: AiModel = AiModel.new()
	model.id = read.integer(d, "id", 1, MAX_COUNT)
	model.name = read.text(d, "name")
	model.params_b = read.number(d, "params_b", 0.0, INF)
	model.tokens_b = read.number(d, "tokens_b", 0.0, INF)
	model.quality = read.number(d, "quality", 0.0, 100.0)
	if model.params_b == 0.0 or model.tokens_b == 0.0:
		read.ok = false
	return model


func _read_repair(d: Dictionary, read: Reader) -> void:
	if d.is_empty():
		return
	if not RepairBook.problem(d).is_empty():
		read.ok = false
		return
	repair = RepairJob.from_dict(d)
	if repair.build(catalog) == null:
		read.ok = false


func _read_items(d: Dictionary, read: Reader) -> void:
	for entry: Dictionary in read.dictionaries(d, "items"):
		var id: String = read.text(entry, "id")
		if items.has(id):
			read.ok = false
			continue
		items.append(id)
		_receipts[id] = {
			"name": read.text(entry, "name"),
			"price": read.number(entry, "price", 0.0, MAX_MONEY),
		}
	var looks: Dictionary = read.dictionary(d, "active")
	for kind: String in ItemCatalog.STANDARD_LOOKS:
		active[kind] = read.text(looks, kind)


## The plans and the orders of a save. An order that cannot come gives its money back.
func _read_plans(d: Dictionary) -> void:
	plan_book = PlanBook.from_lists(d.get("plans"), d.get("copy_orders"), self)
	if plan_book.lost_text.is_empty():
		return
	if plan_book.lost_money > 0.0:
		_pay("parts", plan_book.lost_money)
	load_notice = (load_notice + " " + plan_book.lost_text).strip_edges()


## Takes the items out that the game does not have any more, and gives their price back.
func _remove_lost_items() -> void:
	var names: PackedStringArray = PackedStringArray()
	var sum: float = 0.0
	for id: String in items.duplicate():
		if item_catalog.find(id) == null:
			names.append(_receipts[id]["name"])
			sum += _receipts[id]["price"]
			items.erase(id)
			_receipts.erase(id)
	if not names.is_empty():
		_pay("items", sum)
		load_notice = "The game does not have this any more: %s. You get %s back." % [
			", ".join(names), Money.text(sum)]
	for kind: String in ItemCatalog.STANDARD_LOOKS:
		if _look_kind(active[kind]) != kind:
			active[kind] = ItemCatalog.STANDARD_LOOKS[kind]
	_update_buffs()


## A save from before the internet gets the smallest line, and the switch, that keep its users.
## One mail says so.
func _give_line() -> void:
	internet.since = hour
	internet.plan_id = internet.plans.smallest_for(_needed_users()).id
	var key: String = "line_start" if internet.plan_id == internet.plans.first().id else "line_gift"
	if not _give_switch().is_empty():
		key = "line_gift_switch"
	mailbox.add(key, {
		"provider": internet.plan().provider, "users": floori(internet.plan().users()),
	}, hour)


## A save with more PCs that serve than ports gets the switch as a gift. The answer is its name, or an
## empty text.
func _give_switch() -> String:
	if ports_used() <= ports():
		return ""
	for item: StoreItem in item_catalog.all():
		if item.ports > 0 and not items.has(item.id):
			items.append(item.id)
			_receipts[item.id] = {"name": item.name, "price": 0.0}
			_update_buffs()
			return item.name
	return ""


## The game does not have the plan of this save any more.
func _replace_line() -> void:
	internet.plan_id = internet.plans.smallest_for(_needed_users()).id
	load_notice = (load_notice + " Your internet plan is gone. You now have the line of %s."
			% internet.plan().provider).strip_edges()


## The users that a loaded garage has, or can get when all its PCs that serve are on.
func _needed_users() -> float:
	var model: AiModel = live_model()
	if model == null:
		return users
	var bandwidth: float = 0.0
	for machine: Machine in machines:
		if machine.job == Machine.Job.SERVE:
			bandwidth += machine.bandwidth_gbs
	return maxf(users, minf(target_users(), Market.capacity(bandwidth, model.params_b)))


## True if the parts of a loaded state agree. The step depends on each of these rules.
func _is_consistent() -> bool:
	if not _is_placed():
		return false
	for index: int in goals_done.size():
		if not Goals.is_known(goals_done[index]) or goals_done.find(goals_done[index]) != index:
			return false
	var ids: Dictionary[int, bool] = {}
	for machine: Machine in machines:
		ids[machine.id] = true
	for model: AiModel in models:
		ids[model.id] = true
	for run: TrainingRun in runs:
		ids[run.model.id] = true
	for one: Contract in contracts:
		ids[one.id] = true
	if not has_office() and not (contracts.is_empty() and staff.is_empty()):
		return false
	for one: Staff.Person in staff:
		if person(one.job) != one or (Staff.HALL_JOBS.has(one.job) and not has_hall()):
			return false
	if ids.size() != machines.size() + models.size() + runs.size() + contracts.size():
		return false
	for id: int in ids:
		if id >= _next_id:
			return false
	for part_id: String in inventory:
		if catalog.find(part_id) == null:
			return false
	for order: Dictionary in orders:
		if catalog.find(order["part_id"]) == null or order["hour"] != _next_morning():
			return false
	if live_model_id != 0 and live_model() == null:
		return false
	var working: Array[int] = []
	for run: TrainingRun in runs:
		if run.machine_ids.is_empty() or not _team_problem(run.machine_ids).is_empty():
			return false
		working.append_array(run.machine_ids)
	var training: int = 0
	for machine: Machine in machines:
		var has_power: bool = has_power(machine)
		if machine.is_on and not has_power:
			return false
		if machine.job == Machine.Job.IDLE:
			continue
		# Only a power fault or a dead part turns off a machine that keeps its job.
		if not machine.has_card() or machine.is_on != has_power:
			return false
		if machine.job == Machine.Job.TRAIN:
			training += 1
			var run: TrainingRun = find_run(machine.id)
			if run == null or run.done_hours >= run.total_hours:
				return false
		# An older game had no rule for the PC memory, so a server with too little of it goes on.
		elif machine.job == Machine.Job.SERVE and (live_model() == null \
				or ModelMath.serve_memory_gb(live_model().params_b) > machine.memory_gb):
			return false
	return training == working.size()


## True if the places come in the order of the game, and each machine has its own place in one of them.
func _is_placed() -> bool:
	if sites.size() > Site.LATER.size() + 1:
		return false
	for index: int in range(1, sites.size()):
		if sites[index].id != Site.LATER[index - 1]:
			return false
	if _count_in(Site.GARAGE) > MAX_MACHINES:
		return false
	for machine: Machine in machines:
		if machine.site_id == Site.GARAGE:
			if needs_rack(machine.build) or machine.rack != 0 or machine.slot != 0 or not machine.dead_part.is_empty():
				return false
			continue
		if not machine.dead_part.is_empty() and not machine.build.all_parts().any(
				func(part: Part) -> bool: return part.id == machine.dead_part):
			return false
		var site: Site = find_site(machine.site_id)
		if site == null or not needs_rack(machine.build) or (needs_hall(machine.build) and site.id != Site.HALL):
			return false
		if site.rack(machine.rack) == null or machine.slot < 1 or machine.slot > site.kind.rack_places \
				or machine_at(machine.rack, machine.slot, site.id) != machine:
			return false
	return true


## True if a thing of the game has this id, or if the game did not give it yet.
func _has_id(id: int) -> bool:
	return id < 1 or id >= _next_id or find_machine(id) != null or find_model(id) != null \
			or _run_of(id) != null or find_contract(id) != null


func _take_id() -> int:
	_next_id += 1
	return _next_id - 1


func _no_machine(machine_id: int) -> String:
	return "There is no machine with the number %d." % machine_id


## The date of an hour as `YYYY-MM-DD`, the same form as `Part.launch`.
static func _iso_date(at_hour: int) -> String:
	return Time.get_date_string_from_unix_time(START_UNIX + at_hour * 3600)


static func _long_date(iso: String) -> String:
	var fields: PackedStringArray = iso.split("-")
	return "%d %s %s" % [fields[2].to_int(), MONTHS[fields[1].to_int() - 1], fields[0]]


## A build of parts from the catalog. Null if a part is unknown or does not fit.
static func _build_from(ids: Array[String], parts: Catalog) -> PcBuild:
	var build: PcBuild = PcBuild.new()
	for id: String in ids:
		var part: Part = parts.find(id)
		if part == null or build.place(part) != null:
			return null
	# A second part in a slot that holds one part replaces the first one.
	return build if build.all_parts().size() == ids.size() else null


## Reads typed values from the data of a save. `ok` becomes false after any bad value.
class Reader:
	var ok: bool = true

	## The limits are part of the range, but infinity is never valid.
	func number(d: Dictionary, key: String, low: float, high: float) -> float:
		var value: Variant = d.get(key)
		if (value is float or value is int) and is_finite(value) and value >= low \
				and value <= high:
			return value
		ok = false
		return maxf(low, 0.0)

	## JSON has no integers, so a float with no fraction is valid.
	func integer(d: Dictionary, key: String, low: int, high: int) -> int:
		var value: float = number(d, key, low, high)
		if value != floorf(value):
			ok = false
		return int(value)

	## An integer of 64 bits, as a text.
	func big_integer(d: Dictionary, key: String) -> int:
		var value: String = text(d, key)
		# An integer that is too large for 64 bits gives a different text.
		if value.is_valid_int() and absf(value.to_float()) < 9.3e18 \
				and str(value.to_int()) == value:
			return value.to_int()
		ok = false
		return 0

	func text(d: Dictionary, key: String) -> String:
		var value: Variant = d.get(key)
		if value is String:
			return value
		ok = false
		return ""

	func flag(d: Dictionary, key: String) -> bool:
		var value: Variant = d.get(key)
		if value is bool:
			return value
		ok = false
		return false

	func dictionary(d: Dictionary, key: String) -> Dictionary:
		var value: Variant = d.get(key)
		if value is Dictionary:
			return value
		ok = false
		return {}

	func texts(d: Dictionary, key: String) -> Array[String]:
		var result: Array[String] = []
		for entry: Variant in _list(d, key):
			if entry is String:
				result.append(entry)
			else:
				ok = false
		return result

	func integers(d: Dictionary, key: String, low: int, high: int) -> Array[int]:
		var result: Array[int] = []
		for entry: Variant in _list(d, key):
			result.append(integer({"value": entry}, "value", low, high))
		return result

	func dictionaries(d: Dictionary, key: String) -> Array[Dictionary]:
		var result: Array[Dictionary] = []
		for entry: Variant in _list(d, key):
			if entry is Dictionary:
				result.append(entry)
			else:
				ok = false
		return result

	func _list(d: Dictionary, key: String) -> Array:
		var value: Variant = d.get(key)
		if value is Array:
			return value
		ok = false
		return []
