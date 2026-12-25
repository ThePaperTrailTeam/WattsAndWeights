class_name NetLayout
extends RefCounted
## The places of the network in the garage, in meters: the router, the switch, the box of the second
## line, their small lights, and the cables to the PCs. They hang on the wall above the window.

## The room keeps the box of the second line with the equipment. No item of the store has this id.
const SECOND_ID: String = "second_line"
const BOARD: AABB = AABB(Vector3(-1.42, 2.19, 0.0), Vector3(0.64, 0.36, 0.014))
const ROUTER: AABB = AABB(Vector3(-1.38, 2.25, 0.014), Vector3(0.22, 0.13, 0.036))
const SWITCH: AABB = AABB(Vector3(-1.1, 2.22, 0.014), Vector3(0.29, 0.07, 0.04))
const SECOND: AABB = AABB(Vector3(-0.99, 2.36, 0.014), Vector3(0.1, 0.1, 0.03))
const SWITCH_PORTS: int = 8


## The middle of the front of one port. The router has the first ports, and the switch has the next.
static func port(index: int) -> Vector3:
	if index < Internet.ROUTER_PORTS:
		return Vector3(ROUTER.position.x + 0.05 + float(index) * 0.04, ROUTER.position.y + 0.02, ROUTER.end.z + 0.002)
	var place: int = mini(index - Internet.ROUTER_PORTS, SWITCH_PORTS - 1)
	return Vector3(SWITCH.position.x + 0.027 + float(place) * 0.0337, SWITCH.position.y + 0.02, SWITCH.end.z + 0.002)


## The light of one port, above it.
static func port_lamp(index: int) -> Vector3:
	return port(index) + Vector3(0.0, 0.028, 0.0)


## The light `power`, `line`, or `out` of the router, or the light `second` of the second line.
static func lamp(kind: String) -> Vector3:
	var top: float = ROUTER.end.y - 0.025
	match kind:
		"power":
			return Vector3(ROUTER.position.x + 0.03, top, ROUTER.end.z + 0.002)
		"line":
			return Vector3(ROUTER.position.x + 0.1, top, ROUTER.end.z + 0.002)
		"out":
			return Vector3(ROUTER.end.x - 0.03, top, ROUTER.end.z + 0.002)
	return Vector3(SECOND.get_center().x, SECOND.position.y + 0.03, SECOND.end.z + 0.002)
