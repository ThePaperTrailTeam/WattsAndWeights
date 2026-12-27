extends TestCase
## The common form of the areas, with a small area that exists only here.

## The price of one cup is 2 dollars, and the stand sells one cup each hour.
class Stand extends GameArea:
	var cups: int = 3

	func key() -> String:
		return "test_stand"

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

	func to_dict() -> Dictionary:
		return {"cups": cups}

	func read(data: Dictionary, _state: GameState) -> void:
		var value: Variant = data.get("cups")
		if value is int and value >= 0:
			cups = value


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


func test_an_area_has_its_part_of_the_save() -> void:
	var s: GameState = _state()
	s.step_hour()
	var d: Dictionary = s.to_dict()
	equal(d["test_stand"], {"cups": 2}, "its key")
	var loaded: GameState = _load(d, s)
	equal(loaded.areas[0].cups, 2, "the cups come back")
	equal(loaded.to_dict(), d, "the same save")


func test_a_save_with_no_data_of_an_area_loads() -> void:
	var s: GameState = _state()
	for data: Variant in [null, 7, {}, {"cups": "many"}, {"cups": -1}]:
		var d: Dictionary = s.to_dict()
		if data == null:
			d.erase("test_stand")
		else:
			d["test_stand"] = data
		var loaded: GameState = _load(d, s)
		equal(loaded.areas[0].cups, 3, "a new area with %s" % [data])


## A key of an area must not replace a value of the game.
func test_each_area_has_its_own_key() -> void:
	var s: GameState = _state()
	s.areas.clear()
	var keys: Array = s.to_dict().keys()
	for area: GameArea in GameArea.all():
		check(not area.key().is_empty() and not keys.has(area.key()), "the key %s" % area.key())
		keys.append(area.key())


func test_a_state_is_freed() -> void:
	var s: GameState = _state()
	s.open_office()
	s.open_hall()
	for i: int in 30:
		s.step_hour()
	var loaded: GameState = _load(s.to_dict(), s)
	loaded.step_hour()
	var old: WeakRef = weakref(s)
	var of_load: WeakRef = weakref(loaded)
	var area: WeakRef = weakref(s.areas[0])
	s = null
	loaded = null
	check(old.get_ref() == null, "the state is freed")
	check(of_load.get_ref() == null, "the loaded state is freed")
	check(area.get_ref() == null, "its area is freed")


func _state() -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type))
	var s: GameState = GameState.create(parts, 7, ItemCatalog.new(), TestLines.unlimited())
	s.areas = [Stand.new()]
	return s


## The game does not know the area of this test, so the area reads its data here.
func _load(d: Dictionary, of: GameState) -> GameState:
	var s: GameState = GameState.from_dict(d, of.catalog, of.item_catalog, of.internet.plans)
	check(s != null, "the save loads")
	s.areas = [Stand.new()]
	GameSave._read_areas(s, d)
	return s
