class_name HallPower
extends RefCounted
## The power of the hall: the contract, the water cooling, the second line, and the generator. It has the
## rules and the prices. `GameState` pays, and it turns the servers off and on. The garage and the office
## have none of this.

## The works that the player can order. Each one takes some days.
const CONTRACT: String = "contract"
const WATER: String = "water"
const LINE: String = "line"
const GENERATOR: String = "generator"
const WORKS: Array[String] = [CONTRACT, WATER, LINE, GENERATOR]
const NAMES: Dictionary[String, String] = {
	CONTRACT: "The larger contract", WATER: "The water cooling", LINE: "The second line", GENERATOR: "The generator",
}
const PRICES: Dictionary[String, float] = {CONTRACT: 15000.0, WATER: 26000.0, LINE: 2000.0, GENERATOR: 12000.0}
const DAYS: Dictionary[String, int] = {CONTRACT: 10, WATER: 6, LINE: 8, GENERATOR: 4}

## The first contract is in the rent of the hall. Each step costs money in each month, used or not.
const STEP_W: float = 25000.0
const MOST_W: float = 100000.0
const STEP_FEE: float = 2400.0
const LINE_FEE: float = 150.0
## The plumber who looks at the pipes.
const WATER_FEE: float = 150.0

## Air needs 40 watts to take away 100 watts of heat, and water needs 15. The pump moves the same heat with
## much less work than a fan, and the cooler outside runs on the sea air for most of the year.
const WATER_DRAW: float = 0.15
## The loop holds all eight racks at the limit of their breakers.
const WATER_W: float = 60000.0
## The pipes leak one time in this many days, and never in the first `FaultBook.QUIET_DAYS`.
const LEAK_DAYS: int = 120
const LEAK_LOW: int = 3
const LEAK_HIGH: int = 8
const LEAK_COST: float = 600.0

## This part of the power cuts takes the whole harbor, and a second line is no help then. Such a cut is
## longer by these hours.
const HARBOR_PART: float = 0.25
const HARBOR_HOURS: int = 14
## Each cut of Harbor Road is longer than one in the street of the office by these hours, because its cable
## is old and lies under a tram that nobody finds. A UPS is empty before the end of such a cut.
const MORE_HOURS: int = 4

## The dollars for one kWh from the generator, four times the price of the line. It also burns fuel for
## `LEAST_W` when the hall needs less.
const FUEL_PER_KWH: float = 0.6
const LEAST_W: float = 10000.0
## The test run comes on the first day of each month at this hour.
const TEST_HOUR: int = 10
const TEST_COST: float = 40.0

## Above this part of the contract, the power company writes a letter. It comes one time for each contract.
const FULL_PART: float = 0.9

const DAY: int = 24

var contract_w: float = SiteKind.HALL_LIMIT_W
var has_water: bool = false
var has_line: bool = false
var has_generator: bool = false
## The hour in which each ordered work is ready.
var works: Dictionary[String, int] = {}
## The hour in which the water cooling came.
var water_since: int = 0
## The hour in which the plumber is done, or 0 with no leak.
var leak_until: int = 0
## The hour in which the first line is back while the second line carries the hall, or 0.
var line_out_until: int = 0
## The contract that the last letter about a full contract was for, or 0.
var told_w: float = 0.0
## True while the generator feeds the hall.
var is_running: bool = false
## The last 24 hours, each one at the place of its hour of the day: the watts of the servers, the watts with
## the cooling, and the limit of the contract.
var servers: PackedFloat64Array = ApiDesk._empty()
var loads: PackedFloat64Array = ApiDesk._empty()
var limits: PackedFloat64Array = ApiDesk._empty()


## The power cut of the hall in the part of the time that has this hour.
static func cut(seed_value: int, hour: int) -> Vector2i:
	var time: Vector2i = FaultBook.cut(seed_value, hour, Site.HALL)
	return time + Vector2i(0, MORE_HOURS + (HARBOR_HOURS if is_harbor_cut(seed_value, time.x) else 0))


## True if the cut that starts in this hour takes the whole harbor.
static func is_harbor_cut(seed_value: int, start: int) -> bool:
	return FaultBook._rng("harbor %d %d" % [seed_value, start]).randf() < HARBOR_PART


## The first hour of the leak in the part of the time that has this hour, and the hour after it.
static func leak(seed_value: int, hour: int) -> Vector2i:
	var length: int = LEAK_DAYS * DAY
	var rng: RandomNumberGenerator = FaultBook._rng("leak %d %d" % [seed_value, hour / length])
	var hours: int = rng.randi_range(LEAK_LOW, LEAK_HIGH)
	var start: int = hour / length * length + rng.randi_range(0, length - hours)
	return Vector2i(start, start + hours)


## True while the water takes the heat away. A leak stops it until the plumber is done.
func is_water_on() -> bool:
	return has_water and leak_until == 0


## The heat that the cooling takes away, for servers that draw `pc_watts` and air units that hold `air_w`.
## In a leak, the air units that are still on the racks help, but only with the power that is left.
func cooled(pc_watts: float, air_w: float) -> float:
	if is_water_on():
		return minf(pc_watts, WATER_W)
	if has_water:
		air_w = minf(air_w, maxf(contract_w - pc_watts, 0.0) / Site.COOLING_DRAW)
	return minf(pc_watts, air_w)


## The watts that the cooling draws for one watt of heat.
func draw() -> float:
	return WATER_DRAW if is_water_on() else Site.COOLING_DRAW


## The money of one hour that does not depend on the load.
func fee_per_hour() -> float:
	var month: float = STEP_FEE * (contract_w - SiteKind.HALL_LIMIT_W) / STEP_W
	month += LINE_FEE if has_line else 0.0
	month += WATER_FEE if has_water else 0.0
	return month / Market.HOURS_PER_MONTH


## The fuel of one hour, for a hall that draws this many watts. 0 while the generator stands still.
func fuel_per_hour(watts: float) -> float:
	return maxf(watts, LEAST_W) / 1000.0 * FUEL_PER_KWH if is_running else 0.0


## Why the player cannot order this work, or an empty text. `cash` is the money of now.
func problem(work: String, cash: float) -> String:
	if not WORKS.has(work):
		return "There is no work with the name %s." % work
	if works.has(work):
		return "%s is on its way." % NAMES[work]
	if work == CONTRACT and contract_w >= MOST_W:
		return "The street has no more than %d kW for you." % roundi(MOST_W / 1000.0)
	if _has(work):
		return "The hall has it already."
	if cash < PRICES[work]:
		return "%s costs %s. You need %s more." % [NAMES[work], Money.text(PRICES[work]), Money.missing(PRICES[work], cash)]
	return ""


## Why the contract cannot go down by one step, or an empty text. `full_watts` is what the hall draws when
## each server works.
func lower_problem(full_watts: float) -> String:
	if contract_w <= SiteKind.HALL_LIMIT_W:
		return "The first %d kW are part of the rent." % roundi(SiteKind.HALL_LIMIT_W / 1000.0)
	if works.has(CONTRACT):
		return "%s is on its way." % NAMES[CONTRACT]
	if full_watts > contract_w - STEP_W:
		return "The hall draws up to %d kW when all servers work." % ceili(full_watts / 1000.0)
	return ""


## The watts of the hall when these servers work, with the cooling that it has when no pipe leaks.
func full_watts(pc_watts: float, air_w: float) -> float:
	return pc_watts + (minf(pc_watts, WATER_W) * WATER_DRAW if has_water else minf(pc_watts, air_w) * Site.COOLING_DRAW)


## Writes one hour in the log of the day.
func record(hour: int, pc_watts: float, watts: float) -> void:
	servers[hour % DAY] = pc_watts
	loads[hour % DAY] = watts
	limits[hour % DAY] = contract_w


## The end of an hour. Gives the events of it. An event with a `cost` is money that goes away now.
func step(hour: int, seed_value: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for work: String in works.keys():
		if hour >= works[work]:
			works.erase(work)
			_finish(work, hour)
			events.append({"type": "power_work_done", "work": work, "name": NAMES[work]})
	if line_out_until > 0 and hour >= line_out_until:
		line_out_until = 0
	if leak_until > 0 and hour >= leak_until:
		leak_until = 0
		events.append({"type": "leak_fixed"})
	elif is_water_on() and hour >= water_since + FaultBook.QUIET_DAYS * DAY:
		var time: Vector2i = leak(seed_value, hour)
		if time.x == hour:
			leak_until = time.y
			events.append({"type": "water_leak", "hours": time.y - time.x, "until": "%02d:00" % (time.y % DAY),
				"cost": roundi(LEAK_COST)})
	var part: float = loads[(hour + DAY - 1) % DAY] / contract_w
	if part >= FULL_PART and told_w != contract_w:
		told_w = contract_w
		events.append({"type": "hall_load", "percent": floori(part * 100.0), "kw": roundi(contract_w / 1000.0)})
	if has_generator and not is_running and hour % DAY == TEST_HOUR and GameState._iso_date(hour).ends_with("-01"):
		events.append({"type": "generator_test", "cost": roundi(TEST_COST)})
	return events


func _has(work: String) -> bool:
	return (work == WATER and has_water) or (work == LINE and has_line) or (work == GENERATOR and has_generator)


func _finish(work: String, hour: int) -> void:
	match work:
		CONTRACT:
			contract_w = minf(contract_w + STEP_W, MOST_W)
		WATER:
			has_water = true
			water_since = hour
		LINE:
			has_line = true
		GENERATOR:
			has_generator = true


func to_dict() -> Dictionary:
	return {
		"contract_w": contract_w, "water": has_water, "line": has_line, "generator": has_generator,
		"works": works.duplicate(), "water_since": water_since, "leak_until": leak_until,
		"line_out_until": line_out_until, "told_w": told_w, "running": is_running, "servers": Array(servers), "loads": Array(loads),
		"limits": Array(limits),
	}


## Reads the entry of a save. A save that is older than this has none, and a damaged one gives the hall of
## the first day. Never makes a save unreadable.
static func from_dict(entry: Variant, now: int) -> HallPower:
	if not entry is Dictionary or (entry as Dictionary).is_empty():
		return HallPower.new()
	var d: Dictionary = entry
	var read: SaveReader = SaveReader.new()
	var made: HallPower = HallPower.new()
	made.contract_w = read.number(d, "contract_w", SiteKind.HALL_LIMIT_W, MOST_W)
	made.has_water = read.flag(d, "water")
	made.has_line = read.flag(d, "line")
	made.has_generator = read.flag(d, "generator")
	made.water_since = read.integer(d, "water_since", 0, now)
	made.leak_until = read.integer(d, "leak_until", 0, now + LEAK_HIGH)
	made.line_out_until = read.integer(d, "line_out_until", 0, now + FaultBook.CUT_HIGH + MORE_HOURS)
	made.told_w = read.number(d, "told_w", 0.0, MOST_W)
	made.is_running = read.flag(d, "running")
	var ordered: Dictionary = read.dictionary(d, "works")
	for work: Variant in ordered:
		if not WORKS.has(work) or made._has(work):
			read.ok = false
			continue
		made.works[work] = read.integer(ordered, work, 0, now + (DAYS[work] + 1) * DAY)
	made.servers = ApiDesk._hours(d, "servers", read)
	made.loads = ApiDesk._hours(d, "loads", read)
	made.limits = ApiDesk._hours(d, "limits", read)
	if fmod(made.contract_w, STEP_W) != 0.0 or (made.is_running and not made.has_generator) \
			or (made.leak_until > 0 and not made.has_water):
		read.ok = false
	return made if read.ok else HallPower.new()
