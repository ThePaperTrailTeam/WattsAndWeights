class_name FaultBook
extends RefCounted
## The faults of the office: the dead parts of the PCs.
##
## They are a pure function of the seed of the game, as the outages in `Internet`. Thus they are
## the same at each speed, and no command moves them.

## Each PC of the office has one fault in this many days.
const FAULT_DAYS: int = 120
## How often each type of part dies. The other types never die.
const WEIGHTS: Dictionary[String, int] = {
	"psu": 4, "memory": 3, "storage": 3, "gpu": 2, "cooler": 2, "motherboard": 1,
}


## True if this PC has its fault in this hour.
static func is_fault(seed_value: int, machine_id: int, hour: int) -> bool:
	var length: int = FAULT_DAYS * 24
	var rng: RandomNumberGenerator = _rng("fault %d %d %d" % [seed_value, machine_id, hour / length])
	return rng.randi_range(0, length - 1) == hour % length


## The part that dies, or null for a PC with none of these parts.
static func dead_part(build: PcBuild, seed_value: int, machine_id: int, hour: int) -> Part:
	var total: int = 0
	for part: Part in build.all_parts():
		total += WEIGHTS.get(part.type, 0)
	if total == 0:
		return null
	var left: int = _rng("part %d %d %d" % [seed_value, machine_id, hour]).randi_range(1, total)
	for part: Part in build.all_parts():
		left -= WEIGHTS.get(part.type, 0)
		if left <= 0:
			return part
	return null


static func _rng(words: String) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(words)
	return rng
