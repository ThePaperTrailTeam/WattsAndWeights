extends TestCase
## Tests of the network in the room: the router, the switch, the lights, and the cables.

const WINDOWS: Array[Vector2] = [Vector2(1280.0, 720.0), Vector2(1280.0, 800.0), Vector2(1706.67, 720.0), Vector2(2560.0, 1440.0)]


func _state(serving: int, resting: int = 0) -> GameState:
	var state: GameState = GameState.create(Catalog.new(), 1, null, TestLines.three())
	for index: int in serving + resting:
		var build: PcBuild = PcBuild.new()
		for type: String in PcBuild.SLOTS:
			build.place(TestParts.make(type))
		var machine: Machine = Machine.new()
		machine.id = index + 1
		machine.name = "PC %d" % machine.id
		machine.build = build
		machine.job = Machine.Job.SERVE if index < serving else Machine.Job.IDLE
		state.machines.append(machine)
	return state


func _scene(state: GameState) -> GarageScene:
	var scene: GarageScene = GarageScene.new()
	scene.size = Vector2(1280.0, 720.0)
	scene.bind(state)
	scene.enter()
	scene.refresh()
	return scene


func test_the_network_has_its_own_place_on_the_wall() -> void:
	for box: AABB in [NetLayout.ROUTER, NetLayout.SWITCH, NetLayout.SECOND]:
		check(GarageLayout.ROOM.grow(0.001).encloses(box), "it is in the room: %s" % box)
		for other: AABB in [GarageLayout.BREAKER, GarageLayout.SECOND_BREAKER, GarageLayout.RACK, GarageWorld.title_box()]:
			check(not box.intersects(other), "%s is not in %s" % [box, other])
		check(not Rect2(box.position.x, box.position.y, box.size.x, box.size.y).intersects(GarageLayout.WINDOW), "it is not in front of the window")
		for window: Vector2 in WINDOWS:
			check(Rect2(Vector2.ZERO, window).encloses(GarageLayout.box_rect(box, window)), "it is in the picture at %s" % window)
	check(not NetLayout.ROUTER.intersects(NetLayout.SWITCH) and not NetLayout.SECOND.intersects(NetLayout.SWITCH)
			and not NetLayout.SECOND.intersects(NetLayout.ROUTER), "each box has its own place")


func test_each_light_has_its_own_place() -> void:
	var places: Array[Vector2] = []
	var lamps: Array[Vector3] = [NetLayout.lamp("power"), NetLayout.lamp("line"), NetLayout.lamp("out"), NetLayout.lamp("second")]
	for port: int in Internet.ROUTER_PORTS + 8:
		lamps.append(NetLayout.port_lamp(port))
	for lamp: Vector3 in lamps:
		var at: Vector2 = GarageLayout.project(lamp, WINDOWS[0])
		for other: Vector2 in places:
			check(at.distance_to(other) >= 5.0, "two lights are apart: %s and %s" % [at, other])
		places.append(at)


func test_the_lights_of_the_router_show_the_state() -> void:
	var state: GameState = _state(2, 1)
	var scene: GarageScene = _scene(state)
	var room: GarageRoom = scene.room
	equal(room.router_lights(), ["power", "line", "port_0", "port_1"] as Array[String], "two PCs serve")
	state.internet.out_until = state.hour + 5
	scene.refresh()
	equal(room.router_lights(), ["power", "out"] as Array[String], "an outage: a different light, and no traffic")
	state.internet.has_second = true
	scene.refresh()
	equal(room.router_lights(), ["power", "out", "second", "port_0", "port_1"] as Array[String], "the second line carries the users")
	state.breaker_on = false
	scene.refresh()
	equal(room.router_lights(), [] as Array[String], "no power, no light")
	scene.free()


func test_the_light_of_an_outage_has_its_own_rhythm() -> void:
	var levels: Array[float] = []
	for step: int in 40:
		levels.append(GarageRoom.rhythm("out", float(step) * 0.05))
	check(levels.min() < 0.2 and levels.max() > 0.9, "it blinks")
	equal(GarageRoom.rhythm("line", 0.0), GarageRoom.rhythm("line", 0.7), "the light of a line that works is steady")
	equal(GarageRoom.rhythm("out", 0.6, true), 1.0, "with less motion, it is steady at its own place")


func test_each_pc_that_serves_has_a_cable() -> void:
	var state: GameState = _state(2, 2)
	var scene: GarageScene = _scene(state)
	var room: GarageRoom = scene.room
	var pictures: int = room.still().requests
	equal(room.cables(), {1: 0, 2: 1} as Dictionary[int, int], "the PCs that serve, and their ports")
	state.machines[0].job = Machine.Job.IDLE
	state.machines[3].job = Machine.Job.SERVE
	scene.refresh()
	equal(room.cables(), {2: 0, 4: 1} as Dictionary[int, int], "a job changes the cables")
	equal(room.still().requests, pictures, "and the room needs no new picture")
	state.breaker_on = false
	scene.refresh()
	equal(room.cables().size(), 2, "a cable stays with no power")
	scene.free()


func test_a_cable_goes_from_its_port_to_the_back_of_its_pc() -> void:
	var body: Vector3 = Vector3(0.41, 0.46, 0.21)
	for place: int in GarageLayout.place_count():
		var path: PackedVector3Array = NetLayout.cable(place, place, body)
		equal(path[0], NetLayout.port(place), "it starts at the port")
		var pc: Transform3D = GarageLayout.pc_place(place)
		var end: Vector3 = pc.affine_inverse() * path[-1]
		check(absf(end.x + body.x / 2.0) < 0.03 and end.y > 0.0 and end.y < body.y, "it ends at the back of the PC %d: %s" % [place, end])
		for point: Vector3 in path:
			check(GarageLayout.ROOM.has_point(point), "it is in the room: %s" % point)
		for index: int in GarageLayout.place_count():
			var tape: Rect2 = GarageLayout.box_rect(AABB(GarageLayout.tape_place(index) - Vector3(GarageLayout.TAPE.x, GarageLayout.TAPE.y, 0.0) / 2.0, Vector3(GarageLayout.TAPE.x, GarageLayout.TAPE.y, 0.0)), WINDOWS[0])
			for point: Vector3 in path:
				check(not tape.has_point(GarageLayout.project(point, WINDOWS[0])), "the cable %d does not cover the name %d" % [place, index])


func test_the_room_shows_the_second_line_only_if_the_player_has_it() -> void:
	var state: GameState = _state(1)
	var scene: GarageScene = _scene(state)
	equal(scene.room.equipment(), [] as Array[String], "one line")
	state.internet.has_second = true
	scene.refresh()
	equal(scene.room.equipment(), [NetLayout.SECOND_ID] as Array[String], "the box of the second line")
	scene.free()
	var world: GarageWorld = GarageWorld.new()
	world.set_items(["garage_switch", NetLayout.SECOND_ID] as Array[String])
	world.build()
	while world.has_work():
		world.do_work()
	check(world.shown_things().has("garage_switch") and world.shown_things().has(NetLayout.SECOND_ID), "the world has both boxes")
	world.free()
