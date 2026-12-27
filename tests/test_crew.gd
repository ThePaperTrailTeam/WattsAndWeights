extends TestCase
## Tests of the days of the people: the mood, the skill, the offers of rivals, and the tasks that they do.

var _events: Array[Dictionary] = []


func _office() -> GameState:
	var s: GameState = GameState.create(Catalog.new(), 7)
	s.hour = 24 * 200
	s.cash = 1e6
	equal(s.open_office(), "", "the office")
	_events.clear()
	s.happened.connect(func(event: Dictionary) -> void: _events.append(event))
	return s


func _types() -> Array:
	return _events.map(func(event: Dictionary) -> String: return event["type"])


## Hires this person with a known skill.
func _hire(s: GameState, job: String, key: String, skill: int = 3) -> Staff.Person:
	equal(s.hire(job, key), "", key)
	var one: Staff.Person = s.person(job)
	one.skill = skill
	one.wage = one.fair_wage()
	s.crew().count(s)
	return one


func _days(s: GameState, count: int) -> void:
	for index: int in count * 24:
		s.step_hour()


func test_an_empty_office_changes_nothing() -> void:
	var s: GameState = _office()
	for key: String in GameState.EFFECTS:
		near(s.crew().effect(key), 1.0, 0.0, key)
	_hire(s, Staff.TECHNICIAN, "bram")
	_hire(s, Staff.SALES, "kit")
	for key: String in GameState.EFFECTS:
		near(s.crew().effect(key), 1.0, 0.0, key)


func test_only_a_person_with_a_letter_can_start() -> void:
	var s: GameState = _office()
	check(not s.hire(Staff.LAWYER, "bram").is_empty(), "a technician is no lawyer")
	equal(s.hire(Staff.LAWYER, s.applicants(Staff.LAWYER)[2]), "", "the third letter")
	equal(s.person(Staff.LAWYER).wage, s.person(Staff.LAWYER).fair_wage(), "the usual wage")


func test_each_job_with_a_skill_does_its_part() -> void:
	var s: GameState = _office()
	_hire(s, Staff.DATA, "bettina")
	near(s.effect("data_quality"), 1.12, 1e-9, "the text")
	_hire(s, Staff.SUPPORT, "mabel")
	near(s.effect("user_growth"), 1.15, 1e-9, "the users")
	_hire(s, Staff.LAWYER, "gwendolyn")
	near(s.effect("case_risk"), 0.58, 1e-9, "the cases")
	near(s.effect("contract_pay"), 1.03, 1e-9, "the contracts")
	_hire(s, Staff.SECURITY, "ulrike")
	near(s.effect("attack_risk"), 0.52, 1e-9, "the attacks")
	near(s.effect("contract_pay"), 1.03 * 1.03, 1e-9, "both of them")
	equal(s.let_go(Staff.DATA), "", "a person goes")
	near(s.effect("data_quality"), 1.0, 1e-9, "the text is as before")


func test_a_researcher_brings_points_each_day() -> void:
	var s: GameState = _office()
	_hire(s, Staff.RESEARCHER, "lakshmi", 4)
	_days(s, 10)
	near(s.lab().total, 20.0, 0.5, "2 points a day")


func test_a_low_mood_makes_the_work_smaller() -> void:
	var one: Staff.Person = _hire(_office(), Staff.DATA, "bettina", 4)
	near(one.work(), 4.0, 1e-9, "the usual mood")
	one.mood = 0.0
	near(one.work(), 1.6, 1e-9, "a bad mood")


func test_a_person_with_the_usual_wage_stays() -> void:
	var s: GameState = _office()
	_hire(s, Staff.TECHNICIAN, "bram")
	_days(s, 60)
	check(s.person(Staff.TECHNICIAN) != null, "still here")
	near(s.person(Staff.TECHNICIAN).mood, Staff.START_MOOD, 3.0, "the usual mood")


func test_a_person_with_half_a_wage_warns_and_leaves() -> void:
	var s: GameState = _office()
	var one: Staff.Person = _hire(s, Staff.SALES, "kit")
	s.standing().trust = 5.0
	equal(s.set_wage(Staff.SALES, 60.0), "", "half of the wage")
	check(not s.set_wage(Staff.SALES, 59.0).is_empty(), "nobody works for less")
	check(not s.set_wage(Staff.SALES, NAN).is_empty(), "no number")
	for day: int in 60:
		_days(s, 1)
		s.standing().trust = 5.0
		if one.warned > 0:
			break
	check(one.warned > 0 and _types().has("person_unhappy"), "the warning")
	check(s.person(Staff.SALES) == one, "still here")
	for day: int in Crew.WARN_DAYS:
		_days(s, 1)
		s.standing().trust = 5.0
	check(s.person(Staff.SALES) == null and _types().has("person_left"), "gone")
	check(s.mailbox._mails.any(func(mail: Dictionary) -> bool: return mail["key"] == "person_left"), "the mail")


func test_a_better_wage_ends_the_warning() -> void:
	var s: GameState = _office()
	var one: Staff.Person = _hire(s, Staff.SALES, "kit")
	one.mood = 25.0
	_days(s, 1)
	check(one.warned > 0, "the warning")
	s.set_wage(Staff.SALES, 150.0)
	_days(s, Crew.WARN_DAYS)
	equal([s.person(Staff.SALES) == one, one.warned], [true, 0], "the person stays")


func test_the_skill_grows_with_the_days_and_the_usual_wage_too() -> void:
	var s: GameState = _office()
	var slow: Staff.Person = _hire(s, Staff.SUPPORT, "mabel", 1)
	var fast: Staff.Person = _hire(s, Staff.DATA, "yuki", 1)
	var before: float = fast.fair_wage()
	_days(s, Crew.LEARN_DAYS + 1)
	equal([slow.skill, fast.skill], [1, 2], "one learns fast")
	check(fast.fair_wage() > before, "other companies pay more now")
	_days(s, Crew.GROW_DAYS - Crew.LEARN_DAYS)
	equal(slow.skill, 2, "the other one needs 150 days")
	check(_types().has("person_grew"), "the player hears it")


func test_a_rival_makes_an_offer() -> void:
	var s: GameState = _office()
	var one: Staff.Person = _hire(s, Staff.RESEARCHER, "ingeborg")
	check(not s.crew().job_offer(s, one, "Everdawn", one.wage), "the same wage is no offer")
	check(s.crew().job_offer(s, one, "Everdawn", 300.0), "an offer")
	equal(s.crew().answer_offer(s, Staff.RESEARCHER, true), "", "the player pays")
	near(one.wage, 300.0, 1e-9, "the new wage")
	check(not s.crew().answer_offer(s, Staff.RESEARCHER, true).is_empty(), "one answer")
	s.crew().job_offer(s, one, "Everdawn", 400.0)
	equal(s.crew().answer_offer(s, Staff.RESEARCHER, false), "", "the player says goodbye")
	check(s.person(Staff.RESEARCHER) == null, "gone")


func test_an_offer_with_no_answer_takes_the_person() -> void:
	for is_happy: bool in [false, true]:
		var s: GameState = _office()
		var one: Staff.Person = _hire(s, Staff.RESEARCHER, "ingeborg")
		if is_happy:
			one.wage *= 1.2
			one.mood = 95.0
			s.standing().trust = 80.0
		s.crew().job_offer(s, one, "Everdawn", 900.0)
		_days(s, Crew.OFFER_ANSWER_DAYS + 1)
		equal(s.person(Staff.RESEARCHER) != null, is_happy, "in a good mood: %s" % is_happy)


func test_a_loyal_person_gets_no_offer() -> void:
	var s: GameState = _office()
	check(not s.crew().job_offer(s, _hire(s, Staff.LAWYER, "gwendolyn", 5), "Everdawn", 900.0), "she stays")


func test_the_tasks_need_a_person_and_the_player_first() -> void:
	var s: GameState = _office()
	check(not s.crew().set_help(s, Crew.PRICE, true).is_empty(), "nobody is there")
	_hire(s, Staff.SALES, "kit")
	check(not s.crew().set_help(s, Crew.PRICE, true).is_empty(), "nobody knows how")
	for day: int in Crew.BY_HAND[Crew.PRICE]:
		s.set_price(20.0 + day)
		s.set_price(30.0 + day)
		equal(s.crew().by_hand.get(Crew.PRICE), day + 1, "one time a day")
		s.hour += 24
	equal(s.crew().set_help(s, Crew.PRICE, true), "", "now it works")


func test_the_salesperson_sets_the_fair_price() -> void:
	var s: GameState = _office()
	_hire(s, Staff.SALES, "kit")
	s.crew().by_hand[Crew.PRICE] = Crew.BY_HAND[Crew.PRICE]
	s.crew().set_help(s, Crew.PRICE, true)
	var model: AiModel = AiModel.new()
	model.id = s._take_id()
	model.name = "Test"
	model.params_b = 1.0
	model.tokens_b = 20.0
	model.quality = 50.0
	s.models.append(model)
	s.live_model_id = model.id
	s.price = 1.0
	_days(s, 1)
	near(s.price, roundf(s.fair_price()), 1.0, "the fair price")


func test_a_save_keeps_the_people_and_the_tasks() -> void:
	var s: GameState = _office()
	var one: Staff.Person = _hire(s, Staff.RESEARCHER, "ingeborg", 4)
	_hire(s, Staff.TECHNICIAN, "bram")
	s.crew().job_offer(s, one, "Everdawn", 900.0)
	s.crew().by_hand[Crew.BREAKER] = Crew.BY_HAND[Crew.BREAKER]
	s.crew().set_help(s, Crew.BREAKER, true)
	one.mood = 41.5
	var again: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog, s.internet.plans)
	check(again != null, "it loads")
	var old: Dictionary = s.to_dict()
	var new: Dictionary = again.to_dict()
	for key: String in old:
		# This game began on day 200, so the load sends the story mail of these days.
		if key != "mailbox" and key != "story":
			equal(new[key], old[key], key)
	equal(again.person(Staff.RESEARCHER).offer.company, "Everdawn", "the offer")
	equal(again.crew().helped, [Crew.BREAKER] as Array[String], "the task")


## The technician turns off the newest work, resets the breaker, and the rest goes on.
func test_the_technician_resets_a_breaker() -> void:
	var s: GameState = _racks(6)
	var site: Site = s.find_site(Site.OFFICE)
	_hire(s, Staff.TECHNICIAN, "bram")
	site.rack(1).breaker_on = false
	s.crew().by_hand[Crew.BREAKER] = Crew.BY_HAND[Crew.BREAKER]
	_days(s, 1)
	check(not site.rack(1).breaker_on, "nobody asked the technician")
	equal(s.crew().set_help(s, Crew.BREAKER, true), "", "the player asks")
	s.step_hour()
	check(site.rack(1).breaker_on, "the rack has power again")
	_days(s, 1)
	check(site.rack(1).breaker_on, "and it stays on")


## An office with PCs in its racks that rent out their cards.
func _racks(count: int) -> GameState:
	var s: GameState = _office()
	for type: String in PcBuild.SLOTS:
		s.catalog.add(TestParts.make(type, {"capacity_w": 900} if type == "psu" else {}))
	s.catalog.add(TestParts.rack_case())
	for index: int in count:
		var build: PcBuild = PcBuild.new()
		for id: String in TestParts.ids(Site.OFFICE):
			build.place(s.catalog.find(id))
			s.inventory.append(id)
		equal(s.assemble(build, "PC %d" % index), "", "a PC")
		equal(s.rent_out(s.machines[-1].id), "", "it earns money")
	return s
