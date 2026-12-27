extends TestCase
## Tests of the program for the bank, and of the loan on the other screens.

const SAVES: String = "user://test_bank_app"
const DAY_40: int = 40 * 24

var _answers: Array[Callable] = []
var _questions: PackedStringArray = PackedStringArray()


func test_the_program_comes_with_the_letter_of_the_bank() -> void:
	var main: Main = (load("res://ui/main.tscn") as PackedScene).instantiate() as Main
	main.catalog = Catalog.new()
	main.deck = TextDeck.from_text("{}")
	main.save_folder = SAVES
	main.starts_at_door = false
	main.start()
	main.state.open_office()
	main.state.open_hall()
	main.advance(0.0)
	var scene: ComputerScene = main.scenes["computer"] as ComputerScene
	scene.refresh()
	check(not scene.desktop.icons["bank"].visible, "not before the letter")
	BankRules._offer_loan(main.state)
	scene.refresh()
	check(scene.desktop.icons["bank"].visible, "with the letter")
	main.free()
	remove_folder(SAVES)


func test_the_full_cost_shows_before_the_player_signs() -> void:
	var s: GameState = _state(3000.0)
	var app: BankApp = _app(s)
	equal(app.amount_label.text, Money.text(Bank.MOST), "the most")
	check(app._steps[1].disabled and not app._steps[0].disabled, "only less is possible")
	app._steps[0].pressed.emit()
	var amount: float = Bank.MOST - Bank.STEP
	var offer: Bank.Offer = Bank.offer(amount, s.hour)
	equal(app.values.map(func(label: Label) -> String: return label.text), [UiKit.money(offer.payment),
			GameState.date_of(offer.first_due), GameState.date_of(offer.last_due), UiKit.money(offer.interest),
			UiKit.money(amount + offer.interest)], "the values")
	app.sign_button.pressed.emit()
	check(not s.bank.has_loan(), "a question first")
	for part: String in [Money.text(amount), UiKit.money(offer.payment), UiKit.money(offer.interest), UiKit.money(amount + offer.interest)]:
		check(_questions[0].contains(part), "%s in: %s" % [part, _questions[0]])
	_answers[0].call(1)
	check(not s.bank.has_loan(), "the player said no")
	app.sign_button.pressed.emit()
	_answers[1].call(0)
	equal(s.bank.debt, amount, "the loan")
	check(app.back_button.visible and not app.sign_button.visible and not app.amount_line.visible, "the other form")
	equal(app.values[0].text, UiKit.money(amount), "the debt")
	app.free()


func test_the_profit_limits_the_amount_on_the_screen() -> void:
	var s: GameState = _state(0.0)
	var app: BankApp = _app(s)
	check(app.sign_button.disabled and app._steps[0].disabled and app._steps[1].disabled, "nothing is possible")
	check(app.hint_label.text.contains("too little"), app.hint_label.text)
	_earn(s, 500.0)
	s.hour += 1
	app.refresh()
	equal([app.amount(), app.sign_button.disabled], [s.loan_most(), false], "a small loan")
	check(app.hint_label.text.contains(Money.text(s.loan_most())), app.hint_label.text)
	app.free()


func test_the_player_pays_back_on_the_screen() -> void:
	var s: GameState = _state(3000.0)
	s.take_loan(50000.0)
	s.cash = 100.0
	var app: BankApp = _app(s)
	check(app.back_button.disabled and app.hint_label.text.contains("more"), app.hint_label.text)
	s.cash = 90000.0
	app.refresh()
	check(not app.back_button.disabled and app.hint_label.text.contains("saves"), app.hint_label.text)
	app.back_button.pressed.emit()
	_answers[0].call(0)
	check(not s.bank.has_loan() and app.sign_button.visible, "no loan")
	app.free()


func test_a_missed_payment_shows() -> void:
	var s: GameState = _state(3000.0)
	s.take_loan(50000.0)
	s.cash = 0.0
	s.hour = s.bank.due
	BankRules._step_bank(s)
	var app: BankApp = _app(s)
	check(app.state_label.text.contains("one time"), app.state_label.text)
	check(app.names[1].text.contains(GameState.date_of(s.bank.due)), app.names[1].text)
	app.free()


func test_an_alert_tells_about_a_payment_that_the_cash_cannot_pay() -> void:
	var s: GameState = _state(3000.0)
	s.take_loan(50000.0)
	var has_alert: Callable = func() -> bool:
		return Alerts.list(s).any(func(a: Alerts.Alert) -> bool: return a.kind == "loan")
	s.cash = 10.0
	check(not has_alert.call(), "not a month before")
	s.hour = s.bank.due - Alerts.LOAN_DAYS * 24
	check(has_alert.call(), "some days before")
	s.cash = 50000.0
	check(not has_alert.call(), "not with enough cash")
	s.cash = 0.0
	s.hour = s.bank.due
	BankRules._step_bank(s)
	check(has_alert.call(), "always after a missed payment")


func test_the_finances_show_the_loan_only_if_there_is_one() -> void:
	var s: GameState = _state(3000.0)
	check(not "capital" in MoneyReport.kinds(s) and not "interest" in MoneyReport.kinds(s), "no loan")
	var before: float = MoneyReport._net_per_hour(s)
	s.take_loan(50000.0)
	check("capital" in MoneyReport.kinds(s) and "interest" in MoneyReport.kinds(s), "a loan")
	near(before - MoneyReport._net_per_hour(s), s.bank.payment / Bank.PERIOD, 1e-6, "the cash pays the full payment")
	s.hour += 24
	s.cash = 90000.0
	equal(s.pay_back_loan(), "", "the loan goes back a day later")
	check("capital" in MoneyReport.kinds(s), "the ledger still has it")
	s.hour += Ledger.MAX_DAYS * 24
	s.ledger.add(s.hour / 24, "income", 1.0)
	check(not "capital" in MoneyReport.kinds(s), "after 90 days it is gone")


func test_a_company_with_a_hall_does_not_see_the_kinds_with_no_money() -> void:
	var s: GameState = _state(3000.0)
	check(s.has_hall(), "a hall")
	check(not "repairs" in MoneyReport.kinds(s), "no repair")
	s.ledger.add(s.hour / 24, "repairs", 80.0)
	check("repairs" in MoneyReport.kinds(s), "one repair")
	for kind: String in Ledger.KINDS:
		s.ledger.add(s.hour / 24, kind, 1.0)
	equal(MoneyReport.kinds(s), Ledger.KINDS, "all kinds")


func _earn(s: GameState, profit: float) -> void:
	s.ledger = Ledger.new()
	for day: int in GameState.PROFIT_DAYS:
		s.ledger.add(s.hour / 24 - GameState.PROFIT_DAYS + day, "contracts", profit)


## A company with a hall, an offer of the bank, and this profit of each day.
func _state(profit: float) -> GameState:
	var s: GameState = GameState.create(Catalog.new(), 7)
	s.cash = 20000.0
	s.hour = DAY_40 + Bank.HOUR
	s.open_office()
	s.open_hall()
	s.bank.is_offered = true
	_earn(s, profit)
	return s


func _app(s: GameState) -> BankApp:
	var app: BankApp = BankApp.new()
	_answers.clear()
	_questions.clear()
	app.asked.connect(func(_head: String, text: String, _buttons: PackedStringArray, answer: Callable) -> void:
		_questions.append(text)
		_answers.append(answer))
	app.bind(s)
	return app
