class_name Equipment
extends RefCounted
## What the garage equipment does together: the items of the kind `garage` that the player owns.

## The share of the heat that does not get into the room, from 0 to 1.
var room_cut: float = 0.0
## The share that each PC gets less hot from its own watts, from 0 to 1.
var machine_cut: float = 0.0
## The watts that the equipment draws while the breaker is on. They do not heat the room.
var watts: float = 0.0
## The watts that the breaker holds more than one circuit.
var limit_w: float = 0.0
## The network ports that a switch adds to the router.
var ports: int = 0


## Each cut works on the heat that the others leave, so all of them never reach 1.
static func of(items: Array[StoreItem]) -> Equipment:
	var all: Equipment = Equipment.new()
	for item: StoreItem in items:
		all.room_cut = 1.0 - (1.0 - all.room_cut) * (1.0 - item.room_cut)
		all.machine_cut = 1.0 - (1.0 - all.machine_cut) * (1.0 - item.machine_cut)
		all.watts += item.watts
		all.limit_w += item.limit_w
		all.ports += item.ports
	return all
