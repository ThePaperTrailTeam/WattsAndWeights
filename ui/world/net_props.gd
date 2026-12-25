class_name NetProps
extends RefCounted
## The shapes of the network on the wall of the garage. `NetLayout` has their places, and
## `GarageRoom` paints the lights and the cables to the PCs.


## The board with the router and its two cords. Each garage has it.
static func router(batch: WorldBatch) -> void:
	var board: AABB = NetLayout.BOARD
	batch.box(board.size, WorldMats.scan("plywood", "1k", 0.5), board.get_center(), 0.002)
	for x: float in [board.position.x + 0.02, board.end.x - 0.02]:
		for y: float in [board.position.y + 0.02, board.end.y - 0.02]:
			batch.rod(0.005, 0.003, WorldProps.frame_steel(), Vector3(x, y, board.end.z), Vector3(90.0, 0.0, 0.0), 10)
	var box: AABB = NetLayout.ROUTER
	batch.box(box.size, _shell(), box.get_center(), 0.012)
	# A dark band holds the lights, and a second one holds the ports.
	batch.box(Vector3(box.size.x - 0.02, 0.022, 0.002), WorldProps.dark(), Vector3(box.get_center().x, NetLayout.lamp("line").y, box.end.z), 0.0005)
	_ports(batch, box, 0, Internet.ROUTER_PORTS)
	for side: float in [-1.0, 1.0]:
		var foot: Vector3 = Vector3(box.get_center().x + side * 0.085, box.end.y, box.get_center().z)
		batch.rod(0.008, 0.02, WorldProps.dark(), foot, Vector3.ZERO, 12)
		batch.rod(0.0055, 0.14, WorldProps.dark(), foot + Vector3(side * 0.012, 0.075, 0.0), Vector3(0.0, 0.0, -side * 9.0), 10)
	# The line comes through the wall, and the power comes from the breaker box.
	var wall: Vector3 = Vector3(board.position.x - 0.05, board.position.y + 0.04, 0.004)
	batch.rod(0.016, 0.008, WorldProps.dark(), wall, Vector3(90.0, 0.0, 0.0), 14)
	batch.add(WorldKit.tube(PackedVector3Array([
		wall, wall + Vector3(0.02, -0.02, 0.03), Vector3(box.position.x - 0.01, box.position.y + 0.03, 0.035),
		Vector3(box.position.x + 0.01, box.position.y + 0.04, 0.03),
	]), 0.004, 6, 0.01), WorldProps.dark())
	var breaker: AABB = GarageLayout.BREAKER
	batch.add(WorldKit.tube(PackedVector3Array([
		Vector3(box.position.x + 0.03, box.end.y - 0.01, 0.02), Vector3(box.position.x - 0.03, box.end.y + 0.02, 0.012),
		Vector3(box.position.x - 0.12, box.end.y - 0.08, 0.008), Vector3(breaker.end.x + 0.1, breaker.end.y + 0.1, 0.008),
		Vector3(breaker.end.x + 0.05, breaker.end.y - 0.1, 0.008), Vector3(breaker.end.x - 0.01, breaker.end.y - 0.14, 0.03),
	]), 0.0035, 6, 0.02), WorldProps.dark())


## The switch from the store, and the short cable from the router.
static func switch_box(batch: WorldBatch) -> void:
	var box: AABB = NetLayout.SWITCH
	batch.box(box.size, WorldMats.paint(Color(0.13, 0.2, 0.32), 0.45, 0.4, 6.0, 0.1, 4.0, 0.6), box.get_center(), 0.004)
	_ports(batch, box, Internet.ROUTER_PORTS, NetLayout.SWITCH_PORTS)
	var router_end: Vector3 = Vector3(NetLayout.ROUTER.end.x - 0.005, NetLayout.ROUTER.position.y + 0.07, 0.03)
	batch.add(WorldKit.tube(PackedVector3Array([
		router_end, router_end + Vector3(0.025, 0.01, 0.01), Vector3(box.position.x + 0.02, box.end.y + 0.03, 0.035),
		Vector3(box.position.x + 0.04, box.end.y - 0.004, 0.034),
	]), 0.0035, 6, 0.01), WorldMats.paint(Color(0.75, 0.62, 0.1), 0.5, 0.0, 10.0, 0.3, 60.0, 0.7))


## The box of the second line. It has no cable from the wall, because it uses a mobile network.
static func second_line(batch: WorldBatch) -> void:
	var box: AABB = NetLayout.SECOND
	batch.box(box.size, WorldProps.dark(), box.get_center(), 0.014)
	batch.rod(0.005, 0.1, WorldProps.dark(), Vector3(box.end.x - 0.02, box.end.y + 0.045, box.get_center().z), Vector3(0.0, 0.0, -6.0), 10)
	batch.add(WorldKit.tube(PackedVector3Array([
		Vector3(box.position.x + 0.005, box.get_center().y, 0.028), Vector3(box.position.x - 0.05, box.get_center().y - 0.012, 0.03),
		Vector3(NetLayout.ROUTER.end.x + 0.04, NetLayout.ROUTER.end.y - 0.02, 0.03), Vector3(NetLayout.ROUTER.end.x - 0.005, NetLayout.ROUTER.end.y - 0.04, 0.03),
	]), 0.003, 6, 0.01), WorldProps.dark())


static func _shell() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.66, 0.65, 0.6), 0.5, 0.0, 6.0, 0.12, 4.0, 0.6)


static func _ports(batch: WorldBatch, box: AABB, first: int, count: int) -> void:
	for index: int in range(first, first + count):
		var at: Vector3 = NetLayout.port(index)
		batch.box(Vector3(0.018, 0.016, 0.003), WorldProps.dark(), Vector3(at.x, at.y, box.end.z), 0.001)
