class_name FaultRules
extends RefCounted
## The dead parts, the power cuts, and the events of the hall power, at the end of each hour. `FaultBook` says when.
## Its events are:
## `pc_fault`: a part of a PC in a rack died. `machine`, `machine_id`, `part`, and `has_spare`.
## `power_cut`: `hours`, `until` as a time of the day, and `site`. `power_back`: `site`.
## The hall only: `power_line_cut`: `hours`, `until`, while the second line carries it. `generator_on`. `generator_test`:
## `cost`. `power_work_done`: `work` as an id of `HallPower.WORKS`, and its `name`. `water_leak`: `hours`, `until`, `cost`.
## `leak_fixed`. `hall_load`: `percent` of the contract of `kw`. `driver_letter`: `cards` and `cost`, from `DriverLicense`.


## The faults and the power cuts of the places with racks, at the end of the hour.
static func _step_faults(state: GameState) -> void:
	var count: int = state._events.size()
	# The loop reads each PC, so it does not ask the state for these values each time.
	var seed_value: int = state.rng.seed
	var hour: int = state.hour
	for site: Site in state.sites:
		if not site.has_racks():
			continue
		if site.power != null:
			_step_hall_power(state, site)
		_step_cut(state, site)
		var rate: float = rate_of(state, site)
		var more: RandomNumberGenerator = FaultBook.more_faults(seed_value, site.id, hour)
		for machine: Machine in state.machines:
			if machine.site_id != site.id or not machine.is_on:
				continue
			var is_fault: bool = FaultBook.is_fault(seed_value, machine.id, hour) and (rate >= 1.0 or more.randf() < rate)
			if is_fault or (rate > 1.0 and more.randf() < (rate - 1.0) / float(FaultBook.FAULT_DAYS * 24)):
				_break_part(state, machine)
	if state._events.size() > count:
		state._set_rates(state._all_watts(), state._user_limit())


## How often a part dies in this place, as a factor of the usual rate.
static func rate_of(state: GameState, site: Site) -> float:
	var dust: Dust = state.dust()
	return state.effect("fault_rate") * (1.0 + (dust.harm(site.id) if dust != null else 0.0) * Dust.FAULTS)


## The works, the leaks, the test run, and the letters of the hall.
static func _step_hall_power(state: GameState, site: Site) -> void:
	for event: Dictionary in site.power.step(state.hour, state.rng.seed):
		state._events.append(event)
		if event.has("cost"):
			state._pay("power", -event["cost"])
	var letter: Dictionary = DriverLicense.letter(state)
	if not letter.is_empty():
		state._events.append(letter)
		state._pay("penalties", -letter["cost"])


## All batteries are full again, and each PC with a good breaker and good parts is on.
static func _power_on(state: GameState, site: Site) -> void:
	for one: Site.Rack in site.racks:
		one.ups_wh = Site.UPS_WH if one.has_ups else 0.0
	for machine: Machine in state.machines_in(site.id):
		machine.is_on = state.has_power(machine)


static func _step_cut(state: GameState, site: Site) -> void:
	if site.cut_until > 0 and state.hour >= site.cut_until:
		site.cut_until = 0
		if site.power != null:
			site.power.is_running = false
		_power_on(state, site)
		state._events.append({"type": "power_back", "site": site.id})
	elif site.is_cut() and site.power != null and site.power.has_generator:
		# The generator needs the first hour of the cut to start.
		site.power.is_running = true
		_power_on(state, site)
		state._events.append({"type": "generator_on"})
	if site.cut_until > 0 or state.hour < site.since + FaultBook.QUIET_DAYS * 24:
		return
	var time: Vector2i = FaultBook.cut(state.rng.seed, state.hour, site.id) if site.power == null else HallPower.cut(state.rng.seed, state.hour)
	if time.x != state.hour:
		return
	if site.power != null and site.power.has_line and not HallPower.is_harbor_cut(state.rng.seed, state.hour):
		site.power.line_out_until = time.y
		state._events.append({"type": "power_line_cut", "hours": time.y - time.x, "until": "%02d:00" % (time.y % 24)})
		return
	site.cut_until = time.y
	state._events.append({
		"type": "power_cut", "site": site.id, "hours": time.y - time.x, "until": "%02d:00" % (time.y % 24)})
	for machine: Machine in state.machines_in(site.id):
		if machine.is_on and not state.has_power(machine):
			machine.is_on = false
			if FaultBook.is_hurt(state.rng.seed, machine.id, state.hour):
				_break_part(state, machine)


## One part of this machine dies. The machine keeps its job for the time after the repair.
static func _break_part(state: GameState, machine: Machine) -> void:
	var part: Part = FaultBook.dead_part(machine.build, state.rng.seed, machine.id, state.hour)
	if part != null:
		_kill(state, machine, part)


## This part dies. A dead used part counts as the usual part of its kind, so a new one can take its place.
static func _kill(state: GameState, machine: Machine, part: Part, event_type: String = "pc_fault") -> void:
	if part.is_used():
		var ids: Array[String] = []
		for each: Part in machine.build.all_parts():
			ids.append(each.id)
		ids[ids.find(part.id)] = part.origin_id
		machine.build = MachineRules._build_from(ids, state.catalog)
		state.used().forget(part.id)
	machine.dead_part = part.origin_id
	machine.is_on = false
	state._events.append({
		"type": event_type, "machine": machine.name, "machine_id": machine.id, "part": state.catalog.find(part.origin_id).name,
		"has_spare": state.inventory.has(part.origin_id), "hours": roundi(part.used_hours),
	})
