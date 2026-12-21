class_name Machine
extends RefCounted
## One assembled PC and the job that it does.

enum Job { IDLE, TRAIN, SERVE }

## The part of the full load that an idle machine draws.
const IDLE_SHARE: float = 0.15

var id: int
var name: String
## Set this property again after a change to the parts. The values below come from it.
var build: PcBuild:
	set(value):
		build = value
		_read_build()
var job: Job = Job.IDLE
var is_on: bool = true

## The sum of the speed of all cards, each multiplied by its efficiency.
var speed_tflops: float
## The sum of the memory of all cards.
var memory_gb: float
var bandwidth_gbs: float
## The watts under load.
var load_watts: float
var supply_watts: float


## A machine with no card cannot train or serve.
func has_card() -> bool:
	return speed_tflops > 0.0


## True if the power supply cannot hold the machine under load.
func is_overloaded() -> bool:
	return job != Job.IDLE and is_on and load_watts > supply_watts


## The watts that the machine draws now.
func watts() -> float:
	if not is_on:
		return 0.0
	return load_watts * IDLE_SHARE if job == Job.IDLE else load_watts


## The step runs 240 times each second at 100x, so it must not read the parts again.
func _read_build() -> void:
	speed_tflops = 0.0
	memory_gb = 0.0
	bandwidth_gbs = 0.0
	for card: Part in build.parts_in("gpu"):
		speed_tflops += card.num("tflops") * card.num("efficiency")
		memory_gb += card.num("vram_gb")
		bandwidth_gbs += card.num("bandwidth_gbs")
	load_watts = build.load_watts()
	supply_watts = 0.0
	for supply: Part in build.parts_in("psu"):
		supply_watts += supply.num("capacity_w")
