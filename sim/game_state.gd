class_name GameState
extends RefCounted
## All state of one game. The screens read it and send commands.
## A command returns an empty text on success, or a sentence that says why not.
## A refused command changes nothing.

## Comes one time after each hour, and after each command that succeeds.
signal changed
## Comes before `changed`, when the state is complete. A listener can send a command.
## An event has `type`, `hour`, and the values for its text. The file of each area names its events. The events
## of this file are:
## `first_dollar`: `name` of the model.
## `cash_negative`: `cash`. It comes again only after the cash was above zero.
## `goal_done`: `goal`, an id of `Goals`. It comes one time for each goal.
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
## The days on which a mail of the story comes. The first day of the game is day 1.
const STORY_DAYS: Array[int] = [1, 10, 25, 45, 70, 100, 130, 165, 200, 240, 290, 350]
## `daily_profit` uses this many days and these kinds of `Ledger.KINDS`. The pay of a repair is not
## one of them, because most of it is the price of the parts.
const PROFIT_DAYS: int = 7
const PROFIT_KINDS: Array[String] = ["income", "rent", "electricity", "internet", "office", "contracts", "penalties", "wages", "api", "power", "products"]
## The values that the areas change together, each one at one place in the rules:
## `train_speed`, `serve_users` as the room of all PCs, `user_growth`, `users_wanted` and `fair_price` of the
## subscribers, `contract_pay`, `power_price`, and `api_demand` as the size of its customers. A new key needs its place first.
const EFFECTS: Array[String] = [
	"train_speed", "serve_users", "user_growth", "users_wanted", "fair_price", "contract_pay", "power_price",
	"api_demand", "data_quality", "quality", "train_memory", "serve_memory", "heat", "network", "case_risk",
	"fault_rate", "part_price", "card_price", "memory_price", "attack_risk",
]
## All areas together leave at least this part of the memory that a model needs.
const LEAST_MEMORY: float = 0.5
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
## The areas that have their own data.
var areas: Array[GameArea] = GameArea.all()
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


## `setup` is what the player selected, and null is the story. `shop` has the items of the store, and `lines` has the internet lines. With null, these are the
## items and the lines of the game.
static func create(parts: Catalog, seed_value: int, shop: ItemCatalog = null,
		lines: LineCatalog = null, setup: GameSetup = null) -> GameState:
	var state: GameState = GameState.new()
	state.catalog = parts
	state.item_catalog = ItemCatalog.standard() if shop == null else shop
	state.rng.seed = seed_value
	state.mailbox = Mailbox.create(seed_value)
	state.internet = Internet.create(LineCatalog.standard() if lines == null else lines)
	ItemRules._update_buffs(state)
	MailRules._send_story(state)
	for area: GameArea in state.areas:
		area.begin(state)
	if setup != null:
		state.rules().start(state, setup)
	PriceCurve.update(state)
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


## The share that all items add to a value of `Buffs.VALUES`, such as 0.02 for 2 percent more.
func buff(value: String) -> float:
	return _buffs.get(value, 0.0)


## The temperature of the room if the garage draws this many watts. As in `power_watts`, this is
## the sum with the equipment, which does not heat the room.
func temperature_at(watts: float) -> float:
	return RoomPower.temperature(watts - equipment_watts(), heat_change()) + _dust_warming(Site.GARAGE)


func _dust_warming(site_id: String) -> float:
	var one: Dust = dust()
	return one.warming(site_id) if one != null else 0.0


## The temperature of a place with racks, if its PCs draw this many watts.
func site_temperature(site: Site, pc_watts: float) -> float:
	return RoomPower.ROOM_C + (site.temperature_at(pc_watts) - RoomPower.ROOM_C) * effect("heat") + _dust_warming(site.id)


## Gigabytes of card memory that a run of this size needs. No recipe is the usual one.
func train_memory_gb(params_b: float, recipe: Recipe = null) -> float:
	return (ModelMath.train_memory_gb(params_b) if recipe == null else recipe.train_memory_gb(params_b)) * effect("train_memory")


## Gigabytes of card memory that a PC needs to serve this model.
func serve_memory_gb(model: AiModel) -> float:
	return ModelMath.serve_memory_gb(model.params_b) * effect("serve_memory")


## The temperature of a place without one of its PCs.
func temperature_without(machine_id: int, site_id: String = Site.GARAGE) -> float:
	var one: Machine = find_machine(machine_id)
	var own: float = one.watts() if one != null and one.site_id == site_id else 0.0
	var site: Site = find_site(site_id)
	if site != null and site.has_racks():
		return site_temperature(site, _pc_watts(site_id) - own)
	return temperature_at(power_watts() - own)


## The watts that the equipment draws now.
func equipment_watts() -> float:
	return _equipment.watts if breaker_on else 0.0


func _no_site(site_id: String) -> String:
	var kind: SiteKind = SiteKind.of(site_id)
	return "There is no place with the name %s." % site_id if kind == null else "You do not have %s." % kind.a_title


## Moves the game by one hour.
func step_hour() -> void:
	# A run that ends in this hour used its power for the full hour.
	for machine: Machine in machines:
		if machine.is_overloaded():
			JobRules._check_supply(self, machine)
	var watts: float = 0.0
	for site: Site in sites:
		watts += PowerRules._step_racks_power(self, site) if site.has_racks() else PowerRules._step_power(self)
	TrainingRules._step_training(self)
	# The rooms are the same for the users and for the rentals, so the step reads them one time.
	_read_rooms()
	ContractRules._step_contracts(self)
	ApiRules._step_api(self)
	for area: GameArea in areas:
		area.step(self)
	var limit: float = minf(minf(target_users(), _capacity_now()), line_users())
	users = Market.next_users(users, limit, user_growth())
	_step_money(watts, limit, JobRules._rent_now(self))
	hour += 1
	PriceCurve.update(self)
	if hour % 24 == 0:
		MailRules._send_bill(self)
		MailRules._send_story(self)
		MailRules._send_new_cards(self)
		ApiRules._end_api_day(self)
		_check_goals()
	if hour % 24 == DELIVERY_HOUR:
		SiteRules._offer_office(self)
		SiteRules._offer_hall(self)
		ContractRules._offer_contract(self)
		BankRules._offer_loan(self)
	BankRules._step_bank(self)
	ShopRules._take_delivery(self)
	PlanRules._take_copies(self)
	# After the copies, so that the new ones of a rack with a shift start with the others.
	if shift_plan.step(self):
		_set_rates(_all_watts(), _user_limit())
		_check_goals()
	LineRules._step_internet(self)
	StaffRules._step_repairs(self)
	FaultRules._step_faults(self)
	_send()


## The model that is on sale, or null.
func live_model() -> AiModel:
	return find_model(live_model_id)


## The fame and the trust of the company.
func standing() -> Standing:
	for area: GameArea in areas:
		if area is Standing:
			return area
	return null


## The other companies.
func rivals() -> Rivals:
	for area: GameArea in areas:
		if area is Rivals:
			return area
	return null


## The days of the people.
func crew() -> Crew:
	for area: GameArea in areas:
		if area is Crew:
			return area
	return null


## The dust of the places.
func dust() -> Dust:
	for area: GameArea in areas:
		if area is Dust:
			return area
	return null


## The market for used parts.
func used() -> UsedShop:
	for area: GameArea in areas:
		if area is UsedShop:
			return area
	return null


## The research of the company.
func lab() -> Lab:
	for area: GameArea in areas:
		if area is Lab:
			return area
	return null


## The models that are not a chat.
func products() -> Products:
	for area: GameArea in areas:
		if area is Products:
			return area
	return null


## The cases about the text of a model, and the public tests.
func claims() -> Claims:
	for area: GameArea in areas:
		if area is Claims:
			return area
	return null


## The events of the world.
func events() -> WorldEvents:
	for area: GameArea in areas:
		if area is WorldEvents:
			return area
	return null


## The reports about the large failures.
func incidents() -> Incidents:
	for area: GameArea in areas:
		if area is Incidents:
			return area
	return null


## The owners of the company.
func investors() -> Investors:
	for area: GameArea in areas:
		if area is Investors:
			return area
	return null


## The story of Garage 2.
func story() -> Story:
	for area: GameArea in areas:
		if area is Story:
			return area
	return null


## The ends of the story.
func endings() -> Endings:
	for area: GameArea in areas:
		if area is Endings:
			return area
	return null


## The rules that the player selected before the game.
func rules() -> HouseRules:
	for area: GameArea in areas:
		if area is HouseRules:
			return area
	return null


## The achievements of this game.
func records() -> Records:
	for area: GameArea in areas:
		if area is Records:
			return area
	return null


## The 30 days of a company with less than no cash.
func rescue() -> Rescue:
	for area: GameArea in areas:
		if area is Rescue:
			return area
	return null


## The product of the effects of all areas on one value of `EFFECTS`. It is 1.0 with no effect.
func effect(key: String) -> float:
	assert(EFFECTS.has(key), "no effect has the key %s" % key)
	var product: float = 1.0
	for area: GameArea in areas:
		product *= area.effect(key)
	return product


## The cost of one mean hour of electricity for this many watts. A forecast reads this one.
func electricity(watts: float) -> float:
	return Market.electricity(watts) * effect("power_price")


## The price of electricity in this hour, as a factor of the mean one. The garage has one price for all hours.
func power_factor() -> float:
	return PowerPrice.factor(hour) if has_office() else 1.0


## The best price for the live model if the machines can serve all users. 0 with no live model.
func fair_price() -> float:
	var model: AiModel = live_model()
	return 0.0 if model == null else Market.fair_price(model.quality) * effect("fair_price")


## The share that the users come faster than in an empty company, from the items and the areas. 0 is no change.
func user_growth() -> float:
	var from_items: float = buff("user_growth")
	return from_items + (1.0 + from_items) * (effect("user_growth") - 1.0)


## The users that want the model at this price.
func target_users() -> float:
	var model: AiModel = live_model()
	return 0.0 if model == null else Market.target_users(model.quality, price / effect("fair_price")) \
			* effect("users_wanted")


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
	var free: float = _capacity_in(Site.GARAGE) + of_racks - ContractRules._contract_users_now(self, of_racks) - ApiRules._api_users_now(self)
	# The PCs can all be full, and then the error of the numbers must not give a room below zero.
	return maxf(free, 0.0)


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
	return Market.capacity(bandwidth, live_model().work_b()) * effect("serve_users")


## The users that pay now. A user pays only if a machine has room, the line has room, and the price
## is acceptable.
func paying_users() -> float:
	return minf(users, _user_limit())


## All users that the live model serves now: the ones that pay, those of the contracts, and those of the API.
func served_users() -> float:
	if live_model() == null:
		return 0.0
	return paying_users() + ContractRules._contract_users_now(self, _racks_capacity()) + ApiRules._api_users_now(self)


## The profit for each real second at 1x, at each speed of the clock.
func net_per_second() -> float:
	return net_per_hour() * SimClock.HOURS_PER_SECOND


## The profit of one hour with all rates of now.
func net_per_hour() -> float:
	var of_areas: float = 0.0
	for area: GameArea in areas:
		of_areas += area.profit_per_hour(self)
	return income_per_hour + rent_per_hour() + contract_money_per_hour() + api_money_per_hour() - cost_per_hour \
			- internet.fee_per_hour() - office_rent_per_hour() - wages_per_hour() \
			- bank.interest_per_hour() - hall_power_per_hour() + of_areas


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
		return site_temperature(site, _pc_watts(site_id)) if site != null else RoomPower.ROOM_C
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


func has_hall() -> bool:
	return find_site(Site.HALL) != null


func _live_quality() -> float:
	return 0.0 if live_model() == null else live_model().quality


## The machines of one place, in the order of the player.
func machines_in(site_id: String) -> Array[Machine]:
	return machines.filter(func(machine: Machine) -> bool: return machine.site_id == site_id)


## The machine in a place of a rack. Null if the place is empty.
func machine_at(rack: int, slot: int, site_id: String = Site.OFFICE) -> Machine:
	for machine: Machine in machines:
		if machine.site_id == site_id and machine.rack == rack and machine.slot == slot:
			return machine
	return null


## The watts of the PCs of a place, or of one rack of it.
func _pc_watts(site_id: String, rack: int = 0) -> float:
	var total: float = 0.0
	for machine: Machine in machines:
		if machine.site_id == site_id and (rack == 0 or machine.rack == rack):
			total += machine.watts()
	return total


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


func _set_rates(watts: float, limit: float) -> void:
	income_per_hour = Market.income(minf(users, limit), price)
	cost_per_hour = electricity(watts) * power_factor()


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


func _price_text(name: String, amount: float) -> String:
	return "%s costs %s. You need %s more." % [
		name, Money.text(amount), Money.missing(amount, cash)]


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
		MailRules._mail_event(self, event)
	for event: Dictionary in events:
		happened.emit(event)
	changed.emit()


## True if a thing of the game has this id, or if the game did not give it yet.
func _has_id(id: int) -> bool:
	return id < 1 or id >= _next_id or find_machine(id) != null or find_model(id) != null \
			or TrainingRules._run_of(self, id) != null or find_contract(id) != null


func _take_id() -> int:
	_next_id += 1
	return _next_id - 1


## The date of an hour as `YYYY-MM-DD`, the same form as `Part.launch`.
static func _iso_date(at_hour: int) -> String:
	return Time.get_date_string_from_unix_time(START_UNIX + at_hour * 3600)


static func _long_date(iso: String) -> String:
	var fields: PackedStringArray = iso.split("-")
	return "%d %s %s" % [fields[2].to_int(), MONTHS[fields[1].to_int() - 1], fields[0]]


# ---------------------------------------------------------------- the shop: `ShopRules`

func buy_problem(part_id: String) -> String:
	return ShopRules.buy_problem(self, part_id)


func buy(part_id: String) -> String:
	return ShopRules.buy(self, part_id)


func buy_all_problem(part_ids: Array[String]) -> String:
	return ShopRules.buy_all_problem(self, part_ids)


func buy_all(part_ids: Array[String]) -> String:
	return ShopRules.buy_all(self, part_ids)


func next_delivery_hour() -> int:
	return ShopRules.next_delivery_hour(self)


func ordered_count(part_id: String) -> int:
	return ShopRules.ordered_count(self, part_id)


func sell_part(part_id: String) -> String:
	return ShopRules.sell_part(self, part_id)


# ---------------------------------------------------------------- the internet: `LineRules`

func line_problem(id: String) -> String:
	return LineRules.line_problem(self, id)


func order_line(id: String) -> String:
	return LineRules.order_line(self, id)


func second_line_problem() -> String:
	return LineRules.second_line_problem(self)


func order_second_line() -> String:
	return LineRules.order_second_line(self)


func end_second_line_problem() -> String:
	return LineRules.end_second_line_problem(self)


func end_second_line() -> String:
	return LineRules.end_second_line(self)


func line_users() -> float:
	return LineRules.line_users(self)


func user_limit() -> String:
	return LineRules.user_limit(self)


func ports() -> int:
	return LineRules.ports(self)


func ports_used() -> int:
	return LineRules.ports_used(self)


# ---------------------------------------------------------------- the items: `ItemRules`

func item_problem(id: String) -> String:
	return ItemRules.item_problem(self, id)


func buy_item(id: String) -> String:
	return ItemRules.buy_item(self, id)


func use_item(id: String) -> String:
	return ItemRules.use_item(self, id)


func sell_share() -> float:
	return ItemRules.sell_share(self)


func heat_change(site_id: String = Site.GARAGE) -> float:
	return ItemRules.heat_change(self, site_id)


func machine_cut(site_id: String = Site.GARAGE) -> float:
	return ItemRules.machine_cut(self, site_id)


func equipment_preview(id: String) -> Dictionary:
	return ItemRules.equipment_preview(self, id)


# ---------------------------------------------------------------- the PCs: `MachineRules`

func assemble_problem(build: PcBuild, site_id: String = "") -> String:
	return MachineRules.assemble_problem(self, build, site_id)


static func place_of(build: PcBuild) -> String:
	return MachineRules.place_of(build)


static func needs_rack(build: PcBuild) -> bool:
	return MachineRules.needs_rack(build)


static func needs_hall(build: PcBuild) -> bool:
	return MachineRules.needs_hall(build)


func full_problem() -> String:
	return MachineRules.full_problem(self)


func full_garage_problem() -> String:
	return MachineRules.full_garage_problem(self)


func full_racks_problem(site_id: String = Site.OFFICE) -> String:
	return MachineRules.full_racks_problem(self, site_id)


func assemble(build: PcBuild, name: String, site_id: String = "") -> String:
	return MachineRules.assemble(self, build, name, site_id)


func rebuild_problem(machine_id: int, build: PcBuild) -> String:
	return MachineRules.rebuild_problem(self, machine_id, build)


func rebuild(machine_id: int, build: PcBuild, name: String) -> String:
	return MachineRules.rebuild(self, machine_id, build, name)


func swap_problem(machine_id: int) -> String:
	return MachineRules.swap_problem(self, machine_id)


func swap_part(machine_id: int) -> String:
	return MachineRules.swap_part(self, machine_id)


func machine_value(machine: Machine) -> float:
	return MachineRules.machine_value(self, machine)


func sell_machine(machine_id: int) -> String:
	return MachineRules.sell_machine(self, machine_id)


func take_apart_problem(machine_id: int) -> String:
	return MachineRules.take_apart_problem(self, machine_id)


func take_apart(machine_id: int) -> String:
	return MachineRules.take_apart(self, machine_id)


func free_place(site_id: String = Site.OFFICE) -> Vector2i:
	return MachineRules.free_place(self, site_id)


# ---------------------------------------------------------------- the training: `TrainingRules`

func training_speed(machine_c: float) -> float:
	return TrainingRules.training_speed(self, machine_c)


func training_problem(machine_id: int, name: String, params_b: float, tokens_b: float,
		others: Array[int] = [], recipe: Recipe = null) -> String:
	return TrainingRules.training_problem(self, machine_id, name, params_b, tokens_b, others, recipe)


func team_tflops(ids: Array[int]) -> float:
	return TrainingRules.team_tflops(self, ids)


func team_outlook(ids: Array[int]) -> Dictionary:
	return TrainingRules.team_outlook(self, ids)


func team_mates(machine_id: int) -> Array[int]:
	return TrainingRules.team_mates(self, machine_id)


func join_problem(machine_id: int, model_id: int) -> String:
	return TrainingRules.join_problem(self, machine_id, model_id)


func join_training(machine_id: int, model_id: int) -> String:
	return TrainingRules.join_training(self, machine_id, model_id)


func start_training(machine_id: int, name: String, params_b: float, tokens_b: float,
		others: Array[int] = [], recipe: Recipe = null) -> String:
	return TrainingRules.start_training(self, machine_id, name, params_b, tokens_b, others, recipe)


func run_speed(run: TrainingRun) -> float:
	return TrainingRules.run_speed(self, run)


# ---------------------------------------------------------------- the jobs: `JobRules`

func serve_problem(machine_id: int) -> String:
	return JobRules.serve_problem(self, machine_id)


func serve(machine_id: int) -> String:
	return JobRules.serve(self, machine_id)


func rent_problem(machine_id: int) -> String:
	return JobRules.rent_problem(self, machine_id)


func rent_out(machine_id: int) -> String:
	return JobRules.rent_out(self, machine_id)


func rent_per_hour() -> float:
	return JobRules.rent_per_hour(self)


func release_problem(model_id: int) -> String:
	return JobRules.release_problem(self, model_id)


func release(model_id: int) -> String:
	return JobRules.release(self, model_id)


## Changes how a model looks and talks. `logo` and `color` can be -1, and then its number decides.
func set_card(model_id: int, logo: int, color: int, mood: String) -> String:
	var model: AiModel = find_model(model_id)
	if model == null or logo < -1 or logo >= ModelCard.LOGOS or color < -1 or color >= ModelCard.COLORS.size() or not ModelCard.MOODS.has(mood):
		return "This card is not possible."
	model.card.logo = logo
	model.card.color = color
	model.card.mood = mood
	return _done()


func set_price(value: float) -> String:
	return JobRules.set_price(self, value)


func stop(machine_id: int) -> String:
	return JobRules.stop(self, machine_id)


func fit_problem(model: AiModel, machine: Machine) -> String:
	return JobRules.fit_problem(self, model, machine)


# ---------------------------------------------------------------- the repairs for customers: `RepairRules`

func repair_offer() -> RepairJob:
	return RepairRules.repair_offer(self)


func repair_days_left() -> int:
	return RepairRules.repair_days_left(self)


func take_repair_problem() -> String:
	return RepairRules.take_repair_problem(self)


func take_repair() -> String:
	return RepairRules.take_repair(self)


func refuse_repair() -> String:
	return RepairRules.refuse_repair(self)


func give_back_repair() -> String:
	return RepairRules.give_back_repair(self)


func repair_finish_problem(build: PcBuild) -> String:
	return RepairRules.repair_finish_problem(self, build)


func repair_wanted_type(build: PcBuild) -> String:
	return RepairRules.repair_wanted_type(self, build)


func finish_repair(build: PcBuild) -> String:
	return RepairRules.finish_repair(self, build)


# ---------------------------------------------------------------- the office and the hall: `SiteRules`

func open_office() -> String:
	return SiteRules.open_office(self)


func open_hall() -> String:
	return SiteRules.open_hall(self)


func rack_problem(site_id: String = Site.OFFICE) -> String:
	return SiteRules.rack_problem(self, site_id)


func buy_rack(site_id: String = Site.OFFICE) -> String:
	return SiteRules.buy_rack(self, site_id)


func cooling_problem(rack: int, site_id: String = Site.OFFICE) -> String:
	return SiteRules.cooling_problem(self, rack, site_id)


func buy_cooling(rack: int, site_id: String = Site.OFFICE) -> String:
	return SiteRules.buy_cooling(self, rack, site_id)


func ups_problem(rack: int, site_id: String = Site.OFFICE) -> String:
	return SiteRules.ups_problem(self, rack, site_id)


func buy_ups(rack: int, site_id: String = Site.OFFICE) -> String:
	return SiteRules.buy_ups(self, rack, site_id)


func switch_problem(gb: int, site_id: String = Site.OFFICE) -> String:
	return SiteRules.switch_problem(self, gb, site_id)


func buy_switch(gb: int, site_id: String = Site.OFFICE) -> String:
	return SiteRules.buy_switch(self, gb, site_id)


func move_problem() -> String:
	return SiteRules.move_problem(self)


func rent_office() -> String:
	return SiteRules.rent_office(self)


func hall_problem() -> String:
	return SiteRules.hall_problem(self)


func rent_hall() -> String:
	return SiteRules.rent_hall(self)


func office_rent_per_hour() -> float:
	return SiteRules.office_rent_per_hour(self)


# ---------------------------------------------------------------- the power: `PowerRules`

func power_limit(site_id: String = Site.GARAGE) -> float:
	return PowerRules.power_limit(self, site_id)


func reset_breaker(site_id: String = Site.GARAGE, rack: int = 0) -> String:
	return PowerRules.reset_breaker(self, site_id, rack)


func hall_power() -> HallPower:
	return PowerRules.hall_power(self)


func hall_power_per_hour() -> float:
	return PowerRules.hall_power_per_hour(self)


func power_work_problem(work: String) -> String:
	return PowerRules.power_work_problem(self, work)


func order_power_work(work: String) -> String:
	return PowerRules.order_power_work(self, work)


func full_hall_watts() -> float:
	return PowerRules.full_hall_watts(self)


func lower_contract_problem() -> String:
	return PowerRules.lower_contract_problem(self)


func lower_contract() -> String:
	return PowerRules.lower_contract(self)


func end_power_line_problem() -> String:
	return PowerRules.end_power_line_problem(self)


func end_power_line() -> String:
	return PowerRules.end_power_line(self)


# ---------------------------------------------------------------- the server plans: `PlanRules`

func save_plan_problem(build: PcBuild, name: String) -> String:
	return PlanRules.save_plan_problem(self, build, name)


func save_plan(build: PcBuild, name: String) -> String:
	return PlanRules.save_plan(self, build, name)


func rename_plan(plan_id: int, name: String) -> String:
	return PlanRules.rename_plan(self, plan_id, name)


func delete_plan(plan_id: int) -> String:
	return PlanRules.delete_plan(self, plan_id)


func sample_of(plan: ServerPlan) -> Machine:
	return PlanRules.sample_of(self, plan)


func free_places() -> Array[Vector2i]:
	return PlanRules.free_places(self)


func order_copies_problem(plan_id: int, count: int) -> String:
	return PlanRules.order_copies_problem(self, plan_id, count)


func order_copies(plan_id: int, count: int) -> String:
	return PlanRules.order_copies(self, plan_id, count)


func copies_of(plan: ServerPlan) -> Array[Machine]:
	return PlanRules.copies_of(self, plan)


func serve_copies_problem(plan_id: int) -> String:
	return PlanRules.serve_copies_problem(self, plan_id)


func serve_copies(plan_id: int) -> String:
	return PlanRules.serve_copies(self, plan_id)


func stop_copies_problem(plan_id: int) -> String:
	return PlanRules.stop_copies_problem(self, plan_id)


func stop_copies(plan_id: int) -> String:
	return PlanRules.stop_copies(self, plan_id)


# ---------------------------------------------------------------- the shifts of the hall: `ShiftRules`

func shift_problem(rack: int) -> String:
	return ShiftRules.shift_problem(self, rack)


func start_shift(rack: int) -> String:
	return ShiftRules.start_shift(self, rack)


func end_shift(rack: int) -> String:
	return ShiftRules.end_shift(self, rack)


func night_problem(rack: int, name: String, params_b: float, tokens_b: float, recipe: Recipe = null) -> String:
	return ShiftRules.night_problem(self, rack, name, params_b, tokens_b, recipe)


func start_night_training(rack: int, name: String, params_b: float, tokens_b: float, recipe: Recipe = null) -> String:
	return ShiftRules.start_night_training(self, rack, name, params_b, tokens_b, recipe)


func end_night_training(rack: int) -> String:
	return ShiftRules.end_night_training(self, rack)


# ---------------------------------------------------------------- the contracts: `ContractRules`

func offers() -> Array[Contract]:
	return ContractRules.offers(self)


func signed_contracts() -> Array[Contract]:
	return ContractRules.signed_contracts(self)


func find_contract(id: int) -> Contract:
	return ContractRules.find_contract(self, id)


func promised_users() -> int:
	return ContractRules.promised_users(self)


func office_capacity() -> float:
	return ContractRules.office_capacity(self)


func contract_money_per_hour() -> float:
	return ContractRules.contract_money_per_hour(self)


func contract_pay(one: Contract) -> float:
	return ContractRules.contract_pay(self, one)


func sign_problem(id: int) -> String:
	return ContractRules.sign_problem(self, id)


func sign_contract(id: int) -> String:
	return ContractRules.sign_contract(self, id)


func decline_contract(id: int) -> String:
	return ContractRules.decline_contract(self, id)


# ---------------------------------------------------------------- the API: `ApiRules`

func api_problem() -> String:
	return ApiRules.api_problem(self)


func open_api() -> String:
	return ApiRules.open_api(self)


func close_api() -> String:
	return ApiRules.close_api(self)


func set_api_price(value: float) -> String:
	return ApiRules.set_api_price(self, value)


func api_room() -> float:
	return ApiRules.api_room(self)


func api_users() -> float:
	return ApiRules.api_users(self)


func api_money_per_hour() -> float:
	return ApiRules.api_money_per_hour(self)


func api_money_per_day() -> float:
	return ApiRules.api_money_per_day(self)


func api_rooms() -> PackedFloat64Array:
	return ApiRules.api_rooms(self)


# ---------------------------------------------------------------- the bank: `BankRules`

func loan_most() -> float:
	return BankRules.loan_most(self)


func loan_problem(amount: float) -> String:
	return BankRules.loan_problem(self, amount)


func take_loan(amount: float) -> String:
	return BankRules.take_loan(self, amount)


func pay_back_problem() -> String:
	return BankRules.pay_back_problem(self)


func pay_back_loan() -> String:
	return BankRules.pay_back_loan(self)


# ---------------------------------------------------------------- the people: `StaffRules`

func person(job: String) -> Staff.Person:
	return StaffRules.person(self, job)


func applicant(job: String) -> String:
	return StaffRules.applicant(self, job)


func wages_per_hour() -> float:
	return StaffRules.wages_per_hour(self)


func hire_problem(job: String) -> String:
	return StaffRules.hire_problem(self, job)


func applicants(job: String) -> Array[String]:
	return StaffRules.applicants(self, job)


## `key` is one of the applicants. An empty text is the first one.
func hire(job: String, key: String = "") -> String:
	return StaffRules.hire(self, job, key)


## Dollars for each day.
func set_wage(job: String, wage: float) -> String:
	return StaffRules.set_wage(self, job, wage)


func let_go(job: String) -> String:
	return StaffRules.let_go(self, job)


# ---------------------------------------------------------------- the save: `GameSave`

func to_dict() -> Dictionary:
	return GameSave.to_dict(self)


static func from_dict(d: Dictionary, parts: Catalog, shop: ItemCatalog = null,
		lines: LineCatalog = null) -> GameState:
	return GameSave.from_dict(d, parts, shop, lines)
