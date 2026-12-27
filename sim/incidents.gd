class_name Incidents
extends GameArea
## The reports about the large failures. Each one has a chain of three to five lines, from what happened to why it
## happened, and the last line says what helps. The area reads the events of the other areas and sends none.

const DAY: int = 24
const MOST: int = 20
const MOST_LINES: int = 5
const LONGEST: int = 240
## The same failure at the same thing gets no second report in this many hours.
const AGAIN: int = 72
## A dead part gets a report when the room makes the parts die faster than this, or when no new part is there.
const MORE_FAULTS: float = 1.1


class Report:
	var hour: int
	var title: String
	var lines: PackedStringArray = PackedStringArray()


var reports: Array[Report] = []


func key() -> String:
	return "incidents"


func mail(state: GameState, event: Dictionary) -> void:
	match event["type"]:
		"breaker_tripped":
			_add(state, "The breaker of the garage tripped", _breaker(state, event, Site.GARAGE, 0))
		"office_tripped":
			var room: String = SiteKind.of(event["site"]).title
			var rack: int = event["rack"]
			_add(state, "The main breaker of the %s tripped" % room if rack == 0 else "The breaker of rack %d tripped" % rack,
					_breaker(state, event, event["site"], rack))
		"supply_overload":
			_add(state, "%s shut down" % event["machine"], [
				"%s needed %d W. Its power supply gives %d W." % [event["machine"], event["watts"], event["capacity"]],
				"The parts were chosen for a smaller load, or a new part came later.",
				"What helps: a larger power supply, or a graphics card that needs less."])
		"pc_fault", "used_fault":
			var machine: Machine = state.find_machine(event["machine_id"])
			var site: Site = state.find_site(machine.site_id)
			if event["type"] == "used_fault" or not event["has_spare"] or FaultRules.rate_of(state, site) > MORE_FAULTS:
				_add(state, "A part of %s died" % machine.name, _dead_part(state, event, site))
		"power_cut":
			_add(state, "A power cut in the %s" % SiteKind.of(event["site"]).title, _power_cut(state, event))
		"line_out":
			_add(state, "The internet went out", [
				"The line of %s was out for %d hours." % [event["provider"], event["hours"]],
				"No user can reach a model without the line, so no user pays.",
				"There was no second line.",
				"What helps: a second line, or a larger plan with fewer outages."])
		"data_case":
			_add(state, "A court looked at %s" % event["name"], [
				"The case cost %s and some trust." % Money.text(event["cost"]),
				"The text of %s has the source '%s'." % [event["name"], event["source"]],
				"Nobody asked the people who wrote it.",
				"The company has a lawyer, and it still happened." if state.person(Staff.LAWYER) != null else "The company has no lawyer.",
				"What helps: text with a license, and a lawyer."])


static func _breaker(state: GameState, event: Dictionary, site_id: String, rack: int) -> Array[String]:
	var machines: Array[Machine] = state.machines_in(site_id).filter(
			func(one: Machine) -> bool: return rack == 0 or one.rack == rack)
	var lines: Array[String] = [
		"The PCs and the devices needed %d W. The breaker permits %d W." % [event["watts"], event["limit"]],
	]
	var largest: Machine = null
	for one: Machine in machines:
		if largest == null or one.load_watts > largest.load_watts:
			largest = one
	if largest != null:
		lines.append("%s behind it. %s needs the most: %d W." % [
				"One PC is" if machines.size() == 1 else "%d PCs are" % machines.size(), largest.name, ceili(largest.load_watts)])
	lines.append("A breaker that trips turns off all of them, not only the last one.")
	lines.append("What helps: stop one PC first, or get a place with more power." if site_id == Site.GARAGE
			else "What helps: put some PCs into a different rack.")
	return lines


static func _dead_part(state: GameState, event: Dictionary, site: Site) -> Array[String]:
	var lines: Array[String] = ["%s died, so %s is off." % [event["part"], event["machine"]]]
	if event["type"] == "used_fault":
		lines.append("The part was a used one, with %d hours before you got it." % event["hours"])
	var dust: float = state.dust().of(site.id) if state.dust() != null else 0.0
	if dust >= Dust.HARMLESS:
		lines.append("The dust in the %s was at %d percent. Dusty parts die sooner." % [site.kind.title, roundi(dust * 100.0)])
	if state.effect("fault_rate") > MORE_FAULTS:
		lines.append("An event in the world makes more parts die now. The logbook has it.")
	if lines.size() == 1:
		lines.append("The room was clean. Each part dies one day, and this was the day.")
	if not event["has_spare"] and lines.size() < MOST_LINES - 1:
		lines.append("No new part was on the shelf, so the repair waits for a delivery.")
	lines.append("What helps: compressed air, and a spare part on the shelf." if dust >= Dust.HARMLESS else "What helps: a spare part on the shelf.")
	return lines


static func _power_cut(state: GameState, event: Dictionary) -> Array[String]:
	var site: Site = state.find_site(event["site"])
	var count: int = site.racks.filter(func(one: Site.Rack) -> bool: return one.has_ups).size()
	var lines: Array[String] = [
		"The street had no electricity for %d hours." % event["hours"],
		"%d of %d racks had a battery." % [count, site.racks.size()],
	]
	if site.power != null:
		lines.append("The generator started after one hour." if site.power.has_generator else "The hall has no generator.")
	lines.append("A PC that loses its power can lose a part, too.")
	lines.append("What helps: a battery in each rack." if site.power == null or site.power.has_generator
			else "What helps: a battery in each rack, and a generator.")
	return lines


func _add(state: GameState, title: String, lines: Array[String]) -> void:
	for one: Report in reports:
		if one.title == title and state.hour - one.hour < AGAIN:
			return
	var made: Report = Report.new()
	made.hour = state.hour
	made.title = title.left(LONGEST)
	for line: String in lines:
		made.lines.append(line.left(LONGEST))
	reports.append(made)
	if reports.size() > MOST:
		reports.remove_at(0)


# ---------------------------------------------------------------- the save

func to_dict() -> Dictionary:
	var list: Array = []
	for one: Report in reports:
		list.append({"hour": one.hour, "title": one.title, "lines": Array(one.lines)})
	return {"reports": list}


func read(data: Dictionary, state: GameState) -> void:
	reports.clear()
	for entry: Dictionary in SaveReader.new().dictionaries(data, "reports"):
		var reader: SaveReader = SaveReader.new()
		var one: Report = Report.new()
		one.hour = reader.integer(entry, "hour", 0, state.hour)
		one.title = reader.text(entry, "title")
		one.lines = PackedStringArray(reader.texts(entry, "lines"))
		var is_short: bool = Array(one.lines).all(func(line: String) -> bool: return line.length() <= LONGEST)
		if reader.ok and is_short and one.title.length() <= LONGEST and one.lines.size() <= MOST_LINES and reports.size() < MOST:
			reports.append(one)
