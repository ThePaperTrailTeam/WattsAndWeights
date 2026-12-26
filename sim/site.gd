class_name Site
extends RefCounted
## One place of the company: the garage, or the office. It has its own breaker, power limit, and
## heat. All places share the cash, the parts, the models, and the users.

const GARAGE: String = "garage"
const OFFICE: String = "office"
## The places that a save can have after the garage. The order is the order of the game.
const LATER: Array[String] = [OFFICE]

## The places for PCs in one rack, and the space for racks in the office.
const RACK_PLACES: int = 6
const MAX_RACKS: int = 3
## The main breaker of the office holds this many watts, with the cooling.
const OFFICE_LIMIT_W: float = 30000.0
## The breaker of each rack.
const RACK_LIMIT_W: float = 7300.0
const OFFICE_RENT_PER_DAY: float = 90.0
## The move: three months of rent, the first rack with its power and its switch, and the movers.
const MOVE_PRICE: float = 15000.0
## A rack pulls cool air through each PC, so a PC gets less hot from its own watts.
const RACK_CUT: float = 0.45
## The office is larger than the garage, so a watt warms it less.
const OFFICE_C_PER_WATT: float = 0.002
## One cooling unit takes away this heat, and it draws this part of the heat as power.
const COOLING_W: float = 7300.0
const COOLING_DRAW: float = 0.4
const RACK_PRICE: float = 900.0
const COOLING_PRICE: float = 2200.0
## The speeds of a switch in Gbit/s. The first rack comes with the slowest one.
const SWITCH_SPEEDS: Array[int] = [1, 10, 100]
const SWITCH_PRICES: Dictionary[int, float] = {1: 0.0, 10: 1600.0, 100: 9000.0}
## The network card for one place in a rack. A switch comes with a card for each place.
const CARD_PRICES: Dictionary[int, float] = {1: 0.0, 10: 100.0, 100: 500.0}


## One rack of the office.
class Rack:
	var breaker_on: bool = true
	var has_cooling: bool = false


var id: String = GARAGE
var breaker_on: bool = true
## The garage has none.
var racks: Array[Rack] = []
## The speed of the network between the PCs of the office, in Gbit/s.
var switch_gb: int = 1
## The temperature of the room in the present step. `GameState` sets it.
var room_c: float = RoomPower.ROOM_C


static func garage() -> Site:
	return Site.new()


## The office on its first day: one empty rack with no cooling.
static func office() -> Site:
	var made: Site = Site.new()
	made.id = OFFICE
	made.racks.append(Rack.new())
	return made


func is_office() -> bool:
	return id == OFFICE


## The name of the place in a sentence.
func title() -> String:
	return "office" if is_office() else "garage"


func rent_per_hour() -> float:
	return OFFICE_RENT_PER_DAY / 24.0 if is_office() else 0.0


## The rack with this number, from 1. Null if there is none.
func rack(number: int) -> Rack:
	return racks[number - 1] if number >= 1 and number <= racks.size() else null


## An empty rack, with a network card for each of its places.
func rack_price() -> float:
	return RACK_PRICE + CARD_PRICES[switch_gb] * float(RACK_PLACES)


## A switch, with a network card for each place in the racks of now.
func switch_price(gb: int) -> float:
	return SWITCH_PRICES[gb] + CARD_PRICES[gb] * float(RACK_PLACES * racks.size())


## True if a PC in this rack gets power. The garage has the rack 0.
func has_power(rack_number: int) -> bool:
	if not breaker_on:
		return false
	var found: Rack = rack(rack_number)
	return found == null or found.breaker_on


## The watts of the cooling units, for PCs that draw this many watts.
func cooling_watts(pc_watts: float) -> float:
	return _cooled(pc_watts) * COOLING_DRAW


## The temperature of the office, for PCs that draw this many watts.
func office_temperature(pc_watts: float) -> float:
	return RoomPower.ROOM_C + (pc_watts - _cooled(pc_watts)) * OFFICE_C_PER_WATT


## The heat that the cooling units take away. With no main power, they stand still.
func _cooled(pc_watts: float) -> float:
	if not breaker_on:
		return 0.0
	var most: float = 0.0
	for one: Rack in racks:
		if one.has_cooling:
			most += COOLING_W
	return minf(pc_watts, most)


func to_dict() -> Dictionary:
	return {
		"id": id, "breaker_on": breaker_on, "switch_gb": switch_gb,
		"racks": racks.map(func(one: Rack) -> Dictionary: return {
			"breaker_on": one.breaker_on, "has_cooling": one.has_cooling}),
	}


## The values must also agree. `read.ok` is false if they do not.
static func from_dict(d: Dictionary, read: GameState.Reader) -> Site:
	var made: Site = Site.new()
	made.id = read.text(d, "id")
	made.breaker_on = read.flag(d, "breaker_on")
	made.switch_gb = read.integer(d, "switch_gb", 1, SWITCH_SPEEDS[-1])
	for entry: Dictionary in read.dictionaries(d, "racks"):
		var one: Rack = Rack.new()
		one.breaker_on = read.flag(entry, "breaker_on")
		one.has_cooling = read.flag(entry, "has_cooling")
		made.racks.append(one)
	if not LATER.has(made.id) or not SWITCH_SPEEDS.has(made.switch_gb) or made.racks.is_empty() or made.racks.size() > MAX_RACKS:
		read.ok = false
	return made
