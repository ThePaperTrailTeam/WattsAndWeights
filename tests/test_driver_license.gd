extends TestCase
## The letters about the driver of the GeForce cards in the hall.

const LAUNCH: Dictionary = {"launch": "2019-01-31"}

var _letters: Array[Dictionary] = []


## A company with a hall and one server with this card.
func _hall(card_name: String) -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type, LAUNCH))
	parts.add(TestParts.rack_case())
	var s: GameState = GameState.create(parts, 7, ItemCatalog.new(), TestLines.unlimited())
	parts.find("gpu").name = card_name
	s.cash = 1000000.0
	s.open_office()
	s.open_hall()
	s.happened.connect(func(event: Dictionary) -> void:
		if event["type"] == "driver_letter":
			_letters.append(event))
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		var part: Part = parts.find("case_rack" if type == "case" else type)
		build.place(part)
		s.inventory.append(part.id)
	equal(s.assemble(build, "Server", Site.HALL), "", "a server")
	return s


## The hour of the letter that comes after this many times the pause between two of them.
func _hour(s: GameState, number: int) -> int:
	return (s.find_site(Site.HALL).since / 24 + DriverLicense.FIRST_DAY + number * DriverLicense.EVERY_DAYS) * 24 \
			+ DriverLicense.HOUR


func _penalties(s: GameState) -> float:
	return MoneyReport.sum(s, "penalties", 0)


func test_a_hall_with_a_geforce_card_gets_a_letter_and_pays_a_small_fee() -> void:
	var s: GameState = _hall("GeForce RTX 9999")
	s.hour = _hour(s, 0) - 2
	s.step_hour()
	equal(_letters.size(), 0, "one hour before")
	s.step_hour()
	equal(_letters.size(), 1, "the letter")
	equal([_letters[0]["cards"], _letters[0]["cost"]], [1, roundi(DriverLicense.FEE)], "one card")
	near(_penalties(s), -DriverLicense.FEE, 0.001, "the fee")
	equal(s.mailbox.mails()[-1]["key"], "driver_letter", "the mail")
	for hour: int in 48:
		s.step_hour()
	equal(_letters.size(), 1, "one letter only")
	s.hour = _hour(s, 1) - 1
	s.step_hour()
	equal(_letters.size(), 2, "the next one")


func test_a_different_card_gets_no_letter() -> void:
	var s: GameState = _hall("RTX A9999")
	s.hour = _hour(s, 0) - 1
	s.step_hour()
	equal([_letters.size(), DriverLicense.cards(s)], [0, 0], "a card for a workstation")
	near(_penalties(s), 0.0, 0.001, "no fee")


func test_a_geforce_card_in_the_garage_and_in_the_office_is_free() -> void:
	var s: GameState = _hall("GeForce RTX 9999")
	s.machines[0].site_id = Site.OFFICE
	equal(DriverLicense.cards(s), 0, "the office is no data center")
	s.machines[0].site_id = Site.GARAGE
	equal(DriverLicense.letter(s), {}, "the garage is not either")
