extends TestCase
## The numbers that the player sees before the servers of a rack train at night.

const START: int = 40 * 24 + 10
## The users that one server of the test serves with no heat: 192 GB/s, and a model of 0.1 billion parameters.
const ONE: float = 96.0


func test_the_outlook_is_what_the_racks_do() -> void:
	var s: GameState = _hall(4)
	_serve_all(s)
	s.start_shift(1)
	var team: Array[int] = s.shift_plan.crew(s, 1, 0.1, 20.0)
	var look: ShiftOutlook = ShiftOutlook.of(s, 1, team)
	near(look.day_users, s.office_capacity(), 1e-6, "the day")
	equal([look.night_users, look.trainers], [0.0, 4], "the night")
	equal(ShiftOutlook.of(s).night_users, look.day_users, "with no training, the night is like the day")
	s.start_night_training(1, "Owl", 0.1, 20.0)
	equal(ShiftOutlook.of(s).night_users, 0.0, "the training of now is in it")
	_go_to(s, START + 13)
	near(ShiftOutlook.of(s).day_users, look.day_users, 1e-6, "the same numbers at night")
	near(s.office_capacity(), 0.0, 1e-6, "and the racks serve nobody")
	near(ShiftOutlook.missing_now(s), look.day_users, 1e-6, "all of them are missing")
	_go_to(s, START + 24)
	equal(ShiftOutlook.missing_now(s), 0.0, "not in the day")


func test_a_contract_at_night_gives_a_warning_in_numbers() -> void:
	var s: GameState = _hall(4)
	_serve_all(s)
	s.start_shift(1)
	var team: Array[int] = s.shift_plan.crew(s, 1, 0.1, 20.0)
	equal(ShiftOutlook.warnings(s, 1, team), [], "no contract, no API, no warning")
	_contract(s, 50)
	_contract(s, 60)
	var two: Array[int] = team.slice(0, 2)
	equal(ShiftOutlook.of(s, 1, two).short, [], "two servers hold both")
	var three: ShiftOutlook = ShiftOutlook.of(s, 1, team.slice(0, 3))
	equal(three.short, [s.contracts[1]], "one server holds the first one only")
	near(three.penalty_per_hour(), s.contracts[1].penalty_per_hour(), 1e-9, "its cost")
	equal(ShiftOutlook.last_night(), 7, "72 hours of 11 in a night")
	var text: String = " ".join(ShiftOutlook.warnings(s, 1, team))
	for part: String in ["serve 0 users", "promise 110", "2 contracts", "11 hours", "After 7 hours", "night 7",
			Money.text(s.contracts[0].penalty_per_hour() + s.contracts[1].penalty_per_hour())]:
		check(text.contains(part), "%s in: %s" % [part, text])


## The warning tells the truth: the company leaves in the night that it names.
func test_the_company_leaves_in_the_night_of_the_warning() -> void:
	var s: GameState = _hall(2)
	_serve_all(s)
	_contract(s, 50)
	s.start_shift(1)
	s.start_night_training(1, "Owl", 0.1, 20.0)
	_go_to(s, START + 11 + (ShiftOutlook.last_night() - 1) * 24)
	equal(s.signed_contracts().size(), 1, "before this night")
	_go_to(s, START + 11 + (ShiftOutlook.last_night() - 1) * 24 + ShiftPlan.night_hours())
	equal(s.signed_contracts().size(), 0, "after it")


func test_the_api_at_night() -> void:
	var s: GameState = _hall(4)
	_serve_all(s)
	equal(s.open_api(), "", "the API")
	s.api.reach = s.api_room()
	var full: float = s.api_money_per_day()
	s.start_shift(1)
	var team: Array[int] = s.shift_plan.crew(s, 1, 0.1, 20.0)
	var part: float = 0.0
	var all: float = 0.0
	for hour: int in ApiDesk.DAY:
		all += ApiDesk.curve(hour)
		part += 0.0 if ShiftPlan.is_night(hour) else ApiDesk.curve(hour)
	near(ShiftOutlook.of(s, 1, team).answered(s.api), part / all, 1e-6, "the requests of the day")
	check(" ".join(ShiftOutlook.warnings(s, 1, team)).contains("answers %d percent" % floori(part / all * 100.0)), "the warning")
	s.start_night_training(1, "Owl", 0.1, 20.0)
	near(s.api_money_per_day(), full * part / all, 1e-6, "the money of a day has the night in it")
	var noon: float = s.api_money_per_day()
	_go_to(s, START + 13)
	near(s.api_money_per_day(), noon, 1e-6, "and it is the same at night")


# ---------------------------------------------------------------- the state

func _hall(servers: int) -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type))
	parts.add(TestParts.rack_case())
	var s: GameState = GameState.create(parts, 7, ItemCatalog.new(), TestLines.unlimited())
	s.cash = 1000000.0
	s.hour = START
	s.open_office()
	s.open_hall()
	var model: AiModel = TrainingRules._new_model(s, "Test", 0.1, 1.0)
	model.quality = 60.0
	s.models.append(model)
	s.live_model_id = model.id
	for i: int in servers:
		var build: PcBuild = PcBuild.new()
		for type: String in PcBuild.SLOTS:
			var part: Part = parts.find("case_rack" if type == "case" else type)
			build.place(part)
			s.inventory.append(part.id)
		equal(s.assemble(build, "PC", Site.HALL), "", "a server")
	return s


func _serve_all(s: GameState) -> void:
	for machine: Machine in s.machines:
		equal(s.serve(machine.id), "", "it serves")


func _contract(s: GameState, users: int) -> void:
	var one: Contract = Contract.new()
	one.id = s._take_id()
	one.customer = ContractBook.CUSTOMERS[0]
	one.users = users
	one.quality = 20
	one.start = s.hour
	one.end = s.hour + Contract.TERM_DAYS * 24
	s.contracts.append(one)


func _go_to(s: GameState, hour: int) -> void:
	while s.hour < hour:
		s.step_hour()
