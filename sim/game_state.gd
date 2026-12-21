class_name GameState
extends RefCounted
## All state of one game. The screens read it and send commands.
## A command returns an empty text on success, or a sentence that says why not.
## A refused command changes nothing.

## Comes one time after each hour, and after each command that succeeds.
signal changed
## Comes before `changed`, when the state is complete. A listener can send a command.
## An event has `type`, `hour`, and the values for its text:
## `breaker_tripped`: `watts`, `limit`.
signal happened(event: Dictionary)

const START_CASH: float = 1000.0
## The part of the price that the player gets back.
const SELL_SHARE: float = 0.6
## 1 January 2020, 00:00 UTC.
const START_UNIX: int = 1577836800
const MONTHS: Array[String] = [
	"January", "February", "March", "April", "May", "June", "July", "August",
	"September", "October", "November", "December",
]

var catalog: Catalog
var cash: float = START_CASH
## The game hours since the start.
var hour: int = 0
## The ids of the parts that are not in a machine. An id can be there many times.
var inventory: Array[String] = []
var machines: Array[Machine] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var breaker_on: bool = true

## The events of the current command or hour.
var _events: Array[Dictionary] = []
var _next_id: int = 1


static func create(parts: Catalog, seed_value: int) -> GameState:
	var state: GameState = GameState.new()
	state.catalog = parts
	state.rng.seed = seed_value
	return state


## The date of the current hour, such as "29 February 2020".
func date_text() -> String:
	return _long_date(_iso_date())


## Null if no machine has this id.
func find_machine(machine_id: int) -> Machine:
	for machine: Machine in machines:
		if machine.id == machine_id:
			return machine
	return null


## Why the player cannot buy this part now, or an empty text.
func buy_problem(part_id: String) -> String:
	var part: Part = catalog.find(part_id)
	if part == null:
		return "The shop has no part with the id %s." % part_id
	if part.launch > _iso_date():
		return "%s goes on sale on %s." % [part.name, _long_date(part.launch)]
	if part.price > cash:
		return "%s costs %.2f dollars, but you have %.2f dollars." % [
			part.name, part.price, floorf(cash * 100.0) / 100.0]
	return ""


func buy(part_id: String) -> String:
	var problem: String = buy_problem(part_id)
	if not problem.is_empty():
		return problem
	cash -= catalog.find(part_id).price
	inventory.append(part_id)
	return _done()


func sell_part(part_id: String) -> String:
	var part: Part = catalog.find(part_id)
	if part == null:
		return "The shop has no part with the id %s." % part_id
	if not inventory.has(part_id):
		return "You do not own a free %s." % part.name
	inventory.erase(part_id)
	cash += part.price * SELL_SHARE
	return _done()


## Why these parts do not make a machine, or an empty text.
func assemble_problem(build: PcBuild) -> String:
	for issue: BuildIssue in build.issues():
		if issue.blocks:
			return issue.message
	var left: Array[String] = inventory.duplicate()
	for part: Part in build.all_parts():
		if not left.has(part.id):
			return "You do not own enough of this part: %s." % part.name
		left.erase(part.id)
	return ""


## The machine gets its own copy of `build`.
func assemble(build: PcBuild, name: String) -> String:
	var clean_name: String = name.strip_edges()
	if clean_name.is_empty():
		return "Give the PC a name."
	var problem: String = assemble_problem(build)
	if not problem.is_empty():
		return problem
	var ids: Array[String] = []
	for part: Part in build.all_parts():
		ids.append(part.id)
	var own_build: PcBuild = _build_from(ids, catalog)
	if own_build == null:
		return "The parts do not fit together."
	for id: String in ids:
		inventory.erase(id)
	var machine: Machine = Machine.new()
	machine.id = _take_id()
	machine.name = clean_name
	machine.build = own_build
	machine.is_on = breaker_on
	machines.append(machine)
	return _done()


func sell_machine(machine_id: int) -> String:
	var machine: Machine = find_machine(machine_id)
	if machine == null:
		return _no_machine(machine_id)
	if machine.job != Machine.Job.IDLE:
		return "%s is busy. You must stop it before you sell it." % machine.name
	machines.erase(machine)
	cash += machine.build.price() * SELL_SHARE
	return _done()


## Turns the power on again. Each machine keeps the job that it had.
func reset_breaker() -> String:
	if breaker_on:
		return "The breaker is already on."
	breaker_on = true
	for machine: Machine in machines:
		machine.is_on = true
	return _done()


## Moves the game by one hour.
func step_hour() -> void:
	_step_power()
	hour += 1
	_done()


## The watts that all machines draw now.
func power_watts() -> float:
	var total: float = 0.0
	for machine: Machine in machines:
		total += machine.watts()
	return total


## The temperature of the room in degrees Celsius.
func temperature() -> float:
	return RoomPower.temperature(power_watts())


func _step_power() -> void:
	var watts: float = power_watts()
	if watts <= RoomPower.LIMIT_W:
		return
	breaker_on = false
	for machine: Machine in machines:
		machine.is_on = false
	_events.append({
		"type": "breaker_tripped", "watts": ceili(watts), "limit": floori(RoomPower.LIMIT_W),
	})


## Sends the signals of a command or an hour.
func _done() -> String:
	# A listener can send a command, which has events of its own.
	var events: Array[Dictionary] = _events
	_events = []
	for event: Dictionary in events:
		event["hour"] = hour
	for event: Dictionary in events:
		happened.emit(event)
	changed.emit()
	return ""


func _take_id() -> int:
	_next_id += 1
	return _next_id - 1


func _no_machine(machine_id: int) -> String:
	return "There is no machine with the number %d." % machine_id


## The date as `YYYY-MM-DD`, the same form as `Part.launch`.
func _iso_date() -> String:
	return Time.get_date_string_from_unix_time(START_UNIX + hour * 3600)


static func _long_date(iso: String) -> String:
	var fields: PackedStringArray = iso.split("-")
	return "%d %s %s" % [fields[2].to_int(), MONTHS[fields[1].to_int() - 1], fields[0]]


## A build of parts from the catalog. Null if a part is unknown or does not fit.
static func _build_from(ids: Array[String], parts: Catalog) -> PcBuild:
	var build: PcBuild = PcBuild.new()
	for id: String in ids:
		var part: Part = parts.find(id)
		if part == null or build.place(part) != null:
			return null
	# A second part in a slot that holds one part replaces the first one.
	return build if build.all_parts().size() == ids.size() else null
