class_name HallRoom
extends WorkRoom
## The hall as a 3D room of the stage: it gives `HallWorld` the state of the game.

## The weak light of the night before the first lamp goes on. It takes the strong blue away, because the camera
## at the door sees the ceiling.
const DARK: Color = Color(0.4, 0.34, 0.18)

## The numbers of the new servers that still have no light. The stage takes them out one after another.
var dark: Array[int] = []
## The numbers of the new servers that start: a bright light, until all of them have it.
var starting: Array[int] = []
## True while the lamps go on for the first time. Then the hour does not change the light.
var _has_rows: bool = false


## What the room shows for a game with a hall. The servers of `no_light` show as off, and the ones of
## `first_light` show their start until they have a job.
static func state_of(game: GameState, no_light: Array[int] = [], first_light: Array[int] = []) -> HallWorld.State:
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
		var show: HallWorld.Show = HallWorld.Show.OFF if no_light.has(machine.id) else show_of(machine)
		if show == HallWorld.Show.IDLE and first_light.has(machine.id):
			show = HallWorld.Show.START
		out.racks[machine.rack - 1].servers[machine.slot - 1] = HallWorld.Server.new(machine.id, machine.name, box[0], show)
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
	(_world as HallWorld).set_state(state_of(_state, dark, starting))


## Shows the hall with a part of each row of tubes, from 0 to 1. The row 0 is at the back wall.
func show_rows(rows: Array[float]) -> void:
	_has_rows = true
	(_world as HallWorld).set_rows(rows)
	var part: float = 0.0
	for one: float in rows:
		part += one / float(rows.size())
	var dark: Dictionary[String, Color] = RoomWorld.mix(0.0)
	var bright: Dictionary[String, Color] = RoomWorld.mix(12.0)
	var mix: Dictionary[String, Color] = {}
	for layer: String in bright:
		mix[layer] = (DARK if layer == "night" else dark[layer]).lerp(bright[layer], part)
	_still.set_mix(mix, lerpf(GarageLight.exposure(0.0), GarageLight.exposure(12.0), part), true)


## All lamps are on. They stay on until the next hour, also at night.
func end_rows() -> void:
	if not _has_rows:
		return
	show_rows([1.0, 1.0, 1.0])
	_has_rows = false
	(_world as HallWorld).set_rows([])


func _show_light(at_once: bool = false) -> void:
	if not _has_rows:
		super(at_once)


func _site_id() -> String:
	return Site.HALL


func _glass_corners() -> PackedVector3Array:
	return HallLayout.glass_corners()
