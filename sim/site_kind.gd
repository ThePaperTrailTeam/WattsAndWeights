class_name SiteKind
extends RefCounted
## The values in which the places of the company differ: the space, the power, the heat, and the
## rent. `GameState` asks the kind of a place, so it does not ask which place it is.

var id: String = ""
## The name of the place in a sentence, and the same name with its article.
var title: String = ""
var a_title: String = ""
## The most racks, and the places for PCs in one rack. The garage has no racks.
var max_racks: int = 0
var rack_places: int = 0
## The watts that the main breaker holds with the cooling, and the watts that each rack holds. The
## equipment of the garage adds to its limit.
var limit_w: float = 0.0
var rack_limit_w: float = 0.0
var rent_per_day: float = 0.0
## The share that a rack takes from the heat of the watts of a PC, and the degrees that one watt adds to
## the room. The equipment and the items of the garage change its values.
var rack_cut: float = 0.0
var c_per_watt: float = 0.0


## Null if there is no place with this id.
static func of(site_id: String) -> SiteKind:
	var made: SiteKind = SiteKind.new()
	made.id = site_id
	match site_id:
		Site.GARAGE:
			made.title = "garage"
			made.a_title = "a garage"
			made.limit_w = RoomPower.LIMIT_W
			made.c_per_watt = RoomPower.C_PER_WATT
		Site.OFFICE:
			made.title = "office"
			made.a_title = "an office"
			made.max_racks = Site.MAX_RACKS
			made.rack_places = Site.RACK_PLACES
			made.limit_w = Site.OFFICE_LIMIT_W
			made.rack_limit_w = Site.RACK_LIMIT_W
			made.rent_per_day = Site.OFFICE_RENT_PER_DAY
			made.rack_cut = Site.RACK_CUT
			made.c_per_watt = Site.OFFICE_C_PER_WATT
		_:
			return null
	return made


func has_racks() -> bool:
	return max_racks > 0
