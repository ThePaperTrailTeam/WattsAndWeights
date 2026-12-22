class_name RackLabel
extends RefCounted
## The values on the label of one machine. All labels have the same values, so that a person
## can compare the machines.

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
	if not machine.is_on:
		made.job = "Off"
		made.heat = "--"
		return made
	var run: TrainingRun = state.find_run(machine.id)
	if run != null:
		made.job = "Training %s" % run.model.name
		made.share = run.progress()
	elif machine.job == Machine.Job.SERVE:
		var live: AiModel = state.live_model()
		made.job = "Serving" if live == null else "Serving %s" % live.name
	var celsius: float = machine.temperature(state.temperature())
	made.heat = "%d" % roundi(celsius)
	made.is_hot = celsius > RoomPower.HOT_C
	if made.is_hot:
		made.slower = "-%d %%" % ceili((1.0 - RoomPower.speed_factor(celsius)) * 100.0)
	return made


## A text that changes with each value that the label draws.
func key() -> String:
	return "|".join([name, job, "%.2f" % share, heat, watts, is_on, is_hot, slower])
