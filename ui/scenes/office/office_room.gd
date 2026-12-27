class_name OfficeRoom
extends WorkRoom
## The office as a 3D room of the stage: it gives `OfficeWorld` the state of the game.


## What the room shows for a game with an office.
static func state_of(game: GameState) -> OfficeWorld.State:
	var out: OfficeWorld.State = OfficeWorld.State.new()
	var site: Site = game.find_site(Site.OFFICE)
	if site == null:
		return out
	var pcs: Array[Machine] = game.machines_in(Site.OFFICE)
	out.is_first_day = pcs.is_empty()
	out.has_dentist_chair = site.racks.size() < 2
	for index: int in Staff.JOBS.size():
		if game.person(Staff.JOBS[index]) != null:
			out.desks[index] = OfficeWorld.Desk.USED
		elif not out.is_first_day:
			out.desks[index] = OfficeWorld.Desk.FREE
	out.breaker_on = site.breaker_on
	out.is_power_cut = site.is_cut()
	for rack: Site.Rack in site.racks:
		var shown: OfficeWorld.RackState = OfficeWorld.RackState.new()
		shown.breaker_on = rack.breaker_on
		shown.has_cooling = rack.has_cooling
		shown.has_ups = rack.has_ups
		shown.ups_charge = rack.ups_wh / Site.UPS_WH
		shown.switch_level = maxi(Site.SWITCH_SPEEDS.find(site.switch_gb), 0)
		out.racks.append(shown)
	for machine: Machine in pcs:
		var box: Array[Part] = machine.build.parts_in("case")
		if machine.rack < 1 or machine.rack > out.racks.size() or box.is_empty():
			continue
		out.racks[machine.rack - 1].pcs[machine.slot - 1] = OfficeWorld.RackPc.new(machine.id, machine.name, box[0], light_of(machine))
	return out


## The light of a PC, while its rack has power.
static func light_of(machine: Machine) -> RackModel.Light:
	if not machine.dead_part.is_empty():
		return RackModel.Light.BAD
	return RackModel.Light.GOOD if machine.is_on else RackModel.Light.OFF


func _make_world() -> RoomWorld:
	return OfficeWorld.new()


func _show_state() -> void:
	(_world as OfficeWorld).set_state(state_of(_state))


func _site_id() -> String:
	return Site.OFFICE


func _glass_corners() -> PackedVector3Array:
	return OfficeLayout.glass_corners()
