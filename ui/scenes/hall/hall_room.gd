class_name HallRoom
extends WorkRoom
## The hall as a 3D room of the stage: it gives `HallWorld` the state of the game.


## What the room shows for a game with a hall.
static func state_of(game: GameState) -> HallWorld.State:
	var out: HallWorld.State = HallWorld.State.new()
	var site: Site = game.find_site(Site.HALL)
	if site == null:
		return out
	var servers: Array[Machine] = game.machines_in(Site.HALL)
	out.is_first_day = servers.is_empty()
	out.breaker_on = site.breaker_on
	out.is_power_cut = site.is_cut()
	for rack: Site.Rack in site.racks:
		var shown: HallWorld.RackState = HallWorld.RackState.new()
		shown.breaker_on = rack.breaker_on
		shown.has_cooling = rack.has_cooling
		shown.has_ups = rack.has_ups
		shown.ups_charge = rack.ups_wh / Site.UPS_WH
		shown.switch_level = maxi(Site.SWITCH_SPEEDS.find(site.switch_gb), 0)
		out.racks.append(shown)
	for machine: Machine in servers:
		var box: Array[Part] = machine.build.parts_in("case")
		if machine.rack < 1 or machine.rack > out.racks.size() or box.is_empty():
			continue
		out.racks[machine.rack - 1].servers[machine.slot - 1] = HallWorld.Server.new(machine.id, machine.name, box[0], show_of(machine))
	return out


## What a server shows while its rack has power.
static func show_of(machine: Machine) -> HallWorld.Show:
	if not machine.dead_part.is_empty():
		return HallWorld.Show.BAD
	if not machine.is_on:
		return HallWorld.Show.OFF
	match machine.job:
		Machine.Job.TRAIN:
			return HallWorld.Show.TRAIN
		Machine.Job.SERVE:
			return HallWorld.Show.SERVE
		Machine.Job.RENT:
			return HallWorld.Show.RENT
	return HallWorld.Show.IDLE


func _make_world() -> RoomWorld:
	return HallWorld.new()


func _show_state() -> void:
	(_world as HallWorld).set_state(state_of(_state))


func _site_id() -> String:
	return Site.HALL


func _glass_corners() -> PackedVector3Array:
	return HallLayout.glass_corners()
