class_name BankRules
extends RefCounted
## The loan: the offer, the payments, and the letters. `Bank` calculates the money.
## Its events are `loan_offer`: the mail with the offer of the bank is there. `loan_late`: `payment` with all fees,
## `fee`, `times` in a row, and `until` as a date. `loan_done`: `cost` of the loan that is paid back.

## The letters of the bank about missed payments in a row.
const LOAN_LETTERS: int = 4


## The bank writes on the first morning after the hall opens. A save with a hall gets the mail too.
static func _offer_loan(state: GameState) -> void:
	if state.bank.is_offered or not state.has_hall():
		return
	state.bank.is_offered = true
	state.mailbox.add("loan_offer", {
		"most": roundi(Bank.MOST), "rate": roundi(Bank.RATE * 100.0), "months": Bank.PAYMENTS}, state.hour)
	state._events.append({"type": "loan_offer"})


## The largest loan that the bank gives to the company of now, or 0.
static func loan_most(state: GameState) -> float:
	return Bank.most_for(state.daily_profit())


## Why the player cannot take this loan, or an empty text.
static func loan_problem(state: GameState, amount: float) -> String:
	if not state.has_hall():
		return state._no_site(Site.HALL)
	if not state.bank.is_offered:
		return "The bank did not write to you yet."
	if state.bank.has_loan():
		return "You have a loan already. The bank gives one at a time."
	var most: float = loan_most(state)
	if most <= 0.0:
		return "The bank wants to see more profit before it gives you a loan."
	if not (amount >= Bank.STEP and amount <= most and fmod(amount, Bank.STEP) == 0.0):
		return "The bank gives you %s to %s, in steps of %s." % [
			Money.text(Bank.STEP), Money.text(most), Money.text(Bank.STEP)]
	return ""


## The money is here at once. It is no income.
static func take_loan(state: GameState, amount: float) -> String:
	var problem: String = loan_problem(state, amount)
	if not problem.is_empty():
		return problem
	state.bank.sign_loan(amount, state.hour)
	state._pay("capital", amount)
	return state._done()


## Why the player cannot pay all of the loan back now, or an empty text.
static func pay_back_problem(state: GameState) -> String:
	if not state.bank.has_loan():
		return "You have no loan."
	var price: float = state.bank.payoff(state.hour).total()
	return "" if price <= state.cash else "You owe %s with the interest of today. You need %s more." % [
			Money.text(price), Money.missing(price, state.cash)]


static func pay_back_loan(state: GameState) -> String:
	var problem: String = pay_back_problem(state)
	if not problem.is_empty():
		return problem
	var now: Bank.Bill = state.bank.payoff(state.hour)
	state.bank.close(state.hour)
	_pay_bank(state, now)
	return state._done()


## The bank takes its payment. With too little cash, it takes nothing, writes a letter, and comes again.
static func _step_bank(state: GameState) -> void:
	if not state.bank.has_loan() or state.hour < state.bank.due:
		return
	var now: Bank.Bill = state.bank.bill(state.hour)
	if now.total() <= state.cash:
		state.bank.pay(state.hour)
		_pay_bank(state, now)
		return
	state.bank.miss()
	var event: Dictionary = {
		"payment": roundi(state.bank.bill(state.bank.due).total()), "fee": roundi(state.bank.late_fee()), "until": GameState.date_of(state.bank.due)}
	# The letters get less polite. After the last one, it comes again.
	state.mailbox.add("loan_late", event, state.hour, mini(state.bank.missed, LOAN_LETTERS) - 1)
	state._events.append(event.merged({"type": "loan_late", "times": state.bank.missed}))


static func _pay_bank(state: GameState, now: Bank.Bill) -> void:
	state._pay("capital", -now.back)
	state._pay("interest", -now.cost())
	if not state.bank.has_loan():
		state._events.append({"type": "loan_done", "cost": roundi(state.bank.paid_cost)})
