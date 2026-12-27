class_name Machine
extends RefCounted
## One assembled PC and the job that it does.

## A save has the number of the job, so a new job goes to the end.
## `SERVE` is the live chat model, and `HOST` is a model of another type.
enum Job { IDLE, TRAIN, SERVE, RENT, HOST }

## The part of the full load that an idle machine draws.
const IDLE_SHARE: float = 0.15
## How much warmer than the room an idle machine is.
const IDLE_C: float = 8.0
## How much warmer than the room a busy machine is, before the heat of its watts.
const BUSY_C: float = 28.0
const BUSY_C_PER_WATT: float = 0.055
## No machine gets hotter than this. Its speed is already at its lowest.
const HOTTEST_C: float = 105.0

var id: int
var name: String
## Set this property again after a change to the parts. The values below come from it.
var build: PcBuild:
	set(value):
		build = value
		_read_build()
var job: Job = Job.IDLE
## The type of the model that this machine serves with the job `HOST`, or an empty text.
var product: String = ""
var is_on: bool = true
## The place where it stands. In the office, `rack` and `slot` are numbers from 1. In the garage, both are 0.
var site_id: String = Site.GARAGE
var rack: int = 0
var slot: int = 0
## The id of the part that died, or an empty text. The PC has no power until this part is a new one.
var dead_part: String = ""
## The used parts of the build. They die sooner.
var used_parts: Array[Part] = []
## The buff of the idle watts. `GameState` sets it.
var idle_buff: float = 0.0
## The share that the garage equipment or the rack takes from the heat of the watts. `GameState` sets it.
var heat_cut: float = 0.0

## The sum of the speed of all cards, each multiplied by its efficiency.
var speed_tflops: float
## The part of `speed_tflops` that needs cores. It is less than all of it only with cards for a server.
var asked_tflops: float
## The speed that the processor feeds with data.
var fed_tflops: float
## The sum of the memory of all cards.
var memory_gb: float
## The sum of all memory kits of the PC.
var pc_memory_gb: float
## The sum of all drives.
var drive_gb: float
var bandwidth_gbs: float
## The watts under load.
var load_watts: float
var supply_watts: float


## The speed for training and for rental. The cards wait if the processor is too slow.
func work_tflops() -> float:
	return minf(speed_tflops, fed_tflops)


## The card memory that models can use. A model goes through the memory of the PC to the cards.
func usable_memory_gb() -> float:
	return minf(memory_gb, pc_memory_gb / ModelMath.PC_GB_FOR_CARD_GB)


## The training text that the drives hold, in billions of tokens.
func most_tokens_b() -> float:
	return ModelMath.most_tokens(drive_gb)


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
	return idle_watts() if job == Job.IDLE else load_watts


## The watts with no job, also when the machine has a job now.
func idle_watts() -> float:
	return load_watts * IDLE_SHARE * (1.0 + idle_buff)


## The temperature in degrees Celsius, in a room of `room_c`.
func temperature(room_c: float) -> float:
	if not is_on:
		return room_c
	return room_c + IDLE_C if job == Job.IDLE else busy_temperature(room_c)


## The temperature under load, also when the machine has no job now.
func busy_temperature(room_c: float) -> float:
	return minf(room_c + BUSY_C + BUSY_C_PER_WATT * (1.0 - heat_cut) * load_watts, HOTTEST_C)


## The step runs 240 times each second at 100x, so it must not read the parts again.
func _read_build() -> void:
	speed_tflops = 0.0
	asked_tflops = 0.0
	memory_gb = 0.0
	bandwidth_gbs = 0.0
	for card: Part in build.parts_in("gpu"):
		var speed: float = card.num("tflops") * card.num("efficiency")
		speed_tflops += speed
		asked_tflops += ModelMath.asked_tflops(speed, card.is_server())
		memory_gb += card.num("vram_gb")
		bandwidth_gbs += card.num("bandwidth_gbs")
	fed_tflops = 0.0
	for processor: Part in build.parts_in("cpu"):
		fed_tflops += ModelMath.fed_tflops(processor.num("cores"))
	if asked_tflops < speed_tflops:
		fed_tflops *= speed_tflops / asked_tflops
	pc_memory_gb = 0.0
	for kit: Part in build.parts_in("memory"):
		pc_memory_gb += kit.num("size_gb")
	drive_gb = 0.0
	for drive: Part in build.parts_in("storage"):
		drive_gb += drive.num("size_gb")
	load_watts = build.load_watts()
	used_parts = build.all_parts().filter(func(part: Part) -> bool: return part.is_used())
	supply_watts = 0.0
	for supply: Part in build.parts_in("psu"):
		supply_watts += supply.num("capacity_w")
