extends TestCase

const PAST: String = "2019-01-01"


func test_a_new_ledger_is_empty() -> void:
	var l: Ledger = Ledger.new()
	equal(l.days(), PackedInt32Array(), "no day")
	equal(l.day_total(0, "income"), 0.0, "no money")


func test_amounts_of_one_day_and_kind_add_up() -> void:
	var l: Ledger = Ledger.new()
	l.add(3, "income", 1.5)
	l.add(3, "income", 2.0)
	l.add(3, "electricity", -0.25)
	l.add(4, "income", 7.0)
	equal(l.day_total(3, "income"), 3.5, "income of day 3")
	equal(l.day_total(3, "electricity"), -0.25, "a cost is negative")
	equal(l.day_total(3, "parts"), 0.0, "a kind with no entry")
	equal(l.day_total(4, "income"), 7.0, "income of day 4")
	equal(l.days(), PackedInt32Array([3, 4]), "both days")


func test_it_keeps_90_days() -> void:
	var l: Ledger = Ledger.new()
	for day: int in 100:
		l.add(day, "income", 1.0)
	equal(l.days().size(), 90, "90 days")
	equal(l.days()[0], 10, "the oldest day")
	equal(l.days()[-1], 99, "the newest day")
	equal(l.day_total(9, "income"), 0.0, "an old day is gone")
	l.add(150, "income", 1.0)
	equal(l.days()[0], 61, "a long time with no entry also removes days")


## The game can have a day with no money at all.
func test_a_day_with_no_money_is_also_a_day() -> void:
	var s: GameState = _state()
	_steps(s, 48)
	equal(s.ledger.days(), PackedInt32Array([0, 1]), "two days")


func test_the_ledger_agrees_with_the_cash() -> void:
	var s: GameState = _state()
	_make_machine(s)
	_make_machine(s)
	equal(s.start_training(s.machines[0].id, "Tiny", 0.1, 1.0), "", "train")
	while s.models.is_empty():
		s.step_hour()
	s.release(s.models[0].id)
	s.serve(s.machines[0].id)
	s.buy("gpu")
	_steps(s, 24 * 5)
	equal(s.sell_part("gpu"), "", "sell a part")
	equal(s.sell_machine(s.machines[1].id), "", "sell a machine")
	_steps(s, 24 * 30 - s.hour)
	equal(s.hour, 24 * 30, "30 days")
	var sums: Dictionary[String, float] = {}
	var all: float = 0.0
	for day: int in s.ledger.days():
		for kind: String in Ledger.KINDS:
			sums[kind] = sums.get(kind, 0.0) + s.ledger.day_total(day, kind)
			all += s.ledger.day_total(day, kind)
	near(all, s.cash - 5000.0, 0.01, "all entries together")
	near(sums["income"], s.earned, 0.01, "income")
	near(sums["parts"], -1700.0, 0.01, "17 parts of 100 dollars")
	near(sums["sales"], 540.0, 0.01, "60 percent of a part and of a machine")
	check(sums["electricity"] < 0.0, "electricity is a cost")
	equal(sums["items"], 0.0, "no items yet")


func test_an_entry_belongs_to_the_day_of_its_hour() -> void:
	var s: GameState = _state()
	_make_machine(s)
	s.hour = 24 * 3 + 23
	s.buy("gpu")
	s.step_hour()
	near(s.ledger.day_total(3, "electricity"), -s.cost_per_hour, 0.000001, "the last hour")
	equal(s.ledger.day_total(3, "parts"), -100.0, "bought before midnight")
	equal(s.ledger.day_total(4, "electricity"), 0.0, "nothing on the new day")
	s.buy("gpu")
	equal(s.ledger.day_total(4, "parts"), -100.0, "bought after midnight")


func test_a_refused_purchase_has_no_entry() -> void:
	var s: GameState = _state()
	s.cash = 10.0
	check(s.buy("gpu") != "", "refused")
	equal(s.ledger.days().size(), 0, "no entry")


func _state() -> GameState:
	var c: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		c.add(TestParts.make(type, {"launch": PAST}))
	var s: GameState = GameState.create(c, 7, null, TestLines.unlimited())
	s.cash = 5000.0
	return s


func _steps(s: GameState, count: int) -> void:
	for i: int in count:
		s.step_hour()


## Buys the parts, waits for them, and makes a machine.
func _make_machine(s: GameState) -> void:
	var b: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		equal(s.buy(type), "", "buy " + type)
		b.place(s.catalog.find(type))
	_steps(s, s.next_delivery_hour() - s.hour)
	equal(s.assemble(b, "Rig"), "", "assemble")
