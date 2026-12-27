extends TestCase
## The garage in the new style: its places, its light, its machines, the breaker trip, and
## the tags of the events. Each test builds its own state.

const EQUIPMENT: Array[String] = ["garage_fan", "garage_vent", "garage_rackfans", "garage_ac", "garage_circuit", "garage_switch"]
## The sizes of the room in the units of the game, for windows of 1280 x 720, 1280 x 800, 2560 x 1080, and 2560 x 1440.
const WINDOWS: Array[Vector2] = [Vector2(1280.0, 720.0), Vector2(1280.0, 800.0), Vector2(1706.67, 720.0), Vector2(2560.0, 1440.0)]
const TYPES: Array[String] = ["case", "motherboard", "cpu", "cooler", "memory", "storage", "psu", "gpu"]


func _add(state: GameState, job: Machine.Job = Machine.Job.IDLE) -> Machine:
	var build: PcBuild = PcBuild.new()
	for type: String in TYPES:
		build.place(TestParts.make(type))
	var machine: Machine = Machine.new()
	machine.id = state.machines.size() + 1
	machine.name = "PC %d" % machine.id
	machine.build = build
	machine.is_on = state.breaker_on
	machine.job = job
	state.machines.append(machine)
	return machine


func _state(count: int) -> GameState:
	var state: GameState = GameState.create(Catalog.new(), 1)
	for index: int in count:
		_add(state)
	return state


func _scene(state: GameState) -> GarageScene:
	var scene: GarageScene = GarageScene.new()
	scene.size = Vector2(1280.0, 720.0)
	scene.bind(state)
	scene.enter()
	scene.refresh()
	return scene



func test_the_garage_shows_no_pc_of_the_office() -> void:
	var state: GameState = _state(3)
	state.machines[1].site_id = Site.OFFICE
	var scene: GarageScene = _scene(state)
	var shelf: WorldShelf = scene.stage.shelf
	check(scene.room.unit(1) != null and scene.room.unit(2) == null and scene.room.unit(3) != null, "two PCs stand in the garage")
	equal([shelf.place_of(1), shelf.place_of(2), shelf.place_of(3)], [0, -1, 1], "and they have the first two places")
	check(shelf.free_rect(2).has_area(), "the third place is free")
	scene.free()


# ------------------------------------------------------------------- the light

func test_the_light_follows_each_hour_at_a_low_speed() -> void:
	var clock: LightClock = LightClock.new()
	for hour: int in [3, 4, 9, 30, 31]:
		clock.advance(0.016, hour, 3.0)
		equal(clock.hour, hour % 24, "at 3x the light shows the hour %d" % hour)


func test_the_light_moves_in_slow_steps_at_a_high_speed() -> void:
	for speed: float in [10.0, 30.0, 100.0]:
		var clock: LightClock = LightClock.new()
		clock.advance(0.0, 0, 1.0)
		var hours: float = 0.0
		var changes: int = 0
		var since: float = 99.0
		var last_key: int = GaragePlan.key_index(clock.hour)
		for frame: int in 600:
			hours += SimClock.HOURS_PER_SECOND * speed / 60.0
			since += 1.0 / 60.0
			if clock.advance(1.0 / 60.0, int(hours), speed):
				var key: int = GaragePlan.key_index(clock.hour)
				changes += 1
				check(since >= LightClock.HOLD - 0.02, "a step of the light stays %.1f s at %dx" % [LightClock.HOLD, int(speed)])
				equal(key, (last_key + 1) % GaragePlan.KEY_HOURS.size(), "the light goes to the next phase in order at %dx" % int(speed))
				last_key = key
				since = 0.0
		check(changes >= 3 and changes <= int(10.0 / LightClock.HOLD) + 1, "10 s at %dx have %d steps" % [int(speed), changes])


# ------------------------------------------------------------------- the scene

func test_the_garage_leads_to_each_other_place() -> void:
	var state: GameState = _state(2)
	var scene: GarageScene = _scene(state)
	var went: Array[String] = []
	scene.go_wanted.connect(func(path: String) -> void: went.append(path))
	scene.room.spot("computer").pressed.emit()
	scene.room.spot("rack").pressed.emit()
	scene.room.spot("workshop").pressed.emit()
	scene.room.machine_spot(state.machines[1].id).pressed.emit()
	equal(went, ["computer", "rack", "workshop", "rack/%d" % state.machines[1].id], "each thing opens its place")
	equal(scene.stage.size, scene.size, "the room fills the scene")
	scene.free()


func test_a_machine_in_the_garage_shows_its_real_state() -> void:
	var state: GameState = _state(0)
	var idle: Machine = _add(state)
	var busy: Machine = _add(state, Machine.Job.TRAIN)
	var hot: Machine = _add(state, Machine.Job.SERVE)
	hot.load_watts = 900.0
	var off: Machine = _add(state)
	off.is_on = false
	var run: TrainingRun = TrainingRun.new()
	run.model = AiModel.new()
	run.model.name = "Kevin 0.1"
	run.machine_ids = [busy.id]
	run.total_hours = 100.0
	run.done_hours = 43.0
	state.runs.append(run)
	var scene: GarageScene = _scene(state)
	for machine: Machine in state.machines:
		var art: GarageRoom.Unit = scene.room.unit(machine.id)
		check(art != null and art.build == machine.build, "%s shows its own parts" % machine.name)
		equal(art.powered, machine.is_on, "%s has power: %s" % [machine.name, machine.is_on])
		equal(scene.room.state_text(machine.id)[0], machine.name, "the label of %s has its name" % machine.name)
	check(scene.room.unit(busy.id).load > scene.room.unit(idle.id).load, "a machine that trains works harder")
	equal(scene.room.state_text(busy.id)[1], "Training 43 %", "the label of a run shows the progress")
	equal(scene.room.state_text(idle.id)[1], "No job", "the label of a machine with no job")
	equal(scene.room.state_text(off.id)[1], "Off", "the label of a machine that is off")
	check(hot.temperature(state.temperature()) >= RoomPower.HOT_C, "the test machine is hot")
	check(scene.room.is_hot(hot.id) and not scene.room.is_hot(busy.id), "only the hot machine is hot")
	check(scene.room.state_text(hot.id)[1].contains("°C"), "the label of a hot machine shows its temperature")
	# The lights and the air tell the same on the machine itself.
	equal(scene.room.lights(idle.id), ["power"] as Array[String], "a machine with no job has only its power light")
	equal(scene.room.lights(busy.id), ["power", "train"] as Array[String], "a machine that trains has the light of training")
	equal(scene.room.lights(hot.id), ["power", "serve", "hot"] as Array[String], "a hot machine that serves has the light of serving and the red light")
	equal(scene.room.lights(off.id), [] as Array[String], "a machine that is off has no light")
	check(scene.room.has_air(hot.id), "air moves above the hot machine")
	check(not scene.room.has_air(busy.id) and not scene.room.has_air(off.id), "and above no other machine")
	check(scene.room.lit_machines() == 2, "two machines work")
	scene.free()


func test_the_room_draws_its_light_again_only_after_a_change() -> void:
	var state: GameState = _state(0)
	_add(state, Machine.Job.TRAIN)
	state.hour = 2
	var scene: GarageScene = _scene(state)
	var count: int = scene.room.light_changes()
	state.hour = 3
	scene.refresh()
	check(scene.room.light_changes() > count, "a new hour changes the light")
	count = scene.room.light_changes()
	scene.refresh()
	scene.refresh()
	equal(scene.room.light_changes(), count, "the same hour and the same machines do not draw the light again")
	state.machines[0].job = Machine.Job.IDLE
	scene.refresh()
	check(scene.room.light_changes() > count, "a machine that stops work changes the light")
	scene.free()


func test_a_new_machine_plays_its_start_and_an_old_machine_does_not() -> void:
	var state: GameState = _state(1)
	var scene: GarageScene = _scene(state)
	check(not scene.room.unit(state.machines[0].id).is_starting(), "a machine of a loaded game is on at once")
	var new_machine: Machine = _add(state)
	scene.refresh()
	check(scene.room.unit(new_machine.id).is_starting(), "a machine that comes later plays its start")
	scene.enter()
	check(not scene.room.unit(new_machine.id).is_starting(), "a player who comes back sees no old start")
	state.machines.erase(new_machine)
	scene.refresh()
	check(scene.room.unit(new_machine.id) == null, "a machine that is gone has no picture")
	scene.free()


func test_a_trip_makes_the_room_dark_and_a_reset_starts_the_machines_in_order() -> void:
	near(GarageRoom.TRIP_SECONDS, 2.7, 0.001, "the fans turn down in 2.7 seconds")
	var state: GameState = _state(3)
	var scene: GarageScene = _scene(state)
	check(scene.room.screen_on() and not scene.room.is_dark(), "with power, the screen and the lamp are on")
	state.breaker_on = false
	for machine: Machine in state.machines:
		machine.is_on = false
	scene.refresh()
	check(scene.room.is_dark() and not scene.room.screen_on(), "after a trip, the lamp and the screen are dark at once")
	var first: GarageRoom.Unit = scene.room.unit(state.machines[0].id)
	check(not first.powered, "the machines have no power")
	check(not first.dark, "the fans still turn down, so the machine still shows")
	scene.room.advance(GarageRoom.TRIP_SECONDS + 0.1)
	check(first.dark, "after 2.7 seconds a machine is as dark as the room")
	scene.room.breaker_selected.emit()
	check(state.breaker_on, "a click on the panel resets the breaker")
	for machine: Machine in state.machines:
		machine.is_on = true
	scene.refresh()
	check(not scene.room.is_dark(), "the lamp is on again at once")
	check(not first.powered, "the first machine waits a moment")
	scene.room.advance(GarageRoom.RESET_FIRST + 0.05)
	check(first.powered and not first.dark, "the first machine comes on")
	check(not scene.room.unit(state.machines[1].id).powered, "the second machine waits for its turn")
	scene.room.advance(GarageRoom.RESET_STEP * 2.0)
	check(scene.room.unit(state.machines[2].id).powered, "the last machine comes on")
	state.breaker_on = false
	scene.refresh()
	scene.enter()
	check(first.dark, "a player who comes into a dark garage sees dark machines at once")
	scene.free()


# ------------------------------------------------------------------- the tags of the events

# The settings that decide which program the graphics card compiles for a material.
func _settings(made: BaseMaterial3D) -> Array[int]:
	return [int(made.normal_enabled), int(made.emission_enabled), int(made.ao_enabled), int(made.emission_operator),
			made.roughness_texture_channel, made.cull_mode, made.transparency, int(made.uv1_triplanar), made.shading_mode] as Array[int]


func test_all_solid_materials_share_one_program() -> void:
	var color: Color = Color(0.4, 0.3, 0.2)
	var common: Array[int] = _settings(WorldMats.paint(color, 0.5))
	var others: Dictionary[String, BaseMaterial3D] = {
		"scan": WorldMats.scan("plywood", "1k", 1.0), "paint with dirt": WorldMats.paint(color, 0.5, 0.2, 24.0, 0.25, 30.0, 0.5),
		"coat": WorldMats.coat(color, 0.4, 0.5, 20.0, 0.1, Vector3(6.0, 260.0, 6.0), 0.4), "ink": WorldMats.ink(color),
		"screen glass": WorldMats.screen_glass(), "lamp": WorldMats.lamp(color, 2.0),
		"holes": WorldMats.holes(color, 0.007, 0.6, 0.0), "board": WorldMats.board(Vector2(0.2, 0.2)),
	}
	for name: String in others:
		equal(_settings(others[name]), common, "the material %s has the common settings" % name)


func test_a_scan_reads_each_value_from_its_own_channel() -> void:
	var made: StandardMaterial3D = WorldMats.scan("plywood", "1k", 1.0)
	check(made.ao_texture != null and made.ao_texture == made.roughness_texture and made.roughness_texture == made.metallic_texture, "one picture has three values")
	equal(made.ao_texture_channel, BaseMaterial3D.TEXTURE_CHANNEL_RED, "the shadow is in red")
	equal(made.roughness_texture_channel, BaseMaterial3D.TEXTURE_CHANNEL_GREEN, "the roughness is in green")
	equal(made.metallic_texture_channel, BaseMaterial3D.TEXTURE_CHANNEL_BLUE, "the metal is in blue")
	equal(made.metallic, 1.0, "the picture alone tells where the metal is")


func test_the_solid_materials_of_a_scanned_model_share_the_program() -> void:
	var model: Node3D = Node3D.new()
	var kinds: Array[StandardMaterial3D] = [StandardMaterial3D.new(), StandardMaterial3D.new()]
	kinds[1].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for made: StandardMaterial3D in kinds:
		var part: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.material = made
		part.mesh = box
		model.add_child(part)
	WorldMats.share_all(model)
	equal(_settings(kinds[0]), _settings(WorldMats.paint(Color.WHITE, 0.5)), "a solid material gets the common settings")
	check(not kinds[1].normal_enabled, "a transparent material keeps its own settings")
	model.free()


func test_a_picture_takes_the_color_of_a_light() -> void:
	var image: Image = Image.create(2, 1, false, Image.FORMAT_RGBA8)
	image.set_pixel(0, 0, Color.WHITE)
	image.set_pixel(1, 0, Color.BLACK)
	var color: Color = Color(1.0, 0.8, 0.55)
	var made: Image = WorldMats.tinted(ImageTexture.create_from_image(image), color).get_image()
	for channel: int in 3:
		near(made.get_pixel(0, 0)[channel], color[channel], 0.01, "a white point gets the color of the light")
		near(made.get_pixel(1, 0)[channel], 0.0, 0.01, "a black point stays black")


func test_the_dust_is_in_each_corner_of_the_monitor_and_shows_its_front() -> void:
	var batch: WorldBatch = WorldBatch.new()
	WorldProps.monitor(batch, Transform3D.IDENTITY, WorldMats.lamp(Color.GREEN, 1.0))
	var mesh: ArrayMesh = batch.commit()
	var corners: Dictionary[Vector2, bool] = {}
	for surface: int in mesh.get_surface_count():
		if mesh.surface_get_material(surface) != WorldMats.corner_dust():
			continue
		var tool: MeshDataTool = MeshDataTool.new()
		tool.create_from_surface(mesh, surface)
		equal(tool.get_face_count(), 8, "four sheets have eight triangles")
		for face: int in tool.get_face_count():
			var a: Vector3 = tool.get_vertex(tool.get_face_vertex(face, 0))
			var b: Vector3 = tool.get_vertex(tool.get_face_vertex(face, 1))
			var c: Vector3 = tool.get_vertex(tool.get_face_vertex(face, 2))
			# The points of a front face go around with the clock.
			check((c - a).cross(b - a).z > 0.0, "the front of each sheet looks at the player")
		for point: int in tool.get_vertex_count():
			# The start of the picture has the most dust.
			if tool.get_vertex_uv(point).length() < 0.01:
				var at: Vector3 = tool.get_vertex(point)
				near(absf(at.x), 0.1745, 0.001, "the most dust is at the side edge")
				near(absf(at.y - 0.272), 0.1345, 0.001, "and at the top or bottom edge")
				corners[Vector2(signf(at.x), signf(at.y - 0.272))] = true
	equal(corners.size(), 4, "each corner has dust")


func test_a_batch_joins_boxes_and_rods_in_one_mesh() -> void:
	var steel: StandardMaterial3D = WorldMats.paint(Color(0.2, 0.2, 0.2), 0.5, 0.7)
	var wood: StandardMaterial3D = WorldMats.paint(Color(0.5, 0.4, 0.3), 0.6)
	check(WorldMats.paint(Color(0.2, 0.2, 0.2), 0.5, 0.7) == steel, "a material is made one time")
	var batch: WorldBatch = WorldBatch.new()
	check(batch.is_empty(), "a new batch is empty")
	batch.box(Vector3(0.1, 0.2, 0.3), steel, Vector3(1.0, 0.0, 0.0))
	batch.rod(0.02, 0.5, steel, Vector3(2.0, 0.0, 0.0))
	batch.box(Vector3(0.1, 0.1, 0.1), wood, Vector3(3.0, 0.0, 0.0), 0.0)
	var mesh: ArrayMesh = batch.commit()
	equal(mesh.get_surface_count(), 2, "one surface for each material")
	check(batch.is_empty(), "the batch is empty after the mesh")
	var box: ArrayMesh = WorldKit.bevel_box(Vector3(0.1, 0.2, 0.3), 0.002)
	var rod: ArrayMesh = WorldKit.rod(0.02, 0.5, 16)
	equal(mesh.surface_get_array_len(0), box.surface_get_array_len(0) + rod.surface_get_array_len(0),
			"a rod and a box of one material are both in the surface")
	equal(mesh.surface_get_material(0), steel, "the surface has its material")
	check(mesh.get_aabb().position.x < 1.0 and mesh.get_aabb().end.x > 3.0, "each shape is at its place")
	check(WorldKit.bevel_box(Vector3(0.1, 0.2, 0.3), 0.002) == box, "a shape of one size is made one time")
	near(box.get_aabb().size.y, 0.2, 0.001, "a box with round edges has its full size")
	check(WorldKit.tube(PackedVector3Array([Vector3.ZERO, Vector3(0.0, 0.1, 0.0), Vector3(0.1, 0.2, 0.0)]), 0.01).get_aabb().size.y > 0.19, "a tube goes along its points")
	check(WorldKit.blade_shape(7, 0.3, 1.0).size() == 7 * 6, "a fan has a flat shape for each blade")


func test_a_pc_in_3d_has_the_sizes_of_its_parts() -> void:
	var build: PcBuild = PcBuild.new()
	for type: String in TYPES:
		build.place(TestParts.make(type))
	var pc: PcModel = PcModel.new()
	pc.set_build(build)
	var box: Part = build.parts_in("case")[0]
	var flat: Vector2 = PartSizes.size_mm(box, PartSizes.View.FREE)
	near(pc.depth, flat.x / 1000.0, 0.0001, "the case is as long as its side view")
	near(pc.height, flat.y / 1000.0, 0.0001, "and as high")
	var body: AABB = AABB(Vector3(-pc.depth / 2.0, 0.0, -pc.width / 2.0), pc.size_m())
	for slot: String in ["motherboard", "cpu", "cooler", "memory", "gpu", "storage", "psu"]:
		check(body.has_point(pc.slot_center(slot, 0)), "the %s is in the case: %s" % [slot, pc.slot_center(slot, 0)])
	check(pc.slot_center("memory", 0) != pc.slot_center("memory", 1), "each memory slot has its own place")
	for fan: Transform3D in pc.fan_discs():
		check(body.has_point(fan.origin), "the fan of the cooler is in the case")
		near(fan.basis.z.length(), 1.0, 0.001, "a fan has an axis")
	check(pc.fan_discs().size() >= 1, "a PC with a cooler has a fan that turns")
	check(body.has_point(pc.lamp_point()), "the small light is on the board")
	var empty: PcModel = PcModel.new()
	empty.set_build(PcBuild.new())
	equal(empty.fan_discs().size(), 0, "a PC with no cooler has no fan that turns")
	check(empty.size_m().x > 0.3, "a build with no case has the size of a usual case")
	empty.free()
	pc.free()


func test_each_pc_has_its_own_place_on_the_two_shelves() -> void:
	equal(GarageLayout.place_count(), GameState.MAX_MACHINES, "the rack has a place for each machine")
	var rack: AABB = GarageLayout.RACK.grow(0.02)
	for index: int in GarageLayout.place_count():
		var place: Transform3D = GarageLayout.pc_place(index)
		check(rack.has_point(place.origin), "place %d is in the rack" % index)
		check(absf(place.origin.y - GarageLayout.SHELVES[0]) < 0.001 or absf(place.origin.y - GarageLayout.SHELVES[1]) < 0.001, "place %d stands on a shelf" % index)
		for other: int in index:
			check(place.origin.distance_to(GarageLayout.pc_place(other).origin) > 0.45, "places %d and %d are apart" % [other, index])
	check(GarageLayout.pc_place(0).origin.y > GarageLayout.pc_place(4).origin.y, "the first four places are on the upper shelf")
	for box: AABB in [GarageLayout.DESK, GarageLayout.BENCH, GarageLayout.AC, GarageLayout.BOX_FAN, GarageLayout.BREAKER, GarageLayout.SECOND_BREAKER]:
		check(GarageLayout.ROOM.grow(0.001).encloses(box), "a thing is in the room: %s" % box)
		check(not box.intersects(GarageLayout.RACK), "a thing does not stand in the rack: %s" % box)


func test_each_place_has_a_camera_that_looks_at_its_thing() -> void:
	equal(GarageLayout.VIEWS, ["garage", "computer", "rack", "workshop"] as Array[String], "the garage and the three places")
	near(GarageLayout.view("garage").origin.distance_to(GarageLayout.camera().origin), 0.0, 0.001, "the first place is the full garage")
	var things: Dictionary[String, AABB] = {"computer": GarageLayout.DESK, "rack": GarageLayout.RACK, "workshop": GarageLayout.BENCH}
	for size: Vector2 in [Vector2(1280.0, 720.0), Vector2(1280.0, 800.0), Vector2(1280.0, 960.0), Vector2(1706.67, 720.0)]:
		var whole: Rect2 = Rect2(Vector2.ZERO, size)
		for name: String in GarageLayout.VIEWS:
			var eye: Transform3D = GarageLayout.view(name)
			var middle: Vector2 = GarageLayout.project_from(eye, GarageLayout.view_fov(name, GarageLayout.aspect_of(size)), GarageLayout.view_target(name), size)
			check(middle.distance_to(size / 2.0) < 1.0, "the camera of the %s looks at its thing" % name)
			check(GarageLayout.ROOM.grow(-0.1).has_point(eye.origin), "the camera of the %s is in the room" % name)
			for box: AABB in [GarageLayout.DESK, GarageLayout.RACK, GarageLayout.BENCH, GarageLayout.AC, GarageLayout.BOX_FAN]:
				check(not box.grow(0.15).has_point(eye.origin), "the camera of the %s is not in a thing" % name)
		# From the garage, the monitor is on the left, the rack is in the middle, and the bench on the right.
		var left: float = GarageLayout.project(GarageLayout.view_target("computer"), size).x
		var ahead: float = GarageLayout.project(GarageLayout.view_target("rack"), size).x
		var right: float = GarageLayout.project(GarageLayout.view_target("workshop"), size).x
		check(left < size.x * 0.25 and absf(ahead - size.x / 2.0) < size.x * 0.12 and right > size.x * 0.75,
				"the computer is on the left, the rack straight ahead, and the workshop on the right at %s" % size)
		# Near the computer, the full glass shows, and it fills a large part of the view.
		var glass: Rect2 = Rect2()
		var corners: PackedVector3Array = GarageLayout.glass_corners()
		for index: int in corners.size():
			var at: Vector2 = GarageLayout.project_from(GarageLayout.view("computer"), GarageLayout.view_fov("computer", GarageLayout.aspect_of(size)), corners[index], size)
			glass = Rect2(at, Vector2.ZERO) if index == 0 else glass.expand(at)
		check(whole.grow(-8.0).encloses(glass), "near the computer the full glass shows at %s: %s" % [size, glass])
		check(glass.size.y > size.y * 0.45, "and it fills a large part of the view: %s" % glass)
		# From the garage, the full glass, each PC, and the top of the bench show with free room around them.
		var rack: Rect2 = GarageLayout.box_rect(GarageLayout.RACK, size)
		check(whole.grow(-12.0).encloses(rack), "the full rack shows from the garage at %s: %s" % [size, rack])
		for corner: Vector3 in corners:
			check(whole.grow(-24.0).has_point(GarageLayout.project(corner, size)), "the glass of the monitor shows from the garage at %s" % size)
		check(whole.grow(-24.0).has_point(GarageLayout.project(GarageLayout.view_target("workshop"), size)), "the top of the bench shows from the garage at %s" % size)
		# The camera of the picture and the 2D things have the same angle.
		var world: GarageWorld = GarageWorld.new()
		var still: StillView = StillView.new()
		still.set_world(world)
		still.size = size
		still.notification(Control.NOTIFICATION_RESIZED)
		var clock: Vector2 = GarageLayout.project_from(still.eye(), still.fov(), GarageLayout.CLOCK_AT, size)
		near(clock.distance_to(GarageLayout.project(GarageLayout.CLOCK_AT, size)), 0.0, 0.01, "the hands are on the clock at %s" % size)
		still.free()
		world.free()
	# The glass is a flat rectangle with its four corners in one plane.
	var plane: Plane = Plane(GarageLayout.glass_corners()[0], GarageLayout.glass_corners()[1], GarageLayout.glass_corners()[2])
	near(plane.distance_to(GarageLayout.glass_corners()[3]), 0.0, 0.0001, "the glass of the monitor is flat")
	near(GarageLayout.glass_corners()[0].distance_to(GarageLayout.glass_corners()[1]), GarageLayout.GLASS.x, 0.0001, "the glass has its width")
	near(GarageLayout.glass_corners()[1].distance_to(GarageLayout.glass_corners()[2]), GarageLayout.GLASS.y, 0.0001, "and its height")


## The camera of the garage has no sway. A thing on the picture that moves alone looks loose.
func test_the_picture_of_the_garage_stands_still_over_time() -> void:
	for window: Vector2 in WINDOWS:
		var state: GameState = _state(3)
		var scene: GarageScene = _window_scene(state, window)
		var still: StillView = scene.room.still()
		check(scene.room.motion, "the setting for the motion is on")
		var places: Callable = func() -> Array:
			var out: Array = [still.eye(), still._pictures["garage"].get_rect(), still._pictures["garage"].scale, still.live.get_rect(), still.live.scale,
					scene.room._see(GarageLayout.RACK.get_center())]
			for name: String in GarageRoom.SPOT_NAMES:
				out.append(Rect2(scene.room.spot(name).position, scene.room.spot(name).size))
			return out
		still.advance(0.02)
		var before: Array = places.call()
		var picture: Rect2 = before[1]
		check(picture.encloses(Rect2(Vector2.ZERO, still.size)) and picture.size.x - still.size.x < 4.0, "the picture fills the view at %s" % window)
		for turn: int in 200:
			still.advance(0.37)
			scene.room.advance(0.37)
			if places.call() != before:
				check(false, "nothing moved after %.1f seconds at %s" % [0.37 * float(turn + 1), window])
				break
		scene.free()


func test_day_evening_and_night_have_their_own_light() -> void:
	var noon: Dictionary[String, Color] = GarageLight.mix(12.0, true)
	var evening: Dictionary[String, Color] = GarageLight.mix(18.5, true)
	var night: Dictionary[String, Color] = GarageLight.mix(1.0, true)
	check(noon["day"].r > 0.9 and noon["night"].r < 0.05, "at noon the light of the day shows")
	check(evening["dusk"].r > 0.8 and evening["dusk"].r > evening["day"].r, "in the evening the low sun is the strongest")
	check(night["night"].r > 0.9 and night["day"].r < 0.01 and night["dusk"].r < 0.01, "at night only the night shows")
	check(GarageLight.mix(6.5, true)["dusk"].b > GarageLight.mix(18.2, true)["dusk"].b * 0.9, "the morning is colder than the evening")
	for hour: int in 24:
		var mix: Dictionary[String, Color] = GarageLight.mix(float(hour), true)
		equal(mix.size(), 4, "each of the four layers has a weight at %d h" % hour)
		check(mix["power"] == Color.WHITE, "the lamps are on with power at %d h" % hour)
		check(GarageLight.mix(float(hour), false)["power"] == Color.BLACK, "the lamps are off after a trip at %d h" % hour)
		check(mix["day"].r + mix["dusk"].r + mix["night"].r > 0.4, "the window gives light at %d h" % hour)
	check(GarageLight.exposure(12.0) < GarageLight.exposure(0.0), "the lamps look weaker by day")
	var steps: float = 0.0
	for minute: int in 24 * 60:
		steps = maxf(steps, absf(GarageLight.day_part(float(minute + 1) / 60.0) - GarageLight.day_part(float(minute) / 60.0)))
	check(steps < 0.02, "the light of the day changes in small steps")


func test_the_pictures_of_all_places_need_300_megabytes_or_less() -> void:
	# The memory of the pictures at 2560 x 1440: 8 bits for each color, and four layers.
	var bytes: int = StillView.place_bytes(Vector2i(2560, 1440))
	equal(bytes, 2560 * 1440 * 4 * 4, "a place keeps four layers of 4 bytes for each point")
	# The view keeps the places that are always ready, the place that shows, the place before
	# it, and the place that comes. Each other place gives its pictures back.
	var most: int = StillView.most_places()
	equal(most, StillView.EAGER.size() + 3, "the view keeps five places at the most")
	check(bytes * most <= 300 * 1024 * 1024, "the pictures that the view keeps at one time need 300 MB or less: %d MB" % (bytes * most / 1048576))
	var stage: WorldStage = _stage(_state(2))
	var still: StillView = stage.room.still()
	var largest: int = 0
	for place: String in ["door", "garage", "rack", "workshop", "rack", "computer", "door", "workshop", "garage"]:
		stage.go_to(place, true)
		largest = maxi(largest, still.kept_places().size())
		for kept: String in still.kept_places():
			check(StillView.EAGER.has(kept) or [still.shown_place(), place].has(kept) or not StillView.BRIEF.has(kept),
					"the place %s keeps no pictures after the player left it" % kept)
	check(largest <= most, "no walk keeps more places than this: %d" % largest)
	stage.free()


func test_each_side_of_a_3d_picture_is_a_multiple_of_four_pixels() -> void:
	# With an odd height, the engine leaves the last rows of a 3D picture dark.
	for size: Vector2 in [Vector2(1996.8, 1123.2), Vector2(1331.2, 748.8), Vector2(683.0, 384.0), Vector2(1249.0, 720.0), Vector2(3.0, 3.0)]:
		var pixels: Vector2i = StillView.whole_size(size)
		equal(pixels.x % StillView.SIZE_STEP, 0, "the width for %s is a multiple of four: %d" % [size, pixels.x])
		equal(pixels.y % StillView.SIZE_STEP, 0, "the height for %s is a multiple of four: %d" % [size, pixels.y])
		check(pixels.x >= 8 and pixels.y >= 8, "the picture is not empty")
		if size.x > 100.0:
			check(absf(float(pixels.x) - size.x) <= 2.0 and absf(float(pixels.y) - size.y) <= 2.0, "the size is 2 pixels or less from the exact size: %s for %s" % [pixels, size])
	var stage: WorldStage = _stage(_state(1))
	for window: Vector2 in WINDOWS:
		stage.size = window
		stage.fit()
		var pixels: Vector2i = stage.room.still().picture_size()
		check(pixels.x % 4 == 0 and pixels.y % 4 == 0, "the pictures of a window of %s have such a size: %s" % [window, pixels])
	stage.free()


## A picture has whole steps of pixels, and the view has not. A picture that is stretched to the view is a
## little too wide or too narrow. The large and the half picture are then not equal at the sides, and the
## player sees the room move a little when one replaces the other.
func test_a_still_picture_and_a_moving_one_lie_exactly_above_each_other() -> void:
	for window: Vector2 in [Vector2(1470.0, 923.0), Vector2(1280.0, 720.0), Vector2(1331.0, 749.0), Vector2(1249.0, 703.0)]:
		for scale: float in [2.0, 1.0, 0.5, 1.5]:
			var pixels: Vector2i = StillView.view_pixels(window * scale)
			check(pixels.x % 4 == 0 and pixels.y % 4 == 0, "each side is a multiple of four: %s" % pixels)
			var frame: Rect2 = StillView.frame_of(pixels, window)
			check(frame.position.x <= 0.0 and frame.end.x >= window.x and frame.position.y == 0.0 and frame.size.y == window.y,
					"no side of the view %s is empty: %s" % [window, frame])
			check(frame.size.x - window.x < 14.0 / scale, "and the picture is not much wider: %s" % frame)
			for place: String in ["garage", "rack", "computer"]:
				var eye: Transform3D = GarageLayout.view(place)
				var fov: float = GarageLayout.view_fov(place)
				var point: Vector3 = eye * Vector3(1.3, -0.7, -2.0)
				# The camera draws into its own pixels, and the frame puts them on the view.
				var drawn: Vector2 = GarageLayout.project_from(eye, fov, point, Vector2(pixels))
				var seen: Vector2 = frame.position + drawn / Vector2(pixels) * frame.size
				near(seen.distance_to(GarageLayout.project_from(eye, fov, point, window)), 0.0, 0.01,
						"a thing is where the 2D things are, at %s x %s at the %s" % [window, scale, place])
	# The copy of an old size has a different shape. It fills the view until the new pictures are there.
	equal(StillView.frame_of(Vector2i(1280, 720), Vector2(1000.0, 800.0)), Rect2(0.0, 0.0, 1000.0, 800.0), "a picture of an old size fills the view")
	equal(StillView.frame_of(Vector2i(1000, 800), Vector2(1280.0, 720.0)), Rect2(0.0, 0.0, 1280.0, 720.0), "a narrow one too")


func test_a_place_that_the_player_left_gives_its_pictures_back() -> void:
	var state: GameState = _state(2)
	var stage: WorldStage = _stage(state)
	var still: StillView = stage.room.still()
	equal(still.kept_places(), ["garage", "computer"] as Array[String], "at the start, only the garage and the computer keep their pictures")
	stage.go_to("rack", true)
	equal(still.kept_places(), ["garage", "computer", "rack"] as Array[String], "the place that shows keeps its pictures")
	stage.go_to("garage", true)
	check(still.kept_places().has("rack"), "the place before this one keeps its pictures, so the way back is fast")
	stage.go_to("workshop", true)
	equal(still.kept_places(), ["garage", "computer", "workshop"] as Array[String], "the rack gives its pictures back when the player is two places away")
	stage.go_to("rack", true)
	equal(still.kept_places(), ["garage", "computer", "rack", "workshop"] as Array[String], "four places keep their pictures at the most")
	stage.shelf.look_at(state.machines[0].id)
	for step: int in 80:
		stage.advance(0.02)
	check(still.kept_places().has("near") and not still.kept_places().has("workshop") and still.kept_places().size() <= 4,
			"the near view of a PC takes the place of the bench: %s" % [still.kept_places()])
	stage.free()


func test_the_name_of_the_shop_is_in_paint_on_the_wall_above_the_rack() -> void:
	var box: AABB = GarageWorld.title_box()
	equal(GarageWorld.TITLE, "WATTS & WEIGHTS", "the wall has the name of the game")
	check(box.position.y > GarageLayout.RACK.end.y + 0.22, "the letters are above the things on the top of the rack: %.2f" % box.position.y)
	check(box.end.y < GarageLayout.ROOM.end.y - 0.1, "and below the ceiling")
	check(box.position.x > GarageLayout.SECOND_BREAKER.end.x + 0.05, "the letters start at the right of the breaker boxes")
	check(box.end.x < GarageLayout.CLOCK_AT.x - GarageLayout.CLOCK_RADIUS - 0.02, "and they end at the left of the clock: %.2f" % box.end.x)
	# The camera of the garage shows all of the name, and a person can read it.
	for window: Vector2 in WINDOWS:
		var low_left: Vector2 = GarageLayout.project(box.position, window)
		var top_right: Vector2 = GarageLayout.project(Vector3(box.end.x, box.end.y, 0.0), window)
		check(Rect2(Vector2.ZERO, window).has_point(low_left) and Rect2(Vector2.ZERO, window).has_point(top_right), "the name is in the picture of the garage at %s" % window)
		check(low_left.y - top_right.y >= 34.0 * window.y / 720.0, "the letters are 34 pixels or more at %s: %.0f" % [window, low_left.y - top_right.y])
	var stage: WorldStage = _stage(_state(1))
	stage.room.world().build()
	var label: Label3D = stage.room.world().get_node_or_null("Title") as Label3D
	check(label != null and label.text == GarageWorld.TITLE, "the world has the letters as a shape of the room")
	stage.free()


func test_a_thing_far_outside_of_the_picture_does_not_draw() -> void:
	var aspect: float = 16.0 / 9.0
	# At the bench, the camera looks down. The box fan on the floor is in front of the
	# plane of the camera, but far to its side. Its blades must not draw.
	var bench: Transform3D = BenchLayout.eye(aspect)
	var fan: Vector3 = GarageLayout.BOX_FAN.get_center()
	check(not GarageLayout.in_view(bench, BenchLayout.fov(aspect), aspect, fan), "the box fan does not draw at the bench")
	check(GarageLayout.in_view(bench, BenchLayout.fov(aspect), aspect, BenchLayout.case_middle()), "the case on the bench draws")
	for place: String in ["computer", "rack", "workshop"]:
		var eye: Transform3D = BenchLayout.eye(aspect) if place == "workshop" else GarageLayout.view(place)
		var fov: float = BenchLayout.fov(aspect) if place == "workshop" else GarageLayout.view_fov(place)
		check(GarageLayout.in_view(eye, fov, aspect, GarageLayout.view_target(place)), "the thing that the %s looks at draws" % place)
		check(not GarageLayout.in_view(eye, fov, aspect, eye.origin + eye.basis.z), "a point behind the camera of the %s does not draw" % place)
		# Each thing that draws has a place that is 3 half heights or less from the middle of the picture.
		for box: AABB in [GarageLayout.BOX_FAN, GarageLayout.AC, GarageLayout.BREAKER, GarageLayout.DESK, GarageLayout.BENCH]:
			var point: Vector3 = box.get_center()
			if GarageLayout.in_view(eye, fov, aspect, point):
				var at: Vector2 = GarageLayout.project_from(eye, fov, point, Vector2(1280.0, 720.0))
				check(absf(at.y - 360.0) <= 360.0 * 3.01 and absf(at.x - 640.0) <= 640.0 * 3.01, "a thing that draws at the %s is near the picture: %s" % [place, at])
	check(GarageLayout.in_view(GarageLayout.view("computer"), GarageLayout.view_fov("computer"), aspect, GarageLayout.glass_corners()[0]), "the glass draws at the computer")


func test_the_room_draws_no_screen_of_a_monitor_that_is_behind_the_camera() -> void:
	var stage: WorldStage = _stage(_state(1))
	check(stage.room.screen_shows(), "from the garage, the camera sees the screen of the monitor")
	stage.go_to("workshop", true)
	check(not stage.room.screen_shows(), "at the bench, the monitor is behind the person, so the room draws no screen")
	stage.go_to("computer", true)
	check(stage.room.screen_shows(), "at the computer, the glass is in front of the camera")
	stage.go_to("garage", true)
	check(stage.room.screen_shows(), "and the screen is back in the garage")
	stage.free()


## The system fills the glass only while the player is at the computer. It goes when a move starts, and the
## room must draw its screen in the same frame, or the glass is dark for a moment.
func test_the_glass_is_never_empty_during_a_move() -> void:
	var stage: WorldStage = _stage(_state(1))
	var room: GarageRoom = stage.room
	check(room.draws_screen(), "in the garage, the room draws the screen")
	stage.go_to("computer")
	while stage.is_moving():
		check(room.draws_screen(), "on the way to the computer too")
		stage.advance(0.016)
	check(not room.draws_screen(), "at the computer, the system shows there")
	for goal: String in ["garage", "rack", "door"]:
		stage.go_to("computer", true)
		check(not room.draws_screen(), "at the computer, the system shows there")
		stage.go_to(goal)
		check(room.draws_screen(), "the first frame of the way to the %s has the screen" % goal)
		stage.go_to("computer")
		check(stage.is_moving() and room.draws_screen(), "and a player who turns back sees it until the end")
	stage.free()


func test_a_sign_draws_few_sizes_of_letters_while_the_camera_moves() -> void:
	# A font keeps each size that it draws in the video memory. A turn of the camera
	# must not ask for a new size in each frame.
	var seen: Dictionary[int, bool] = {}
	for px: int in range(6, 121):
		var out: int = GarageRoom.sign_px(px, true)
		seen[out] = true
		check(out <= px and float(out) >= float(px) * 0.78, "the letters of %d pixels are a little smaller while the camera moves: %d" % [px, out])
		equal(GarageRoom.sign_px(px, false), px, "the letters have their full size of %d pixels at rest" % px)
	check(seen.size() <= 16, "a turn of the camera uses 16 sizes or less: %d" % seen.size())
	equal(GarageRoom.sign_px(3, true), GarageRoom.MOVE_SIZES[0], "very small letters take the smallest size")


func test_a_new_light_of_a_still_view_is_soft() -> void:
	var view: StillView = StillView.new()
	view.size = Vector2(1280.0, 664.0)
	view.set_mix({"day": Color.WHITE, "power": Color.WHITE}, 1.0, true)
	view.set_mix({"day": Color.BLACK, "power": Color.BLACK}, 1.0)
	check(view.weight("day").r > 0.9, "a new light comes in a soft way")
	view.advance(2.0)
	check(view.weight("day").r < 0.01, "and it is there after a short time")
	view.set_mix({"day": Color.WHITE, "power": Color.WHITE}, 1.0, true)
	equal(view.weight("power"), Color.WHITE, "a switch shows at once")
	check(not view.is_covered() and not view.is_ready(), "a view with no screen makes no picture and shows no cover")
	equal(view.layers_drawn, 0, "it draws no layer")
	view.free()


func test_each_equipment_changes_the_world_only_if_the_player_owns_it() -> void:
	var world: GarageWorld = GarageWorld.new()
	var none: String = world.key()
	var keys: Array[String] = [none]
	for id: String in EQUIPMENT:
		world.set_items([id, "wall_hill", "prog_power"] as Array[String])
		check(not keys.has(world.key()), "%s changes the room" % id)
		keys.append(world.key())
	world.set_items(["prog_power", "wall_hill"] as Array[String])
	equal(world.key(), none, "a different item changes nothing in the room")
	check(not world.is_built() and not world.has_work(), "a world that no screen shows builds no shape")
	var build: PcBuild = PcBuild.new()
	for type: String in TYPES:
		build.place(TestParts.make(type))
	world.set_machines([build] as Array[PcBuild])
	check(world.key() != none, "a PC changes the room")
	world.free()
	equal(GarageLayout.equipment_fans("garage_fan").size() + GarageLayout.equipment_fans("garage_vent").size()
			+ GarageLayout.equipment_fans("garage_rackfans").size(), 5, "the box fan and the vent have one fan each, and the rack fans are three")
	equal(GarageLayout.equipment_fans("garage_ac").size(), 0, "the air conditioner shows no fan")
	for id: String in EQUIPMENT:
		for fan: Transform3D in GarageLayout.equipment_fans(id):
			check(GarageLayout.ROOM.has_point(fan.origin), "a fan of %s is in the room" % id)


func test_the_desk_items_of_the_player_show_in_the_room() -> void:
	var world: GarageWorld = GarageWorld.new()
	var none: String = world.key()
	var keys: Array[String] = [none]
	for id: String in GarageLayout.DESK_ITEMS:
		world.set_items([id] as Array[String])
		check(not keys.has(world.key()), "%s changes the room" % id)
		keys.append(world.key())
	equal(GarageLayout.DESK_ITEMS.size(), 5, "the shop has five things for the desk")
	world.set_items([] as Array[String])
	world.build()
	while world.has_work():
		world.do_work()
	equal(world.shown_things(), ["stool", "keyboard"] as Array[String], "with no desk item, the room has the stool and the old keyboard")
	world.set_items(GarageLayout.DESK_ITEMS)
	while world.has_work():
		world.do_work()
	var shown: Array[String] = world.shown_things()
	for id: String in GarageLayout.DESK_ITEMS:
		check(shown.has(id), "the room shows %s" % id)
	check(not shown.has("stool"), "the good chair replaces the stool")
	check(not shown.has("keyboard"), "the loud keyboard replaces the old keyboard")
	world.set_items(["desk_plant"] as Array[String])
	while world.has_work():
		world.do_work()
	equal(world.shown_things(), ["stool", "keyboard", "desk_plant"] as Array[String], "a thing that the player does not own any more goes away")
	world.free()
	# Each thing of the desk stands on the desk, and the seat is in front of the monitor.
	var top: AABB = AABB(GarageLayout.DESK.position, GarageLayout.DESK.size).grow(0.02)
	for place: Transform3D in [GarageLayout.desk_place(0.0, 0.29), GarageLayout.desk_spot(0.36, -0.17), GarageLayout.desk_spot(0.58, 0.05), GarageLayout.desk_spot(-0.44, -0.03)]:
		check(top.has_point(place.origin - Vector3(0.0, 0.01, 0.0)), "the thing stands on the desk: %s" % place.origin)
	var seat: Vector3 = GarageLayout.seat_place().origin
	check(not GarageLayout.DESK.grow(0.1).has_point(seat) and seat.distance_to(GarageLayout.view("computer").origin * Vector3(1.0, 0.0, 1.0)) < 0.2,
			"the seat is on the floor below the eyes of the person at the computer")
	# The room gives the desk items of the state to the world.
	var state: GameState = _state(1)
	state.items.append("desk_coffee")
	var scene: GarageScene = _scene(state)
	equal(scene.room.desk_items(), ["desk_coffee"] as Array[String], "the room knows the desk item of the player")
	scene.free()


func test_the_settings_keep_the_light_quality() -> void:
	var folder: String = OS.get_user_data_dir().path_join("test_settings_3d")
	DirAccess.make_dir_recursive_absolute(folder)
	var settings: GameSettings = GameSettings.open(folder)
	equal(settings.light_quality, "high", "the light quality is high at the start")
	settings.light_quality = "low"
	settings.scene_move = false
	check(settings.full_screen, "the full screen at the start")
	settings.window_mode = "window"
	settings.save()
	var again: GameSettings = GameSettings.open(folder)
	equal(again.light_quality, "low", "the light quality stays after a restart")
	check(not again.scene_move, "the setting for motion stays too")
	check(not again.full_screen, "and the window")
	check(GameSettings.active == again, "the scenes read the settings that the game opened last")
	DirAccess.remove_absolute(folder.path_join(GameSettings.FILE))
	DirAccess.remove_absolute(folder)
	GameSettings.active = null


func _window_scene(state: GameState, window: Vector2) -> GarageScene:
	var scene: GarageScene = GarageScene.new()
	scene.size = window
	scene.bind(state)
	scene.enter()
	scene.refresh()
	return scene


func test_each_click_area_is_on_its_object_in_each_window() -> void:
	for window: Vector2 in WINDOWS:
		var state: GameState = _state(8)
		var scene: GarageScene = _window_scene(state, window)
		var room: GarageRoom = scene.room
		var whole: Rect2 = Rect2(Vector2.ZERO, room.size)
		for name: String in GarageRoom.SPOT_NAMES:
			var area: Rect2 = Rect2(room.spot(name).position, room.spot(name).size)
			check(area.size.x >= 44.0 and area.size.y >= 44.0, "the %s is large enough to click at %s" % [name, window])
			check(whole.grow(0.5).encloses(area), "the %s is in the picture at %s" % [name, window])
			var middle: Vector2 = GarageLayout.project(GarageLayout.spot(name).get_center(), room.size)
			check(area.has_point(middle), "the %s is below its click area at %s" % [name, window])
		for index: int in state.machines.size():
			var machine: Machine = state.machines[index]
			var area: Rect2 = Rect2(room.machine_spot(machine.id).position, room.machine_spot(machine.id).size)
			check(whole.encloses(area), "%s is in the picture at %s" % [machine.name, window])
			var body: Vector3 = room.unit(machine.id).body
			var middle: Vector2 = GarageLayout.project(GarageLayout.pc_place(index) * Vector3(0.0, body.y / 2.0, 0.0), room.size)
			check(area.has_point(middle), "%s is below its click area at %s" % [machine.name, window])
			for other: int in index:
				var far: Rect2 = Rect2(room.machine_spot(state.machines[other].id).position, room.machine_spot(state.machines[other].id).size)
				check(not area.intersects(far), "the click areas of two machines do not overlap at %s" % window)
		for name: String in GarageRoom.SPOT_NAMES:
			for other: String in GarageRoom.SPOT_NAMES:
				if other < name:
					check(not Rect2(room.spot(name).position, room.spot(name).size).intersects(
							Rect2(room.spot(other).position, room.spot(other).size)), "the %s and the %s do not overlap at %s" % [name, other, window])
		scene.free()


func test_a_machine_with_each_job_shows_in_the_room() -> void:
	# Each value of `Machine.Job` has a load, a light or no light, and a text.
	equal(GarageRoom.LOADS.size(), Machine.Job.size(), "each job has a load")
	equal(GarageRoom.JOB_LIGHTS.size(), Machine.Job.size(), "each job has a light or no light")
	var state: GameState = _state(0)
	var texts: Dictionary[String, bool] = {}
	for job: int in Machine.Job.values():
		_add(state, job as Machine.Job)
	var scene: GarageScene = _scene(state)
	for machine: Machine in state.machines:
		var on: Array[String] = scene.room.lights(machine.id)
		check(on.has("power"), "a machine with the job %d is on" % machine.job)
		equal(on.size(), 1 if machine.job == Machine.Job.IDLE else 2, "the job %d has its light" % machine.job)
		texts[scene.room.state_text(machine.id)[1]] = true
		check(scene.room.unit(machine.id).load > 0.0, "the job %d has a load" % machine.job)
	equal(texts.size(), Machine.Job.size(), "each job has its own text")
	var rented: Machine = state.machines[Machine.Job.RENT]
	equal(scene.room.lights(rented.id), ["power", "rent"] as Array[String], "a rented machine has the light of the rental")
	equal(scene.room.state_text(rented.id)[1], "Rented out", "and its text")
	scene.free()


func test_a_message_that_waits_shows_on_the_monitor() -> void:
	var stage: WorldStage = _stage(_state(1))
	check(not stage.is_waiting and not stage.room.is_waiting, "at the start no message waits")
	stage.is_waiting = true
	check(stage.room.is_waiting, "the stage tells the room that a message waits")
	# The light pulses slowly: it is not only a color.
	var low: float = 1.0
	var high: float = 0.0
	var changes: int = 0
	var before: bool = GarageRoom.rhythm("wait", 0.0) > 0.5
	for step: int in 600:
		var level: float = GarageRoom.rhythm("wait", float(step) * 0.01)
		low = minf(low, level)
		high = maxf(high, level)
		changes += 1 if (level > 0.5) != before else 0
		before = level > 0.5
	check(high > 0.95 and low < 0.2, "the light goes from dark to bright")
	check(changes >= 3 and changes <= 6, "it pulses slowly: %d changes in 6 seconds" % changes)
	equal(GarageRoom.rhythm("wait", 1.0, true), 1.0, "with less motion the light is steady")
	for window: Vector2 in WINDOWS:
		var lamp: Vector2 = GarageLayout.project(GarageLayout.monitor_lamp(), window)
		check(Rect2(Vector2.ZERO, window).grow(-8.0).has_point(lamp), "the light of the monitor is in the picture at %s" % window)
		check(GarageLayout.box_rect(GarageLayout.spot("computer"), window).has_point(lamp), "and it is on the computer at %s" % window)
	var glass: PackedVector3Array = GarageLayout.glass_corners()
	check(GarageLayout.monitor_lamp().y < minf(glass[2].y, glass[3].y), "the light is below the glass, on the edge of the monitor")
	stage.is_waiting = false
	check(not stage.room.is_waiting, "the light goes off when the player read the message")
	stage.free()


func test_the_tape_with_the_name_is_on_the_shelf_below_its_machine() -> void:
	for window: Vector2 in WINDOWS:
		var state: GameState = _state(8)
		var scene: GarageScene = _window_scene(state, window)
		var room: GarageRoom = scene.room
		var rack: Rect2 = GarageLayout.box_rect(GarageLayout.RACK, room.size)
		for index: int in 8:
			var tape: Rect2 = room.tape_rect(index)
			var body: Rect2 = room.machine_rect(state.machines[index].id)
			check(rack.grow(2.0).encloses(tape), "the tape %d is on the rack at %s" % [index, window])
			check(tape.position.y >= body.end.y - body.size.y * 0.12, "the tape %d is below its machine at %s" % [index, window])
			var place: Vector3 = GarageLayout.pc_place(index).origin
			check(absf(tape.get_center().x - GarageLayout.project(Vector3(place.x, place.y, GarageLayout.RACK.end.z), room.size).x) < 4.0, "the tape %d is at the middle of its place at %s" % [index, window])
			check(tape.size.y >= 9.0 * window.y / 720.0, "the tape %d has room for a name that a player can read at %s: %s" % [index, window, tape.size])
			check(Rect2(room.machine_spot(state.machines[index].id).position, room.machine_spot(state.machines[index].id).size).grow(1.0).encloses(tape),
					"a click on the tape %d opens its machine at %s" % [index, window])
			for other: int in index:
				check(not tape.intersects(room.tape_rect(other)), "the tapes %d and %d do not overlap at %s" % [index, other, window])
			for other: int in 8:
				if other != index:
					check(not tape.intersects(room.machine_rect(state.machines[other].id).grow(-4.0)), "the tape %d covers no other machine at %s" % [index, window])
		scene.free()


func test_the_lights_of_a_machine_differ_in_place_and_in_rhythm() -> void:
	var state: GameState = _state(1)
	var scene: GarageScene = _scene(state)
	var room: GarageRoom = scene.room
	var id: int = state.machines[0].id
	equal(GarageRoom.JOB_LIGHTS.size(), Machine.Job.size(), "each job has a light or no light")
	# Each light has its own place on the machine.
	var places: Array[Vector2] = []
	for light: String in GarageRoom.LIGHTS:
		var at: Vector2 = GarageLayout.project(room.light_point(id, light), room.size)
		check(room.machine_rect(id).grow(3.0).has_point(at), "the light %s is on the machine" % light)
		for other: Vector2 in places:
			check(at.distance_to(other) >= 5.0, "the light %s has its own place: %s" % [light, at])
		places.append(at)
	# Each light has its own rhythm: in 6 seconds, the time that each one is bright is different.
	var bright: Dictionary[String, int] = {}
	var changes: Dictionary[String, int] = {}
	for light: String in GarageRoom.LIGHTS:
		bright[light] = 0
		changes[light] = 0
		var before: bool = GarageRoom.rhythm(light, 0.0) > 0.6
		for step: int in 600:
			var is_on: bool = GarageRoom.rhythm(light, float(step) * 0.01) > 0.6
			bright[light] += 1 if is_on else 0
			changes[light] += 1 if is_on != before else 0
			before = is_on
			check(GarageRoom.rhythm(light, float(step) * 0.01, true) == 1.0, "with less motion, the light %s is steady" % light)
	equal(changes["power"], 0, "the power light is steady")
	for light: String in ["train", "serve", "rent", "hot"]:
		check(changes[light] >= 4, "the light %s changes: %d times in 6 seconds" % [light, changes[light]])
		for other: String in ["train", "serve", "rent", "hot"]:
			if other < light:
				check(changes[light] != changes[other] or bright[light] != bright[other], "the lights %s and %s do not have the same rhythm" % [light, other])
	check(changes["hot"] <= 6 * 2 * 3, "the red light flashes 3 times each second or less")
	scene.free()


func test_a_small_label_tells_the_thing_below_the_pointer() -> void:
	var state: GameState = _state(2)
	var scene: GarageScene = _scene(state)
	var room: GarageRoom = scene.room
	equal(room.pointed_thing(), "", "with no pointer on a thing, there is no label")
	check(room.label_text("").is_empty(), "and no text")
	for name: String in GarageRoom.SPOT_NAMES:
		room.spot(name).pointed.emit(true)
		room.spot(name).is_pointed = true
		equal(room.pointed_thing(), name, "the pointer is on the %s" % name)
		check(not room.label_text(name)[0].is_empty(), "the %s has a name" % name)
		room.spot(name).is_pointed = false
	var id: int = state.machines[1].id
	room.machine_spot(id).is_pointed = true
	equal(room.pointed_thing(), "machine/%d" % id, "the pointer is on a machine")
	equal(room.label_text(room.pointed_thing()), room.state_text(id), "the label tells the name and the state of the machine")
	var ink: Ink = Ink.new(null)
	room.paint_over(ink)
	check(ink.calls >= 2 and ink.calls <= 4, "the label is one small plate with its text: %d calls" % ink.calls)
	check(room.label_rect().end.y <= room.machine_spot(id).position.y + 0.5 or room.label_rect().position.y < 5.0, "with no pointer, the label is above the thing")
	check(Rect2(Vector2.ZERO, room.size).encloses(room.label_rect()), "and it is in the picture")
	room.machine_spot(id).is_pointed = false
	ink = Ink.new(null)
	room.paint_over(ink)
	equal(ink.calls, 0, "nothing more is above the room: no plate, no tag, and no arrow")
	equal(room.label_text("breaker")[1], "%s of %s W" % [Money.count(roundi(state.power_watts())), Money.count(roundi(state.power_limit()))], "the breaker box tells the power")
	state.breaker_on = false
	scene.refresh()
	check(room.label_text("breaker")[1].contains("reset"), "after a trip, the label of the breaker box tells what to do")
	scene.free()


func test_the_clock_on_the_wall_shows_the_hour_of_the_game() -> void:
	var state: GameState = _state(1)
	state.hour = 3
	var scene: GarageScene = _scene(state)
	var room: GarageRoom = scene.room
	near(room.clock_hands().x, 3.0 / 12.0, 0.001, "at 3:00 the short hand is at the 3")
	near(room.clock_hands().y, 0.0, 0.001, "and the long hand is at the 12")
	scene.set_clock_speed(1.0)
	room.advance(0.5 / SimClock.HOURS_PER_SECOND)
	near(room.clock_hands().y, 0.5, 0.001, "after half an hour of the game, the long hand is at the 6")
	near(room.clock_hands().x, 3.5 / 12.0, 0.001, "and the short hand is between the 3 and the 4")
	state.hour = 15
	scene.refresh()
	near(room.clock_hands().x, 3.0 / 12.0, 0.001, "at 15:00 the short hand is at the 3 again")
	for window: Vector2 in WINDOWS:
		var at: Vector2 = GarageLayout.project(GarageLayout.CLOCK_AT, window)
		var radius: float = GarageLayout.CLOCK_RADIUS * 2.0 * window.y / 720.0 * 100.0
		check(Rect2(Vector2.ZERO, window).grow(-radius * 0.2).has_point(at), "the clock is in the picture at %s: %s" % [window, at])
		check(not GarageLayout.box_rect(GarageLayout.RACK, window).has_point(at), "and it is not behind the rack")
	scene.free()


func test_the_breaker_box_warns_near_the_limit() -> void:
	var state: GameState = _state(1)
	var scene: GarageScene = _scene(state)
	var room: GarageRoom = scene.room
	equal(room.breaker_lights(), [] as Array[String], "with little power in use, the breaker box has no light")
	state.machines[0].job = Machine.Job.TRAIN
	state.machines[0].load_watts = state.power_limit() * 0.95 - state.equipment_watts()
	check(state.power_watts() > state.power_limit() * GarageRoom.NEAR_LIMIT and state.power_watts() <= state.power_limit(), "the test uses 95 percent of the limit")
	scene.refresh()
	equal(room.breaker_lights(), ["warn"] as Array[String], "above 90 percent of the limit, the warning light is on")
	state.breaker_on = false
	scene.refresh()
	equal(room.breaker_lights(), ["trip"] as Array[String], "after a trip, the red light is on")
	var warn: Vector2 = GarageLayout.project(GarageLayout.breaker_lamp("warn"), room.size)
	var trip: Vector2 = GarageLayout.project(GarageLayout.breaker_lamp("trip"), room.size)
	check(warn.distance_to(trip) >= 8.0, "the two lights are at different places")
	var box: Rect2 = Rect2(room.spot("breaker").position, room.spot("breaker").size)
	check(box.has_point(warn) and box.has_point(trip), "and both are on the breaker box")
	scene.free()


func test_a_trip_turns_off_the_lamps_at_once_and_the_breaker_stays_visible() -> void:
	var state: GameState = _state(2)
	state.hour = 23
	var scene: GarageScene = _scene(state)
	var view: StillView = scene.room.still()
	equal(view.weight("power"), Color.WHITE, "the lamps are on")
	state.breaker_on = false
	scene.refresh()
	equal(view.weight("power"), Color.BLACK, "all lamps of the circuit are dark in the same frame")
	check(view.weight("night").r > 0.9, "the light of the night stays")
	equal(scene.room.breaker_lights(), ["trip"] as Array[String], "the red light of the breaker box shows the way")
	var lamp: Vector2 = GarageLayout.project(GarageLayout.breaker_lamp("trip"), scene.room.size)
	check(Rect2(Vector2.ZERO, scene.room.size).grow(-8.0).has_point(lamp), "the red light is in the picture")
	state.breaker_on = true
	scene.refresh()
	equal(view.weight("power"), Color.WHITE, "a reset turns the lamps on at once")
	scene.free()


func test_the_room_makes_new_pictures_only_for_a_change_of_its_shapes() -> void:
	var state: GameState = _state(3)
	var scene: GarageScene = _scene(state)
	var view: StillView = scene.room.still()
	var count: int = view.requests
	var lights: int = scene.room.light_changes()
	# At 100x, the state changes 240 times in one second.
	for step: int in 240:
		state.cash += 1.0
		scene.refresh()
	equal(view.requests, count, "a state with the same shapes makes no new picture")
	equal(scene.room.light_changes(), lights, "and no new light")
	state.hour = (state.hour + 6) % 24
	state.machines[0].job = Machine.Job.TRAIN
	state.breaker_on = false
	scene.refresh()
	equal(view.requests, count, "the hour, a job, and a trip only mix the pictures that the room has")
	_add(state)
	scene.refresh()
	equal(view.requests, count + 1, "a new machine needs new pictures")
	state.items.append("garage_fan")
	state.items.append("desk_plant")
	scene.refresh()
	scene.refresh()
	equal(view.requests, count + 2, "a new piece of equipment needs new pictures, one time")
	scene.room.set_low_quality(true)
	equal(view.requests, count + 3, "a different light quality needs new pictures")
	scene.free()


func test_thirty_days_at_100x_with_no_change_of_the_shapes_make_no_new_picture() -> void:
	var state: GameState = _state(8)
	state.items.assign(EQUIPMENT)
	var scene: GarageScene = _scene(state)
	scene.set_clock_speed(100.0)
	var view: StillView = scene.room.still()
	var count: int = view.requests
	var drawn: int = view.layers_drawn
	var lights: int = scene.room.light_changes()
	var hours: float = 0.0
	var frame: int = 0
	while hours < 30.0 * 24.0:
		hours += SimClock.HOURS_PER_SECOND * 100.0 / 60.0
		frame += 1
		# The clock, the load, the heat, the jobs, and the breaker change all the time.
		state.hour = int(hours) % 24
		state.cash += 0.37
		for index: int in state.machines.size():
			var machine: Machine = state.machines[index]
			machine.load_watts = 200.0 + float((frame + index * 37) % 700)
			machine.job = [Machine.Job.IDLE, Machine.Job.TRAIN, Machine.Job.SERVE][(frame / 24 + index) % 3]
		if frame % 40 == 0:
			state.breaker_on = not state.breaker_on
			for machine: Machine in state.machines:
				machine.is_on = state.breaker_on
		for step: int in 4:
			scene.refresh()
		scene.room.advance(1.0 / 60.0)
		view.advance(1.0 / 60.0)
	check(frame >= 150, "30 days at 100x are some seconds of frames: %d" % frame)
	equal(view.requests, count, "30 days with the same shapes ask for no new picture")
	equal(view.layers_drawn, drawn, "and no layer draws again")
	check(scene.room.light_changes() > lights + 4, "but the light of the room changed: %d times" % (scene.room.light_changes() - lights))
	scene.free()


func test_the_room_shows_the_equipment_of_the_player() -> void:
	var state: GameState = _state(1)
	var scene: GarageScene = _scene(state)
	equal(scene.room.equipment(), [] as Array[String], "a new game has no equipment")
	state.items.assign(["garage_vent", "desk_plant", "garage_rackfans"])
	var before: int = scene.room.equipment_changes()
	scene.refresh()
	scene.refresh()
	equal(scene.room.equipment(), ["garage_vent", "garage_rackfans"] as Array[String], "the room shows the equipment of the player")
	equal(scene.room.desk_items(), ["desk_plant"] as Array[String], "the plant is a thing of the desk, as before")
	equal(scene.room.equipment_changes(), before + 1, "one change for the two purchases")
	scene.free()


func test_the_blades_turn_only_with_power_and_with_the_setting_for_motion() -> void:
	var state: GameState = _state(1)
	state.items.assign(EQUIPMENT)
	var scene: GarageScene = _scene(state)
	var room: GarageRoom = scene.room
	var art: GarageRoom.Unit = room.unit(state.machines[0].id)
	check(room.gear_level() > 0.99, "the fans of the equipment turn with power")
	var angle: float = art.angle
	room.advance(0.2)
	check(art.angle != angle and art.turns > 0.99, "the fan of a PC that is on turns")
	state.breaker_on = false
	state.machines[0].is_on = false
	scene.refresh()
	room.advance(0.2)
	check(art.turns > 0.0 and art.turns < 1.0 and room.gear_level() < 1.0, "the fans run down after a trip")
	room.advance(GarageRoom.TRIP_SECONDS)
	equal(art.turns, 0.0, "then the fan of the PC is still")
	equal(room.gear_level(), 0.0, "and the fans of the equipment are still")
	state.breaker_on = true
	state.machines[0].is_on = true
	scene.refresh()
	room.advance(GarageRoom.RESET_FIRST + GarageRoom.START_SECONDS + 0.1)
	check(art.turns > 0.99 and room.gear_level() > 0.99, "after the reset they turn again")
	room.motion = false
	room.advance(0.1)
	equal(room.gear_level(), 0.0, "the setting for less motion stops the fans of the equipment at once")
	scene.free()


func test_the_garage_uses_the_settings_for_motion_and_light() -> void:
	var settings: GameSettings = GameSettings.new()
	settings.light_quality = "low"
	settings.scene_move = false
	GameSettings.active = settings
	var state: GameState = _state(1)
	var scene: GarageScene = _scene(state)
	check(scene.room.still().is_low and not scene.room.motion, "the garage uses the two settings")
	settings.light_quality = "high"
	settings.scene_move = true
	scene.refresh()
	check(not scene.room.still().is_low and scene.room.motion, "a change shows at the next refresh")
	scene.free()
	GameSettings.active = null


func test_at_night_the_small_lamps_carry_the_picture() -> void:
	var world: GarageWorld = GarageWorld.new()
	world.build()
	check(world.lamp_energy("rack") > 0.0 and world.lamp_energy("desk") > 0.0, "the lamps have a name")
	check(world.lamp_energy("rack") < world.lamp_energy("desk") * 0.5, "the lamp above the rack is much weaker than the lamp of the desk")
	check(world.lamp_energy("rack") < world.lamp_energy("bench"), "and weaker than the lamp of the bench")
	check(world.lamp_energy("strip_low") > world.lamp_energy("strip_top") * 1.5, "the strip of the low shelf is stronger, so that the low PCs show")
	check(GarageWorld.WARM.g / GarageWorld.WARM.r >= 0.75 and GarageWorld.WARM.b / GarageWorld.WARM.r >= 0.5, "the warm lamps are not deep yellow")
	check(float(GarageWorld.SKY_LIGHT["day"][3]) > float(GarageWorld.SKY_LIGHT["night"][3]) * 5.0, "the day has much more light from all sides than the night")
	world.free()


func test_two_places_of_the_rack_never_have_the_same_marks() -> void:
	var body: Vector3 = Vector3(0.41, 0.46, 0.21)
	var seen: Dictionary[String, int] = {}
	for place: int in GarageLayout.place_count():
		var batch: WorldBatch = WorldBatch.new()
		WorldProps.pc_wear(batch, Transform3D.IDENTITY, body, place)
		check(not batch.is_empty(), "the place %d has marks" % place)
		var mesh: ArrayMesh = batch.commit()
		var box: AABB = mesh.get_aabb()
		var key: String = "%d %s %s" % [mesh.get_surface_count(), box.position.snappedf(0.001), box.size.snappedf(0.001)]
		check(not seen.has(key), "the places %d and %d do not have the same marks" % [seen.get(key, -1), place])
		seen[key] = place
		check(AABB(Vector3(-body.x / 2.0, -0.1, -body.z / 2.0), body + Vector3(0.0, 0.12, 0.0)).grow(0.09).encloses(box), "the marks of the place %d are on its PC: %s" % [place, box])
		var again: WorldBatch = WorldBatch.new()
		WorldProps.pc_wear(again, Transform3D.IDENTITY, body, place)
		equal(again.commit().get_aabb(), box, "the marks of the place %d are the same each time" % place)


func test_the_small_lights_of_the_parts_come_from_the_parts() -> void:
	var dark: int = 0
	for color: Color in GarageRoom.PART_GLOWS:
		dark += 1 if color.a == 0.0 else 0
	check(dark >= 2 and dark <= GarageRoom.PART_GLOWS.size() - 3, "some parts have a light and some have none")
	var state: GameState = _state(1)
	var build: PcBuild = state.machines[0].build
	var first: GarageRoom.Unit = GarageRoom.Unit.new()
	first.set_build(build)
	var second: GarageRoom.Unit = GarageRoom.Unit.new()
	second.set_build(build)
	equal(first.glows, second.glows, "the same parts give the same lights")
	check(first.glows.size() <= build.parts_in("memory").size() + build.parts_in("gpu").size(), "a part has one light or no light")
	for glow: Array in first.glows:
		check(AABB(Vector3(-first.body.x / 2.0, 0.0, -first.body.z / 2.0), first.body).grow(0.02).has_point(glow[0]), "the light of a part is in the case: %s" % [glow[0]])
	# Two sticks with different ids can have different lights.
	var colors: Dictionary[int, bool] = {}
	for id: String in ["stick_a", "stick_b", "stick_c", "stick_d", "stick_e", "stick_f", "stick_g", "stick_h"]:
		colors[absi(hash(id)) % GarageRoom.PART_GLOWS.size()] = true
	check(colors.size() >= 3, "different parts give different lights")


# ------------------------------------------------------------------- the stage

func _stage(state: GameState, window: Vector2 = Vector2(1280.0, 720.0)) -> WorldStage:
	var stage: WorldStage = WorldStage.new()
	stage.size = window
	stage.bind(state)
	stage.refresh()
	return stage


func test_the_stage_goes_to_each_place_and_tells_when_it_is_there() -> void:
	var stage: WorldStage = _stage(_state(1))
	equal(stage.place, "garage", "the player starts in the garage")
	equal(WorldStage.PLACES, ["garage", "computer", "rack", "workshop", "door"] as Array[String], "the four places of the room, and the door")
	var came: Array[String] = []
	stage.arrived.connect(func(place: String) -> void: came.append(place))
	for place: String in ["computer", "rack", "workshop", "garage"]:
		stage.go_to(place, true)
		equal(stage.place, place, "the stage is at the place %s" % place)
		check(not stage.is_moving(), "a move at once is complete")
		equal(stage.room.is_active(), place == "garage", "the click areas of the room are on only in the garage: %s" % place)
	equal(came, ["computer", "rack", "workshop", "garage"] as Array[String], "the stage tells each place one time")
	stage.go_to("cellar", true)
	equal(stage.place, "garage", "a name that is not a place does nothing")
	equal(came.size(), 4, "and it tells nothing")
	stage.free()


func test_the_rack_and_the_workshop_have_their_own_view() -> void:
	var state: GameState = _state(3)
	var stage: WorldStage = _stage(state)
	var still: StillView = stage.room.still()
	var came: Array[String] = []
	stage.arrived.connect(func(place: String) -> void: came.append(place))
	for place: String in ["rack", "workshop"]:
		stage.go_to("garage", true)
		came.clear()
		stage.go_to(place)
		check(stage.is_moving() and stage.place == place and still.is_live(), "the camera really turns to the %s" % place)
		var spent: float = 0.0
		while stage.is_moving() and spent < 2.0:
			stage.advance(0.02)
			spent += 0.02
		check(spent <= 0.7, "the move to the %s takes 0.7 seconds or less: %.2f" % [place, spent])
		equal(came, [place] as Array[String], "the stage tells the place at the end")
		equal(still.shown_place(), place, "the %s shows its own still pictures" % place)
		check(still.eye().origin.distance_to(GarageLayout.view(place).origin) < 0.0001, "the 2D things use the camera of the %s" % place)
		equal(stage.bench.visible, place == "workshop", "an empty bench shows only at the workshop")
	# The near view of one PC of the rack.
	stage.go_to("rack", true)
	stage.shelf.look_at(state.machines[1].id)
	equal(stage.view_name(), "near", "the rack shows the near view")
	equal(still.shown_place(), "near", "with its own still pictures")
	equal(stage.room.world().near_index, 1, "the world knows the PC of the near view")
	check(still.eye().origin.distance_to(GarageLayout.pc_place(1).origin) < 1.3, "the camera is near the PC")
	stage.shelf.look_at_all()
	equal(still.shown_place(), "rack", "and the full rack shows again")
	stage.shelf.look_at(state.machines[0].id)
	stage.go_to("garage", true)
	equal(stage.room.world().near_index, -1, "in the garage no PC is near")
	equal(still.shown_place(), "garage", "and the garage shows")
	stage.free()


func test_the_camera_turns_to_the_computer_and_back() -> void:
	var stage: WorldStage = _stage(_state(1))
	var still: StillView = stage.room.still()
	var came: Array[String] = []
	stage.arrived.connect(func(place: String) -> void: came.append(place))
	stage.go_to("computer")
	check(stage.is_moving() and still.is_live(), "the world draws in each frame during the turn")
	check(still.eye().origin.distance_to(GarageLayout.camera().origin) < 0.01 or still.live_alpha() == 0.0, "the turn starts at the camera of the garage")
	stage.advance(0.016)
	check(still.live_alpha() == 0.0, "in the first frame the world makes its first picture, and the view does not move")
	var way: float = 0.0
	var before: Vector3 = GarageLayout.camera().origin
	for step: int in 30:
		stage.advance(0.01)
		way += still.eye().origin.distance_to(before) if still.live_alpha() > 0.0 else 0.0
		before = still.eye().origin if still.live_alpha() > 0.0 else before
	check(stage.is_moving() and still.live_alpha() == 1.0, "the picture of the moving camera shows during the turn")
	check(way > 0.5, "the camera really moves through the room: %.2f m" % way)
	for step: int in 36:
		stage.advance(0.01)
	stage.advance(0.001)
	check(not stage.is_moving(), "the turn takes 0.7 seconds or less")
	equal(came, ["computer"] as Array[String], "the stage tells the computer at the end")
	equal(still.shown_place(), "computer", "the still picture of the computer shows")
	check(not still.is_live() and still.live_alpha() == 0.0, "the world does not draw in each frame any more")
	check(still.eye().origin.distance_to(GarageLayout.view("computer").origin) < 0.0001, "the 2D things use the camera of the computer")
	check(not stage.room.is_active(), "the click areas of the room are off at the computer")
	stage.go_to("rack")
	check(still.is_live(), "the way from the computer to the rack is a turn too")
	stage.advance(0.016)
	stage.advance(0.1)
	stage.advance(0.3)
	stage.advance(0.3)
	stage.advance(0.01)
	check(not stage.is_moving() and still.shown_place() == "rack", "then the pictures of the rack show")
	stage.free()


func test_a_second_command_during_a_move_changes_the_goal_at_once() -> void:
	var stage: WorldStage = _stage(_state(1))
	var still: StillView = stage.room.still()
	var came: Array[String] = []
	stage.arrived.connect(func(place: String) -> void: came.append(place))
	stage.go_to("computer")
	stage.advance(0.016)
	stage.advance(0.25)
	var at: Vector3 = still.eye().origin
	stage.go_to("workshop")
	equal(stage.place, "workshop", "the goal changes at once")
	check(still.eye().origin.distance_to(at) < 0.0001, "the camera goes on from where it is")
	var spent: float = 0.0
	while stage.is_moving() and spent < 2.0:
		stage.advance(0.02)
		spent += 0.02
	check(spent <= 0.62, "the new move takes 0.6 seconds or less: %.2f" % spent)
	equal(came, ["workshop"] as Array[String], "the stage tells only the last goal")
	stage.go_to("rack")
	stage.advance(0.016)
	stage.advance(0.1)
	var eye: Vector3 = still.eye().origin
	stage.go_to("garage")
	check(still.eye().origin.distance_to(eye) < 0.0001, "the way back starts where the camera is")
	stage.advance(0.3)
	stage.advance(0.3)
	check(not stage.is_moving() and still.shown_place() == "garage", "and the garage shows again")
	equal(came, ["workshop", "garage"] as Array[String], "the rack never came")
	stage.free()


func test_the_setting_for_less_motion_makes_each_move_a_cut() -> void:
	var stage: WorldStage = _stage(_state(1))
	stage.room.motion = false
	var came: Array[String] = []
	stage.arrived.connect(func(place: String) -> void: came.append(place))
	for place: String in ["rack", "computer", "workshop", "garage"]:
		stage.go_to(place)
		check(not stage.is_moving() and not stage.room.still().is_live(), "the view is at the %s at once" % place)
	equal(came, ["rack", "computer", "workshop", "garage"] as Array[String], "the stage tells each place")
	stage.free()


func test_the_world_shows_all_lights_with_their_weights_for_the_moving_camera() -> void:
	var world: GarageWorld = GarageWorld.new()
	world.build()
	world.show_layer("night")
	near(world.light_part("night"), 1.0, 0.0001, "a still layer has its light at full energy")
	equal(world.light_part("power"), 0.0, "and no other light")
	world.show_live(GarageLight.mix(23.0, true))
	near(world.light_part("night"), 1.0, 0.0001, "at night with power, the moving camera has the light of the night")
	near(world.light_part("power"), 1.0, 0.0001, "and the light of the lamps")
	near(world.light_part("day"), 0.0, 0.0001, "and no light of the day")
	world.show_live(GarageLight.mix(23.0, false))
	near(world.light_part("power"), 0.0, 0.0001, "after a trip, the lamps are off for the moving camera too")
	world.show_layer("power")
	near(world.light_part("power"), 1.0, 0.0001, "a still layer has the full energy again")
	world.use_view("computer")
	check(world.camera.transform.origin.distance_to(GarageLayout.view("computer").origin) < 0.0001, "the still picture of the computer has its camera")
	near(world.camera.fov, GarageLayout.view_fov("computer"), 0.0001, "and its angle")
	world.use_view("garage")
	near(world.camera.fov, GarageLayout.FOV, 0.0001, "the picture of the garage has the size of the view")
	world.free()


## The live picture comes above the still one with a short fade. If the camera moves in this time, the
## player sees two monitors, and one of them comes late.
func test_the_camera_stands_until_its_picture_covers_the_still_one() -> void:
	for way: Array in [["garage", "computer"], ["computer", "garage"], ["garage", "rack"], ["door", "garage"], ["garage", "door"]]:
		var stage: WorldStage = _stage(_state(2))
		var still: StillView = stage.room.still()
		stage.go_to(way[0], true)
		var started: Array[float] = []
		stage.door_started.connect(func(_opens: bool) -> void: started.append(still.live_alpha()))
		var from: Transform3D = still.eye()
		stage.go_to(way[1])
		var waits: int = 0
		while still.live_alpha() < 1.0 and waits < 50:
			check(still.eye().is_equal_approx(from) and is_equal_approx(still.fov(), still.world.view_fov(way[0])), "%s: the eye is the one of the still picture" % [way])
			stage.advance(0.016)
			waits += 1
		check(still.eye().is_equal_approx(from), "%s: also in the first full frame" % [way])
		check(waits <= 5, "%s: the wait is short: %d frames" % [way, waits])
		if way.has("door"):
			equal(started, [1.0] as Array[float], "the sound of the door starts with the move")
		while stage.is_moving() and still.eye().is_equal_approx(from) and waits < 200:
			stage.advance(0.016)
			waits += 1
		check(not still.eye().is_equal_approx(from), "%s: then the camera goes" % [way])
		var now: Transform3D = still.eye()
		if stage.is_moving() and not way.has("door"):
			# A new goal during the move: the live picture shows already.
			stage.go_to("workshop")
			stage.advance(0.016)
			stage.advance(0.016)
			check(not still.eye().is_equal_approx(now), "%s: a new goal has no wait" % [way])
		stage.free()


## The still picture stays on the screen while the camera waits. A new near PC, or no near PC, changes the
## world at once, but the 2D things must stay on the picture that shows.
func test_the_2d_things_keep_the_eye_of_the_picture_that_shows() -> void:
	var state: GameState = _state(3)
	for goal: int in [2, -1]:
		var stage: WorldStage = _stage(state)
		var still: StillView = stage.room.still()
		stage.go_to("rack", true)
		stage.shelf.look_at(state.machines[0].id)
		for step: int in 80:
			stage.advance(0.02)
		equal([stage.is_moving(), still.shown_place()], [false, "near"], "the PC is near")
		var eye: Transform3D = still.eye()
		var fov: float = still.fov()
		stage.room.world().near_index = goal
		check(still.eye().is_equal_approx(eye) and is_equal_approx(still.fov(), fov), "the picture that shows is still the one of the first PC")
		still.set_eye(eye, fov)
		still.set_live(true)
		check(still.eye().is_equal_approx(eye) and is_equal_approx(still.fov(), fov), "also in the first frame of the camera")
		stage.free()


## A person turns the head to the side and down, and the horizon stays level. The shortest rotation between two
## views leans the head to one side.
func test_the_horizon_stays_level_during_a_move() -> void:
	for way: Array in [["workshop", "garage"], ["garage", "workshop"], ["workshop", "computer"], ["computer", "rack"], ["rack", "workshop"], ["garage", "door"]]:
		var stage: WorldStage = _stage(_state(2))
		stage.go_to(way[0], true)
		stage.go_to(way[1])
		var lean: float = 0.0
		var most: float = 0.0
		var before: Vector3 = stage.room.still().eye().basis.z
		while stage.is_moving():
			stage.advance(1.0 / 60.0)
			var eye: Basis = stage.room.still().eye().basis
			lean = maxf(lean, absf(rad_to_deg(asin(clampf(eye.x.y, -1.0, 1.0)))))
			most = maxf(most, rad_to_deg(eye.z.angle_to(before)))
			before = eye.z
		check(lean < 0.1, "%s: the head does not lean: %.1f degrees" % [way, lean])
		check(most < 13.0, "%s: and no frame turns far: %.1f degrees" % [way, most])
		stage.free()


## A PC on the bench stays there when the player goes away.
func test_a_pc_on_the_bench_shows_from_each_place_that_sees_it() -> void:
	for way: Array in [["workshop", "garage"], ["garage", "rack"], ["rack", "garage"], ["garage", "workshop"], ["computer", "garage"], ["door", "garage"]]:
		var stage: WorldStage = _stage(_state(2))
		var still: StillView = stage.room.still()
		var bench: WorldBench = stage.bench
		var build: PcBuild = PcBuild.new()
		build.place(TestParts.make("case"))
		bench.show_build(build)
		var sees: Callable = func(place: String) -> bool: return place in ["garage", "rack", "workshop"]
		stage.go_to(way[0], true)
		stage.advance(0.0)
		equal([bench.visible, bench.modulate.a], [sees.call(way[0]), 1.0 if sees.call(way[0]) else 0.0], "%s: at rest, before" % [way])
		stage.go_to(way[1])
		var last: float = bench.modulate.a
		var frames: int = 0
		var hidden: int = 0
		while stage.is_moving() and frames < 1000:
			frames += 1
			stage.advance(0.016)
			if way[0] == "door" and stage.is_moving():
				# From the outside, only the opening of the door shows the room.
				hidden += 0 if bench.window.has_area() else 1
				if still.eye().origin.z <= WorldDoor.WALL_Z:
					equal(bench.window, Rect2(Vector2.ZERO, stage.size), "%s: inside, all of it shows" % [way])
				last = bench.modulate.a
				continue
			if sees.call(way[0]):
				near(bench.modulate.a, 1.0, 0.0001, "%s: the PC does not fade" % [way])
			check(absf(bench.modulate.a - last) < 0.5, "%s: and it does not jump" % [way])
			last = bench.modulate.a
		check((hidden > 5) == (way[0] == "door"), "%s: the closed door hides the bench: %d frames" % [way, hidden])
		equal([bench.visible, bench.modulate.a], [true, 1.0], "%s: at the end" % [way])
		equal(bench.window, Rect2(Vector2.ZERO, stage.size), "%s: with nothing before it" % [way])
		var lamp: Vector3 = BenchLayout.lamp_point("good")
		near(bench.see(lamp).distance_to(BenchLayout.project(lamp, stage.size) if way[1] == "workshop"
				else GarageLayout.project_from(still.eye(), still.fov(), lamp, stage.size)), 0.0, 0.001, "%s: at the place of the bench in the picture" % [way])
		stage.go_to("computer", true)
		check(not bench.visible, "the picture of the monitor does not show the bench")
		stage.free()


## With less motion, the old picture goes with a short fade above the new one. The bench is part of the one
## picture that sees it: it uses the camera of this picture, and it fades with it.
func test_the_bench_fades_with_the_picture_that_sees_it() -> void:
	for way: Array in [["garage", "door"], ["near", "door"], ["door", "garage"]]:
		var state: GameState = _state(2)
		var stage: WorldStage = _stage(state)
		var still: StillView = stage.room.still()
		var bench: WorldBench = stage.bench
		var build: PcBuild = PcBuild.new()
		build.place(TestParts.make("case"))
		bench.show_build(build)
		var lamp: Vector3 = BenchLayout.lamp_point("good")
		var first: String = "rack" if way[0] == "near" else way[0]
		stage.go_to(first, true)
		if way[0] == "near":
			stage.shelf.look_at(state.machines[1].id)
			equal(still.shown_place(), "near", "the view is near one PC")
		var is_old: bool = way[1] == "door"
		var place: Vector2 = GarageLayout.project_from(still.eye(), still.fov(), lamp, stage.size)
		if is_old:
			# The old picture still shows while the pictures of the door come.
			stage.place = "door"
			stage._use_near()
			stage._show_bench()
			near(bench.see(lamp).distance_to(place), 0.0, 0.001, "%s: the bench stands before the fade" % [way])
			stage.place = first
		still._cover_up()
		stage._is_held = true
		stage.go_to(way[1], true)
		if not is_old:
			place = GarageLayout.project_from(still.eye(), still.fov(), lamp, stage.size)
		var steps: int = 0
		while still.cover_alpha() > 0.0 and steps < 100:
			steps += 1
			stage.advance(0.0)
			var old: float = still.cover_alpha()
			near(bench.modulate.a, old if is_old else 1.0 - old, 0.0001, "%s: the bench fades with its picture" % [way])
			near(bench.see(lamp).distance_to(place), 0.0, 0.001, "%s: the bench stands in the fade" % [way])
			still.advance(0.05)
		check(steps > 3, "%s: the fade has steps: %d" % [way, steps])
		stage.advance(0.0)
		equal(bench.visible, not is_old, "%s: at the end" % [way])
		stage.free()


## The first picture of the bench is slow, because the graphics card compiles its programs. So the bench
## draws while the picture of the door still covers the start, and not in the first move to the workshop.
func test_the_bench_draws_one_time_before_the_player_sees_the_door() -> void:
	var stage: WorldStage = _stage(_state(1))
	var bench: WorldBench = stage.bench
	stage.go_to("door", true)
	check(stage.is_warm() and not bench.visible, "nobody asked, so nothing waits")
	stage.warm_up()
	var followed: Array[bool] = []
	for index: int in 2:
		for wait: int in 3:
			stage.advance(0.016)
			check(not stage.is_warm(), "the stage waits for picture %d" % index)
			equal([bench.visible, bench.modulate.a], [true, 0.0], "the bench draws, and the player does not see it")
		followed.append(bench._is_followed)
		bench.pictures += 1
	equal(followed, [true, false] as Array[bool], "one picture for a move, and one for a person at the bench")
	stage.advance(0.016)
	check(stage.is_warm() and not bench.visible, "then the bench rests")
	stage.warm_up()
	stage.go_to("garage", true)
	check(stage.is_warm() and not bench.visible, "a player who goes on does not wait for it")
	stage.free()


## The case, the free parts, and the lamps of the switch box are not in the pictures of the room. They must
## turn with the room on the way to the bench and away from it.
func test_the_things_on_the_bench_turn_with_the_room() -> void:
	var window: Vector2 = Vector2(1280.0, 720.0)
	var lamp: Vector3 = BenchLayout.lamp_point("good")
	for way: Array in [["workshop", "garage"], ["garage", "workshop"], ["workshop", "rack"], ["computer", "workshop"]]:
		var stage: WorldStage = _stage(_state(2))
		var still: StillView = stage.room.still()
		var bench: WorldBench = stage.bench
		stage.go_to(way[0], true)
		equal(bench.visible, way[0] == "workshop", "%s: at rest, an empty bench shows only at the workshop" % [way])
		var rest: Vector2 = BenchLayout.project(lamp, window)
		stage.go_to(way[1])
		check(bench.visible, "%s: the bench draws from the start" % [way])
		var most: float = 0.0
		var last: float = bench.modulate.a
		while stage.is_moving():
			stage.advance(0.016)
			if not stage.is_moving():
				break
			var seen: Vector2 = GarageLayout.project_from(still.eye(), still.fov(), lamp, window)
			near(bench.see(lamp).distance_to(seen), 0.0, 0.001, "%s: the lamp is where the eye of the move sees it" % [way])
			most = maxf(most, seen.distance_to(rest))
			# The pictures of the other place do not have the things, so the things come and go with the fade.
			var want: float = 1.0 if still.shown_place() == "workshop" else still.live_alpha()
			near(bench.modulate.a, want, 0.0001, "%s: the things come with the picture that has them" % [way])
			check(absf(bench.modulate.a - last) < 0.5, "%s: and not at once" % [way])
			last = bench.modulate.a
		check(most > 200.0, "%s: the lamp really moves on the screen: %.0f" % [way, most])
		equal(bench.visible, way[1] == "workshop", "%s: at the end too, an empty bench shows only at the workshop" % [way])
		if bench.visible:
			equal([bench.modulate.a, bench.see(lamp)], [1.0, rest], "%s: and its things are at their places" % [way])
		stage.free()


func test_a_bench_that_the_player_does_not_see_does_not_draw_during_a_move() -> void:
	var stage: WorldStage = _stage(_state(2))
	stage.go_to("rack")
	while stage.is_moving():
		check(not stage.bench.visible, "a move from the garage to the rack has no bench")
		stage.advance(0.016)
	stage.go_to("workshop")
	for step: int in 12:
		stage.advance(0.016)
	stage.go_to("rack")
	check(stage.bench.visible and is_equal_approx(stage.bench.modulate.a, 1.0), "a new goal during the move does not take the things away")
	while stage.is_moving():
		stage.advance(0.016)
	check(not stage.bench.visible, "but its end does")
	stage.free()


func test_a_door_that_starts_during_a_turn_has_its_sound() -> void:
	var stage: WorldStage = _stage(_state(1))
	var started: Array[bool] = []
	stage.door_started.connect(func(opens: bool) -> void: started.append(opens))
	stage.go_to("rack")
	for step: int in 15:
		stage.advance(0.016)
	stage.go_to("door")
	stage.advance(0.016)
	equal(started, [false] as Array[bool], "the live picture shows already, so there is no wait")
	stage.free()


func test_the_stage_tells_each_thing_that_the_player_clicks() -> void:
	var state: GameState = _state(2)
	var stage: WorldStage = _stage(state)
	var pressed: Array[String] = []
	stage.thing_pressed.connect(func(path: String) -> void: pressed.append(path))
	stage.room.spot("computer").pressed.emit()
	stage.room.spot("rack").pressed.emit()
	stage.room.spot("workshop").pressed.emit()
	stage.room.machine_spot(state.machines[1].id).pressed.emit()
	equal(pressed, ["computer", "rack", "workshop", "rack/%d" % state.machines[1].id] as Array[String], "each thing has its path")
	state.breaker_on = false
	stage.refresh()
	stage.room.spot("breaker").pressed.emit()
	check(state.breaker_on, "a click on the breaker box resets the breaker")
	equal(pressed[pressed.size() - 1], "breaker", "and the stage tells it")
	stage.free()


func test_the_glass_of_the_monitor_is_a_level_rectangle_that_fills_the_view() -> void:
	# The camera of the computer looks straight at the glass.
	var eye: Transform3D = GarageLayout.view("computer")
	var corners: PackedVector3Array = GarageLayout.glass_corners()
	near(absf(eye.basis.z.dot((corners[1] - corners[0]).normalized())), 0.0, 0.0001, "the camera looks straight at the glass, to the side")
	near(absf(eye.basis.z.dot((corners[3] - corners[0]).normalized())), 0.0, 0.0001, "and up and down")
	near(GarageLayout.GLASS.x / GarageLayout.GLASS.y, 4.0 / 3.0, 0.0001, "the glass has the shape 4:3")
	for window: Vector2 in WINDOWS:
		var stage: WorldStage = _stage(_state(1), window)
		var glass: Rect2 = stage.glass_rect()
		var points: PackedVector2Array = PackedVector2Array()
		for corner: Vector3 in corners:
			points.append(GarageLayout.project_from(eye, GarageLayout.view_fov("computer"), corner, window))
		near(points[0].y, points[1].y, 0.01, "the top side of the glass is level at %s" % window)
		near(points[0].x, points[3].x, 0.01, "the left side of the glass is upright at %s" % window)
		check(points[0].distance_to(glass.position) < 1.0 and points[2].distance_to(glass.end) < 1.0, "the rectangle is on the glass at %s" % window)
		check(glass.size.y >= window.y * 0.9, "the glass is 90 percent or more of the height at %s: %s" % [window, glass])
		near(glass.size.x / glass.size.y, 4.0 / 3.0, 0.01, "the rectangle has the shape 4:3 at %s" % window)
		check(Rect2(Vector2.ZERO, window).grow(-8.0).encloses(glass), "the edge of the monitor shows around the glass at %s" % window)
		equal(glass.position, glass.position.round(), "the glass starts on a whole pixel at %s" % window)
		stage.free()


## The base window is 1280 x 720. A narrow window is higher, and a wide window is wider.
func test_the_full_glass_and_the_paper_show_in_a_window_of_each_shape() -> void:
	for window: Vector2 in [Vector2(1280.0, 1024.0), Vector2(1280.0, 960.0), Vector2(1280.0, 853.0), Vector2(1280.0, 800.0), Vector2(1280.0, 720.0), Vector2(1720.0, 720.0)]:
		var whole: Rect2 = Rect2(Vector2.ZERO, window)
		var glass: Rect2 = GarageLayout.glass_rect(window)
		check(whole.grow(-8.0).encloses(glass), "the glass shows at %s: %s" % [window, glass])
		check(whole.encloses(GarageLayout.note_rect("computer", window)), "the paper shows at %s: %s" % [window, GarageLayout.note_rect("computer", window)])
		check(glass.size.y >= 660.0, "the desktop does not get smaller at %s: %s" % [window, glass.size])
		near(glass.size.x / glass.size.y, 4.0 / 3.0, 0.01, "the shape of the glass at %s" % window)
		for corner: int in [0, 2]:
			var at: Vector2 = glass.position if corner == 0 else glass.end
			check(OfficeLayout.project("computer", OfficeLayout.glass_corners()[corner], window).distance_to(at) < 1.5, "the same place in the office at %s" % window)
			check(HallLayout.project("computer", HallLayout.glass_corners()[corner], window).distance_to(at) < 1.5, "and in the hall at %s" % window)
		var stage: WorldStage = _stage(_state(1), window)
		stage.room.still().advance(0.0)
		near(stage.room.world().view_fov("computer"), GarageLayout.view_fov("computer", window.x / window.y), 0.0001, "the picture has the same angle at %s" % window)
		stage.free()


func test_only_the_computer_has_a_paper_for_a_note() -> void:
	for window: Vector2 in WINDOWS:
		check(GarageLayout.note_rect("computer", window).has_area(), "the computer has a paper at %s" % window)
		check(not GarageLayout.note_rect("computer", window).intersects(GarageLayout.glass_rect(window)), "the paper is not on the glass at %s" % window)
		for place: String in ["garage", "rack", "workshop"]:
			check(not GarageLayout.note_rect(place, window).has_area(), "the %s has no note" % place)


func test_the_sticky_note_is_a_paper_on_the_frame_of_the_monitor() -> void:
	var corners: PackedVector3Array = GarageLayout.note_corners()
	var glass: PackedVector3Array = GarageLayout.glass_corners()
	var eye: Transform3D = GarageLayout.view("computer")
	# The top of the paper is flat on the front of the monitor, so its face points straight
	# at the camera. Only the lower edge lifts a little.
	var face: Vector3 = (corners[1] - corners[0]).cross(GarageLayout.note_point(0.0, 0.2) - corners[0]).normalized()
	near(absf(face.dot(eye.basis.z)), 1.0, 0.0001, "the face of the paper points straight at the camera of the computer")
	var all: Vector3 = (corners[1] - corners[0]).cross(corners[3] - corners[0]).normalized()
	check(absf(all.dot(eye.basis.z)) > 0.995, "and the paper as a whole does not lean: %.4f" % absf(all.dot(eye.basis.z)))
	var plane: Plane = Plane(glass[0], glass[1], glass[2])
	check(absf(plane.distance_to(corners[0])) < 0.002 and absf(plane.distance_to(corners[2])) < 0.01, "the paper lies on the front of the monitor")
	near(corners[0].distance_to(corners[1]), GarageLayout.NOTE.x, 0.0001, "the paper has its width")
	for window: Vector2 in WINDOWS:
		var stage: WorldStage = _stage(_state(1), window)
		var paper: Rect2 = stage.room.note_area()
		var pane: Rect2 = stage.glass_rect()
		check(not paper.intersects(pane) and paper.position.x >= pane.end.x, "the paper is at the right of the glass and covers no part of it at %s" % window)
		check(paper.position.x - pane.end.x < 24.0 * window.y / 720.0, "the paper is at the frame, near the glass at %s" % window)
		check(Rect2(Vector2.ZERO, window).encloses(paper), "the full paper shows at the computer at %s: %s" % [window, paper])
		check(pane.size.y >= window.y * 0.9 and Rect2(Vector2.ZERO, window).grow(-8.0).encloses(pane), "the glass keeps its size and shows fully at %s" % window)
		# The letters are 16 pixels or more at 1280 x 720, and a long text with its action fits.
		var px: int = GarageRoom.note_letter(paper.size.x)
		check(float(px) >= 16.0 * window.y / 720.0, "the letters of the note are large enough to read at %s: %d" % [window, px])
		var text: String = "Buy a second graphics card in the shop when you have the money for it."
		check(text.length() >= 70, "the test text has 70 letters")
		var lines: PackedStringArray = GarageRoom.note_lines(text, paper.size.x, px)
		check(float(lines.size() + 1) * float(px) * 1.16 + float(px) <= paper.size.y, "a text of 70 letters and one action line fit on the paper at %s: %d lines" % [window, lines.size()])
		for line: String in lines:
			check(ArtFonts.hand().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x <= paper.size.x, "the line '%s' is not wider than the paper" % line)
		equal(" ".join(lines), text, "the lines have each word of the text one time")
		# With a small cross, the first line ends before the cross.
		var cross: float = stage.room.hide_area().size.x
		for short: String in ["Goal: Four cool PCs.", text]:
			var first: String = GarageRoom.note_lines(short, paper.size.x, px, cross)[0]
			check(ArtFonts.hand().get_string_size(first, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x + float(px) * 0.45 <= paper.size.x - cross,
					"the first line '%s' does not touch the cross at %s" % [first, window])
			equal(" ".join(GarageRoom.note_lines(short, paper.size.x, px, cross)), short, "and no word is lost")
		# From the garage it is the same paper, small, on the monitor.
		var far: Rect2 = Rect2()
		for index: int in corners.size():
			var at: Vector2 = GarageLayout.project(corners[index], window)
			far = Rect2(at, Vector2.ZERO) if index == 0 else far.expand(at)
		check(far.size.x < 40.0 * window.y / 720.0, "from the garage the paper is small, and nobody reads its text at %s" % window)
		check(Rect2(stage.room.spot("computer").position, stage.room.spot("computer").size).grow(4.0).encloses(far), "and it is on the monitor")
		stage.free()


## The strip of tape is on the paper, and a pen cannot write on it well. All of the text is below it.
func test_no_text_of_the_note_touches_its_tape() -> void:
	var tape: PackedVector3Array = GarageLayout.note_tape_corners()
	equal(tape.size(), 4, "the strip has four corners")
	near(tape[0].distance_to(tape[1]), GarageLayout.NOTE_TAPE.x, 0.0001, "it has the length of the strip in the world")
	var batch: WorldBatch = WorldBatch.new()
	WorldProps.sticky_note(batch, Transform3D.IDENTITY)
	var strip: AABB = _bounds(batch.commit().surface_get_arrays(1)[Mesh.ARRAY_VERTEX])
	for corner: Vector3 in tape:
		check(strip.grow(0.0001).has_point(corner), "the corner is the one of the shape: %s" % corner)
	for window: Vector2 in WINDOWS:
		var stage: WorldStage = _stage(_state(1), window)
		var room: GarageRoom = stage.room
		var paper: Rect2 = room.note_area()
		var low: float = -INF
		for corner: Vector3 in tape:
			low = maxf(low, GarageLayout.project_from(GarageLayout.view("computer"), GarageLayout.view_fov("computer"), GarageLayout.monitor_place() * corner, window).y)
		for text: String in ["Goal: Four cool PCs. Now 1 of 4.", "Buy a second graphics card in the shop when you have the money for it."]:
			for can_hide: bool in [false, true]:
				stage.set_note(text, "Go to the workshop", can_hide)
				var px: int = GarageRoom.note_letter(paper.size.x)
				var lines: Array[Rect2] = room.note_ink(paper.size, px)
				check(paper.position.y + lines[0].position.y > low, "the first line is below the tape at %s: %.1f, %.1f" % [window, paper.position.y + lines[0].position.y, low])
				for index: int in range(1, lines.size()):
					check(lines[index].position.y >= lines[index - 1].position.y + float(px) * 1.1, "the line %d has its own place at %s" % [index, window])
				check(lines[-1].end.y <= paper.size.y, "the last line is on the paper at %s" % window)
		stage.free()


func _bounds(points: PackedVector3Array) -> AABB:
	var out: AABB = AABB(points[0], Vector3.ZERO)
	for point: Vector3 in points:
		out = out.expand(point)
	return out


func test_the_paper_of_the_note_is_a_bent_shape_with_tape() -> void:
	# The top of the paper is flat on the frame, and the lower edge lifts a few millimeters.
	var flat: float = GarageLayout.note_local(0.5, 0.0).z
	for u: float in [0.0, 0.5, 1.0]:
		near(GarageLayout.note_local(u, 0.1).z, flat, 0.00001, "the paper is flat where the tape holds it")
		var lift: float = GarageLayout.note_local(u, 1.0).z - flat
		check(lift >= 0.003 and lift <= 0.009, "the lower edge lifts a few millimeters: %.4f" % lift)
		check(GarageLayout.note_local(u, 0.6).z < GarageLayout.note_local(u, 1.0).z, "the bend is soft: the paper lifts more and more")
	check(GarageLayout.note_local(1.0, 1.0).z > GarageLayout.note_local(0.0, 1.0).z, "the corner at the bottom right lifts most")
	check(flat > GarageLayout.GLASS_AT.z - 0.002 and flat < GarageLayout.GLASS_AT.z + 0.001, "the paper is on the front of the monitor")
	# The paper is level and it faces the camera of the computer: it does not lean back.
	for window: Vector2 in WINDOWS:
		var corners: PackedVector2Array = PackedVector2Array()
		for corner: Vector3 in GarageLayout.note_corners():
			corners.append(GarageLayout.project_from(GarageLayout.view("computer"), GarageLayout.view_fov("computer"), corner, window))
		near(corners[0].y, corners[1].y, 0.5, "the top edge is level at %s" % window)
		near(corners[0].x, corners[3].x, window.y * 0.006, "the left edge is upright at %s" % window)
		var wide: float = corners[1].x - corners[0].x
		var high: float = corners[3].y - corners[0].y
		check(absf(wide / high - 1.0) < 0.04, "the paper is square to the eye, so it does not lean back at %s: %.3f" % [window, wide / high])
	# The shapes: the paper, the tape, and the shadow, each with its own material.
	var batch: WorldBatch = WorldBatch.new()
	WorldProps.sticky_note(batch, Transform3D.IDENTITY)
	var mesh: ArrayMesh = batch.commit()
	equal(mesh.get_surface_count(), 3, "the note has a paper, a tape, and a shadow")
	var box: AABB = mesh.get_aabb()
	var top: float = GarageLayout.note_local(0.0, 0.0).y
	check(box.end.y > top + 0.005 and box.end.y < top + 0.014, "half of the tape is above the paper, on the plastic: %.4f" % (box.end.y - top))
	check(box.end.z - box.position.z < 0.012, "the note is thin: %.4f" % (box.end.z - box.position.z))
	# The paper has marks, and its edge is worn.
	var paper: StandardMaterial3D = WorldMats.note_paper()
	var picture: Image = paper.albedo_texture.get_image()
	equal(picture.get_pixel(0, 0).a, 0.0, "the corner of the paper is round")
	check(picture.get_pixel(picture.get_width() / 2, picture.get_height() / 2).a > 0.9, "the middle of the paper is there")
	var tones: Dictionary[int, bool] = {}
	for x: int in range(40, picture.get_width() - 40, 3):
		tones[int(picture.get_pixel(x, picture.get_height() / 3).g * 255.0)] = true
	check(tones.size() >= 6, "the paper has fibers and patches, and not one flat color: %d tones" % tones.size())
	check(paper.normal_enabled and paper.cull_mode == BaseMaterial3D.CULL_DISABLED, "the light sees the fibers, and the back of the paper shows where it lifts")
	check(Tone.contrast(picture.get_pixel(picture.get_width() / 3, picture.get_height() / 3), GarageRoom.NOTE_INK) >= 7.0, "the pen is dark on the paper")


func test_the_paper_gives_its_own_light_only_in_the_layer_of_the_night() -> void:
	var stage: WorldStage = _stage(_state(1))
	var world: GarageWorld = stage.room.world()
	world.build()
	for layer: String in GarageWorld.LAYERS:
		world.show_layer(layer)
		equal(WorldMats.note_paper().emission_energy_multiplier > 0.0, layer == "night", "the paper gives light in the layer %s: %s" % [layer, layer == "night"])
	world.show_live({"day": Color.WHITE, "power": Color.WHITE} as Dictionary[String, Color])
	equal(WorldMats.note_paper().emission_energy_multiplier, 0.0, "by day the camera that moves sees a paper with no light of its own")
	world.show_live({"night": Color.WHITE} as Dictionary[String, Color])
	check(WorldMats.note_paper().emission_energy_multiplier > 0.0, "at night it sees a paper that a person can read")
	stage.free()


func test_the_ink_of_the_note_shows_only_with_its_paper() -> void:
	var stage: WorldStage = _stage(_state(1))
	var still: StillView = stage.room.still()
	check(not still.has_note_paper(), "with no note, the room has no paper")
	stage.set_note("Buy a case.", "Open the shop", true)
	check(stage.room.world().has_note(), "the note puts the paper into the world")
	stage.set_note("")
	check(not stage.room.world().has_note() and not still.has_note_paper(), "an empty text takes the paper away")
	stage.free()


func test_the_stage_sets_the_note_and_tells_a_click_on_it() -> void:
	var stage: WorldStage = _stage(_state(1))
	var room: GarageRoom = stage.room
	var asked: int = room.still().requests
	var key: String = room.world().key()
	equal(room.note_text(), "", "at the start the monitor has no note")
	check(not room.world().has_note(), "and the room has no paper")
	stage.set_note("Build your first PC.", "Go to the workshop", true)
	equal(room.note_text(), "Build your first PC.", "the stage puts the note on the monitor")
	# The paper is a shape of the room: it comes with one new picture.
	check(room.world().has_note() and room.world().key() != key, "the paper is a shape of the world")
	equal(room.still().requests, asked + 1, "the paper comes with one new picture of the room")
	asked = room.still().requests
	key = room.world().key()
	stage.set_note("Now rent it out.", "", false)
	equal(room.note_text(), "Now rent it out.", "a new text replaces the old one")
	stage.refresh()
	equal(room.still().requests, asked, "a new text makes no new picture of the room")
	equal(room.world().key(), key, "and it does not change the shapes of the world")
	var events: Array[String] = []
	stage.note_pressed.connect(func() -> void: events.append("pressed"))
	stage.note_hidden.connect(func() -> void: events.append("hidden"))
	stage.set_note("Read your mail.", "Open the mail", true)
	check(not room.get("_note_spot").visible, "in the garage the player cannot click the paper")
	stage.go_to("computer", true)
	var paper: GarageSpot = room.get("_note_spot")
	var cross: GarageSpot = room.get("_hide_spot")
	check(paper.visible and cross.visible, "at the computer the paper and its cross take a click")
	equal(Rect2(paper.position, paper.size), room.note_area(), "the click area is the paper")
	check(room.note_area().encloses(room.hide_area()) and room.hide_area().size.x >= 20.0, "the cross is on the paper, and it is large enough to click")
	paper.pressed.emit()
	cross.pressed.emit()
	equal(events, ["pressed", "hidden"] as Array[String], "the stage tells each click")
	stage.set_note("No cross.", "", false)
	check(paper.visible and not cross.visible, "a note that the player cannot hide has no cross")
	stage.set_note("")
	check(not paper.visible and not cross.visible, "an empty text takes the paper away")
	stage.set_note("Back.", "")
	stage.go_to("garage", true)
	check(not paper.visible, "away from the computer the paper takes no click")
	stage.free()


func test_a_glass_that_the_camera_passes_draws_nothing() -> void:
	var cross: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2(9.0, 9.0), Vector2(9.0, 0.0), Vector2(0.0, 9.0)])
	check(not GlassInk.can_fill(cross), "two sides cross, so the engine cannot fill it")
	check(GlassInk.can_fill(PackedVector2Array([Vector2.ZERO, Vector2(9.0, 0.0), Vector2(9.0, 9.0), Vector2(0.0, 9.0)])), "a square is good")
