class_name UsedShop
extends GameArea
## The market for used parts. A few adverts are open at a time. A used part is cheaper, but it dies sooner, and some of
## them die in the first weeks. A test shows which ones, and one seller takes a part back.
## Its event is `used_fault`: `machine`, `machine_id`, `part`, `has_spare`, and the `hours` of the part before the sale.

const DAY: int = 24
const TYPES: Array[String] = ["gpu", "cpu", "memory", "storage", "motherboard", "psu", "cooler"]
## Of 100 adverts, this many are for a graphics card.
const CARDS: int = 45
## The most adverts at a time, the chance of a new one each day, and the days that an advert stays.
const MOST: int = 7
const CHANCE: float = 0.6
const STAYS: Vector2i = Vector2i(6, 16)
## The first adverts come on this day, so a new player knows the shop first.
const FIRST_DAY: int = 5
## A part comes to the market when it is this old.
const LEAST_AGE: float = 300.0
## The mean number of days until a used part dies, in a PC that is on: a good one and a bad one.
const GOOD_DAYS: float = 700.0
const BAD_DAYS: float = 16.0
## A tested part that dies soon brings this share of the usual money, because you tell the buyer.
const HONEST_SHARE: float = 0.25


class Advert:
	var part_id: String
	var seller: String
	## The number of the text of the seller, and the hour in which the advert goes away.
	var text: int
	var until: int


var adverts: Array[Advert] = []
## The parts that the player tested.
var tested: Array[String] = []
## The hour until which the seller takes a part back, by the id of the part.
var returns: Dictionary[String, int] = {}
var book: UsedBook = UsedBook.standard()
var _number: int = 0


func key() -> String:
	return "used"


func find(part_id: String) -> Advert:
	for one: Advert in adverts:
		if one.part_id == part_id:
			return one
	return null


func step(state: GameState) -> void:
	if state.hour % DAY == 0:
		_new_day(state)
	for machine: Machine in state.machines:
		if machine.is_on and not machine.used_parts.is_empty():
			_step_machine(state, machine)


## The parts of a PC that is on can die in each hour. The numbers come from the part and the hour, not from the game.
func _step_machine(state: GameState, machine: Machine) -> void:
	for part: Part in machine.used_parts:
		var chance: float = state.effect("fault_rate") / (BAD_DAYS if part.is_bad else GOOD_DAYS * _strength(part)) / float(DAY)
		if FaultBook.used_faults(part.id, state.hour).randf() < chance:
			FaultRules._kill(state, machine, part, "used_fault")
			return


## A part with many hours lives half as long as a part with none.
static func _strength(part: Part) -> float:
	return 1.0 - 0.5 * minf(part.used_hours / 30000.0, 1.0)


func _new_day(state: GameState) -> void:
	adverts = adverts.filter(func(one: Advert) -> bool: return one.until > state.hour)
	for id: String in returns.keys():
		if returns[id] <= state.hour:
			returns.erase(id)
	var day: int = state.hour / DAY
	var rng: RandomNumberGenerator = FaultBook.used_adverts(state.rng.seed, day)
	if day < FIRST_DAY or adverts.size() >= MOST or rng.randf() > CHANCE or book.sellers.is_empty():
		return
	var seller: UsedBook.Seller = book.sellers[rng.randi_range(0, book.sellers.size() - 1)]
	var types: Array[String] = seller.types if not seller.types.is_empty() else TYPES
	var type: String = types[rng.randi_range(0, types.size() - 1)]
	if types.has("gpu") and rng.randi_range(1, 100) <= CARDS:
		type = "gpu"
	var date: String = state.iso_date()
	var parts: Array[Part] = state.catalog.of_type(type).filter(
			func(part: Part) -> bool: return PriceCurve.days(part.launch, date) >= LEAST_AGE)
	if parts.is_empty():
		return
	var part: Part = parts[rng.randi_range(0, parts.size() - 1)]
	var hours: float = minf(PriceCurve.days(part.launch, date), 2000.0) * DAY * rng.randf_range(seller.wear.x, seller.wear.y)
	_number += 1
	var one: Advert = Advert.new()
	one.part_id = UsedPart.make_id(part.id, roundi(rng.randf_range(seller.share.x, seller.share.y) * 100.0),
			mini(roundi(hours / 10.0) * 10, UsedPart.MOST_HOURS), _number, rng.randf() < seller.bad)
	one.seller = seller.id
	one.text = rng.randi_range(0, seller.adverts.size() - 1)
	one.until = state.hour + rng.randi_range(STAYS.x, STAYS.y) * DAY
	adverts.append(one)


func buy_problem(state: GameState, part_id: String) -> String:
	if find(part_id) == null:
		return "Somebody else bought it."
	var part: Part = state.catalog.find(part_id)
	var rule: String = state.rules().part_problem(part)
	if not rule.is_empty():
		return rule
	return state._price_text(part.name, part.price) if part.price > state.cash else ""


## The part arrives on the next morning, like a new one.
func buy(state: GameState, part_id: String) -> String:
	var problem: String = buy_problem(state, part_id)
	if not problem.is_empty():
		return problem
	var one: Advert = find(part_id)
	var days: int = book.find(one.seller).return_days
	if days > 0:
		returns[part_id] = state.hour + days * DAY
	adverts.erase(one)
	ShopRules._order(state, part_id)
	return state._done()


## Why the player cannot test this part, or an empty text. The test needs the part on the bench, not in a PC.
func test_problem(state: GameState, part_id: String) -> String:
	if not state.inventory.has(part_id) or not state.catalog.find(part_id).is_used():
		return "You do not own a free used part like this."
	return "You tested it already." if tested.has(part_id) else ""


func test(state: GameState, part_id: String) -> String:
	var problem: String = test_problem(state, part_id)
	if not problem.is_empty():
		return problem
	tested.append(part_id)
	return state._done()


## True if the player knows that this part dies soon.
func is_known_bad(part: Part) -> bool:
	return part.is_bad and tested.has(part.id)


func return_problem(state: GameState, part_id: String) -> String:
	if not state.inventory.has(part_id):
		return "The part must be free."
	return "" if returns.has(part_id) else "This seller takes nothing back."


## The seller pays the price of today.
func give_back(state: GameState, part_id: String) -> String:
	var problem: String = return_problem(state, part_id)
	if not problem.is_empty():
		return problem
	state.inventory.erase(part_id)
	state._pay("parts", state.catalog.find(part_id).price)
	forget(part_id)
	return state._done()


## The money for a free part of the player.
func value(state: GameState, part: Part) -> float:
	return part.price * state.sell_share() * (HONEST_SHARE if is_known_bad(part) else 1.0)


## The part is not with the player any more.
func forget(part_id: String) -> void:
	tested.erase(part_id)
	returns.erase(part_id)


func to_dict() -> Dictionary:
	return {
		"adverts": adverts.map(func(one: Advert) -> Dictionary:
			return {"part": one.part_id, "seller": one.seller, "text": one.text, "until": one.until}),
		"tested": tested.duplicate(), "returns": returns.duplicate(), "number": _number,
	}


func read(data: Dictionary, state: GameState) -> void:
	var reader: SaveReader = SaveReader.new()
	adverts.clear()
	tested.clear()
	returns.clear()
	_number = 0
	if data.is_empty():
		return
	_number = reader.integer(data, "number", 0, GameState.MAX_COUNT)
	for entry: Dictionary in reader.dictionaries(data, "adverts"):
		var one: Advert = Advert.new()
		one.part_id = reader.text(entry, "part")
		one.seller = reader.text(entry, "seller")
		one.text = reader.integer(entry, "text", 0, 1000)
		one.until = reader.integer(entry, "until", 0, GameState.MAX_COUNT)
		var part: Part = state.catalog.find(one.part_id)
		var seller: UsedBook.Seller = book.find(one.seller)
		if part != null and part.is_used() and seller != null and one.text < seller.adverts.size() and find(one.part_id) == null:
			adverts.append(one)
	for id: String in reader.texts(data, "tested"):
		if state.catalog.find(id) != null and not tested.has(id):
			tested.append(id)
	var found: Dictionary = reader.dictionary(data, "returns")
	for id: String in found:
		if state.catalog.find(id) != null:
			returns[id] = reader.integer(found, id, 0, GameState.MAX_COUNT)
