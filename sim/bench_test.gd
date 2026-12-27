class_name BenchTest
extends RefCounted
## Turns a PC on under full load before it goes to the rack. All functions are static.
## A `Machine` gives each value, so the rack gives the same result.


## What goes wrong when this PC works. `room_c` is the temperature of the garage now, without
## this PC. The PC makes the garage warmer, and the test includes this heat. `heat_buff` is
## `GameState.heat_change()`, and `machine_cut` is `GameState.machine_cut()`.
## A PC with one of these issues can still go to the rack: `supply_too_small`, `too_hot`.
## A build that cannot start gives the issues that block it. `dead` has the ids of the parts that
## do not work, such as `RepairJob.dead_ids`, and each of them blocks.
static func run(build: PcBuild, room_c: float, heat_buff: float = 0.0,
		machine_cut: float = 0.0, dead: Array[String] = []) -> Array[BuildIssue]:
	var found: Array[BuildIssue] = []
	if not build.can_start():
		found.assign(build.issues().filter(
				func(issue: BuildIssue) -> bool: return issue.blocks))
		return found
	for part: Part in build.all_parts():
		if dead.has(part.id):
			found.append(BuildIssue.make("dead_part", part.type, true,
					"%s is dead. The PC does not work with it." % part.name))
	if not found.is_empty():
		return found
	var machine: Machine = Machine.new()
	machine.build = build
	machine.heat_cut = machine_cut
	if not machine.has_card():
		# It gets no job in the rack, so it never works under load.
		return found
	machine.job = Machine.Job.TRAIN
	if machine.is_overloaded():
		# The PC turns off at once, so it does not get hot.
		found.append(BuildIssue.make("supply_too_small", "psu", false,
				"The power supply gives %d W, but the PC needs %d W at work. It turns off." % [
					floori(machine.supply_watts), ceili(machine.load_watts)]))
		return found
	var celsius: float = machine.temperature(
			room_c + RoomPower.warming(machine.watts(), heat_buff))
	var speed: float = RoomPower.speed_factor(celsius)
	if speed < 1.0:
		found.append(BuildIssue.make("too_hot", "gpu", false,
				"The PC gets %s at work. Above %s it slows down, here to %d percent." % [
					Units.heat(ceilf(celsius)), Units.heat(RoomPower.HOT_C), floori(speed * 100.0)]))
	return found
