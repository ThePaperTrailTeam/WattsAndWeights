class_name Internet
extends RefCounted
## The internet of the garage: the line of now, the second line, the changes for the next morning,
## and the outages. `GameState` owns it, pays for it, and sends its events.
##
## The outages are a pure function of the seed of the game and of the plan, as the repairs in
## `RepairBook`. Thus they are the same at each speed, and no command moves them.

## A garage has no outage in this many days after it gets its first line.
const QUIET_DAYS: int = 30
## The router comes with the first line. Each PC that serves needs one free port, and the house uses
## the other ports of the router.
const ROUTER_PORTS: int = 2

var plans: LineCatalog
var plan_id: String
## The plan that starts on the next morning, or an empty text.
var ordered_id: String = ""
var has_second: bool = false
## True if the second line starts or ends on the next morning.
var changes_second: bool = false
## The hour in which the outage of now ends, or 0 if the line works.
var out_until: int = 0
## The hour in which the garage got its first line.
var since: int = 0


static func create(lines: LineCatalog) -> Internet:
	var net: Internet = Internet.new()
	net.plans = lines
	net.plan_id = lines.first().id
	return net


func to_dict() -> Dictionary:
	return {
		"plan": plan_id, "ordered": ordered_id, "has_second": has_second,
		"changes_second": changes_second, "out_until": out_until, "since": since,
	}


## A bad value sets `read.ok` to false. A plan that the game does not have gives an empty `plan_id`.
static func from_dict(d: Dictionary, now: int, read: SaveReader, lines: LineCatalog) -> Internet:
	var net: Internet = create(lines)
	net.plan_id = read.text(d, "plan")
	net.ordered_id = read.text(d, "ordered")
	net.has_second = read.flag(d, "has_second")
	net.changes_second = read.flag(d, "changes_second")
	net.out_until = read.integer(d, "out_until", 0, now + 23)
	net.since = read.integer(d, "since", 0, now)
	if lines.find(net.plan_id) == null:
		net.plan_id = ""
		net.out_until = 0
	if lines.find(net.ordered_id) == null:
		net.ordered_id = ""
	return net


func plan() -> LinePlan:
	return plans.find(plan_id)


func is_out() -> bool:
	return out_until > 0


## The line that carries the users now, or null.
func active() -> LinePlan:
	if not is_out():
		return plan()
	return plans.second() if has_second else null


## The users that can reach the model now.
func users() -> float:
	var line: LinePlan = active()
	return 0.0 if line == null else line.users()


func fee_per_hour() -> float:
	return plan().fee_per_hour() + (plans.second().fee_per_hour() if has_second else 0.0)


## Moves the lines to this hour, and gives the events. `morning` is the hour of the day in which a
## change starts to work.
func step(hour: int, seed_value: int, morning: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if hour % 24 == morning:
		_change(events)
	if is_out() and hour >= out_until:
		out_until = 0
		events.append({"type": "line_back", "provider": plan().provider})
	if not is_out():
		_start_outage(hour, seed_value, events)
	return events


## The first hour of the outage in the part of the time that has this hour, and the hour after it.
## Both are 0 if the plan has no outage.
static func outage(line: LinePlan, seed_value: int, hour: int) -> Vector2i:
	if line.outage_days == 0:
		return Vector2i.ZERO
	var length: int = line.outage_days * 24
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("outage %d %s %d" % [seed_value, line.id, hour / length])
	var hours: int = rng.randi_range(line.outage_low, line.outage_high)
	var start: int = hour / length * length + rng.randi_range(0, length - hours)
	return Vector2i(start, start + hours)


## Stops the line for this many hours. A line that is out already stays out for the longer time.
func cut(hour: int, hours: int, events: Array[Dictionary]) -> void:
	if is_out():
		out_until = maxi(out_until, hour + hours)
	else:
		_stop_line(Vector2i(hour, hour + hours), events)


func _change(events: Array[Dictionary]) -> void:
	if not ordered_id.is_empty():
		plan_id = ordered_id
		ordered_id = ""
		out_until = 0
		events.append({
			"type": "line_changed", "provider": plan().provider, "users": floori(plan().users()),
		})
	if changes_second:
		changes_second = false
		has_second = not has_second
		events.append({
			"type": "second_ready" if has_second else "second_ended",
			"provider": plans.second().provider,
		})


func _start_outage(hour: int, seed_value: int, events: Array[Dictionary]) -> void:
	if hour < since + QUIET_DAYS * 24:
		return
	var time: Vector2i = outage(plan(), seed_value, hour)
	if time.x != hour or time.y <= hour:
		return
	_stop_line(time, events)


func _stop_line(time: Vector2i, events: Array[Dictionary]) -> void:
	out_until = time.y
	events.append({
		"type": "line_second" if has_second else "line_out", "provider": plan().provider,
		"hours": time.y - time.x, "until": "%02d:00" % (time.y % 24),
	})
	if has_second:
		events[-1]["second"] = plans.second().provider
