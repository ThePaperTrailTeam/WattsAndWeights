extends TestCase
## Tests of money as text.


func test_money_has_a_sign_and_two_decimals() -> void:
	equal(Money.text(1234.5), "$1,234.50", "a comma after three digits")
	equal(Money.text(-12.0), "-$12.00", "below zero")
	equal(Money.text(-0.001), "$0.00", "no sign for zero")


func test_the_missing_money_is_enough() -> void:
	equal(Money.missing(60.0, -20.0), "$80.00", "with a debt")
	equal(Money.missing(60.0, 59.999), "$0.01", "rounded up")
	equal(Money.missing(100.0, 50.0), "$50.00", "no cent too much")


func test_a_whole_number_in_a_text_has_commas() -> void:
	equal(Money.in_text({"watts": 4188, "count": 7, "name": "Rig 2000", "price": "$1.00"}),
			{"watts": "4,188", "count": "7", "name": "Rig 2000", "price": "$1.00"}, "values")
