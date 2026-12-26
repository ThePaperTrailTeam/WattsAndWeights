class_name Staff
extends RefCounted
## The people who can work in the office. Each job has one desk, so one person at most.

const TECHNICIAN: String = "technician"
const SALES: String = "sales"
## The jobs, in the order of their desks.
const JOBS: Array[String] = [TECHNICIAN, SALES]
## Dollars for each day. The office pays them for all hours, as its rent.
const WAGES: Dictionary[String, float] = {TECHNICIAN: 140.0, SALES: 120.0}
## The technician needs this many hours to change a dead part.
const REPAIR_HOURS: int = 4
## With a salesperson, the days between two offers of contracts are these, and not `ContractBook.EVERY_DAYS`.
const OFFER_DAYS: int = 20
## A person who must go gets the wages of this many days.
const NOTICE_DAYS: int = 7
## The keys of `people.json`: the people who want each job.
const PEOPLE: Dictionary[String, Array] = {
	TECHNICIAN: ["ottilie", "bram", "wanda"],
	SALES: ["percival", "dolores", "kit"],
}


## One person with a desk.
class Person:
	var job: String = ""
	## One of `PEOPLE`.
	var key: String = ""
	## The hour of the first day.
	var since: int = 0
	## The PC that the technician repairs now, or 0, and the hours of this work so far.
	var machine_id: int = 0
	var work_hours: int = 0

	func wage_per_hour() -> float:
		return WAGES[job] / 24.0

	func to_dict() -> Dictionary:
		return {"job": job, "key": key, "since": since, "machine": machine_id, "work_hours": work_hours}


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
	if not JOBS.has(made.job) or not PEOPLE[made.job].has(made.key):
		read.ok = false
		made.job = TECHNICIAN
	return made
