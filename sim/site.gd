class_name Site
extends RefCounted
## One place of the company: the garage, the office, or the hall. It has its own breaker, power limit, and
## heat. All places share the cash, the parts, the models, and the users.

const GARAGE: String = "garage"
const OFFICE: String = "office"
const HALL: String = "hall"
## The places that a save can have after the garage. The order is the order of the game.
const LATER: Array[String] = [OFFICE, HALL]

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
## The UPS of one rack: a battery that holds its PCs in a power cut, but not the cooling.
const UPS_PRICE: float = 900.0
const UPS_WH: float = 15000.0
## The speeds of a switch in Gbit/s. The first rack comes with the slowest one.
const SWITCH_SPEEDS: Array[int] = [1, 10, 100]
const SWITCH_PRICES: Dictionary[int, float] = {1: 0.0, 10: 1600.0, 100: 9000.0}
## The network card for one place in a rack. A switch comes with a card for each place.
const CARD_PRICES: Dictionary[int, float] = {1: 0.0, 10: 100.0, 100: 500.0}


## One rack of a place.
class Rack:
	var breaker_on: bool = true
	var has_cooling: bool = false
	var has_ups: bool = false
	## The energy in the battery. It is full again when the power is back.
	var ups_wh: float = 0.0


## The id and all values that depend on it.
var kind: SiteKind = SiteKind.of(GARAGE)
var id: String:
	get:
		return kind.id
var breaker_on: bool = true
## The garage has none.
var racks: Array[Rack] = []
## The speed of the network between the PCs of this place, in Gbit/s.
var switch_gb: int = 1
## The hour in which the power cut of now ends, or 0 if the street has power.
var cut_until: int = 0
## The hour of the move.
var since: int = 0
## The temperature of the room in the present step. `GameState` sets it.
var room_c: float = RoomPower.ROOM_C
## The contract, the water cooling, and the generator of the hall. Null for each other place.
var power: HallPower = null


static func garage() -> Site:
	return Site.new()


## The office on its first day: one empty rack with no cooling.
static func office(hour: int = 0) -> Site:
	return _with_racks(OFFICE, hour)


## The hall on its first day: one empty rack with no cooling, as in the office.
static func hall(hour: int = 0) -> Site:
	var made: Site = _with_racks(HALL, hour)
	made.power = HallPower.new()
	return made


static func _with_racks(site_id: String, hour: int) -> Site:
	var made: Site = Site.new()
	made.kind = SiteKind.of(site_id)
	made.since = hour
	made.racks.append(Rack.new())
	return made


## True for a place where the PCs stand in racks. Each rack has its own breaker, and parts can die there.
func has_racks() -> bool:
	return kind.has_racks()


## The watts that the main breaker holds with the cooling. The equipment of the garage adds to its limit.
func limit_w() -> float:
	return kind.limit_w if power == null else power.contract_w


func rent_per_day() -> float:
	return kind.rent_per_day + kind.rack_rent_per_day * float(racks.size())


func rent_per_hour() -> float:
	return rent_per_day() / 24.0


## The rack with this number, from 1. Null if there is none.
func rack(number: int) -> Rack:
	return racks[number - 1] if number >= 1 and number <= racks.size() else null


## An empty rack, with a network card for each of its places.
func rack_price() -> float:
	return RACK_PRICE + CARD_PRICES[switch_gb] * float(kind.rack_places)


## A switch, with a network card for each place in the racks of now.
func switch_price(gb: int) -> float:
	return SWITCH_PRICES[gb] + CARD_PRICES[gb] * float(kind.rack_places * racks.size())


## True if a PC in this rack gets power. The garage has the rack 0.
func has_power(rack_number: int) -> bool:
	if not breaker_on:
		return false
	var found: Rack = rack(rack_number)
	if is_cut() and (found == null or found.ups_wh <= 0.0):
		return false
	return found == null or found.breaker_on


## True while the place gets no power from the street, and no generator feeds it.
func is_cut() -> bool:
	return cut_until > 0 and (power == null or not power.is_running)


## The hours that the full UPS of a rack holds these watts, with no fraction. It has power for one
## full hour or for none of it.
static func ups_hours(watts: float) -> int:
	return floori(UPS_WH / maxf(watts, 1.0))


## The watts of the cooling units, for PCs that draw this many watts.
func cooling_watts(pc_watts: float) -> float:
	return _cooled(pc_watts) * (COOLING_DRAW if power == null else power.draw())


## The temperature of a place with racks, for PCs that draw this many watts.
func temperature_at(pc_watts: float) -> float:
	return RoomPower.ROOM_C + (pc_watts - _cooled(pc_watts)) * kind.c_per_watt


## The heat that the cooling units take away. With no main power, they stand still. The batteries
## are only for the PCs.
func _cooled(pc_watts: float) -> float:
	if not breaker_on or is_cut():
		return 0.0
	return minf(pc_watts, air_watts()) if power == null else power.cooled(pc_watts, air_watts())


## The heat that all cooling units on the racks can take away.
func air_watts() -> float:
	var most: float = 0.0
	for one: Rack in racks:
		if one.has_cooling:
			most += COOLING_W
	return most


func to_dict() -> Dictionary:
	var d: Dictionary = {
		"id": id, "breaker_on": breaker_on, "switch_gb": switch_gb,
		"cut_until": cut_until, "since": since,
		"racks": racks.map(func(one: Rack) -> Dictionary: return {
			"breaker_on": one.breaker_on, "has_cooling": one.has_cooling,
			"has_ups": one.has_ups, "ups_wh": one.ups_wh}),
	}
	if power != null:
		d["power"] = power.to_dict()
	return d


## The values must also agree. `read.ok` is false if they do not.
static func from_dict(d: Dictionary, now: int, read: SaveReader) -> Site:
	var made: Site = Site.new()
	var site_id: String = read.text(d, "id")
	if not LATER.has(site_id):
		read.ok = false
		return made
	made.kind = SiteKind.of(site_id)
	made.breaker_on = read.flag(d, "breaker_on")
	made.switch_gb = read.integer(d, "switch_gb", 1, SWITCH_SPEEDS[-1])
	var longest: int = FaultBook.CUT_HIGH
	if site_id == HALL:
		longest += HallPower.MORE_HOURS + HallPower.HARBOR_HOURS
		made.power = HallPower.from_dict(d.get("power"), now)
	made.cut_until = read.integer(d, "cut_until", 0, now + longest)
	made.since = read.integer(d, "since", 0, now)
	for entry: Dictionary in read.dictionaries(d, "racks"):
		var one: Rack = Rack.new()
		one.breaker_on = read.flag(entry, "breaker_on")
		one.has_cooling = read.flag(entry, "has_cooling")
		one.has_ups = read.flag(entry, "has_ups")
		one.ups_wh = read.number(entry, "ups_wh", 0.0, UPS_WH if one.has_ups else 0.0)
		made.racks.append(one)
	if not SWITCH_SPEEDS.has(made.switch_gb) or made.racks.is_empty() or made.racks.size() > made.kind.max_racks:
		read.ok = false
	return made
