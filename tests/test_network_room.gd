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
