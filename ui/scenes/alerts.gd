class_name Alerts
extends RefCounted
## The things that need attention now. The list comes from the state and not from events,
## so it is also correct after a load.

## One thing, and the place where the player can correct it.
class Alert:
	## `breaker`, `hot`, `cash`, `line`, `off`, `idle`, or `delivery`.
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
	var room_c: float = state.temperature()
	for machine: Machine in state.machines:
		var celsius: float = machine.temperature(room_c)
		if celsius > RoomPower.HOT_C:
			found.append(_make("hot", "%s is at %d °C. It runs at %d percent of its speed." % [
				machine.name, roundi(celsius), roundi(RoomPower.speed_factor(celsius) * 100.0)],
				"rack/%d" % machine.id, "Go to the rack", true, machine.id))
	if state.cash < 0.0:
		found.append(_make("cash", "The cash is below zero: %s." % UiKit.cash(state.cash),
				"computer/models", "Go to the models", true))
	if state.internet.is_out():
		found.append(_make("line", InternetApp.state_text(state), "computer/internet", "Show the line", false))
	if state.breaker_on:
		for machine: Machine in state.machines:
			if machine.job != Machine.Job.IDLE:
				continue
			var path: String = "rack/%d" % machine.id
			if not machine.is_on:
				found.append(_make("off", "%s is off. Its power supply is too small." % machine.name,
						path, "Go to the rack", false, machine.id))
			else:
				found.append(_make("idle", "%s has no job." % machine.name, path, "Go to the rack",
						false, machine.id))
	if not state.orders.is_empty():
		var count: int = state.orders.size()
		found.append(_make("delivery", "%s on the way. The delivery comes at %02d:00." % [
			"1 part is" if count == 1 else "%d parts are" % count, GameState.DELIVERY_HOUR],
			"workshop", "Go to the workshop", false))
	return found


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
