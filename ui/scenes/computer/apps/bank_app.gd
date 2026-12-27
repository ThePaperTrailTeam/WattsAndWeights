class_name BankApp
extends OsApp
## The loan at Brickwall Savings Bank: what it costs before the player signs it, and what is left of it after
## that. It is a program and not a page of the finances, because the finances only show money, and here the player
## makes a decision. The program is on the computer after the letter of the bank.

const HEAD: String = "Brickwall Savings Bank"

var state_label: Label
## The amount of a new loan, with a key on each side.
var amount_line: HBoxContainer
var amount_label: Label
## The five values below the head. Their names depend on the loan.
var names: Array[Label] = []
var values: Array[Label] = []
var hint_label: Label
var sign_button: Button
var back_button: Button

var _state: GameState
var _key: String = ""
var _steps: Array[Button] = []
## The amount that the player selected. The bank can offer less than this.
var _wanted: float = Bank.MOST


func _init() -> void:
	app_id = "bank"
	title = "Bank"
	first_size = Vector2(540.0, 400.0)
	smallest = Vector2(480.0, 390.0)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(6)
	margin.add_child(body)
	var panel: PanelContainer = UiKit.panel()
	body.add_child(panel)
	var head: VBoxContainer = UiKit.column(5)
	panel.add_child(head)
	head.add_child(UiKit.label(HEAD, "HeadLabel"))
	state_label = UiKit.paragraph("")
	head.add_child(state_label)
	var sums: PanelContainer = UiKit.panel()
	sums.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(sums)
	var lines: VBoxContainer = UiKit.column(5)
	sums.add_child(lines)
	_add_amount(lines)
	for index: int in 5:
		var line: HBoxContainer = UiKit.row()
		names.append(UiKit.label(""))
		line.add_child(names[index])
		line.add_child(UiKit.spring())
		values.append(UiKit.label("", "NumberLabel"))
		line.add_child(values[index])
		lines.add_child(line)
	hint_label = UiKit.paragraph("", "DimLabel")
	lines.add_child(hint_label)
	var keys: HBoxContainer = UiKit.row(6)
	body.add_child(keys)
	sign_button = UiKit.button("Sign...", "", "PrimaryButton")
	sign_button.pressed.connect(_ask_to_sign)
	keys.add_child(sign_button)
	back_button = UiKit.button("Pay all of it back...")
	back_button.pressed.connect(_ask_to_pay_back)
	keys.add_child(back_button)


func _add_amount(lines: Container) -> void:
	amount_line = UiKit.row(6)
	lines.add_child(amount_line)
	amount_line.add_child(UiKit.label("Amount of the loan"))
	amount_line.add_child(UiKit.spring())
	_steps.append(_step_button("-", "less", -Bank.STEP))
	amount_line.add_child(_steps[0])
	amount_label = UiKit.label("", "NumberLabel")
	amount_label.custom_minimum_size.x = 96.0
	amount_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	amount_line.add_child(amount_label)
	_steps.append(_step_button("+", "more", Bank.STEP))
	amount_line.add_child(_steps[1])


func bind(state: GameState) -> void:
	_state = state
	_key = ""
	_wanted = Bank.MOST
	refresh()


func refresh() -> void:
	if not _state.has_hall():
		return
	var key: String = "%d %.2f %.2f %.2f %.2f %s" % [
			_state.hour, _state.cash, _state.loan_most(), _state.bank.debt, _wanted, _state.bank.is_offered]
	if key == _key:
		return
	_key = key
	var has_loan: bool = _state.bank.has_loan()
	amount_line.visible = not has_loan
	sign_button.visible = not has_loan
	back_button.visible = has_loan
	if has_loan:
		_show_loan(_state.bank)
	else:
		_show_offer()


## The amount that the player can sign now. 0 if the bank gives nothing.
func amount() -> float:
	return minf(_wanted, _state.loan_most())


func _show_offer() -> void:
	var most: float = _state.loan_most()
	var now: float = amount()
	state_label.text = "One loan at a time, at %d percent a year, back in %d payments of the same size." % [
			roundi(Bank.RATE * 100.0), Bank.PAYMENTS]
	amount_label.text = Money.text(now)
	_steps[0].disabled = now <= Bank.STEP
	_steps[1].disabled = now >= most
	sign_button.disabled = not _state.loan_problem(now).is_empty()
	hint_label.text = _limit_text(most)
	for index: int in values.size():
		names[index].get_parent().visible = now > 0.0
	if now <= 0.0:
		return
	var offer: Bank.Offer = Bank.offer(now, _state.hour)
	_show_value(0, "Payment each month", UiKit.money(offer.payment))
	_show_value(1, "First payment", GameState.date_of(offer.first_due))
	_show_value(2, "Last payment", GameState.date_of(offer.last_due))
	_show_value(3, "Interest in all", UiKit.money(offer.interest))
	_show_value(4, "You pay back in all", UiKit.money(now + offer.interest))


func _limit_text(most: float) -> String:
	var rule: String = "A payment is never more than the profit of %d days. " % roundi(Bank.PROFIT_DAYS)
	if most <= 0.0:
		return rule + "Your profit is %s a day, and that is too little for a loan. Come back with more." % UiKit.money(_state.daily_profit())
	if most < Bank.MOST:
		return rule + "With a profit of %s a day, you can get up to %s." % [UiKit.money(_state.daily_profit()), Money.text(most)]
	return "This is the most that the bank gives. " + _late_text() if amount() >= most else _late_text()


static func _late_text() -> String:
	return "If the cash is too small on the day of a payment, you pay a fee of %d percent of it, and the bank tries again after %d days." % [
			roundi(Bank.LATE_SHARE * 100.0), Bank.RETRY_DAYS]


func _show_loan(bank: Bank) -> void:
	var next: Bank.Bill = bank.bill(bank.due)
	var date: String = GameState.date_of(bank.due)
	if bank.missed > 0:
		state_label.text = "The bank did not find enough cash %s. It tries again on %s." % [
				"one time" if bank.missed == 1 else "%d times" % bank.missed, date]
	else:
		state_label.text = "You have a loan of %s. The bank takes each payment from the cash." % Money.text(bank.amount)
	_show_value(0, "You still owe", UiKit.money(bank.debt))
	_show_value(1, "Next payment, on %s" % date, UiKit.money(next.total()))
	_show_value(2, "Payments left", str(bank.left))
	_show_value(3, "Interest and fees so far", UiKit.money(bank.paid_cost))
	_show_value(4, "Interest and fees to come", UiKit.money(bank.cost_to_come()))
	for index: int in values.size():
		names[index].get_parent().visible = true
	var problem: String = _state.pay_back_problem()
	back_button.disabled = not problem.is_empty()
	hint_label.text = "To pay all of it back today: %s. This saves %s of interest." % [
			UiKit.money(bank.payoff(_state.hour).total()), UiKit.money(_saved())] if problem.is_empty() else problem


## The interest that the company does not pay if it pays all of the loan back now.
func _saved() -> float:
	return maxf(_state.bank.cost_to_come() - _state.bank.payoff(_state.hour).cost(), 0.0)


func _show_value(index: int, name: String, value: String) -> void:
	names[index].text = name
	values[index].text = value


func _on_step(change: float) -> void:
	_wanted = clampf(amount() + change, Bank.STEP, Bank.MOST)
	_key = ""
	refresh()


## The question says the full cost again. The amount is the one of the question, also if the hour changes.
func _ask_to_sign() -> void:
	var now: float = amount()
	var offer: Bank.Offer = Bank.offer(now, _state.hour)
	ask(title, "Take a loan of %s? You pay %s each month, %d times. The interest is %s, so you pay back %s in all." % [
			Money.text(now), UiKit.money(offer.payment), Bank.PAYMENTS, UiKit.money(offer.interest), UiKit.money(now + offer.interest)],
			["Sign", "Cancel"], func(index: int) -> void:
				if index == 0 and _state.take_loan(now).is_empty():
					_show_again())


func _ask_to_pay_back() -> void:
	ask(title, "Pay all of the loan back now? This costs %s." % UiKit.money(_state.bank.payoff(_state.hour).total()),
			["Pay", "Cancel"], func(index: int) -> void:
				if index == 0 and _state.pay_back_loan().is_empty():
					_show_again())


func _show_again() -> void:
	_key = ""
	refresh()
	changed.emit()


func _step_button(text: String, word: String, change: float) -> Button:
	var made: Button = UiKit.button(text)
	made.custom_minimum_size.x = 30.0
	made.tooltip_text = "%s %s" % [Money.text(Bank.STEP), word]
	made.pressed.connect(_on_step.bind(change))
	return made
