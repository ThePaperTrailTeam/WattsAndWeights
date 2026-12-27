extends TestCase
## The rules of a loan, with no company around them.

const DAY_40: int = 40 * 24


func test_the_payments_bring_the_debt_to_zero() -> void:
	var bank: Bank = Bank.new()
	bank.sign_loan(120000.0, DAY_40 + Bank.HOUR)
	var back: float = 0.0
	var cost: float = 0.0
	var count: int = 0
	while bank.has_loan():
		var now: Bank.Bill = bank.bill(bank.due)
		near(now.total(), bank.payment, 1e-6, "payment %d is like the others" % count)
		back += now.back
		cost += now.cost()
		bank.pay(bank.due)
		count += 1
	equal(count, Bank.PAYMENTS, "the number of payments")
	near(back, 120000.0, 1e-6, "all of the loan is back")
	near(bank.debt, 0.0, 1e-6, "no debt")
	near(bank.paid_cost, cost, 1e-6, "the bank knows its cost")


func test_the_offer_is_the_exact_cost_at_each_hour_of_the_day() -> void:
	for hour: int in [0, 7, 8, 9, 23]:
		var offer: Bank.Offer = Bank.offer(150000.0, DAY_40 + hour)
		var bank: Bank = Bank.new()
		bank.sign_loan(150000.0, DAY_40 + hour)
		equal([bank.due, bank.due % 24], [offer.first_due, Bank.HOUR], "the first payment")
		var last: int = 0
		while bank.has_loan():
			last = bank.due
			bank.pay(bank.due)
		near(bank.paid_cost, offer.interest, 1e-6, "the interest from hour %d" % hour)
		equal(last, offer.last_due, "the last payment")
		check(offer.interest > 0.0 and offer.interest < 150000.0 * Bank.RATE, "less than a year of the full debt")


func test_the_profit_limits_the_loan() -> void:
	equal([Bank.most_for(-50.0), Bank.most_for(0.0)], [0.0, 0.0], "no profit, no loan")
	equal(Bank.most_for(1e9), Bank.MOST, "never more than the most")
	for profit: float in [100.0, 400.0, 900.0]:
		var most: float = Bank.most_for(profit)
		check(Bank.payment_for(most) <= profit * Bank.PROFIT_DAYS, "the company can carry %d" % roundi(most))
		check(Bank.payment_for(most + Bank.STEP) > profit * Bank.PROFIT_DAYS, "and not one step more")
		equal(fmod(most, Bank.STEP), 0.0, "a full step")


func test_a_missed_payment_costs_a_fee_and_the_interest_goes_on() -> void:
	var bank: Bank = Bank.new()
	bank.sign_loan(100000.0, DAY_40 + Bank.HOUR)
	var first: int = bank.due
	var planned: float = bank.cost_to_come()
	bank.miss()
	bank.miss()
	equal([bank.missed, bank.due], [2, first + 2 * Bank.RETRY_DAYS * 24], "two weeks later")
	near(bank.bill(bank.due).fees, 2.0 * bank.late_fee(), 1e-9, "two fees")
	check(bank.bill(bank.due).interest > bank.bill(first).interest, "more interest")
	bank.pay(bank.due)
	equal([bank.missed, bank.fees, bank.left], [0, 0.0, Bank.PAYMENTS - 1], "all is good again")
	check(bank.paid_cost + bank.cost_to_come() > planned + 2.0 * bank.late_fee(), "it cost more than the plan")


## A company with no cash for a very long time never gets a larger debt.
func test_the_debt_never_grows() -> void:
	var bank: Bank = Bank.new()
	bank.sign_loan(100000.0, DAY_40)
	for week: int in 200:
		bank.miss()
	var now: Bank.Bill = bank.bill(bank.due)
	check(now.interest > bank.payment and now.back == 0.0, "the interest is more than a payment")
	bank.pay(bank.due)
	equal(bank.debt, 100000.0, "the same debt")
	near(now.fees, 200.0 * bank.late_fee(), 1e-6, "a fee has no interest")


func test_an_early_end_saves_the_interest_that_is_left() -> void:
	var bank: Bank = Bank.new()
	bank.sign_loan(100000.0, DAY_40 + Bank.HOUR)
	var all: float = bank.cost_to_come()
	bank.pay(bank.due)
	var hour: int = bank.since + 240
	near(bank.payoff(hour).interest, bank.debt * Bank.RATE / 36.0, 1e-6, "ten days of interest")
	bank.close(hour)
	check(not bank.has_loan() and bank.debt == 0.0, "no loan")
	check(bank.paid_cost < all * 0.2, "most of the interest is saved")


func test_a_save_and_a_damaged_entry() -> void:
	var bank: Bank = Bank.new()
	bank.is_offered = true
	bank.sign_loan(70000.0, DAY_40)
	bank.miss()
	equal(Bank.from_dict(bank.to_dict(), DAY_40 + 800).to_dict(), bank.to_dict(), "the same loan")
	for bad: Variant in [null, [], {}, {"offered": true}]:
		equal(Bank.from_dict(bad, DAY_40).to_dict(), Bank.new().to_dict(), str(bad))
	for change: Array in [["debt", 70001.0], ["debt", 0.0], ["payment", 0.0], ["due", DAY_40], ["left", 13],
			["since", DAY_40 + 1], ["fees", -1.0], ["missed", 0.5]]:
		var d: Dictionary = bank.to_dict()
		d[change[0]] = change[1]
		check(not Bank.from_dict(d, DAY_40).has_loan(), "%s = %s" % change)
