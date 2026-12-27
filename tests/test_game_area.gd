extends TestCase
## The common form of the areas, with a small area that exists only here.

## The price of one cup is 2 dollars, and the stand sells one cup each hour.
class Stand extends GameArea:
	var cups: int = 3

	func step(state: GameState) -> void:
		var money: float = profit_per_hour(state)
		if cups == 0:
			return
		cups -= 1
		state._pay("api", money)
		if cups == 0:
			state._events.append({"type": "stand_empty", "money": roundi(money)})

	func profit_per_hour(_state: GameState) -> float:
		return 2.0 if cups > 0 else 0.0

	func mail(state: GameState, event: Dictionary) -> void:
		if event["type"] == "stand_empty":
			state.mailbox.add("cash_low", {"cash": event["money"]}, state.hour)


func test_an_area_has_its_place_in_the_hour() -> void:
	var with: GameState = _state()
	var without: GameState = _state()
	without.areas.clear()
	with.step_hour()
	without.step_hour()
	equal(with.areas[0].cups, 2, "one cup is sold")
	equal(with.cash - without.cash, 2.0, "the money of one cup")
	equal(with.ledger.day_total(0, "api"), 2.0, "the ledger has it")


func test_an_area_is_in_the_profit() -> void:
	var s: GameState = _state()
	var before: float = s.net_per_hour()
	s.areas.append(Stand.new())
	equal(s.net_per_hour() - before, 2.0, "the hour of now")
	var without: GameState = _state()
	s.areas = [Stand.new()]
	without.areas.clear()
	for i: int in 24:
		s.step_hour()
		without.step_hour()
	near(s.daily_profit() - without.daily_profit(), 6.0 / GameState.PROFIT_DAYS, 0.0001, "three cups of the first day")


func test_an_area_has_events_and_mails() -> void:
	var s: GameState = _state()
	var seen: Array[Dictionary] = []
	s.happened.connect(func(event: Dictionary) -> void: seen.append(event))
	for i: int in 3:
		s.step_hour()
	equal(seen.filter(func(event: Dictionary) -> bool: return event["type"] == "stand_empty"),
			[{"type": "stand_empty", "money": 2, "hour": 3}], "one event")
	equal(s.mailbox.mails()[-1]["key"], "cash_low", "one mail")


func _state() -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type))
	var s: GameState = GameState.create(parts, 7, ItemCatalog.new(), TestLines.unlimited())
	s.areas = [Stand.new()]
	return s
