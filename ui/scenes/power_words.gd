class_name PowerWords
extends RefCounted
## Why a PC has no power, in words. All screens use the same words.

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
	if not site.has_racks():
		return "The breaker in the garage is off."
	return cut(site) if site.breaker_on else "The main breaker of the %s is off." % site.kind.title


## The words of the button that leads to a place. The scene of a full room has the name of its place.
static func go_to(site_id: String) -> String:
	return "Go to the %s" % SiteKind.of(site_id).title


## The power cut, with the time of its end.
static func cut(site: Site) -> String:
	return "Power cut until %02d:00." % (site.cut_until % 24)


## The generator of the hall, with the time of the end of the cut and the price of its fuel.
static func generator(site: Site, watts: float) -> String:
	return "The generator feeds the hall until %02d:00. The fuel costs %s each hour." % [
			site.cut_until % 24, UiKit.money(site.power.fuel_per_hour(watts))]


## A leak in the water cooling of the hall, with the time of its end.
static func leak(power: HallPower) -> String:
	return "A water pipe leaks. The plumber is done at %02d:00." % (power.leak_until % 24)


## The second line while the first one is dead, with the time of its end.
static func second_line(power: HallPower) -> String:
	return "The second line feeds the hall. The first one is back at %02d:00." % (power.line_out_until % 24)


## The name of the dead part of a PC, or an empty text.
static func dead_name(state: GameState, machine: Machine) -> String:
	var part: Part = state.catalog.find(machine.dead_part)
	return "" if part == null else part.name


## The place that shows one PC.
static func path(machine: Machine) -> String:
	return "%s/%d" % ["rack" if machine.site_id == Site.GARAGE else machine.site_id, machine.id]


static func _are_breakers_on(site: Site, rack: int) -> bool:
	return site.breaker_on and (site.rack(rack) == null or site.rack(rack).breaker_on)
