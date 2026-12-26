class_name PowerWords
extends RefCounted
## Why a PC has no power, in words. All screens use the same words.

## The scene of the office, and the words of the button that leads there.
const OFFICE: String = "office"
const GO_OFFICE: String = "Go to the office"


## A few words for a key of a paper, or an empty text for a PC with power.
static func short(state: GameState, machine: Machine) -> String:
	if not machine.dead_part.is_empty():
		return "a part is dead"
	if state.has_power(machine):
		return ""
	var site: Site = state.find_site(machine.site_id)
	return "power cut" if site != null and site.is_cut() and _are_breakers_on(site, machine.rack) else "no power"


## One sentence about the breaker or the power cut that turns this PC off. An empty text if the
## power is there. A dead part has its own words.
static func long(state: GameState, machine: Machine) -> String:
	var site: Site = state.find_site(machine.site_id)
	if site == null or site.has_power(machine.rack):
		return ""
	if not site.breaker_on:
		return of_place(state, site.id)
	if not site.rack(machine.rack).breaker_on:
		return "The breaker of rack %d is off." % machine.rack
	return cut(site)


## One sentence about why the lamps of a place are off, or an empty text.
static func of_place(state: GameState, site_id: String) -> String:
	var site: Site = state.find_site(site_id)
	if site == null or site.has_power(0):
		return ""
	if not site.is_office():
		return "The breaker in the garage is off."
	return cut(site) if site.breaker_on else "The main breaker of the office is off."


## The power cut, with the time of its end.
static func cut(site: Site) -> String:
	return "Power cut until %02d:00." % (site.cut_until % 24)


## The name of the dead part of a PC, or an empty text.
static func dead_name(state: GameState, machine: Machine) -> String:
	var part: Part = state.catalog.find(machine.dead_part)
	return "" if part == null else part.name


## The place that shows one PC.
static func path(machine: Machine) -> String:
	return ("%s/%d" % [OFFICE, machine.id]) if machine.site_id == Site.OFFICE else "rack/%d" % machine.id


static func _are_breakers_on(site: Site, rack: int) -> bool:
	return site.breaker_on and (site.rack(rack) == null or site.rack(rack).breaker_on)
