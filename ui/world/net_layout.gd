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
## The gap between two cables that lie side by side.
const GAP: float = 0.006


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


## The points of the cable from a port to the back of the PC at a place of the rack. `body` is the
## size of the PC. The cable hangs to the post of the rack, lies on the front of a shelf, and
## goes down between two PCs.
static func cable(from: int, place: int, body: Vector3) -> PackedVector3Array:
	var rack: AABB = GarageLayout.RACK
	var side: float = float(place % 4) * GAP
	var front: float = rack.end.z + 0.012
	var start: Vector3 = port(from)
	var is_low: bool = place >= GarageLayout.COLUMNS
	var beam: float = GarageLayout.TOP_SHELF - 0.022 - side
	var points: PackedVector3Array = PackedVector3Array([
		start, start + Vector3(0.0, -0.05, 0.02),
		Vector3(lerpf(start.x, rack.position.x, 0.6), 2.0 - side, 0.24),
	])
	if is_low:
		var post: float = rack.position.x - 0.012 - side
		beam = GarageLayout.SHELVES[0] - 0.006 - side * 0.3
		points.append_array([Vector3(post, GarageLayout.TOP_SHELF, front), Vector3(post, beam + 0.03, front), Vector3(post + 0.03, beam, front)])
	else:
		points.append(Vector3(rack.position.x + 0.01, beam, front))
	var pc: Transform3D = GarageLayout.pc_place(place)
	var edge: Vector3 = pc * Vector3(-body.x / 2.0, body.y * 0.62, body.z / 2.0)
	# The cable falls in the gap at the left of the PC, and it goes around the edge to the back.
	var drop: float = edge.x - 0.018
	points.append(Vector3(maxf(drop - 0.06, rack.position.x + 0.015), beam, front))
	points.append(Vector3(drop, beam - 0.05, front - 0.02))
	points.append(Vector3(drop, edge.y + 0.06, edge.z))
	points.append(pc * Vector3(-body.x / 2.0 - 0.006, body.y * 0.55, body.z / 2.0 - 0.004))
	return points


## The same cable as a smooth line.
static func smooth(points: PackedVector3Array) -> PackedVector3Array:
	var curve: Curve3D = Curve3D.new()
	for index: int in points.size():
		var before: Vector3 = points[maxi(index - 1, 0)]
		var after: Vector3 = points[mini(index + 1, points.size() - 1)]
		var way: Vector3 = (after - before).normalized()
		# Each side has its own length, so that a short step beside a long one makes no wide loop.
		curve.add_point(points[index], -way * before.distance_to(points[index]) * 0.3, way * after.distance_to(points[index]) * 0.3)
	return curve.tessellate(3, 4.0)
