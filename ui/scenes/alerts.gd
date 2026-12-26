class_name Alerts
extends RefCounted
## The things that need attention now. The list comes from the state and not from events,
## so it is also correct after a load.

## One thing, and the place where the player can correct it.
class Alert:
	## `breaker`, `hot`, `cash`, `line`, `cut`, `dead`, `off`, `idle`, or `delivery`.
	var kind: String
	## The machine of this alert, or 0.
	var machine_id: int = 0
	var text: String
	## The place, as in `GameScene`, and the text of the button that leads there.
	var path: String
	var action: String
	## Red is only for a tripped breaker, a hot machine, and cash below zero.
	var is_red: bool = false


## The warnings come first.
static func list(state: GameState) -> Array[Alert]:
	var found: Array[Alert] = []
	if not state.breaker_on:
		found.append(_make("breaker", "The breaker is off, so no machine has power.",
				"garage", "Go to the garage", true))
	var office: Site = state.find_site(Site.OFFICE)
	if office != null:
		_add_office(found, office)
	for machine: Machine in state.machines:
		var celsius: float = machine.temperature(state.room_of(machine))
		if celsius > RoomPower.HOT_C:
			found.append(_make("hot", "%s is at %d °C. It runs at %d percent of its speed." % [
				machine.name, roundi(celsius), roundi(RoomPower.speed_factor(celsius) * 100.0)],
				PowerWords.path(machine), "Go to the rack", true, machine.id))
	if state.cash < 0.0:
		found.append(_make("cash", "The cash is below zero: %s." % UiKit.cash(state.cash),
				"computer/models", "Go to the models", true))
	if state.internet.is_out():
		found.append(_make("line", InternetApp.state_text(state), "computer/internet", "Show the line", false))
	# The office can have many PCs with no job, so they share one line.
	var idle: Array[Machine] = state.machines_in(Site.OFFICE).filter(func(machine: Machine) -> bool:
		return machine.is_on and machine.job == Machine.Job.IDLE and state.has_power(machine))
	for machine: Machine in state.machines:
		var path: String = PowerWords.path(machine)
		if not machine.dead_part.is_empty():
			found.append(_make("dead", "%s is off. This part is dead: %s." % [
				machine.name, PowerWords.dead_name(state, machine)], path, "Go to the rack", false, machine.id))
		elif machine.job != Machine.Job.IDLE or not state.has_power(machine):
			continue
		elif not machine.is_on:
			found.append(_make("off", "%s is off. Its power supply is too small." % machine.name,
					path, "Go to the rack", false, machine.id))
		elif idle.size() > 1 and idle.has(machine):
			if machine == idle[0]:
				found.append(_make("idle", "%d PCs in the office have no job." % idle.size(), path,
						"Go to the rack", false, machine.id))
		else:
			found.append(_make("idle", "%s has no job." % machine.name, path, "Go to the rack",
					false, machine.id))
	if not state.orders.is_empty():
		var count: int = state.orders.size()
		found.append(_make("delivery", "%s on the way. The delivery comes at %02d:00." % [
			"1 part is" if count == 1 else "%d parts are" % count, GameState.DELIVERY_HOUR],
			"workshop", "Go to the workshop", false))
	return found


## The breakers of the office and the power cut. The main breaker hides the ones of the racks.
static func _add_office(found: Array[Alert], office: Site) -> void:
	if office.is_cut():
		found.append(_make("cut", "The office has no power from the street. %s" % PowerWords.cut(office),
				PowerWords.OFFICE, PowerWords.GO_OFFICE, false))
	if not office.breaker_on:
		found.append(_make("breaker", "The main breaker of the office is off, so no rack has power.",
				PowerWords.OFFICE, PowerWords.GO_OFFICE, true))
		return
	for number: int in range(1, office.racks.size() + 1):
		if not office.rack(number).breaker_on:
			found.append(_make("breaker", "The breaker of rack %d is off." % number,
					PowerWords.OFFICE, PowerWords.GO_OFFICE, true))


static func _make(kind: String, text: String, path: String, action: String, is_red: bool,
		machine_id: int = 0) -> Alert:
	var made: Alert = Alert.new()
	made.kind = kind
	made.text = text
	made.path = path
	made.action = action
	made.is_red = is_red
	made.machine_id = machine_id
	return made
