class_name RackLabel
extends RefCounted
## The values of one machine in words, for the label below the pointer and for its paper. All
## machines have the same values, so that a person can compare them.

var name: String
## What the machine does, with the name of the model.
var job: String
## The part of the run that is done, from 0 to 1, or -1 with no run.
var share: float = -1.0
## The temperature in degrees Celsius, or two lines for a machine that is off.
var heat: String
var watts: String
var is_on: bool = true
var is_hot: bool = false
## By how much a hot machine is slower, such as `-20 %`.
var slower: String = ""


static func of(state: GameState, machine: Machine) -> RackLabel:
	var made: RackLabel = RackLabel.new()
	made.name = machine.name
	made.is_on = machine.is_on
	made.watts = "%d" % roundi(machine.watts())
	made.job = "No job"
	if not state.has_power(machine):
		# A machine with no power keeps its job for later.
		made.is_on = false
		made.watts = "0"
	if not made.is_on:
		var reason: String = PowerWords.short(state, machine)
		made.job = "Off" if reason.is_empty() else reason[0].to_upper() + reason.substr(1)
		made.heat = "--"
		return made
	var run: TrainingRun = state.find_run(machine.id)
	if run != null:
		made.job = "Training %s" % run.model.name
		made.share = run.progress()
	elif machine.job == Machine.Job.SERVE:
		var live: AiModel = state.live_model()
		made.job = "Serving" if live == null else "Serving %s" % live.name
	elif machine.job == Machine.Job.HOST:
		var shown: AiModel = state.products().model_of(state, machine.product)
		made.job = "Serving" if shown == null else "Serving %s" % shown.name
	elif machine.job == Machine.Job.RENT:
		made.job = "Rented out"
	var celsius: float = machine.temperature(state.room_of(machine))
	made.heat = "%d" % roundi(celsius)
	made.is_hot = celsius > RoomPower.HOT_C
	if made.is_hot:
		made.slower = "-%d %%" % ceili((1.0 - RoomPower.speed_factor(celsius)) * 100.0)
	return made


## All values in one line, for the small label below the pointer.
func line() -> String:
	if not is_on:
		return job
	var parts: PackedStringArray = PackedStringArray([job])
	if share >= 0.0:
		parts[0] += " %d %%" % floori(share * 100.0)
	parts.append("%s °C%s" % [heat, ", hot" if is_hot else ""])
	parts.append("%s W" % watts)
	return "  ".join(parts)


## A text that changes with each value that the label draws.
func key() -> String:
	return "|".join([name, job, "%.2f" % share, heat, watts, is_on, is_hot, slower])
