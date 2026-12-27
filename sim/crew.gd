class_name Crew
extends GameArea
## The days of the people: their mood, their skill, the offers of rivals, and what the people of the long table do for
## the company. `StaffRules` hires them, and `Staff` has their numbers.
## Its events have `person` (a key) and `job`: `person_unhappy` with `days`, `person_left`, `person_grew` with `skill`,
## and `person_offer` with `company`, `wage`, and `until`.

const DAY: int = 24
## The part of the way to the mood of the day that a person goes in one day.
const MOOD_STEP: float = 0.1
const CALM_STEP: float = 0.05
## What the wage, the trust, and too much work do to the mood.
const WAGE_MOOD: float = 150.0
const LEAST_WAGE_MOOD: float = -45.0
const MOST_WAGE_MOOD: float = 25.0
const TRUST_MOOD: float = 0.5
const WORK_MOOD: float = -30.0
## Below the first mood, a person says that it is enough. Above the second one, it is forgotten.
const LOW_MOOD: float = 30.0
const GOOD_MOOD: float = 40.0
const WARN_DAYS: int = 10
## A technician has too much work with more dead parts than this, and a support person with more users for each
## point of the skill.
const MOST_DEAD: int = 4
const USERS_FOR_SKILL: float = 400.0
const GROW_DAYS: int = 150
const LEARN_DAYS: int = 75

## The points of the research each day, and the shares of the other jobs, for each point of the skill.
const POINTS: float = 0.5
const DATA_SHARE: float = 0.04
const SUPPORT_SHARE: float = 0.05
const SUPPORT_TRUST: float = 0.03
const LAWYER_RISK: float = 0.14
const LAWYER_PAY: float = 0.01

## The offers of rivals.
const OFFER_EVERY: int = 30
const OFFER_CHANCE: float = 0.2
const OFFER_SKILL: int = 3
const OFFER_PART: float = 1.25
const OFFER_ANSWER_DAYS: int = 5
## A person in this mood stays with no answer of the player.
const HAPPY_MOOD: float = 80.0

var _factors: Dictionary[String, float] = {}


func key() -> String:
	return "crew"


func effect(name: String) -> float:
	return _factors.get(name, 1.0)


func step(state: GameState) -> void:
	if state.staff.is_empty():
		return
	if state.hour % DAY != 0:
		return
	# A person who leaves is not in the list any more, so the loop reads a copy.
	for one: Staff.Person in state.staff.duplicate():
		_day(state, one)
	count(state)


## The mood that a person goes to, with the reasons for the player: each one is a text and its points.
static func reasons(state: GameState, one: Staff.Person) -> Array[Array]:
	var found: Array[Array] = []
	var by_wage: float = clampf((one.wage / one.fair_wage() - 1.0) * WAGE_MOOD, LEAST_WAGE_MOOD, MOST_WAGE_MOOD)
	if absf(by_wage) >= 1.0:
		found.append(["The wage is above the usual one." if by_wage > 0.0 else "Other companies pay more.", by_wage])
	var by_trust: float = clampf((state.standing().trust - Standing.START_TRUST) * TRUST_MOOD, -25.0, 15.0) \
			* (2.0 if one.trait_id() == Staff.PROUD else 1.0)
	if absf(by_trust) >= 1.0:
		found.append(["People speak well of the company." if by_trust > 0.0 else "People speak badly of the company.", by_trust])
	if is_overloaded(state, one):
		found.append(["There is too much work.", WORK_MOOD])
	return found


static func mood_goal(state: GameState, one: Staff.Person) -> float:
	var goal: float = Staff.START_MOOD
	for reason: Array in reasons(state, one):
		goal += reason[1]
	return clampf(goal, 0.0, 100.0)


static func is_overloaded(state: GameState, one: Staff.Person) -> bool:
	match one.job:
		Staff.TECHNICIAN:
			return state.machines.filter(func(machine: Machine) -> bool: return not machine.dead_part.is_empty()).size() > MOST_DEAD
		Staff.SUPPORT:
			return state.users > USERS_FOR_SKILL * float(one.skill)
	return false


func _day(state: GameState, one: Staff.Person) -> void:
	one.mood += (mood_goal(state, one) - one.mood) * (CALM_STEP if one.trait_id() == Staff.CALM else MOOD_STEP)
	if one.warned > 0 and one.mood >= GOOD_MOOD:
		one.warned = 0
	elif one.warned > 0 and state.hour >= one.warned + WARN_DAYS * DAY:
		_leave(state, one)
		return
	elif one.warned == 0 and one.mood < LOW_MOOD:
		one.warned = state.hour
		_tell(state, "person_unhappy", one, {"days": WARN_DAYS})
	if one.offer != null and state.hour >= one.offer.until:
		one.offer = null
		if one.mood < HAPPY_MOOD:
			_leave(state, one)
			return
	if not Staff.SKILLED.has(one.job):
		return
	if one.skill < Staff.MOST_SKILL and state.hour >= one.grown + (LEARN_DAYS if one.trait_id() == Staff.LEARNER else GROW_DAYS) * DAY:
		one.skill += 1
		one.grown = state.hour
		_tell(state, "person_grew", one, {"skill": one.skill})
	if one.job == Staff.RESEARCHER:
		state.lab().add(POINTS * one.work())
	elif one.job == Staff.SUPPORT:
		state.standing().add_quietly("trust", SUPPORT_TRUST * one.work())
	_think_about_an_offer(state, one)


## The person goes at once and gets no more wages.
func _leave(state: GameState, one: Staff.Person) -> void:
	state.staff.erase(one)
	state._left_count += 1
	_tell(state, "person_left", one)


func _tell(state: GameState, type: String, one: Staff.Person, more: Dictionary = {}) -> void:
	state._events.append({"type": type, "person": one.key, "job": Staff.TITLES[one.job]}.merged(more))


func mail(state: GameState, event: Dictionary) -> void:
	match event["type"]:
		"person_unhappy":
			state.mailbox.add("person_unhappy", {"job": event["job"], "days": event["days"]}, state.hour)
		"person_left":
			state.mailbox.add("person_left", {"job": event["job"]}, state.hour)
		"person_offer":
			state.mailbox.add("person_offer", {
				"job": event["job"], "company": event["company"], "wage": event["wage"], "until": event["until"]}, state.hour)


## Reads the work of the people again. `StaffRules` calls it when somebody comes or goes.
func count(state: GameState) -> void:
	_factors.clear()
	for one: Staff.Person in state.staff:
		match one.job:
			Staff.DATA:
				_factors["data_quality"] = 1.0 + DATA_SHARE * one.work()
			Staff.SUPPORT:
				_factors["user_growth"] = 1.0 + SUPPORT_SHARE * one.work()
			Staff.LAWYER:
				_factors["case_risk"] = maxf(1.0 - LAWYER_RISK * one.work(), 0.2)
				_factors["contract_pay"] = 1.0 + LAWYER_PAY * one.work()


# ---------------------------------------------------------------- the offers of rivals

func _think_about_an_offer(state: GameState, one: Staff.Person) -> void:
	if state.hour % (OFFER_EVERY * DAY) != 0 or one.offer != null or one.skill < OFFER_SKILL:
		return
	if _random(state, one.key) >= OFFER_CHANCE * (1.5 if one.mood < Staff.START_MOOD else 1.0):
		return
	var companies: Array[Rival] = state.rivals().list.filter(func(rival: Rival) -> bool:
		return not rival.is_closed and rival.company.id != state.rivals().partner_id)
	if not companies.is_empty():
		job_offer(state, one, companies[int(_random(state, "who " + one.key) * float(companies.size()))].company.name,
				roundf(one.fair_wage() * OFFER_PART))


## A company wants this person. A loyal one does not tell the player, and stays.
func job_offer(state: GameState, one: Staff.Person, company: String, wage: float) -> bool:
	if one.trait_id() == Staff.LOYAL or one.offer != null or wage <= one.wage:
		return false
	one.offer = Staff.Offer.new()
	one.offer.company = company
	one.offer.wage = wage
	one.offer.until = state.hour + OFFER_ANSWER_DAYS * DAY
	_tell(state, "person_offer", one, {"company": company, "wage": roundi(wage), "until": GameState.date_of(one.offer.until)})
	return true


## Pays the wage of the offer, or lets the person go with no more wages.
func answer_offer(state: GameState, job: String, is_paid: bool) -> String:
	var one: Staff.Person = state.person(job)
	if one == null or one.offer == null:
		return "Nobody waits for this answer."
	if is_paid:
		one.wage = one.offer.wage
		one.offer = null
	else:
		_leave(state, one)
	count(state)
	return state._done()


static func _random(state: GameState, words: String) -> float:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("crew %d %s %d" % [state.rng.seed, words, state.hour])
	return rng.randf()


# ---------------------------------------------------------------- the save

func read(_data: Dictionary, state: GameState) -> void:
	count(state)
