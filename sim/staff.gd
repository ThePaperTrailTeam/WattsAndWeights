class_name Staff
extends RefCounted
## The people who can work in the company. Each job has one person at most. The first jobs of the office have a
## desk, the later ones share the long table, and the job of the hall has a chair between the racks.

const TECHNICIAN: String = "technician"
const SALES: String = "sales"
## The second technician. This person works only in the hall, and only at night.
const NIGHT: String = "night"
const RESEARCHER: String = "researcher"
const DATA: String = "data"
const SUPPORT: String = "support"
const LAWYER: String = "lawyer"
const SECURITY: String = "security"
## The jobs of the office with a desk in the room, in the order of their desks.
const JOBS: Array[String] = [TECHNICIAN, SALES]
## The jobs of the long table. Their people have a skill from 1 to 5.
const SKILLED: Array[String] = [RESEARCHER, DATA, SUPPORT, LAWYER, SECURITY]
## The jobs that come with the hall.
const HALL_JOBS: Array[String] = [NIGHT]
const TITLES: Dictionary[String, String] = {
	TECHNICIAN: "technician", SALES: "salesperson", NIGHT: "night technician", RESEARCHER: "researcher",
	DATA: "data engineer", SUPPORT: "support person", LAWYER: "lawyer",
	SECURITY: "security person",
}
## Dollars for each day. The company pays them for all hours, as its rent.
## The night technician saves about $27 a day in a full hall of RTX 3090 servers with no spare parts, and $12 in
## half of one. The wage is between these numbers. It is low, because these people are awake at 02:00 anyway.
const WAGES: Dictionary[String, float] = {TECHNICIAN: 90.0, SALES: 120.0, NIGHT: 10.0}
## The fair wage of a job with a skill: the first number, and the second one for each point of the skill.
const SKILL_WAGES: Dictionary[String, Array] = {
	RESEARCHER: [60.0, 40.0], DATA: [50.0, 30.0], SUPPORT: [30.0, 20.0], LAWYER: [60.0, 35.0],
	SECURITY: [35.0, 20.0],
}
## A technician needs this many hours to change a dead part.
const REPAIR_HOURS: int = 4
## With a salesperson, the days between two offers of contracts are these, and not `ContractBook.EVERY_DAYS`.
const OFFER_DAYS: int = 20
## A person who must go gets the wages of this many days.
const NOTICE_DAYS: int = 7
const LEAST_SKILL: int = 1
const MOST_SKILL: int = 5
## A person with no skill in the list works like this one.
const USUAL_SKILL: int = 3
const START_MOOD: float = 70.0
## The keys of `people.json`: the people who want each job.
const PEOPLE: Dictionary[String, Array] = {
	TECHNICIAN: ["ottilie", "bram", "wanda"],
	SALES: ["percival", "dolores", "kit"],
	NIGHT: ["agatha", "lorcan", "minh"],
	RESEARCHER: ["ingeborg", "tobias", "lakshmi"],
	DATA: ["horace", "yuki", "bettina"],
	SUPPORT: ["mabel", "anselm", "zofia"],
	LAWYER: ["cornelius", "priya", "gwendolyn"],
	SECURITY: ["ulrike", "santiago", "nneka"],
}
## What is special about a person. Only a job with a skill has people who are modest or who learn fast.
const CALM: String = "calm"
const PROUD: String = "proud"
const LOYAL: String = "loyal"
const LEARNER: String = "learner"
const MODEST: String = "modest"
const TRAITS: Dictionary[String, String] = {
	CALM: "Stays calm: a bad week changes the mood half as fast.",
	PROUD: "Proud: the trust in the company counts double for the mood.",
	LOYAL: "Loyal: no rival gets this person.",
	LEARNER: "Learns fast: the skill grows two times as fast.",
	MODEST: "Modest: the fair wage is 15 percent lower.",
}
const TRAIT_OF: Dictionary[String, String] = {
	"ottilie": CALM, "bram": PROUD, "wanda": CALM, "percival": LOYAL, "dolores": CALM, "kit": PROUD,
	"agatha": LOYAL, "lorcan": PROUD, "minh": CALM,
	"ingeborg": PROUD, "tobias": LEARNER, "lakshmi": CALM, "horace": MODEST, "yuki": LEARNER, "bettina": LOYAL,
	"mabel": CALM, "anselm": MODEST, "zofia": LEARNER, "cornelius": PROUD, "priya": LEARNER, "gwendolyn": LOYAL,
	"ulrike": CALM, "santiago": MODEST, "nneka": LEARNER,
}
const MODEST_PART: float = 0.85


## An offer of a rival for one person.
class Offer:
	var company: String = ""
	## Dollars for each day.
	var wage: float = 0.0
	## The hour of the decision.
	var until: int = 0


## One person with a job.
class Person:
	var job: String = ""
	## One of `PEOPLE`.
	var key: String = ""
	## The hour of the first day.
	var since: int = 0
	## The PC that a technician repairs now, or 0, and the hours of this work so far.
	var machine_id: int = 0
	var work_hours: int = 0
	var skill: int = USUAL_SKILL
	## The hour in which the skill grew.
	var grown: int = 0
	## From 0 to 100.
	var mood: float = START_MOOD
	## Dollars for each day.
	var wage: float = 0.0
	## The hour in which this person said that it is enough, or 0.
	var warned: int = 0
	## Null with no offer.
	var offer: Offer = null

	func wage_per_hour() -> float:
		return wage / 24.0

	func trait_id() -> String:
		return TRAIT_OF[key]

	## The wage that other companies pay for this person.
	func fair_wage() -> float:
		return Staff.fair_wage(job, key, skill)

	## The skill that the company gets. A person in a bad mood looks out of the window.
	func work() -> float:
		return float(skill) * clampf(0.4 + 0.6 * mood / START_MOOD, 0.4, 1.1)

	func to_dict() -> Dictionary:
		var d: Dictionary = {
			"job": job, "key": key, "since": since, "machine": machine_id, "work_hours": work_hours,
			"skill": skill, "grown": grown, "mood": mood, "wage": wage, "warned": warned,
		}
		if offer != null:
			d["offer"] = {"company": offer.company, "wage": offer.wage, "until": offer.until}
		return d


## All jobs, first those of the office.
static func all_jobs() -> Array[String]:
	return JOBS + SKILLED + HALL_JOBS


static func fair_wage(job: String, key: String, skill: int) -> float:
	if WAGES.has(job):
		return WAGES[job]
	var each: Array = SKILL_WAGES[job]
	var wage: float = each[0] + each[1] * float(skill)
	return roundf(wage * (MODEST_PART if TRAIT_OF[key] == MODEST else 1.0))


## The key of the person who wants this job now. After `left` people left the company, it is
## somebody else.
static func applicant(seed_value: int, job: String, left: int) -> String:
	return applicants(seed_value, job, left)[0]


## The keys of all people who want this job, in the order of their letters.
static func applicants(seed_value: int, job: String, left: int) -> Array[String]:
	var all: Array = PEOPLE[job]
	var first: int = posmod(hash("people %d %s" % [seed_value, job]) + left, all.size())
	var found: Array[String] = []
	for index: int in all.size():
		found.append(all[(first + index) % all.size()])
	return found


## The skill of a person on the first day, from 1 to 4. A job with no skill has the usual one.
static func first_skill(seed_value: int, job: String, key: String) -> int:
	return LEAST_SKILL + posmod(hash("skill %d %s" % [seed_value, key]), 4) if SKILLED.has(job) else USUAL_SKILL


## A bad value sets `read.ok` to false. A person from before the moods starts with the usual one and the fair wage.
static func person_from_dict(d: Dictionary, now: int, read: SaveReader) -> Person:
	var made: Person = Person.new()
	made.job = read.text(d, "job")
	made.key = read.text(d, "key")
	made.since = read.integer(d, "since", 0, now)
	made.machine_id = read.integer(d, "machine", 0, GameState.MAX_COUNT)
	made.work_hours = read.integer(d, "work_hours", 0, REPAIR_HOURS - 1)
	if not all_jobs().has(made.job) or not PEOPLE[made.job].has(made.key):
		read.ok = false
		made.job = TECHNICIAN
		made.key = PEOPLE[TECHNICIAN][0]
		return made
	if not d.has("mood"):
		made.grown = made.since
		made.wage = made.fair_wage()
		return made
	made.skill = read.integer(d, "skill", LEAST_SKILL, MOST_SKILL)
	made.grown = read.integer(d, "grown", 0, now)
	made.mood = read.number(d, "mood", 0.0, 100.0)
	made.wage = read.number(d, "wage", 0.0, GameState.MAX_MONEY)
	made.warned = read.integer(d, "warned", 0, now)
	if d.has("offer"):
		var entry: Dictionary = read.dictionary(d, "offer")
		made.offer = Offer.new()
		made.offer.company = read.text(entry, "company")
		made.offer.wage = read.number(entry, "wage", 0.0, GameState.MAX_MONEY)
		made.offer.until = read.integer(entry, "until", 0, GameState.MAX_COUNT)
	return made
