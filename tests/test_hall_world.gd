extends TestCase
## The 3D hall: the parts that each state shows, the lights of its servers, and its lamps. Each test builds its
## own state.

const WINDOW: Vector2 = Vector2(1280.0, 720.0)


## A hall with this number of servers in each rack.
func _state(counts: Array[int], box: Part = TestParts.server_case()) -> HallWorld.State:
	var state: HallWorld.State = HallWorld.State.new()
	for count: int in counts:
		var rack: HallWorld.RackState = HallWorld.RackState.new()
		for place: int in count:
			rack.servers[place] = HallWorld.Server.new(state.racks.size() * 10 + place, "S %d" % place, box)
		state.racks.append(rack)
	return state


func _full() -> HallWorld.State:
	return _state([4, 4, 4, 4, 4, 4, 4, 4])


func _world(state: HallWorld.State) -> HallWorld:
	var world: HallWorld = HallWorld.new()
	world.set_state(state)
	world.build()
	_finish(world)
	return world


## Does all the work, and gives the number of its steps.
func _finish(world: HallWorld) -> int:
	var steps: int = 0
	while world.has_work() and steps < 400:
		world.do_work()
		steps += 1
	check(not world.has_work(), "the work comes to an end")
	return steps


## The number of the parts whose names start with this text.
func _count(world: HallWorld, start: String) -> int:
	return world.pieces().filter(func(name: String) -> bool: return name.begins_with(start)).size()


## The lights that show in a layer. The emergency lamp has its own number.
func _lights_on(world: HallWorld, layer: String) -> Array[int]:
	world.show_layer(layer)
	var out: Array[int] = [0, 0]
	for node: Node in world.find_children("*", "Light3D", true, false):
		if (node as Light3D).visible:
			out[1 if node.has_meta("is_emergency") else 0] += 1
	return out


## The materials that a part shows.
func _materials(world: HallWorld, piece: String) -> Array[Material]:
	var out: Array[Material] = []
	for node: Node in world.find_child(piece.replace(" ", "_"), false, false).find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node
		for surface: int in mesh.mesh.get_surface_count():
			out.append(mesh.get_active_material(surface))
	return out


func test_the_first_day_has_boxes_and_one_empty_rack() -> void:
	var state: HallWorld.State = _state([0])
	state.is_first_day = true
	var world: HallWorld = _world(state)
	var names: Array[String] = world.pieces()
	names.sort()
	equal(names, ["boxes", "rack 0", "tubes"] as Array[String], "the parts of the first day")
	var lit: int = _lights_on(world, "day")[0]
	world.set_state(_state([1]))
	_finish(world)
	check(world.pieces().has("work") and not world.pieces().has("boxes"), "the boxes are open")
	equal(_lights_on(world, "day")[0], lit, "all tubes are lit from the first day")
	world.free()


func test_each_number_of_racks_and_servers() -> void:
	for counts: Array[int] in [[] as Array[int], [0] as Array[int], [3, 1] as Array[int], [4, 4, 4, 4, 4, 4, 4, 4] as Array[int]]:
		var world: HallWorld = _world(_state(counts))
		var sum: int = 0
		for count: int in counts:
			sum += count
		equal([_count(world, "rack "), _count(world, "pc ")], [counts.size(), sum], "the racks and the servers of %s" % [counts])
		for rack: int in HallLayout.RACKS:
			equal(world.has_view("hall_%d" % (rack + 1)), rack < counts.size(), "a rack that is there has a view")
		world.free()


func test_the_areas_lead_to_the_racks_and_to_each_server() -> void:
	var state: HallWorld.State = _state([2, 4])
	state.racks[0].servers[0] = null
	var world: HallWorld = _world(state)
	var names: Array[String] = world.areas("hall", WINDOW).keys()
	check(names.has("hall_2") and not names.has("hall_3"), "only the racks that are there: %s" % [names])
	equal(world.areas("hall_1", WINDOW).keys(), ["hall/1"], "a free place has no area")
	equal(world.areas("hall_3", WINDOW).size(), 0, "no rack, no area")
	equal(world.area_at("hall_2", HallLayout.cell_rect(1, 3, WINDOW).get_center(), WINDOW), "hall/13", "a click on a server")
	equal([world.view_of(13), world.view_of(-5)], ["hall_2", ""], "the view of a server")
	world.free()


func test_each_job_has_its_own_color() -> void:
	var state: HallWorld.State = _state([4])
	var shows: Array[HallWorld.Show] = [HallWorld.Show.SERVE, HallWorld.Show.TRAIN, HallWorld.Show.RENT, HallWorld.Show.IDLE]
	for place: int in 4:
		state.racks[0].servers[place].show = shows[place]
	var world: HallWorld = _world(state)
	var bars: Array[Material] = []
	for show: HallWorld.Show in shows:
		bars.append(world._led("bar %d" % show))
	for place: int in 4:
		var used: Array[Material] = _materials(world, "pc 0 %d" % place)
		for index: int in 4:
			equal(used.has(bars[index]), index == place, "the bar %d at the place %d" % [index, place])
	world.free()


func test_a_dead_server_has_one_red_bar() -> void:
	var state: HallWorld.State = _state([2])
	state.racks[0].servers[1].show = HallWorld.Show.BAD
	var world: HallWorld = _world(state)
	var used: Array[Material] = _materials(world, "pc 0 1")
	check(used.has(world._led("bar 5")) and used.has(world._led("fault")), "red lights")
	check(not used.has(world._led("bar 2")) and not used.has(world._led("status")), "no light of a good server")
	check(not _materials(world, "pc 0 0").has(world._led("fault")), "the other server is good")
	world.free()


func test_a_rack_case_shows_its_job_too() -> void:
	var state: HallWorld.State = _state([1], TestParts.rack_case())
	state.racks[0].servers[0].show = HallWorld.Show.TRAIN
	var world: HallWorld = _world(state)
	check(_materials(world, "pc 0 0").has(world._led("bar 3")), "the light bar of the job")
	world.free()


func test_a_change_of_one_server_changes_its_own_part() -> void:
	var world: HallWorld = _world(_full())
	var before: String = world.key()
	var next: HallWorld.State = _full()
	next.racks[1].servers[2].name = "New name"
	world.set_state(next)
	check(world.key() != before, "the key is new")
	equal(_finish(world), 1, "one step")
	world.set_state(_full())
	_finish(world)
	equal(world.key(), before, "the same state has the same key")
	world.free()


func test_the_breaker_of_one_rack() -> void:
	var state: HallWorld.State = _state([2, 2, 2])
	state.racks[0].has_ups = true
	state.racks[1].has_ups = true
	state.racks[1].breaker_on = false
	var world: HallWorld = _world(state)
	equal([world.rack_runs(0), world.rack_runs(1), world.rack_runs(2)], [true, false, true], "one rack is off")
	equal(world.shown(1, 0), HallWorld.Show.OFF, "a server with no power is dark")
	check(world.pieces().has("glow 0") and not world.pieces().has("glow 1"), "a dark rack gives no light to the floor")
	state.is_power_cut = true
	world.set_state(state)
	_finish(world)
	equal([world.rack_runs(0), world.rack_runs(1), world.rack_runs(2)], [true, false, false], "only the UPS helps in a power cut")
	state.racks[0].ups_charge = 0.0
	world.set_state(state)
	_finish(world)
	check(not world.rack_runs(0), "an empty UPS gives no power")
	world.free()


func test_a_power_cut_makes_the_hall_dark() -> void:
	var state: HallWorld.State = _state([1])
	var world: HallWorld = _world(state)
	var night: int = _lights_on(world, "night")[0]
	for layer: String in ["day", "dusk", "night", "power"]:
		var on: Array[int] = _lights_on(world, layer)
		check(on[0] > 0, "the layer %s has a light" % layer)
		equal(on[1], 0, "the emergency lamp waits")
	state.is_power_cut = true
	world.set_state(state)
	_finish(world)
	for layer: String in ["day", "dusk"]:
		equal(_lights_on(world, layer)[0], 0, "the layer %s has no light" % layer)
	world.show_layer("power")
	for node: Node in world.find_children("*", "Light3D", true, false):
		if (node as Light3D).visible:
			check(node.has_meta("is_emergency") or world.find_child("dark", false, false).is_ancestor_of(node), "only the weak light of the dark, and the emergency lamp")
	check(_lights_on(world, "power")[1] > 0, "the emergency lamp is on")
	check(_lights_on(world, "night")[0] < night, "the lamp at the door is off")
	world.free()


func test_the_cooling_unit_the_ups_and_the_switch() -> void:
	var state: HallWorld.State = _state([1, 1])
	var world: HallWorld = _world(state)
	var next: HallWorld.State = _state([1, 1])
	next.racks[1].has_cooling = true
	next.racks[1].has_ups = true
	next.racks[0].switch_level = 2
	world.set_state(next)
	equal(_finish(world), 3, "two racks and one unit are new")
	check(world.pieces().has("cooling 1") and not world.pieces().has("cooling 0"), "only the second rack has a unit")
	world.free()


## The graphics card compiles a program for each kind of material, and the first start waits for it. So the hall
## uses only the kinds of the garage.
func test_the_hall_adds_no_kind_of_material() -> void:
	var state: HallWorld.State = _full()
	for rack: HallWorld.RackState in state.racks:
		rack.has_cooling = true
		rack.has_ups = true
	state.racks[2].servers[1] = HallWorld.Server.new(500, "PC", TestParts.rack_case(), HallWorld.Show.BAD)
	state.racks[7].servers[3] = null
	state.has_generator = true
	state.has_water = true
	state.is_leaking = true
	var hall: HallWorld = _world(state)
	var garage: GarageWorld = GarageWorld.new()
	garage.build()
	var known: Dictionary[String, Color] = MaterialKinds.of(garage)
	var used: Dictionary[String, Color] = MaterialKinds.of(hall)
	check(used.size() > 3, "the test sees the kinds: %d" % used.size())
	for kind: String in used:
		check(known.has(kind), "a new kind for %s: %s" % [used[kind], kind])
	hall.free()
	garage.free()


func test_the_generator_and_the_water_are_in_the_room_when_the_hall_has_them() -> void:
	var state: HallWorld.State = _state([4, 1])
	var world: HallWorld = _world(state)
	for name: String in ["generator", "pump", "pipes", "leak"]:
		equal(_count(world, name), 0, "not at the start: " + name)
	state = _state([4, 1])
	state.has_generator = true
	state.has_water = true
	world.set_state(state)
	_finish(world)
	equal([_count(world, "generator"), _count(world, "pump"), _count(world, "pipes"), _count(world, "leak")], [1, 1, 1, 0], "the new things")
	state = _state([4, 1])
	state.has_water = true
	state.is_leaking = true
	world.set_state(state)
	_finish(world)
	equal([_count(world, "generator"), _count(world, "leak")], [0, 1], "the water on the floor")
	world.free()


## The things stay in the boxes that the layout keeps free for them.
func test_the_generator_and_the_pump_have_the_size_of_their_boxes() -> void:
	for box: AABB in [HallLayout.GENERATOR, HallLayout.PUMP]:
		var b: WorldBatch = WorldBatch.new()
		if box == HallLayout.GENERATOR:
			PowerProps.generator(b, OfficeProps.black(), OfficeProps.black())
		else:
			PowerProps.pump(b, OfficeProps.black())
		var root: Node3D = Node3D.new()
		b.node(root)
		var low: float = INF
		var left: float = INF
		for node: Node in root.find_children("*", "MeshInstance3D", true, false):
			var bounds: AABB = (node as MeshInstance3D).transform * (node as MeshInstance3D).get_aabb()
			low = minf(low, bounds.position.y)
			left = minf(left, bounds.position.x)
		check(low > -0.001, "it stands on the floor: %.4f" % low)
		check(left > box.position.x - 0.03, "it stays in its place: %.4f" % left)
		root.free()


## The paper of the workshop is on the board behind the bench, so nothing can be in front of its low edge.
func test_nothing_covers_the_board_behind_the_bench() -> void:
	var world: HallWorld = _world(_state([]))
	var bench: AABB = HallLayout.bench_box()
	var front: float = HallLayout.ROOM.end.x - 0.036
	for z: float in [-0.4, 0.0, 0.4]:
		var to: Vector3 = Vector3(front, bench.end.y + 0.012, bench.get_center().z + z)
		var from: Vector3 = to + Vector3(-0.3, 0.4, 0.0)
		near(_first_hit(world, from, (to - from).normalized()).x, front, 0.01, "the board or its paper at %.1f" % z)
	world.free()


## The point where a ray meets the room first.
func _first_hit(world: HallWorld, from: Vector3, way: Vector3) -> Vector3:
	var best: Vector3 = from + way * 100.0
	for node: Node in world.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node
		var faces: TriangleMesh = null if mesh.mesh == null else mesh.mesh.generate_triangle_mesh()
		if faces == null:
			continue
		var place: Transform3D = mesh.transform
		var parent: Node = mesh.get_parent()
		while parent != world:
			if parent is Node3D:
				place = (parent as Node3D).transform * place
			parent = parent.get_parent()
		var back: Transform3D = place.affine_inverse()
		var hit: Dictionary = faces.intersect_ray(back * from, (back.basis * way).normalized())
		if not hit.is_empty():
			var point: Vector3 = place * (hit["position"] as Vector3)
			if from.distance_to(point) < from.distance_to(best):
				best = point
	return best


func test_the_bars_follow_the_load_and_no_part_is_new() -> void:
	var state: HallWorld.State = _state([2])
	state.racks[0].servers[1].show = HallWorld.Show.TRAIN
	var world: HallWorld = _world(state)
	world.show_layer("power")
	var serve: StandardMaterial3D = world._leds["bar 2"]
	var train: StandardMaterial3D = world._leds["bar 3"]
	var full: Array[float] = [serve.emission_energy_multiplier, train.emission_energy_multiplier]
	var key: String = world.key()
	var low: HallWorld.State = _state([2])
	low.racks[0].servers[1].show = HallWorld.Show.TRAIN
	low.load_step = 0
	world.set_state(low)
	check(not world.has_work(), "the same shapes")
	check(world.key() != key, "but new pictures")
	near(serve.emission_energy_multiplier, full[0] * HallWorld.LOADS[0], 0.001, "a server that serves is dark at night")
	near(train.emission_energy_multiplier, full[1], 0.001, "a training is always at work")
	low.racks[0].servers[0].show = HallWorld.Show.TRAIN
	key = world.key()
	low.load_step = 1
	equal(world.key(), key, "with no server that serves, the load needs no picture")
	world.free()


func test_a_change_during_a_move_keeps_the_light() -> void:
	var world: HallWorld = _world(_state([1]))
	var weights: Dictionary[String, Color] = {"day": Color.WHITE, "dusk": Color.BLACK, "night": Color.BLACK, "power": Color.WHITE}
	world.show_layer("power")
	world.show_live(weights)
	var before: Array[int] = _lit(world)
	check(before[0] > 0 and before[1] > 0, "the lamps of two layers are on while the camera moves")
	world.set_state(_state([2]))
	equal(_lit(world), before, "a new server changes nothing in the light")
	world.show_layer("power")
	world.set_state(_state([3]))
	equal(_lit(world)[0], 0, "a still picture has the lamps of one layer")
	world.free()


func test_a_camera_that_moves_has_a_faster_shadow_filter() -> void:
	var world: HallWorld = _world(_state([1]))
	world.show_live({"day": Color.WHITE, "power": Color.WHITE} as Dictionary[String, Color])
	equal(world.shadow_filter, RoomWorld.LIVE_FILTER, "the camera moves")
	check(RoomWorld.LIVE_FILTER < RoomWorld.STILL_FILTER, "the filter is faster")
	world.show_layer("day")
	equal(world.shadow_filter, RoomWorld.STILL_FILTER, "a still picture")
	world.free()


## The numbers of the lit lamps of the day and of the power.
func _lit(world: HallWorld) -> Array[int]:
	var out: Array[int] = []
	for layer: String in ["day", "power"]:
		out.append((world._lights[layer] as Array).filter(func(light: Light3D) -> bool: return light.visible).size())
	return out
