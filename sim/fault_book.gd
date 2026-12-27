class_name FaultBook
extends RefCounted
## The faults of the office and of the hall: the dead parts of the PCs, and the power cuts of the street.
##
## Both are a pure function of the seed of the game, as the outages in `Internet`. Thus they are
## the same at each speed, and no command moves them.

## Each PC in a rack has one fault in this many days.
const FAULT_DAYS: int = 120
## The street of each place has one power cut in this many days.
const CUT_DAYS: int = 45
const CUT_LOW: int = 1
const CUT_HIGH: int = 4
## A place has no power cut in this many days after it opens.
const QUIET_DAYS: int = 14
## A PC that loses its power in a cut has this chance of a dead part.
const CUT_CHANCE: float = 0.08
## How often each type of part dies. The other types never die.
const WEIGHTS: Dictionary[String, int] = {
	"psu": 4, "memory": 3, "storage": 3, "gpu": 2, "cooler": 2, "motherboard": 1,
}


## True if this PC has its fault in this hour.
static func is_fault(seed_value: int, machine_id: int, hour: int) -> bool:
	var length: int = FAULT_DAYS * 24
	var rng: RandomNumberGenerator = _rng("fault %d %d %d" % [seed_value, machine_id, hour / length])
	return rng.randi_range(0, length - 1) == hour % length


## The random numbers of one hour for the faults above or below the usual rate.
static func more_faults(seed_value: int, site_id: String, hour: int) -> RandomNumberGenerator:
	return _rng("more %d %s %d" % [seed_value, site_id, hour])


## The random numbers of a used part in one hour, and of the new advert of one day.
static func used_faults(part_id: String, hour: int) -> RandomNumberGenerator:
	return _rng("worn %s %d" % [part_id, hour])


static func used_adverts(seed_value: int, day: int) -> RandomNumberGenerator:
	return _rng("used %d %d" % [seed_value, day])


## True if this PC gets a dead part because its power went away in this hour.
static func is_hurt(seed_value: int, machine_id: int, hour: int) -> bool:
	return _rng("hurt %d %d %d" % [seed_value, machine_id, hour]).randf() < CUT_CHANCE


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


## The first hour of the power cut in the part of the time that has this hour, and the hour after it. The
## office and the hall are in different streets, so each one has its own cuts.
static func cut(seed_value: int, hour: int, site_id: String = Site.OFFICE) -> Vector2i:
	var length: int = CUT_DAYS * 24
	var rng: RandomNumberGenerator = _rng("cut %d %d%s" % [
		seed_value, hour / length, "" if site_id == Site.OFFICE else " " + site_id])
	var hours: int = rng.randi_range(CUT_LOW, CUT_HIGH)
	var start: int = hour / length * length + rng.randi_range(0, length - hours)
	return Vector2i(start, start + hours)


static func _rng(words: String) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(words)
	return rng
