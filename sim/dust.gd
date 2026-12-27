class_name Dust
extends GameArea
## The dust in each place of the company, from 0 to 1. It grows with the time, and faster in a warm room. Above a small
## amount, it makes the room warmer and kills parts sooner. One can of compressed air removes all of it.

const DAY: int = 24
## The days in which a room of the usual temperature gets the full amount. The hall has filters.
const FULL_DAYS: Dictionary[String, float] = {Site.GARAGE: 150.0, Site.OFFICE: 220.0, Site.HALL: 300.0}
## Each degree above the usual temperature makes the dust faster by this part, because the fans turn faster.
const FOR_DEGREE: float = 0.03
const MOST_SPEED: float = 2.0
## Less dust than this does nothing.
const HARMLESS: float = 0.2
## With the full amount of dust, a room is this many degrees warmer, and parts die this much more often.
const WARMING: float = 6.0
const FAULTS: float = 1.0
## The air for one place, in dollars.
const COST: Dictionary[String, float] = {Site.GARAGE: 8.0, Site.OFFICE: 35.0, Site.HALL: 140.0}
## A person who cleans for the player waits for this amount.
const TO_CLEAN: float = 0.4

## The dust of each place, by the id of the place.
var amounts: Dictionary[String, float] = {}


func key() -> String:
	return "dust"


func of(site_id: String) -> float:
	return amounts.get(site_id, 0.0)


## The part of the harm that the dust of this place does, from 0 to 1.
func harm(site_id: String) -> float:
	return maxf(of(site_id) - HARMLESS, 0.0) / (1.0 - HARMLESS)


## The degrees that the dust adds to this place.
func warming(site_id: String) -> float:
	return harm(site_id) * WARMING


func step(state: GameState) -> void:
	if state.hour % DAY != 0:
		return
	for site: Site in state.sites:
		if state.machines_in(site.id).is_empty():
			continue
		var speed: float = clampf(1.0 + (state.temperature(site.id) - RoomPower.ROOM_C) * FOR_DEGREE, 1.0, MOST_SPEED)
		amounts[site.id] = minf(of(site.id) + speed / FULL_DAYS[site.id], 1.0)


func clean_problem(state: GameState, site_id: String) -> String:
	if state.find_site(site_id) == null:
		return "You do not have this place."
	if of(site_id) < HARMLESS:
		return "There is almost no dust."
	return "" if state.cash >= COST[site_id] else state._price_text("Compressed air", COST[site_id])


## Blows out all PCs of this place.
func clean(state: GameState, site_id: String) -> String:
	var problem: String = clean_problem(state, site_id)
	if not problem.is_empty():
		return problem
	remove(state, site_id)
	return state._done()


## The cleaning with no check. It sends no signal, so a person can do it inside of an hour.
func remove(state: GameState, site_id: String) -> void:
	amounts[site_id] = 0.0
	state._pay("items", -COST[site_id])
	state._read_rooms()
	for run: TrainingRun in state.runs:
		TrainingRules._read_run(state, run)


func to_dict() -> Dictionary:
	return {"amounts": amounts.duplicate()}


func read(data: Dictionary, _state: GameState) -> void:
	amounts.clear()
	var reader: SaveReader = SaveReader.new()
	var found: Dictionary = reader.dictionary(data, "amounts")
	for id: String in FULL_DAYS:
		if found.has(id):
			amounts[id] = reader.number(found, id, 0.0, 1.0)
