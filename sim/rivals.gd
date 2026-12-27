class_name Rivals
extends GameArea
## The other companies and the market that they share with the player. They decide one time each week, and all of
## their random numbers come from the seed of the game and the week, so a save needs no random stream.
## Events for the player: `rival_war`, `rival_copy`, `rival_letter`, `rival_won`,
## `rival_lost`, `rival_closed`, `partner_end`. Each one has `name` and `cost`, and the letter has `until`.

const WEEK: int = 168
const DAY: int = 24
## The other companies do nothing against a new garage.
const QUIET_DAYS: int = 120
## A company does something against the player with this chance, each time after this many weeks.
const ACTION_WEEKS: int = 4
const ACTION_CHANCE: float = 0.4
## The best quality of the player from which a lawyer takes notice.
const LETTER_QUALITY: float = 45.0
const LETTER_DAYS: int = 7
## A letter costs this many days of profit. A lost case costs `LOST` times as much.
const LETTER_PROFIT_DAYS: float = 3.0
const LEAST_LETTER: float = 200.0
const LOST: float = 2.0
const WIN_CHANCE: float = 0.55
const CASE_TRUST: float = 5.0
const WAR_DAYS: int = 21
const WAR_PRICE: float = 0.92
const COPY_DAYS: int = 30
const COPY_USERS: float = 0.92
## The company that copies.
const GIANT: String = "omnivast"
## A report shows the numbers of one company for some days.
const REPORT_DAYS: int = 60
const LEAST_REPORT: float = 100.0
## The free plan takes a part of the room of the PCs, and gives fame each day.
const FREE_ROOM: float = 0.85
const FREE_FAME: float = 0.35
## The users come this much faster at the fame 100.
const FAME_GROWTH: float = 0.5
## A model that everybody can load gives this much, if it is as good as the usual one of the market.
const OPEN_FAME: float = 10.0
const OPEN_TRUST: float = 6.0
## A model that is this much worse than the usual one interests nobody.
const OPEN_GAP: float = 30.0
## The rivals learn this part of the quality of an open model.
const LEARNED: float = 0.95
const PARTNER_DAYS: int = 90
const PARTNER_PROFIT_DAYS: float = 3.0
const LEAST_PARTNER: float = 200.0
## The newest news that the save keeps.
const MOST_NEWS: int = 60

var list: Array[Rival] = []
## The quality that people know from the market: the mean of all companies that are open.
var usual: float = 0.0
var has_free_plan: bool = false
## The ids of the models of the player that everybody can load.
var opened: Array[int] = []
## The company of the partnership, and its last hour.
var partner_id: String = ""
var partner_until: int = 0
var war_until: int = 0
var copy_until: int = 0
## The company of the letter that waits for an answer, its price, and its last hour.
var letter_from: String = ""
var letter_cost: float = 0.0
var letter_until: int = 0
## The last hour of the report about each company.
var reports: Dictionary[String, int] = {}
## What the companies did, from the oldest to the newest: `hour`, `kind`, `rival`, `name`, and `quality`.
var news: Array[Dictionary] = []

## The factors for `GameState.EFFECTS`. A change of the state changes them at the end of the day.
var _factors: Dictionary[String, float] = {}


func key() -> String:
	return "rivals"


func effect(name: String) -> float:
	return _factors.get(name, 1.0)


func begin(state: GameState) -> void:
	list.clear()
	for company: RivalCatalog.Company in RivalCatalog.standard().all():
		list.append(Rival.create(company))
	# A game from before this area: the companies did their work in the background.
	var best: float = best_quality(state)
	for week: int in range(1, state.hour / WEEK + 1):
		for rival: Rival in list:
			if rival.week(week * 7, 1.0, best * minf(float(week * WEEK) / maxf(state.hour, 1.0), 1.0)) == "closed":
				rival.closed_hour = week * WEEK
	_update(state)


func step(state: GameState) -> void:
	if state.hour % DAY != 0:
		return
	if state.hour % WEEK == 0:
		_week(state)
	if has_free_plan and state.live_model() != null:
		state.standing().add_quietly("fame", FREE_FAME)
	if not letter_from.is_empty() and state.hour >= letter_until:
		_judge(state)
	if not partner_id.is_empty() and state.hour >= partner_until:
		_event(state, "partner_end", find(partner_id))
		partner_id = ""
	_update(state)


## Null if no company has this id.
func find(id: String) -> Rival:
	for rival: Rival in list:
		if rival.company.id == id:
			return rival
	return null


static func best_quality(state: GameState) -> float:
	var best: float = 0.0
	for model: AiModel in state.models:
		best = maxf(best, model.quality)
	return best


## The companies and the player, from the best model to the worst. The player is null.
func table(state: GameState) -> Array:
	var rows: Array = list.duplicate()
	rows.append(null)
	var quality_of: Callable = func(rival: Rival) -> float:
		return state._live_quality() if rival == null else (-1.0 if rival.is_closed else rival.told_quality())
	rows.sort_custom(func(a: Rival, b: Rival) -> bool: return quality_of.call(a) > quality_of.call(b))
	return rows


## True if the model on sale is better than each open company has. The true quality counts, not the told one.
func is_player_best(state: GameState) -> bool:
	var mine: float = state._live_quality()
	return mine > 0.0 and list.all(func(rival: Rival) -> bool: return rival.is_closed or rival.quality < mine)


## The factor of the users from the quality of the live model beside the market.
func market_factor(state: GameState) -> float:
	return 1.0 if state.live_model() == null else Crowd.quality_factor(state._live_quality(), usual, state.hour / DAY)


# ---------------------------------------------------------------- the commands of the player

func set_free_plan(state: GameState, is_on: bool) -> String:
	has_free_plan = is_on
	_update(state)
	return state._done()


func has_report(state: GameState, id: String) -> bool:
	return reports.get(id, 0) > state.hour


func report_cost(state: GameState) -> float:
	return _price(state, 1.0, LEAST_REPORT)


func report_problem(state: GameState, id: String) -> String:
	var rival: Rival = find(id)
	if rival == null or rival.is_closed:
		return "This company is closed."
	if has_report(state, id):
		return "You have a report about this company."
	return _cash_problem(state, "The report", report_cost(state))


func buy_report(state: GameState, id: String) -> String:
	var problem: String = report_problem(state, id)
	if not problem.is_empty():
		return problem
	state._pay("rivals", -report_cost(state))
	reports[id] = state.hour + REPORT_DAYS * DAY
	return state._done()


func open_problem(state: GameState, model_id: int) -> String:
	if state.find_model(model_id) == null:
		return "Select a model that is ready."
	if model_id == state.live_model_id:
		return "This model is on sale. Nobody pays for a thing that is free."
	if opened.has(model_id):
		return "Everybody has this model already."
	return ""


## The fame that a model gives when everybody can load it. An old model is only polite.
func open_fame(model: AiModel) -> float:
	return OPEN_FAME * clampf(1.0 + (model.quality - usual) / OPEN_GAP, 0.05, 1.5)


func open_model(state: GameState, model_id: int) -> String:
	var problem: String = open_problem(state, model_id)
	if not problem.is_empty():
		return problem
	var model: AiModel = state.find_model(model_id)
	var share: float = open_fame(model) / OPEN_FAME
	opened.append(model_id)
	state.standing().add_fame(state, share * OPEN_FAME, "%s is free for everybody." % model.name)
	state.standing().add_trust(state, share * OPEN_TRUST, "%s is free for everybody." % model.name)
	for rival: Rival in list:
		if not rival.is_closed and rival.quality < model.quality * LEARNED:
			rival.quality = model.quality * LEARNED
			rival.params_b = model.params_b
			rival.version += 1
	_update(state)
	return state._done()


func partner_cost(state: GameState, id: String) -> float:
	var half: float = 0.5 if find(id).company.is_friend else 1.0
	return half * _price(state, PARTNER_PROFIT_DAYS, LEAST_PARTNER)


func partner_problem(state: GameState, id: String) -> String:
	var rival: Rival = find(id)
	if rival == null or rival.is_closed:
		return "This company is closed."
	if not partner_id.is_empty():
		return "You have a partner until %s." % GameState.date_of(partner_until)
	if state.live_model() == null:
		return "A partner wants to see a model on sale first."
	if letter_from == id:
		return "Answer the letter of their lawyer first."
	if state.standing().fame < rival.company.needs_fame:
		return "%s wants a partner with the fame %d. You have %d." % [
				rival.company.name, roundi(rival.company.needs_fame), floori(state.standing().fame)]
	if state.standing().trust < rival.company.needs_trust:
		return "%s wants a partner with the trust %d. You have %d." % [
				rival.company.name, roundi(rival.company.needs_trust), floori(state.standing().trust)]
	return _cash_problem(state, "The partnership", partner_cost(state, id))


func start_partnership(state: GameState, id: String) -> String:
	var problem: String = partner_problem(state, id)
	if not problem.is_empty():
		return problem
	state._pay("rivals", -partner_cost(state, id))
	partner_id = id
	partner_until = state.hour + PARTNER_DAYS * DAY
	_write(state, "partner", find(id))
	_update(state)
	return state._done()


func pay_letter_problem(state: GameState) -> String:
	return "No letter waits for an answer." if letter_from.is_empty() else _cash_problem(state, "The agreement", letter_cost)


func pay_letter(state: GameState) -> String:
	var problem: String = pay_letter_problem(state)
	if not problem.is_empty():
		return problem
	state._pay("rivals", -letter_cost)
	letter_from = ""
	return state._done()


# ---------------------------------------------------------------- the week of the companies

func _week(state: GameState) -> void:
	var week: int = state.hour / WEEK
	var best: float = best_quality(state)
	for rival: Rival in list:
		var luck: float = _random(state, "luck %s" % rival.company.id, week)
		var seen: String = rival.week(state.hour / DAY, luck, best)
		if seen.is_empty():
			continue
		_write(state, seen, rival)
		if seen == "closed":
			rival.closed_hour = state.hour
			_share_out(rival)
			_event(state, "rival_closed", rival)
			if partner_id == rival.company.id:
				partner_id = ""
			if letter_from == rival.company.id:
				letter_from = ""
	if state.hour / DAY >= QUIET_DAYS and week % ACTION_WEEKS == 0 and state.live_model() != null \
			and _random(state, "action", week) < ACTION_CHANCE:
		_act(state, _random(state, "which", week))


## The richest company buys the cards of a closed one.
func _share_out(closed: Rival) -> void:
	var rich: Rival = null
	for rival: Rival in list:
		if not rival.is_closed and not rival.company.is_friend and (rich == null or rival.cash > rich.cash):
			rich = rival
	if rich != null:
		rich.tflops += closed.tflops
	closed.tflops = 0.0
	closed.cash = 0.0


## One company does one thing against the player. The cause is always something that the player has.
func _act(state: GameState, luck: float) -> void:
	if luck < 0.34:
		var free: Rival = _first(func(one: Rival) -> bool: return one.company.is_open)
		if free != null:
			war_until = state.hour + WAR_DAYS * DAY
			_event(state, "rival_war", free)
			_write(state, "war", free)
	elif luck < 0.67:
		var giant: Rival = find(GIANT)
		if giant != null and not giant.is_closed and partner_id != GIANT:
			copy_until = state.hour + COPY_DAYS * DAY
			_event(state, "rival_copy", giant)
			_write(state, "copy", giant)
	elif letter_from.is_empty() and best_quality(state) >= LETTER_QUALITY:
		var angry: Array[Rival] = list.filter(func(one: Rival) -> bool:
			return not (one.is_closed or one.company.is_open or one.company.is_friend or one.company.id == partner_id))
		if not angry.is_empty():
			var one: Rival = angry[int(_random(state, "lawyer", state.hour) * float(angry.size()))]
			letter_from = one.company.id
			letter_cost = _price(state, LETTER_PROFIT_DAYS, LEAST_LETTER)
			letter_until = state.hour + LETTER_DAYS * DAY
			_event(state, "rival_letter", one)


## The lawyers write a letter.
func mail(state: GameState, event: Dictionary) -> void:
	if event["type"] == "rival_letter":
		state.mailbox.add("rival_letter", {"name": event["name"], "cost": event["cost"], "until": event["until"]}, state.hour)


## A letter with no payment goes to a judge.
func _judge(state: GameState) -> void:
	var rival: Rival = find(letter_from)
	var is_won: bool = _random(state, "judge", state.hour) < WIN_CHANCE
	var cost: float = 0.0 if is_won else letter_cost * LOST
	if not is_won:
		state._pay("rivals", -cost)
	state.standing().add_trust(state, CASE_TRUST if is_won else -CASE_TRUST,
			"You won against the lawyers of %s." % rival.company.name if is_won
			else "You lost against the lawyers of %s." % rival.company.name)
	letter_from = ""
	state._events.append({"type": "rival_won" if is_won else "rival_lost", "name": rival.company.name, "cost": roundi(cost)})


func _first(fits: Callable) -> Rival:
	for rival: Rival in list:
		if not rival.is_closed and fits.call(rival):
			return rival
	return null


func _event(state: GameState, type: String, rival: Rival) -> void:
	var event: Dictionary = {"type": type, "name": rival.company.name, "cost": roundi(letter_cost)}
	if type == "rival_letter":
		event["until"] = GameState.date_of(letter_until)
	state._events.append(event)


func _write(state: GameState, kind: String, rival: Rival) -> void:
	news.append({
		"hour": state.hour, "kind": kind, "rival": rival.company.id, "name": rival.model_name(),
		"quality": roundi(rival.told_quality()),
	})
	if news.size() > MOST_NEWS:
		news.pop_front()


## The dollars for some days of profit, in round numbers.
static func _price(state: GameState, days: float, least: float) -> float:
	return snappedf(maxf(state.daily_profit() * days, least), 10.0)


static func _cash_problem(state: GameState, name: String, cost: float) -> String:
	return "" if state.cash >= cost else state._price_text(name, cost)


static func _random(state: GameState, words: String, number: int) -> float:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("rivals %d %s %d" % [state.rng.seed, words, number])
	return rng.randf()


# ---------------------------------------------------------------- the effects

func _count_usual() -> void:
	var sum: float = 0.0
	var count: int = 0
	for rival: Rival in list:
		if not rival.is_closed and rival.quality > 0.0:
			sum += rival.quality
			count += 1
	usual = sum / float(count) if count > 0 else 0.0


func _update(state: GameState) -> void:
	_count_usual()
	var fair: float = 0.0 if state.live_model() == null else Market.fair_price(state._live_quality())
	_factors.clear()
	var here: Standing = state.standing()
	var market: float = market_factor(state)
	_factors["users_wanted"] = Crowd.wanted(state.price / fair if fair > 0.0 else 1.0, market, here.trust, here.fame)
	_factors["api_demand"] = market
	if here.fame != Standing.START_FAME:
		_factors["user_growth"] = 1.0 + FAME_GROWTH * (here.fame - Standing.START_FAME) / (100.0 - Standing.START_FAME)
	if has_free_plan:
		_factors["serve_users"] = FREE_ROOM
	if war_until > state.hour:
		_factors["fair_price"] = WAR_PRICE
	if copy_until > state.hour:
		_factors["users_wanted"] *= COPY_USERS
	if not partner_id.is_empty():
		var company: RivalCatalog.Company = find(partner_id).company
		_factors[company.gift_key] = effect(company.gift_key) * company.gift


# ---------------------------------------------------------------- the save

func to_dict() -> Dictionary:
	var companies: Array = []
	for rival: Rival in list:
		companies.append(rival.to_dict())
	return {
		"companies": companies, "free_plan": has_free_plan, "opened": opened.duplicate(),
		"partner": partner_id, "partner_until": partner_until, "war_until": war_until, "copy_until": copy_until,
		"letter": letter_from, "letter_cost": letter_cost, "letter_until": letter_until,
		"reports": reports.duplicate(), "news": news.duplicate(true), "factors": _factors.duplicate(),
	}


## A damaged entry gives new companies, and the game goes on.
func read(data: Dictionary, state: GameState) -> void:
	begin(state)
	if data.is_empty():
		return
	var reader: SaveReader = SaveReader.new()
	var found: Rivals = Rivals.new()
	var entries: Array[Dictionary] = reader.dictionaries(data, "companies")
	for rival: Rival in list:
		var made: Rival = Rival.create(rival.company)
		for entry: Dictionary in entries:
			if entry.get("id") == rival.company.id:
				made.read(entry, reader)
		found.list.append(made)
	found.has_free_plan = reader.flag(data, "free_plan")
	for id: int in reader.integers(data, "opened", 1, 1 << 40):
		found.opened.append(id)
	const LAST: int = 1 << 40
	found.partner_id = reader.text(data, "partner")
	found.partner_until = reader.integer(data, "partner_until", 0, LAST)
	found.war_until = reader.integer(data, "war_until", 0, LAST)
	found.copy_until = reader.integer(data, "copy_until", 0, LAST)
	found.letter_from = reader.text(data, "letter")
	found.letter_cost = reader.number(data, "letter_cost", 0.0, GameState.MAX_MONEY)
	found.letter_until = reader.integer(data, "letter_until", 0, LAST)
	var dates: Dictionary = reader.dictionary(data, "reports")
	for id: Variant in dates:
		if id is String:
			found.reports[id] = reader.integer(dates, id, 0, LAST)
	for entry: Dictionary in reader.dictionaries(data, "news"):
		found.news.append({
			"hour": reader.integer(entry, "hour", 0, state.hour), "kind": reader.text(entry, "kind"),
			"rival": reader.text(entry, "rival"), "name": reader.text(entry, "name"),
			"quality": reader.integer(entry, "quality", 0, 1000),
		})
	var factors: Dictionary = reader.dictionary(data, "factors")
	for name: String in GameState.EFFECTS:
		if factors.has(name):
			found._factors[name] = reader.number(factors, name, 0.0, 100.0)
	for id: String in [found.partner_id, found.letter_from]:
		if not id.is_empty() and found.find(id) == null:
			reader.ok = false
	if not reader.ok:
		return
	for name: String in ["list", "has_free_plan", "opened", "partner_id", "partner_until", "war_until", "copy_until",
			"letter_from", "letter_cost", "letter_until", "reports", "news", "_factors"]:
		set(name, found.get(name))
	_count_usual()
