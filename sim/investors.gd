class_name Investors
extends GameArea
## The owners of the company. An investor pays for new shares, so the part of each older owner gets smaller. The
## money is `capital` and no income. Each month, the company pays a part of its profit to the owners. The part of
## the player stays in the company, and the parts of the others are `shares` in the ledger.
## Each investor wants one thing until a date. After the second missed date, an owner of less than a half of the
## company loses it: the board votes.
## Events: `share_offer` with `name`, `cash`, `percent`, and `until`; `share_goal` and `share_missed` with `name`;
## `share_paid` with `cost`; `board_vote` with `name`.

const DAY: int = 24
const MONTH: int = 720
## The investors look at the company at this hour.
const HOUR: int = 9
const OFFER_DAYS: int = 21
## The days before the same investor writes again, and the days between two investors.
const AGAIN_DAYS: int = 120
const QUIET_DAYS: int = 30
## The worth of a company is its things and its cash, plus the profit of this many days.
const WORTH_DAYS: float = 150.0
## The part of the profit that the company pays to its owners.
const PAYOUT: float = 0.5
## An investor sells a share back for this many times its worth.
const BACK: float = 1.25
## The days that the investors add after the first missed date.
const MORE_DAYS: int = 60
const CONTROL: float = 0.5
## The hard investor pays the debt of the company this many times.
const RESCUE_DEBTS: float = 1.5
## A company can ask for no less than this trust, and for no more than this one.
const TRUST_GOAL: float = 60.0
const MISS_TRUST: float = 4.0
const GOAL_FAME: float = 4.0
## A model gets no better than this, so nobody asks for more.
const MOST_QUALITY: float = 95.0


class Share:
	## The id of an investor.
	var id: String
	## The part of the company, from 0 to 1.
	var part: float
	var paid: float
	## The value that the investor wants, and the hour of the date. 0 after the goal is done.
	var goal: float
	var until: int
	var missed: int


var book: InvestorBook = InvestorBook.standard()
## The other owners, in the order in which they came.
var shares: Array[Share] = []
## The investor whose offer is open, or an empty text. The offer has a fixed sum until its end.
var offer_id: String = ""
var offer_cash: float = 0.0
var offer_until: int = 0
## The hour from which an investor can write again. An investor that sold its shares does not come back.
var again: Dictionary[String, int] = {}
var gone: Array[String] = []
var next_hour: int = 0
## The hour in which the board took the company from the player, or 0.
var voted_out: int = 0


func key() -> String:
	return "investors"


## True after the first offer. The player knows of the investors from then on.
func is_known() -> bool:
	return not (offer_id.is_empty() and shares.is_empty() and again.is_empty())


## The part of the company that belongs to the player.
func own_part() -> float:
	var others: float = 0.0
	for one: Share in shares:
		others += one.part
	return 1.0 - others


func has_control() -> bool:
	return own_part() >= CONTROL


func share_of(id: String) -> Share:
	for one: Share in shares:
		if one.id == id:
			return one
	return null


## What the company is worth: its cash and its parts, less its debt, and the profit of some months. Never below zero.
static func worth(state: GameState) -> float:
	var sum: float = state.cash - state.bank.debt
	for id: String in state.inventory:
		sum += _resale(state.catalog.find(id))
	for machine: Machine in state.machines:
		for part: Part in machine.build.all_parts():
			sum += _resale(part)
	return maxf(sum + maxf(state.daily_profit(), 0.0) * WORTH_DAYS, 0.0)


static func _resale(part: Part) -> float:
	return 0.0 if part == null else part.price * GameState.SELL_SHARE


func effect(key_name: String) -> float:
	var product: float = 1.0
	for one: Share in shares:
		var investor: InvestorBook.Investor = book.find(one.id)
		if investor.effect == key_name:
			product *= investor.by
	return product


func step(state: GameState) -> void:
	if state.hour % DAY != HOUR or voted_out > 0:
		return
	if not offer_id.is_empty() and state.hour >= offer_until:
		_end_offer(state)
	if offer_id.is_empty() and state.hour >= next_hour:
		_make_offer(state)
	for one: Share in shares.duplicate():
		_check(state, one)
		if voted_out > 0:
			return
	if state.hour % MONTH == HOUR:
		_pay_owners(state)


# ---------------------------------------------------------------- the offers

func _make_offer(state: GameState) -> void:
	for one: InvestorBook.Investor in book.investors:
		if one.writes != "profit" or share_of(one.id) != null or gone.has(one.id) or state.hour < again.get(one.id, 0):
			continue
		if state.find_site(one.place) == null or state.daily_profit() < one.least_profit:
			continue
		# For the part `s` of the new company, they pay s / (1 - s) of the old one.
		_open_offer(state, one, worth(state) * one.times * one.share / (1.0 - one.share), state.hour + OFFER_DAYS * DAY)
		return


## A company below zero gets a hard offer that pays the debt, if no other offer is open. A garage gets none.
func offer_rescue(state: GameState, until: int) -> void:
	if not offer_id.is_empty() or not state.has_office():
		return
	for one: InvestorBook.Investor in book.investors:
		if one.writes == "rescue" and share_of(one.id) == null:
			_open_offer(state, one, RESCUE_DEBTS * -state.cash + worth(state) * one.times * one.share, until)
			return


func _open_offer(state: GameState, one: InvestorBook.Investor, amount: float, until: int) -> void:
	offer_id = one.id
	offer_cash = _round(amount)
	offer_until = until
	state._events.append({"type": "share_offer", "investor": one.id, "name": one.name, "cash": roundi(offer_cash),
			"percent": roundi(one.share * 100.0), "until": GameState.date_of(until)})


## Two digits, and then zeros. An investor does not write 13,482 dollars.
static func _round(amount: float) -> float:
	if amount < 100.0:
		return 100.0
	var size: float = pow(10.0, floorf(log(amount) / log(10.0)) - 1.0)
	return roundf(amount / size) * size


func _end_offer(state: GameState) -> void:
	again[offer_id] = state.hour + AGAIN_DAYS * DAY
	next_hour = state.hour + QUIET_DAYS * DAY
	offer_id = ""
	offer_cash = 0.0
	offer_until = 0


func offer_problem(_state: GameState) -> String:
	return "Nobody wants to buy a part of the company now." if offer_id.is_empty() else ""


## The part that the player has after the signature.
func part_after() -> float:
	return own_part() if offer_id.is_empty() else own_part() * (1.0 - book.find(offer_id).share)


func sign_offer(state: GameState) -> String:
	var problem: String = offer_problem(state)
	if not problem.is_empty():
		return problem
	var investor: InvestorBook.Investor = book.find(offer_id)
	var made: Share = _add_owner(investor)
	made.paid = offer_cash
	made.goal = goal_of(state, investor)
	made.until = state.hour + investor.days * DAY
	state._pay("capital", offer_cash)
	_end_offer(state)
	_read_runs(state)
	return state._done()


## The part of each older owner gets smaller.
func _add_owner(investor: InvestorBook.Investor) -> Share:
	for one: Share in shares:
		one.part *= 1.0 - investor.share
	var made: Share = Share.new()
	made.id = investor.id
	made.part = investor.share
	shares.append(made)
	return made


## A person of the story gets a part for work and not for money, and asks for nothing.
func add_partner(id: String) -> void:
	if share_of(id) == null:
		_add_owner(book.find(id))


func refuse_offer(state: GameState) -> String:
	var problem: String = offer_problem(state)
	if not problem.is_empty():
		return problem
	_end_offer(state)
	return state._done()


## The value that this investor asks for if the player signs now.
static func goal_of(state: GameState, investor: InvestorBook.Investor) -> float:
	match investor.goal:
		"profit":
			return _round(maxf(state.daily_profit(), investor.least_profit) * investor.factor)
		"quality":
			return minf(ceilf(maxf(value_of(state, "quality"), 10.0) * investor.factor), MOST_QUALITY)
	return TRUST_GOAL


## The value of the company that a goal asks for.
static func value_of(state: GameState, goal: String) -> float:
	match goal:
		"profit":
			return state.daily_profit()
		"quality":
			return Goals._best_quality(state)
	return roundf(state.standing().trust)


# ---------------------------------------------------------------- the goals

func _check(state: GameState, one: Share) -> void:
	if one.until == 0:
		return
	var investor: InvestorBook.Investor = book.find(one.id)
	# The trust must be there on the date. The other goals count on the day on which the company reaches them.
	var is_there: bool = value_of(state, investor.goal) >= one.goal
	if is_there and (investor.goal != "trust" or state.hour >= one.until):
		one.until = 0
		state.standing().add_fame(state, GOAL_FAME, "%s is happy with you." % investor.name)
		state._events.append({"type": "share_goal", "investor": one.id, "name": investor.name})
	elif state.hour >= one.until:
		one.missed += 1
		if one.missed > 1 and not has_control():
			voted_out = state.hour
			state._events.append({"type": "board_vote", "investor": one.id, "name": investor.name})
			return
		one.until = state.hour + MORE_DAYS * DAY
		state.standing().add_trust(state, -MISS_TRUST, "%s expected more." % investor.name)
		state._events.append({"type": "share_missed", "investor": one.id, "name": investor.name,
				"until": GameState.date_of(one.until), "has_control": has_control()})


# ---------------------------------------------------------------- the money

## What the other owners get in one month at the profit of now.
func payout(state: GameState) -> float:
	return maxf(state.daily_profit(), 0.0) * float(MONTH / DAY) * PAYOUT * (1.0 - own_part())


func _pay_owners(state: GameState) -> void:
	var cost: float = minf(payout(state), maxf(state.cash, 0.0))
	if cost > 0.0:
		state._pay("shares", -cost)
		state._events.append({"type": "share_paid", "cost": roundi(cost)})


## What this investor wants for all of its shares.
func back_price(state: GameState, id: String) -> float:
	var one: Share = share_of(id)
	return 0.0 if one == null else _round(maxf(worth(state) * one.part, one.paid) * BACK)


func back_problem(state: GameState, id: String) -> String:
	if share_of(id) == null:
		return "This investor has no part of the company."
	if book.find(id).writes == "story":
		return "%s does not sell. You did not really want to ask." % book.find(id).name
	var price: float = back_price(state, id)
	return "" if state.cash >= price else state._price_text("This part of the company", price)


## The company buys the shares and burns them, so the part of each other owner grows.
func buy_back(state: GameState, id: String) -> String:
	var problem: String = back_problem(state, id)
	if not problem.is_empty():
		return problem
	var one: Share = share_of(id)
	state._pay("capital", -back_price(state, id))
	shares.erase(one)
	gone.append(id)
	for other: Share in shares:
		other.part /= 1.0 - one.part
	_read_runs(state)
	return state._done()


static func _read_runs(state: GameState) -> void:
	for run: TrainingRun in state.runs:
		TrainingRules._read_run(state, run)


# ---------------------------------------------------------------- the mail and the save

func mail(state: GameState, event: Dictionary) -> void:
	match event["type"]:
		"share_offer":
			state.mailbox.add("share_offer_" + event["investor"],
					{"cash": event["cash"], "percent": event["percent"], "until": event["until"]}, state.hour)
		"share_goal":
			state.mailbox.add("share_goal", {"name": event["name"]}, state.hour)
		"share_missed":
			state.mailbox.add("share_missed" if event["has_control"] else "share_warning",
					{"name": event["name"], "until": event["until"]}, state.hour)
		"board_vote":
			state.mailbox.add("board_vote", {"name": event["name"]}, state.hour)


func to_dict() -> Dictionary:
	var list: Array = []
	for one: Share in shares:
		list.append({"id": one.id, "part": one.part, "paid": one.paid, "goal": one.goal, "until": one.until, "missed": one.missed})
	return {"shares": list, "offer": offer_id, "cash": offer_cash, "until": offer_until, "again": again.duplicate(),
			"gone": gone.duplicate(), "next": next_hour, "voted_out": voted_out}


func read(data: Dictionary, state: GameState) -> void:
	if data.is_empty():
		return
	var reader: SaveReader = SaveReader.new()
	var latest: int = state.hour + 1000 * DAY
	var others: float = 0.0
	for entry: Dictionary in reader.dictionaries(data, "shares"):
		var from: SaveReader = SaveReader.new()
		var one: Share = Share.new()
		one.id = from.text(entry, "id")
		one.part = from.number(entry, "part", 0.0, 1.0)
		one.paid = from.number(entry, "paid", 0.0, GameState.MAX_MONEY)
		one.goal = from.number(entry, "goal", 0.0, GameState.MAX_MONEY)
		one.until = from.integer(entry, "until", 0, latest)
		one.missed = from.integer(entry, "missed", 0, GameState.MAX_COUNT)
		if from.ok and book.find(one.id) != null and share_of(one.id) == null and others + one.part < 1.0:
			others += one.part
			shares.append(one)
	for id: String in reader.texts(data, "gone"):
		if book.find(id) != null and share_of(id) == null:
			gone.append(id)
	var waits: Dictionary = reader.dictionary(data, "again")
	for id: Variant in waits:
		if id is String and book.find(id) != null:
			again[id] = reader.integer(waits, id, 0, latest)
	next_hour = reader.integer(data, "next", 0, latest)
	voted_out = reader.integer(data, "voted_out", 0, state.hour)
	var open: SaveReader = SaveReader.new()
	var id: String = open.text(data, "offer")
	var sum: float = open.number(data, "cash", 0.0, GameState.MAX_MONEY)
	var until: int = open.integer(data, "until", 0, latest)
	if open.ok and book.find(id) != null and share_of(id) == null:
		offer_id = id
		offer_cash = sum
		offer_until = until
