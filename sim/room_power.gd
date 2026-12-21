class_name RoomPower
extends RefCounted
## The breaker and the heat of the garage. All functions are static.

## One 16 A circuit at 230 V.
const LIMIT_W: float = 3680.0
const ROOM_C: float = 20.0
const C_PER_WATT: float = 0.008
## Cards run at full speed up to this temperature.
const FULL_SPEED_C: float = 35.0
## At this temperature and above, cards run at the lowest speed.
const SLOWEST_C: float = 55.0
const SLOWEST_FACTOR: float = 0.5


static func temperature(watts: float) -> float:
	return ROOM_C + watts * C_PER_WATT


## The speed of the cards from 0.5 to 1.
static func heat_factor(celsius: float) -> float:
	var share: float = clampf(inverse_lerp(FULL_SPEED_C, SLOWEST_C, celsius), 0.0, 1.0)
	return lerpf(1.0, SLOWEST_FACTOR, share)
