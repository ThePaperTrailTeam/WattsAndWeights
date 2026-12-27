class_name Staff
extends RefCounted
## The people who can work in the company. Each job has one person at most. The jobs of the office have a
## desk, and the job of the hall has a chair between the racks.

const TECHNICIAN: String = "technician"
const SALES: String = "sales"
## The second technician. This person works only in the hall, and only at night.
const NIGHT: String = "night"
## The jobs of the office, in the order of their desks.
const JOBS: Array[String] = [TECHNICIAN, SALES]
## The jobs that come with the hall.
const HALL_JOBS: Array[String] = [NIGHT]
## Dollars for each day. The company pays them for all hours, as its rent.
## The night technician saves about $27 a day in a full hall of RTX 3090 servers with no spare parts, and $12 in
## half of one. The wage is between these numbers. It is low, because these people are awake at 02:00 anyway.
const WAGES: Dictionary[String, float] = {TECHNICIAN: 90.0, SALES: 120.0, NIGHT: 20.0}
## A technician needs this many hours to change a dead part.
const REPAIR_HOURS: int = 4
## With a salesperson, the days between two offers of contracts are these, and not `ContractBook.EVERY_DAYS`.
const OFFER_DAYS: int = 20
## A person who must go gets the wages of this many days.
const NOTICE_DAYS: int = 7
## The keys of `people.json`: the people who want each job.
const PEOPLE: Dictionary[String, Array] = {
	TECHNICIAN: ["ottilie", "bram", "wanda"],
	SALES: ["percival", "dolores", "kit"],
	NIGHT: ["agatha", "lorcan", "minh"],
}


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

	func wage_per_hour() -> float:
		return WAGES[job] / 24.0

	func to_dict() -> Dictionary:
		return {"job": job, "key": key, "since": since, "machine": machine_id, "work_hours": work_hours}


## All jobs, first those of the office.
static func all_jobs() -> Array[String]:
	return JOBS + HALL_JOBS


## The key of the person who wants this job now. After `left` people left the company, it is
## somebody else.
static func applicant(seed_value: int, job: String, left: int) -> String:
	var all: Array = PEOPLE[job]
	return all[posmod(hash("people %d %s" % [seed_value, job]) + left, all.size())]


## A bad value sets `read.ok` to false.
static func person_from_dict(d: Dictionary, now: int, read: GameState.Reader) -> Person:
	var made: Person = Person.new()
	made.job = read.text(d, "job")
	made.key = read.text(d, "key")
	made.since = read.integer(d, "since", 0, now)
	made.machine_id = read.integer(d, "machine", 0, GameState.MAX_COUNT)
	made.work_hours = read.integer(d, "work_hours", 0, REPAIR_HOURS - 1)
	if not all_jobs().has(made.job) or not PEOPLE[made.job].has(made.key):
		read.ok = false
		made.job = TECHNICIAN
	return made
