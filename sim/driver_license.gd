class_name DriverLicense
extends RefCounted
## The license of the driver for a GeForce card does not permit a data center. A hall with such cards gets
## a very polite letter some times a year, with a small fee for each card. The dates count from the day of the move,
## so no save needs them. All functions are static.

const NAME: String = "GeForce"
## The first letter comes on this day after the move, and then one comes each time after `EVERY_DAYS`.
const FIRST_DAY: int = 21
const EVERY_DAYS: int = 90
## The hour of the day at which the lawyer has the first coffee.
const HOUR: int = 10
## The dollars of each letter for one card.
const FEE: float = 25.0


## The cards in the hall that the license does not permit there. A card with no power counts too.
static func cards(state: GameState) -> int:
	var count: int = 0
	for machine: Machine in state.machines_in(Site.HALL):
		for card: Part in machine.build.parts_in("gpu"):
			count += int(card.real_name.contains(NAME))
	return count


## The event of a letter in this hour, or an empty dictionary.
static func letter(state: GameState) -> Dictionary:
	var hall: Site = state.find_site(Site.HALL)
	if hall == null or state.hour % 24 != HOUR:
		return {}
	var day: int = state.hour / 24 - hall.since / 24 - FIRST_DAY
	if day < 0 or day % EVERY_DAYS != 0:
		return {}
	var count: int = cards(state)
	return {} if count == 0 else {"type": "driver_letter", "cards": count, "cost": roundi(FEE * float(count))}
