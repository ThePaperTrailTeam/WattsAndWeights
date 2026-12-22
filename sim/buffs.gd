class_name Buffs
extends RefCounted
## The small effects of the items. All functions are static.

const VALUES: Array[String] = [
	"user_growth", "training_speed", "idle_watts", "room_heat", "sell_share",
]
## All items together change one value by no more than this share.
const LIMIT: float = 0.10


## The share that these items add to a value. 0.02 is 2 percent more, and 0 is no change.
static func total(items: Array[StoreItem], value: String) -> float:
	var sum: float = 0.0
	for item: StoreItem in items:
		if item.value == value:
			sum += item.amount
	return clampf(sum, -LIMIT, LIMIT)
