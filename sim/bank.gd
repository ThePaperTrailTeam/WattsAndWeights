class_name Bank
extends RefCounted
## The one loan of the company at Brickwall Savings Bank. It has only the rules of a loan. `GameState` moves
## the money. Borrowed money is no income: the ledger has it in the kind `capital`, which is also the place for
## the money of investors. The interest and the fees are a cost, in the kind `interest`.

## The interest of one year.
const RATE: float = 0.10
## A loan has this many payments, one in each period. A month has 720 hours, as for the users.
const PAYMENTS: int = 12
const PERIOD: int = 720
const MOST: float = 150000.0
## The amounts of a loan are steps of this. The first step is also the smallest loan.
const STEP: float = 10000.0
## One payment is never more than the profit of this many days.
const PROFIT_DAYS: float = 10.0
## The bank takes a payment at this hour of the day.
const HOUR: int = 8
## A missed payment costs this part of the payment, and the bank tries again after this many days.
const LATE_SHARE: float = 0.05
const RETRY_DAYS: int = 7

## True after the mail with the offer.
var is_offered: bool = false
## The amount at the signature, and the part of it that the company still owes.
var amount: float = 0.0
var debt: float = 0.0
## The same payment each month, and the number of payments that are left. The last one takes all that is open.
var payment: float = 0.0
var left: int = 0
## The hour from which the interest of the next payment counts, and the hour of this payment.
var since: int = 0
var due: int = 0
## The fees that are not paid, and the times in a row that the bank found too little cash.
var fees: float = 0.0
var missed: int = 0
## The interest and the fees that the company paid for this loan.
var paid_cost: float = 0.0


## The parts of one payment.
class Bill:
	var back: float = 0.0
	var interest: float = 0.0
	var fees: float = 0.0

	func total() -> float:
		return back + interest + fees

	func cost() -> float:
		return interest + fees


## What a loan costs if the player signs it in this hour and pays each time.
class Offer:
	var amount: float = 0.0
	var payment: float = 0.0
	var first_due: int = 0
	var last_due: int = 0
	var interest: float = 0.0


## The largest loan for a company with this profit of one day. 0 if the profit is too small for a loan.
static func most_for(profit: float) -> float:
	var steps: float = floorf(minf(profit * PROFIT_DAYS / payment_for(1.0), MOST) / STEP)
	return maxf(steps * STEP, 0.0)


## The payment of each month that brings a debt to zero after the last payment.
static func payment_for(borrowed: float) -> float:
	var rate: float = RATE / 12.0
	return borrowed * rate / (1.0 - pow(1.0 + rate, -float(PAYMENTS)))


## The bank uses the same rules for the offer and for the loan, so the offer is exact.
static func offer(borrowed: float, hour: int) -> Offer:
	var loan: Bank = Bank.new()
	loan.sign_loan(borrowed, hour)
	var made: Offer = Offer.new()
	made.amount = borrowed
	made.payment = loan.payment
	made.first_due = loan.due
	made.interest = loan.cost_to_come()
	made.last_due = loan.last_due()
	return made


func has_loan() -> bool:
	return left > 0


func sign_loan(borrowed: float, hour: int) -> void:
	amount = borrowed
	debt = borrowed
	payment = payment_for(borrowed)
	left = PAYMENTS
	since = hour
	due = hour - hour % 24 + HOUR + PERIOD
	fees = 0.0
	missed = 0
	paid_cost = 0.0


## The interest from the last payment to this hour.
func interest_at(hour: int) -> float:
	return debt * RATE / 12.0 * float(maxi(hour - since, 0)) / float(PERIOD)


## What the bank takes in this hour for one payment.
func bill(hour: int) -> Bill:
	var made: Bill = Bill.new()
	made.interest = interest_at(hour)
	made.fees = fees
	made.back = debt if left <= 1 else clampf(payment - made.interest, 0.0, debt)
	return made


## What the bank takes if the company pays all of the loan back in this hour.
func payoff(hour: int) -> Bill:
	var made: Bill = Bill.new()
	made.interest = interest_at(hour)
	made.fees = fees
	made.back = debt
	return made


## The company paid the bill of this hour.
func pay(hour: int) -> void:
	var now: Bill = bill(hour)
	debt -= now.back
	paid_cost += now.cost()
	fees = 0.0
	missed = 0
	left -= 1
	since = hour
	due += PERIOD


## The company paid all of the loan back.
func close(hour: int) -> void:
	paid_cost += payoff(hour).cost()
	debt = 0.0
	fees = 0.0
	missed = 0
	left = 0


## The company did not have the cash for the bill. The loan goes on, and the bank tries again.
func miss() -> void:
	fees += late_fee()
	missed += 1
	due += RETRY_DAYS * 24


func late_fee() -> float:
	return payment * LATE_SHARE


## The interest and the fees until the end, if the company pays each time.
func cost_to_come() -> float:
	var copy: Bank = _copy()
	while copy.has_loan():
		copy.pay(copy.due)
	return copy.paid_cost - paid_cost


## The hour of the last payment, if the company pays each time.
func last_due() -> int:
	return due + (left - 1) * PERIOD


## The interest of one hour at the debt of now. It is a cost of the company, and the money back is none.
func interest_per_hour() -> float:
	return debt * RATE / 12.0 / float(PERIOD)


## What the payments take from the cash, as a mean of each hour.
func payment_per_hour() -> float:
	return payment / float(PERIOD) if has_loan() else 0.0


func to_dict() -> Dictionary:
	return {
		"offered": is_offered, "amount": amount, "debt": debt, "payment": payment, "left": left,
		"since": since, "due": due, "fees": fees, "missed": missed, "paid_cost": paid_cost,
	}


## Reads the entry of a save. An older save has none, and a damaged one gives no loan. Never makes a save
## unreadable.
static func from_dict(entry: Variant, now: int) -> Bank:
	if not entry is Dictionary or (entry as Dictionary).is_empty():
		return Bank.new()
	var d: Dictionary = entry
	var read: GameState.Reader = GameState.Reader.new()
	var made: Bank = Bank.new()
	made.is_offered = read.flag(d, "offered")
	made.amount = read.number(d, "amount", 0.0, MOST)
	made.debt = read.number(d, "debt", 0.0, made.amount)
	made.payment = read.number(d, "payment", 0.0, MOST)
	made.left = read.integer(d, "left", 0, PAYMENTS)
	made.since = read.integer(d, "since", 0, now)
	made.due = read.integer(d, "due", 0, now + PERIOD + 24)
	made.fees = read.number(d, "fees", 0.0, GameState.MAX_MONEY)
	made.missed = read.integer(d, "missed", 0, GameState.MAX_COUNT)
	made.paid_cost = read.number(d, "paid_cost", 0.0, GameState.MAX_MONEY)
	if made.has_loan() and (made.debt <= 0.0 or made.payment <= 0.0 or made.due <= now):
		read.ok = false
	return made if read.ok else Bank.new()


func _copy() -> Bank:
	var made: Bank = Bank.new()
	made.debt = debt
	made.payment = payment
	made.left = left
	made.since = since
	made.due = due
	made.fees = fees
	made.paid_cost = paid_cost
	return made
