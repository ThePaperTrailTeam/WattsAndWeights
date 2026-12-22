class_name RoomPower
extends RefCounted
## The breaker and the heat of the garage. All functions are static.

## One 16 A circuit at 230 V.
const LIMIT_W: float = 3680.0
const ROOM_C: float = 20.0
const C_PER_WATT: float = 0.008
## A machine runs at full speed up to this temperature.
const HOT_C: float = 80.0
## At this temperature and above, a machine runs at the lowest speed.
const SLOWEST_C: float = 100.0
const SLOWEST_FACTOR: float = 0.5


## The temperature of the room. `buff` is the buff of the heat.
static func temperature(watts: float, buff: float = 0.0) -> float:
	return ROOM_C + warming(watts, buff)


## The degrees that these watts add to the room.
static func warming(watts: float, buff: float) -> float:
	return watts * C_PER_WATT * (1.0 + buff)


## The speed of a machine at its own temperature, from 0.5 to 1.
static func speed_factor(machine_c: float) -> float:
	var share: float = clampf(inverse_lerp(HOT_C, SLOWEST_C, machine_c), 0.0, 1.0)
	return lerpf(1.0, SLOWEST_FACTOR, share)
