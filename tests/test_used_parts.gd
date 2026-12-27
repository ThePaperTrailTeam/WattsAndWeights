extends TestCase
## Tests of the used parts: the id, the adverts, the sale, the test, the return, and the early end of a part.

const PAST: String = "2017-01-31"

var _events: Array[Dictionary] = []


func test_the_file_has_no_error() -> void:
	var book: UsedBook = UsedBook.standard()
	equal(book.errors, PackedStringArray(), "the sellers")
	check(book.sellers.size() >= 4, "enough sellers")
	for one: UsedBook.Seller in book.sellers:
		check(one.adverts.size() >= 5, "%s has enough texts" % one.id)
	check(book.sellers.any(func(one: UsedBook.Seller) -> bool: return one.return_days > 0), "one seller takes parts back")
	for text: String in ['{}', '[1]', '[{"id": "a"}]']:
		check(not UsedBook.from_text(text).errors.is_empty(), text)


func test_the_id_has_all_values() -> void:
	var s: GameState = _state()
	var id: String = UsedPart.make_id("gpu", 40, 1200, 3, true)
	var part: Part = s.catalog.find(id)
	equal([part.id, part.origin_id, part.price, part.used_hours, part.is_bad], [id, "gpu", 40.0, 1200.0, true], "the values")
	check(part.is_used() and not s.catalog.find("gpu").is_used(), "only this one is used")
	equal(s.catalog.find(id), part, "the same part each time")
	check(not s.catalog.of_type("gpu").has(part), "the shop does not sell it as new")
	equal(s.buy_problem(id), "The shop sells only new parts.", "the shop")
	for bad: String in ["used:gpu", "used:none:40:10:1:0", "used:gpu:0:10:1:0", "used:gpu:100:10:1:0", "used:gpu:40:x:1:0",
			"used:gpu:40:10:1:2", "used:gpu:040:10:1:0", "used:gpu:40:99999999:1:0"]:
		equal(s.catalog.find(bad), null, bad)


func test_a_used_part_follows_the_price_of_the_new_one() -> void:
	var s: GameState = _state()
	var part: Part = s.catalog.find(UsedPart.make_id("gpu", 40, 1200, 3, false))
	s.hour = int(PriceCurve.days("2020-01-01", "2021-03-01")) * 24
	PriceCurve.update(s)
	near(part.price, roundf(s.catalog.find("gpu").price * 0.4), 1e-9, "the price")
	check(part.price > 45.0, "cards are rare")


func test_adverts_come_and_go() -> void:
	var s: GameState = _state()
	var seen: Dictionary[String, bool] = {}
	var most: int = 0
	for day: int in 120:
		_hours(s, 24)
		most = maxi(most, s.used().adverts.size())
		for one: UsedShop.Advert in s.used().adverts:
			seen[one.part_id] = true
			check(one.until >= s.hour, "it is open")
			check(s.catalog.find(one.part_id).price < s.catalog.find(s.catalog.find(one.part_id).origin_id).price, "it is cheaper")
	check(seen.size() > 30 and most <= UsedShop.MOST and most >= 3, "adverts: %d, at a time %d" % [seen.size(), most])
	var bad: int = seen.keys().filter(func(id: String) -> bool: return s.catalog.find(id).is_bad).size()
	check(bad > 2 and bad < seen.size() / 2, "bad ones: %d" % bad)


func test_the_same_game_has_the_same_adverts() -> void:
	var ids: Array = []
	for index: int in 2:
		var s: GameState = _state()
		_hours(s, 24 * 30)
		ids.append(s.used().adverts.map(func(one: UsedShop.Advert) -> String: return one.part_id))
	equal(ids[0], ids[1], "the adverts")


func test_the_player_buys_tests_and_gives_back() -> void:
	var s: GameState = _state()
	var id: String = _advert(s, "socket", true)
	s.cash = 10.0
	check(not s.used().buy(s, id).is_empty(), "no cash")
	s.cash = 100.0
	equal(s.used().buy(s, id), "", "the player buys")
	near(s.cash, 60.0, 1e-9, "the price")
	check(s.used().adverts.is_empty() and not s.used().buy(s, id).is_empty(), "there was one piece")
	check(not s.used().test(s, id).is_empty(), "it is on its way")
	_hours(s, 24)
	check(s.inventory.has(id), "it is here")
	check(not s.used().is_known_bad(s.catalog.find(id)), "nobody knows it")
	equal(s.used().test(s, id), "", "the test")
	check(s.used().is_known_bad(s.catalog.find(id)), "now the player knows it")
	near(s.used().value(s, s.catalog.find(id)), 40.0 * s.sell_share() * UsedShop.HONEST_SHARE, 1e-6, "an honest sale")
	equal(s.used().give_back(s, id), "", "the return")
	near(s.cash, 100.0, 2.0, "the money is back")
	check(not s.inventory.has(id) and s.used().tested.is_empty() and s.used().returns.is_empty(), "it is gone")


func test_a_private_seller_takes_nothing_back() -> void:
	var s: GameState = _state()
	var id: String = _advert(s, "private", false)
	s.cash = 100.0
	s.used().buy(s, id)
	_hours(s, 24)
	check(not s.used().give_back(s, id).is_empty(), "no return")
	equal(s.sell_part(id), "", "but a sale works")


func test_a_return_ends_after_some_days() -> void:
	var s: GameState = _state()
	var id: String = _advert(s, "socket", false)
	s.used().buy(s, id)
	_hours(s, 24 * 13)
	check(s.used().returns.has(id), "still open")
	_hours(s, 24 * 2)
	check(not s.used().returns.has(id), "over")


## A bad part dies in some weeks, and a new part of the same kind repairs the PC in the garage.
func test_a_bad_part_dies_in_the_garage() -> void:
	var s: GameState = _state()
	var id: String = UsedPart.make_id("gpu", 40, 1200, 3, true)
	var machine: Machine = _pc(s, id)
	equal(machine.used_parts.size(), 1, "one used part")
	var hours: int = 0
	while machine.dead_part.is_empty() and hours < 24 * 200:
		s.step_hour()
		hours += 1
	equal(machine.dead_part, "gpu", "the dead part counts as a usual one")
	check(not machine.is_on and machine.used_parts.is_empty(), "the PC is off")
	equal(_events.filter(func(event: Dictionary) -> bool: return event["type"] == "used_fault").size(), 1, "one event")
	var again: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog)
	check(again != null and again.machines[0].dead_part == "gpu", "a save keeps it")
	s.cash = 1000.0
	equal(s.buy("gpu"), "", "a new one")
	_hours(s, 24)
	equal(s.swap_part(machine.id), "", "the repair")
	check(machine.is_on, "the PC works again")


func test_a_good_part_lives_much_longer() -> void:
	var days: Array[float] = [0.0, 0.0]
	for is_bad: bool in [false, true]:
		for number: int in 60:
			var s_hours: int = 0
			var id: String = UsedPart.make_id("gpu", 40, 1200, number, is_bad)
			var chance: float = 1.0 / (UsedShop.BAD_DAYS if is_bad else UsedShop.GOOD_DAYS) / 24.0
			while s_hours < 24 * 3000 and FaultBook.used_faults(id, s_hours).randf() >= chance:
				s_hours += 1
			days[int(is_bad)] += s_hours / 24.0 / 60.0
	check(days[1] > 9.0 and days[1] < 26.0, "a bad one: %.0f days" % days[1])
	check(days[0] > 450.0, "a good one: %.0f days" % days[0])


func test_a_save_keeps_the_market() -> void:
	var s: GameState = _state()
	_hours(s, 24 * 30)
	s.cash = 1000.0
	_advert(s, "socket", true)
	var id: String = s.used().adverts[-1].part_id
	s.used().buy(s, id)
	_hours(s, 24)
	s.used().test(s, id)
	_pc(s, UsedPart.make_id("cpu", 50, 100, 900, false))
	var again: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog)
	check(again != null, "it loads")
	equal(again.used().to_dict(), s.used().to_dict(), "the market")
	equal(again.machines[-1].used_parts.size(), 1, "the part in the PC")
	var broken: Dictionary = s.to_dict()
	broken.erase("used")
	check(GameState.from_dict(broken, s.catalog, s.item_catalog) != null, "an old save has no market")


func test_the_page_of_the_shop() -> void:
	var s: GameState = _state()
	s.cash = 1000.0
	var id: String = _advert(s, "socket", true)
	var shop: ShopApp = ShopApp.new()
	shop.size = Vector2(764.0, 560.0)
	shop.bind(s)
	equal(shop.used_button.text, "Used parts (1)", "the key")
	shop.used_button.pressed.emit()
	check(shop.used_page.visible and shop.is_at("used"), "the page")
	equal(shop.used_page.list.ids(), [id], "the list")
	check(shop.used_page.seller_label.text.contains("14 days"), shop.used_page.seller_label.text)
	check(not shop.used_page.price_label.text.contains("soon"), "the page does not tell the state")
	shop.used_page.buy_button.pressed.emit()
	equal(s.orders.size(), 1, "the order")
	check(shop.message_label.text.contains("(used)"), shop.message_label.text)
	shop.open("gpu")
	check(shop.is_at("gpu") and not shop.used_page.visible, "back to the list")
	equal(shop.count_label.text, "1 part", "the number of new cards")
	shop.free()


func test_the_inventory_tests_and_returns() -> void:
	var s: GameState = _state()
	s.cash = 1000.0
	var id: String = _advert(s, "socket", true)
	s.used().buy(s, id)
	_hours(s, 24)
	var app: InventoryApp = InventoryApp.new()
	app.bind(s)
	app.select("free/" + id)
	equal([app.test_button.visible, app.test_button.text], [true, "Test it"], "the test")
	app.test_button.pressed.emit()
	check(app.note_label.text.contains("dies soon"), app.note_label.text)
	check(app.test_button.text.begins_with("Give it back"), app.test_button.text)
	app.test_button.pressed.emit()
	check(not s.inventory.has(id), "it goes back")
	app.free()


# ---------------------------------------------------------------- helpers

func _state() -> GameState:
	var catalog: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		catalog.add(TestParts.make(type, {"launch": PAST, "capacity_w": 900} if type == "psu" else {"launch": PAST}))
	var s: GameState = GameState.create(catalog, 7)
	_events.clear()
	s.happened.connect(func(event: Dictionary) -> void: _events.append(event))
	return s


## Adds an advert for a card at 40 percent.
func _advert(s: GameState, seller: String, is_bad: bool) -> String:
	var one: UsedShop.Advert = UsedShop.Advert.new()
	one.part_id = UsedPart.make_id("gpu", 40, 1200, 500, is_bad)
	one.seller = seller
	one.until = s.hour + 240
	s.used().adverts.append(one)
	return one.part_id


## A PC with this used part.
func _pc(s: GameState, used_id: String) -> Machine:
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		var id: String = used_id if s.catalog.find(used_id).type == type else type
		s.inventory.append(id)
		build.place(s.catalog.find(id))
	equal(s.assemble(build, "PC"), "", "a PC")
	return s.machines[-1]


func _hours(s: GameState, count: int) -> void:
	for hour: int in count:
		s.step_hour()
