class_name RepairJob
extends RefCounted
## The broken PC of one customer, and what the customer wants. `RepairBook` checks the values.

## The end of the id of a dead part. A new part of the same type has the id without it, so the
## dead part and its replacement are never the same.
const DEAD: String = "#dead"

## The key of the texts in `data/text/repairs.json`.
var id: String
## The ids of the parts in the PC of the customer.
var parts: Array[String] = []
## The ids of the parts that do not work. Each one is also in `parts`.
var dead: Array[String] = []
## The slots that the player can change.
var open: Array[String] = []
## What the PC must have at the end. The speed is `Machine.speed_tflops`.
var min_tflops: float
var min_vram_gb: float
## Dollars. The player pays for the new parts.
var pay: float


static func from_dict(d: Dictionary) -> RepairJob:
	var job: RepairJob = RepairJob.new()
	job.id = d["id"]
	job.parts.assign(d["parts"])
	job.dead.assign(d["dead"])
	job.open.assign(d["open"])
	job.min_tflops = d["min_tflops"]
	job.min_vram_gb = d["min_vram_gb"]
	job.pay = d["pay"]
	return job


func to_dict() -> Dictionary:
	return {
		"id": id, "parts": parts.duplicate(), "dead": dead.duplicate(), "open": open.duplicate(),
		"min_tflops": min_tflops, "min_vram_gb": min_vram_gb, "pay": pay,
	}


## The PC as the customer brings it. Null if the catalog does not have a part, or if the parts
## do not fit. A dead part is a copy with the id of `dead_ids`, so the catalog cannot find it.
func build(catalog: Catalog) -> PcBuild:
	var pc: PcBuild = PcBuild.new()
	var broken: Array[String] = dead.duplicate()
	for part_id: String in parts:
		var part: Part = catalog.find(part_id)
		if part == null:
			return null
		if broken.has(part_id):
			broken.erase(part_id)
			part = part.copy(part_id + DEAD)
		if pc.place(part) != null:
			return null
	return pc if pc.all_parts().size() == parts.size() else null


## The ids of the dead parts in the PC of `build`, for `BenchTest.run`.
func dead_ids() -> Array[String]:
	var ids: Array[String] = []
	for part_id: String in dead:
		ids.append(part_id + DEAD)
	return ids


static func is_dead(part: Part) -> bool:
	return part.id.ends_with(DEAD)
