class_name BlueprintPlan
extends RefCounted
## The nodes and the wires on the blueprint of one place. It reads the state and draws nothing, so a test
## can ask it questions.

enum Layer { POWER, COOLING, NETWORK, RACK }
## `NONE` is a thing that the player did not buy.
enum State { GOOD, NEAR, BAD, NONE }

## The sheet is this large before the program stretches it.
const SIZE: Vector2 = Vector2(840.0, 320.0)
const RACK_TOP: float = 146.0
const RACK_HIGH: float = 62.0
const BOX: Vector2 = Vector2(126.0, 50.0)
## The y of the lines that join the boxes of a layer.
const SOURCE_BAR: float = 66.0
const RACK_BAR: float = 136.0
const COOL_BAR: float = 220.0
const NET_BAR: float = 232.0
const LOW_TOP: float = 248.0
## The part of a limit from which a node says that it is almost full.
const NEAR: float = 0.9


class Point:
	var id: String
	var layer: Layer
	var state: State
	var title: String
	var line: String
	var note: String
	var box: Rect2
	## What this node is and does now, and what happens when it fails.
	var about: String
	var fails: String
	## The place where the player changes it, and the words of the button.
	var path: String
	var button: String


class Wire:
	var layer: Layer
	var points: PackedVector2Array
	## False for a wire that carries nothing now.
	var is_live: bool


var points: Array[Point] = []
var wires: Array[Wire] = []

var _state: GameState
var _site: Site


static func of(state: GameState, site_id: String) -> BlueprintPlan:
	var made: BlueprintPlan = BlueprintPlan.new()
	made._state = state
	made._site = state.find_site(site_id)
	if made._site != null:
		made._add_power()
		made._add_racks()
		made._add_cooling()
		made._add_network()
	return made


func find(id: String) -> Point:
	for point: Point in points:
		if point.id == id:
			return point
	return null


## The numbers of the racks that lose power when the street does, in this place as it is now.
func racks_with_no_ups() -> PackedStringArray:
	var found: PackedStringArray = []
	for number: int in range(1, _site.racks.size() + 1):
		if not _site.rack(number).has_ups:
			found.append(str(number))
	return found


func _add_power() -> void:
	var power: HallPower = _site.power
	var is_street_dead: bool = _site.cut_until > 0 or (power != null and power.line_out_until > 0)
	var where: String = "computer/power" if power != null else "computer/network"
	var watts: float = _state.power_watts(_site.id)
	var street: Point = _point("street", Layer.POWER, State.BAD if is_street_dead else State.GOOD, "Street", 20.0, 8.0)
	street.line = "No power" if is_street_dead else "Power is on"
	street.about = "The line of the power company."
	street.fails = _cut_words()
	var feeds: Array[Point] = [street]
	var is_fed: Array[bool] = [not is_street_dead]
	if power != null:
		var second: Point = _point("second", Layer.POWER, State.GOOD if power.has_line else State.NONE, "Second line", 166.0, 8.0)
		var is_second_dead: bool = power.has_line and _site.cut_until > 0
		second.line = "Not built"
		if power.has_line:
			second.line = "No power" if is_second_dead else "In use" if power.line_out_until > 0 else "Ready"
			second.state = State.BAD if is_second_dead else State.GOOD
		second.about = "It feeds the hall when the first line fails."
		second.fails = "A fault of the full harbor stops both lines. Then only a generator or a UPS helps."
		second.path = where + "/" + HallPower.LINE
		var motor: Point = _point("generator", Layer.POWER, State.GOOD if power.has_generator else State.NONE, "Generator", 312.0, 8.0)
		motor.line = "Not built" if not power.has_generator else "Runs" if power.is_running else "Ready"
		motor.about = "It starts when no line has power. It burns fuel for each hour."
		motor.fails = "It has no fault of its own. It only costs fuel."
		motor.path = where + "/" + HallPower.GENERATOR
		feeds.append_array([second, motor])
		is_fed.append_array([power.has_line and power.line_out_until > 0 and _site.cut_until == 0, power.is_running])
		for one: Point in [second, motor] as Array[Point]:
			one.button = "Go to Power"
		street.path = where + "/" + HallPower.CONTRACT
		street.button = "Go to Power"
	var part: float = watts / _site.limit_w()
	var main: Point = _point("breaker", Layer.POWER, State.GOOD, "Main breaker", 694.0, 78.0)
	main.state = State.BAD if not _site.breaker_on else State.NEAR if part >= NEAR else State.GOOD
	main.line = "Off" if not _site.breaker_on else "%s of %s kW" % [_kw(watts), _kw(_site.limit_w())]
	main.about = "It holds %s kW for the PCs and the cooling." % _kw(_site.limit_w())
	main.fails = "Above its limit, it trips and the full %s stops. Then a person must switch it on." % _site.kind.title
	main.path = _site.id
	main.button = PowerWords.go_to(_site.id)
	var entry: Vector2 = Vector2(main.box.get_center().x, main.box.position.y)
	for index: int in feeds.size():
		var foot: Vector2 = Vector2(feeds[index].box.get_center().x, feeds[index].box.end.y)
		_wire(Layer.POWER, is_fed[index], [foot, Vector2(foot.x, SOURCE_BAR), Vector2(entry.x, SOURCE_BAR), entry])


func _add_racks() -> void:
	var count: int = _site.kind.max_racks
	var step: float = SIZE.x / float(count)
	var wide: float = minf(step - 8.0, 200.0)
	var main: Point = find("breaker")
	var is_fed: bool = _site.breaker_on and not _site.is_cut()
	for number: int in range(1, count + 1):
		var rack: Site.Rack = _site.rack(number)
		var made: Point = _point("rack_%d" % number, Layer.RACK, State.NONE, "Rack %d" % number, 0.0, RACK_TOP)
		made.box = Rect2(step * (float(number) - 0.5) - wide / 2.0, RACK_TOP, wide, RACK_HIGH)
		made.path = "computer/network"
		made.button = "Go to Racks & Network"
		if rack == null:
			made.line = "Empty"
			made.about = "There is space for one more rack."
			continue
		var watts: float = _state.rack_watts(number, _site.id)
		var pcs: int = 0
		for machine: Machine in _state.machines_in(_site.id):
			pcs += 1 if machine.rack == number else 0
		made.line = "%s kW" % _kw(watts)
		made.note = "UPS" if rack.has_ups else "No UPS"
		made.about = "%d of %d PCs. They draw %s of %s kW." % [pcs, _site.kind.rack_places, _kw(watts), _kw(_site.kind.rack_limit_w)]
		made.state = State.NEAR if watts >= _site.kind.rack_limit_w * NEAR else State.GOOD
		if not _site.has_power(number):
			made.state = State.BAD
			made.line = "No power"
		elif _site.is_cut():
			made.state = State.NEAR
			made.note = "On battery"
		made.fails = "Its breaker stops only this rack. "
		made.fails += "In a power cut, its full UPS holds for %s." % _hours(Site.ups_hours(watts)) if rack.has_ups and watts > 0.0 \
				else "Its UPS is ready for a power cut." if rack.has_ups else "It has no UPS for a power cut."
		var x: float = made.box.get_center().x
		_wire(Layer.POWER, is_fed and rack.breaker_on, [Vector2(main.box.get_center().x, main.box.end.y),
				Vector2(main.box.get_center().x, RACK_BAR), Vector2(x, RACK_BAR), Vector2(x, RACK_TOP)])


func _add_cooling() -> void:
	var power: HallPower = _site.power
	var units: int = 0
	for rack: Site.Rack in _site.racks:
		units += 1 if rack.has_cooling else 0
	var is_fed: bool = _site.breaker_on and not _site.is_cut()
	var room: Point = _point("room", Layer.COOLING, State.GOOD, "Room", 8.0, LOW_TOP)
	var pc_watts: float = 0.0
	for number: int in range(1, _site.racks.size() + 1):
		pc_watts += _state.rack_watts(number, _site.id)
	var warm: float = pc_watts - _site._cooled(pc_watts)
	room.line = Units.heat(_state.temperature(_site.id), 1)
	# One watt over can come from the error of the numbers.
	room.state = State.NEAR if warm > 1.0 else State.GOOD
	room.about = "The cooling takes away all of the heat." if warm <= 1.0 \
			else "The cooling does not take away %s kW of heat. It makes the room warmer." % _kw(warm)
	room.fails = "In a hot room, the cards become slow and their parts die earlier."
	var is_water_on: bool = power != null and power.is_water_on()
	var air: Point = _point("air", Layer.COOLING, State.GOOD if units > 0 else State.NONE, "Cooling units", 146.0, LOW_TOP)
	air.line = "None" if units == 0 else "%d for %s kW" % [units, _kw(_site.air_watts())]
	air.about = "Each unit on a rack takes away %s kW of heat." % _kw(Site.COOLING_W)
	air.fails = "They stop with the main power. A UPS feeds only the PCs."
	air.path = "computer/network"
	air.button = "Go to Racks & Network"
	if units > 0 and not is_fed:
		air.state = State.BAD
		air.line = "No power"
	elif units > 0 and is_water_on:
		air.line = "Ready for a leak"
	_join_cooling(air, is_fed and not is_water_on, false)
	if power == null:
		return
	var water: Point = _point("water", Layer.COOLING, State.GOOD if power.has_water else State.NONE, "Water cooling", 284.0, LOW_TOP)
	water.line = "Not built" if not power.has_water else "Leak" if power.leak_until > 0 else "For %s kW" % _kw(HallPower.WATER_W)
	water.about = "Water takes the heat of all racks away. It draws less power than cooling units."
	water.fails = "A leak stops it until the plumber is done. Then only the cooling units on the racks help."
	water.path = "computer/power/" + HallPower.WATER
	water.button = "Go to Power"
	if power.has_water and (power.leak_until > 0 or not is_fed):
		water.state = State.BAD
		water.line = "Leak" if power.leak_until > 0 else "No power"
	if power.has_water:
		_join_cooling(water, is_fed and is_water_on, true)


## The wires from one kind of cooling to its racks.
func _join_cooling(from: Point, is_live: bool, has_all: bool) -> void:
	for number: int in range(1, _site.racks.size() + 1):
		if has_all or _site.rack(number).has_cooling:
			var x: float = find("rack_%d" % number).box.get_center().x - 12.0
			var top: Vector2 = Vector2(from.box.get_center().x, LOW_TOP)
			_wire(Layer.COOLING, is_live, [top, Vector2(top.x, COOL_BAR), Vector2(x, COOL_BAR), Vector2(x, RACK_TOP + RACK_HIGH)])


func _add_network() -> void:
	var net: Internet = _state.internet
	var fast: Point = _point("switch", Layer.NETWORK, State.GOOD, "Switch", 422.0, LOW_TOP)
	fast.line = "%d Gbit/s" % _site.switch_gb
	fast.about = "It joins the PCs of this place. A fast switch helps PCs that train one model together."
	fast.fails = "It has no fault. A slow one only makes a training of many PCs slower."
	fast.path = "computer/network"
	fast.button = "Go to Racks & Network"
	var line: Point = _point("line", Layer.NETWORK, State.BAD if net.is_out() else State.GOOD, "Internet", 566.0, LOW_TOP)
	line.line = "Out" if net.is_out() else "%s Mbit/s" % UiKit.number(net.plan().mbit)
	line.about = "%s, for %s users. All places share it." % [net.plan().name, UiKit.count(floori(net.plan().users()))]
	line.fails = "The second line carries the users." if net.has_second else "No user reaches your model. Rentals and repairs go on."
	if not net.is_out() and _state.live_model() != null and _state.target_users() >= net.users() * NEAR:
		line.state = State.NEAR
	var spare: Point = _point("spare", Layer.NETWORK, State.GOOD if net.has_second else State.NONE, "Second internet", 706.0, LOW_TOP)
	spare.line = "None" if not net.has_second else "In use" if net.is_out() else "Ready"
	spare.about = "%s carries up to %s users when the first line is out." % [net.plans.second().provider, UiKit.count(floori(net.plans.second().users()))]
	spare.fails = "Both lines do not fail in the same hour."
	for one: Point in [line, spare] as Array[Point]:
		one.path = "computer/internet"
		one.button = "Go to Internet"
	for number: int in range(1, _site.racks.size() + 1):
		var x: float = find("rack_%d" % number).box.get_center().x + 12.0
		var top: Vector2 = Vector2(fast.box.get_center().x, LOW_TOP)
		_wire(Layer.NETWORK, _site.has_power(number), [top, Vector2(top.x, NET_BAR), Vector2(x, NET_BAR), Vector2(x, RACK_TOP + RACK_HIGH)])
	var middle: float = LOW_TOP + BOX.y / 2.0
	_wire(Layer.NETWORK, not net.is_out(), [Vector2(fast.box.end.x, middle), Vector2(line.box.position.x, middle)])
	var low: float = LOW_TOP + BOX.y + 10.0
	var from: float = fast.box.get_center().x
	var to: float = spare.box.get_center().x
	_wire(Layer.NETWORK, net.is_out() and net.has_second, [Vector2(from, fast.box.end.y), Vector2(from, low), Vector2(to, low), Vector2(to, spare.box.end.y)])


## What stops when the street has no power, for this place as it is now.
func _cut_words() -> String:
	var power: HallPower = _site.power
	if power != null and power.has_generator:
		return "The generator starts, and the hall goes on."
	var bare: PackedStringArray = racks_with_no_ups()
	var words: String = "The second line takes over, but not in a fault of the full harbor. Then: " if power != null and power.has_line else ""
	if bare.is_empty():
		return words + "All racks go on until their UPS is empty. The cooling stops."
	return words + ("Rack %s stops at once." if bare.size() == 1 else "Racks %s stop at once.") % ", ".join(bare)


func _point(id: String, layer: Layer, state: State, title: String, x: float, y: float) -> Point:
	var made: Point = Point.new()
	made.id = id
	made.layer = layer
	made.state = state
	made.title = title
	made.box = Rect2(Vector2(x, y), BOX)
	points.append(made)
	return made


func _wire(layer: Layer, is_live: bool, way: Array[Vector2]) -> void:
	var made: Wire = Wire.new()
	made.layer = layer
	made.is_live = is_live
	made.points = PackedVector2Array(way)
	wires.append(made)


static func _kw(watts: float) -> String:
	return UiKit.number(watts / 1000.0, 1)


static func _hours(count: int) -> String:
	return "less than one hour" if count == 0 else "1 hour" if count == 1 else "%d hours" % count
