extends TestCase
## The contracts of the office: the offers and the money.


func test_the_pay_grows_with_the_quality() -> void:
	for want: Array in [[45, 334.0], [50, 500.0], [60, 1008.0]]:
		var one: Contract = Contract.new()
		one.users = 400
		one.quality = want[0]
		near(one.pay_per_hour() * 24.0, want[1], 1.0, "400 users at the quality %d" % want[0])
		near(one.penalty_per_hour(), one.pay_per_hour() * 3.0, 0.001, "the penalty")


func test_the_offers_are_the_same_for_a_seed_and_possible() -> void:
	var names: Array[String] = []
	for number: int in 24:
		var one: Contract = ContractBook.offer(3, number, 62.0)
		equal(one.to_dict(), ContractBook.offer(3, number, 62.0).to_dict(), "the same offer")
		if number > 0:
			check(one.users >= 200 and one.users <= 500 and one.users % 50 == 0, "%d users" % one.users)
			check(one.quality >= 50 and one.quality <= 65 and one.quality % 5 == 0, "the quality %d" % one.quality)
		names.append(one.customer)
		var days: int = ContractBook.days_to_next(3, number)
		check(days >= 37 and days <= 53, "%d days" % days)
		check(ContractBook.days_to_next(3, number, 20) <= 23, "less with a salesperson")
	for turn: int in 2:
		var some: Array[String] = names.slice(turn * 12, turn * 12 + 12)
		for name: String in ContractBook.CUSTOMERS:
			equal(some.count(name), 1, "%s comes one time in each round" % name)
