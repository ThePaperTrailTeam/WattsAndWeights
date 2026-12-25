extends TestCase
## A PC can rent its card to a company, for steady money and with no users.


func test_the_rent_of_one_hour() -> void:
	near(Market.rent(2.0), 2.0 * Market.RENT_PER_TFLOPS_HOUR, 1e-12, "2 TFLOPS")
	equal(Market.rent(0.0), 0.0, "no card")


func test_a_pc_that_rents_out_earns_money() -> void:
	var s: GameState = _state()
	equal(s.rent_problem(1), "", "no problem")
	equal(s.rent_out(1), "", "rent out")
	equal(s.machines[0].job, Machine.Job.RENT, "the job")
	var hour: float = Market.rent(4.4 * 0.3)
	near(s.rent_per_hour(), hour, 1e-12, "the rent")
	near(s.net_per_second(), (hour - s.cost_per_hour) * 2.4, 1e-12, "at once")
	var cash: float = s.cash
	s.step_hour()
	near(s.cash, cash + hour - Market.electricity(275.0), 1e-9, "the cash")
	near(s.ledger.day_total(0, "rent"), hour, 1e-12, "the ledger")
	equal([s.earned, s.income_per_hour, s.users], [0.0, 0.0, 0.0], "nothing from users")
	near(s.net_per_second(), (hour - s.cost_per_hour) * 2.4, 1e-12, "after the hour")


func test_a_hot_pc_earns_less() -> void:
	var s: GameState = _state(800.0)
	equal(s.rent_out(1), "", "rent out")
	var factor: float = RoomPower.speed_factor(s.machines[0].temperature(s.temperature()))
	check(factor < 1.0, "the PC is hot")
	near(s.rent_per_hour(), Market.rent(4.4 * 0.3) * factor, 1e-12, "the rent")


func test_no_power_gives_no_rent() -> void:
	var s: GameState = _state(4000.0)
	equal(s.rent_out(1), "", "rent out")
	var cash: float = s.cash
	s.step_hour()
	check(not s.breaker_on, "tripped")
	equal([s.rent_per_hour(), s.cash], [0.0, cash], "no money")
	equal(s.machines[0].job, Machine.Job.RENT, "the PC keeps its job")


func test_stop_ends_the_rental() -> void:
	var s: GameState = _state()
	s.rent_out(1)
	check(s.rent_problem(1).contains("busy"), "busy")
	check(s.rent_out(1).contains("busy"), "a second rental is refused")
	equal(s.stop(1), "", "stop")
	equal([s.machines[0].job, s.rent_per_hour()], [Machine.Job.IDLE, 0.0], "free")


func test_a_rental_that_is_refused() -> void:
	var s: GameState = _state()
	check(s.rent_out(9).contains("no machine"), "unknown PC")
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.REQUIRED:
		s.inventory.append(type)
		build.place(s.catalog.find(type))
	s.assemble(build, "Bare")
	equal(s.rent_out(2), "Bare has no graphics card to rent out.", "no card")
	s.breaker_on = false
	check(s.rent_out(1).contains("breaker"), "no power")


func test_a_weak_supply_turns_off() -> void:
	var s: GameState = _state(6000.0)
	equal(s.rent_out(1), "", "the command succeeds")
	equal([s.machines[0].job, s.machines[0].is_on], [Machine.Job.IDLE, false], "off")


func test_a_rental_is_in_the_save_data() -> void:
	var s: GameState = _state()
	s.rent_out(1)
	s.step_hour()
	var again: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog, s.internet.plans)
	check(again != null, "it loads with no model")
	s.step_hour()
	again.step_hour()
	equal(again.to_dict(), s.to_dict(), "the same future")


## The job of older saves is a number, so a new job must be the last one.
func test_the_numbers_of_the_jobs() -> void:
	equal([Machine.Job.IDLE, Machine.Job.TRAIN, Machine.Job.SERVE, Machine.Job.RENT],
			[0, 1, 2, 3], "the numbers")


## Users must stay the better choice for a PC that they fill. The card is a GTX 1060.
func test_users_pay_more_than_a_rental() -> void:
	var quality: float = 10.0
	var price: float = Market.fair_price(quality)
	var users: float = minf(Market.target_users(quality, price), Market.capacity(192.0, 0.1))
	check(Market.income(users, price) > Market.rent(4.37 * 0.3), "%.3f and %.3f for each hour" % [
		Market.income(users, price), Market.rent(4.37 * 0.3)])


## One PC with this card.
func _state(card_watts: float = 120.0) -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		var d: Dictionary = {"launch": "2019-01-01", "capacity_w": 5000}
		if type == "gpu":
			d["watts"] = card_watts
		parts.add(TestParts.make(type, d))
	var s: GameState = GameState.create(parts, 1, null, TestLines.unlimited())
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		s.inventory.append(type)
		build.place(parts.find(type))
	equal(s.assemble(build, "Rig"), "", "assemble")
	return s
