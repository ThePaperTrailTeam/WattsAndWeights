extends TestCase
## The 3D office: the places of its things, the areas that the player clicks, and the parts that each state
## shows. Each test builds its own state.

const WINDOWS: Array[Vector2] = [Vector2(1280.0, 720.0), Vector2(1280.0, 800.0), Vector2(1706.67, 720.0), Vector2(2560.0, 1440.0)]


func _box() -> Part:
	return TestParts.make("case", {"id": "box", "kind": "rack", "rack_units": 4, "depth_mm": 470, "card_slots": 7, "drive_places": 3, "front_fans": 2, "front_bays": 2})


## A room with this number of PCs in each rack.
func _state(counts: Array[int]) -> OfficeWorld.State:
	var state: OfficeWorld.State = OfficeWorld.State.new()
	var box: Part = _box()
	for count: int in counts:
		var rack: OfficeWorld.RackState = OfficeWorld.RackState.new()
		for place: int in count:
			rack.pcs[place] = OfficeWorld.RackPc.new(state.racks.size() * 10 + place, "PC %d" % place, box)
		state.racks.append(rack)
	return state


func _world(state: OfficeWorld.State) -> OfficeWorld:
	var world: OfficeWorld = OfficeWorld.new()
	world.set_state(state)
	world.build()
	_finish(world)
	return world


## Does all the work, and gives the number of its steps.
func _finish(world: OfficeWorld) -> int:
	var steps: int = 0
	while world.has_work() and steps < 200:
		world.do_work()
		steps += 1
	check(not world.has_work(), "the work comes to an end")
	return steps


func _sorted(world: OfficeWorld) -> Array[String]:
	var out: Array[String] = world.pieces()
	out.sort()
	return out


# ------------------------------------------------------------------- the layout

func test_no_large_thing_overlaps_another_one() -> void:
	var boxes: Dictionary[String, AABB] = {"bench": OfficeLayout.bench_box(), "breaker": OfficeLayout.BREAKER}
	for rack: int in OfficeLayout.RACKS:
		boxes["rack %d" % rack] = OfficeLayout.rack_box(rack)
	for desk: int in OfficeLayout.DESKS:
		boxes["desk %d" % desk] = OfficeLayout.desk_box(desk)
	for index: int in OfficeLayout.COOLERS:
		boxes["cooler %d" % index] = OfficeLayout.cooler_box(index)
	var names: Array[String] = boxes.keys()
	for index: int in names.size():
		check(OfficeLayout.ROOM.grow(0.001).encloses(boxes[names[index]]), "%s is in the room: %s" % [names[index], boxes[names[index]]])
		for other: int in index:
			check(not boxes[names[index]].intersects(boxes[names[other]]), "%s and %s do not overlap" % [names[index], names[other]])


func test_nothing_hangs_above_a_rack() -> void:
	for rack: int in OfficeLayout.RACKS:
		var box: AABB = OfficeLayout.rack_box(rack)
		for index: int in OfficeLayout.COOLERS:
			var cooler: AABB = OfficeLayout.cooler_box(index)
			check(cooler.position.y >= box.end.y, "the cooling unit %d is higher than the rack %d" % [index, rack])
			for window: Vector2 in WINDOWS:
				check(not OfficeLayout.box_rect("office", cooler, window).grow(-2.0).intersects(OfficeLayout.spot_rect("rack_%d" % (rack + 1), window)),
						"the rack %d does not hide the cooling unit %d at %s" % [rack, index, window])


func test_eighteen_pcs_fit() -> void:
	equal(OfficeLayout.RACKS * OfficeLayout.PC_PLACES, 18, "three racks have 18 places")
	near(OfficeLayout.pc_size().y, 0.1778, 0.0001, "a PC is 4 units high")
	near(OfficeLayout.pc_size().x, 0.4826, 0.0001, "a PC is 19 inches wide")
	for rack: int in OfficeLayout.RACKS:
		var frame: AABB = OfficeLayout.rack_box(rack)
		for place: int in OfficeLayout.PC_PLACES:
			var box: AABB = OfficeLayout.pc_box(rack, place)
			check(frame.grow(0.001).encloses(box), "the PC %d is in the rack %d" % [place, rack])
			check(OfficeLayout.pc_unit(place) >= OfficeLayout.UPS_UNIT + OfficeLayout.UPS_UNITS, "the PC %d is above the UPS" % place)
			check(OfficeLayout.pc_unit(place) + OfficeLayout.PC_UNITS <= OfficeLayout.SWITCH_UNIT, "the PC %d is below the switch" % place)
			if place > 0:
				check(box.position.y >= OfficeLayout.pc_box(rack, place - 1).end.y, "the PC %d is above the PC %d" % [place, place - 1])


func test_each_thing_that_the_player_clicks_is_in_the_view() -> void:
	for window: Vector2 in WINDOWS:
		for name: String in OfficeLayout.SPOTS:
			var area: Rect2 = OfficeLayout.spot_rect(name, window)
			check(area.size.x >= 40.0 and area.size.y >= 40.0, "%s has an area at %s: %s" % [name, window, area])
			check(Rect2(Vector2.ZERO, window).encloses(area), "%s is in the view at %s" % [name, window])
			for other: String in OfficeLayout.SPOTS:
				if other < name:
					check(not area.grow(-2.0).intersects(OfficeLayout.spot_rect(other, window).grow(-2.0)), "%s and %s have their own areas at %s" % [name, other, window])


func test_each_pc_place_is_in_the_view_of_its_rack() -> void:
	for window: Vector2 in WINDOWS:
		for rack: int in OfficeLayout.RACKS:
			for place: int in OfficeLayout.PC_PLACES:
				var cell: Rect2 = OfficeLayout.cell_rect(rack, place, window)
				check(Rect2(Vector2.ZERO, window).encloses(cell), "the place %d of the rack %d is in its view at %s: %s" % [place, rack, window, cell])
				if place > 0:
					check(not cell.intersects(OfficeLayout.cell_rect(rack, place - 1, window)), "the places %d and %d do not overlap" % [place, place - 1])


func test_the_glass_is_at_the_same_place_of_the_screen_as_in_the_garage() -> void:
	for window: Vector2 in WINDOWS:
		var glass: Rect2 = GarageLayout.glass_rect(window)
		var corners: Array[Vector2] = [glass.position, Vector2(glass.end.x, glass.position.y), glass.end, Vector2(glass.position.x, glass.end.y)]
		for index: int in 4:
			var at: Vector2 = OfficeLayout.project("computer", OfficeLayout.glass_corners()[index], window)
			check(at.distance_to(corners[index]) < 1.5, "corner %d at %s: %s and %s" % [index, window, at, corners[index]])


func test_the_glass_of_the_monitor_fills_the_view_of_the_computer() -> void:
	var window: Vector2 = Vector2(1280.0, 720.0)
	for corner: Vector3 in OfficeLayout.glass_corners():
		var at: Vector2 = OfficeLayout.project("computer", corner, window)
		check(Rect2(Vector2.ZERO, window).has_point(at), "the corner is in the view: %s" % at)
		check(absf(at.y - window.y / 2.0) > window.y * 0.4, "the glass is large: %s" % at)


# ------------------------------------------------------------------- the states

func test_the_first_day() -> void:
	var state: OfficeWorld.State = _state([0])
	state.is_first_day = true
	state.has_dentist_chair = true
	var world: OfficeWorld = _world(state)
	equal(_sorted(world), ["boxes", "dentist", "rack 0"] as Array[String], "boxes, the chair, and one empty rack")
	world.free()


func test_the_chair_of_the_dentist_goes_alone() -> void:
	var state: OfficeWorld.State = _state([1])
	state.has_dentist_chair = true
	var world: OfficeWorld = _world(state)
	check(world.pieces().has("dentist") and world.pieces().has("work"), "the chair stays after the boxes are open")
	var next: OfficeWorld.State = _state([1])
	world.set_state(next)
	check(not world.pieces().has("dentist"), "the chair is not there")
	check(not world.has_work(), "no other part changes")
	world.free()


func test_each_number_of_racks_and_pcs() -> void:
	for counts: Array[int] in [[] as Array[int], [0] as Array[int], [3] as Array[int], [6, 1] as Array[int], [6, 6, 6] as Array[int]]:
		var world: OfficeWorld = _world(_state(counts))
		var racks: int = 0
		var pcs: int = 0
		for name: String in world.pieces():
			racks += 1 if name.begins_with("rack ") else 0
			pcs += 1 if name.begins_with("pc ") else 0
		var sum: int = 0
		for count: int in counts:
			sum += count
		equal(racks, counts.size(), "the racks of %s" % [counts])
		equal(pcs, sum, "the PCs of %s" % [counts])
		for rack: int in OfficeLayout.RACKS:
			equal(world.has_view("rack_%d" % (rack + 1)), rack < counts.size(), "a rack that is there has a view")
		world.free()


func test_the_areas_lead_to_the_racks_and_to_each_pc() -> void:
	var window: Vector2 = WINDOWS[0]
	var state: OfficeWorld.State = _state([2, 6])
	state.racks[0].pcs[1] = null
	var world: OfficeWorld = _world(state)
	equal(world.areas("office", window).keys(), ["computer", "rack_1", "rack_2", "workshop", "breaker", "garage"], "the third rack is not there")
	equal(world.areas("rack_1", window).keys(), ["office/%d" % state.racks[0].pcs[0].id], "a free place has no area")
	equal(world.areas("rack_2", window).size(), 6, "each PC has an area")
	equal(world.areas("rack_3", window).size(), 0, "no rack, no area")
	var pc: OfficeWorld.RackPc = state.racks[1].pcs[4]
	equal(world.area_at("rack_2", OfficeLayout.cell_rect(1, 4, window).get_center(), window), "office/%d" % pc.id, "a click on a PC")
	equal(world.area_at("rack_2", Vector2.ZERO, window), "", "a click on nothing")
	equal(world.view_of(pc.id), "rack_2", "the view of a PC")
	equal(world.view_of(-5), "", "a PC that is not in a rack")
	world.free()


func test_a_change_of_one_pc_makes_one_part_new() -> void:
	var world: OfficeWorld = _world(_state([6, 6, 6]))
	var before: String = world.key()
	var next: OfficeWorld.State = _state([6, 6, 6])
	next.racks[1].pcs[2].light = RackModel.Light.BAD
	world.set_state(next)
	check(world.key() != before, "the key is new")
	equal(_finish(world), 1, "one step")
	world.set_state(_state([6, 6, 6]))
	_finish(world)
	equal(world.key(), before, "the same state has the same key")
	world.free()


func test_a_pc_shows_the_front_of_its_case() -> void:
	var state: OfficeWorld.State = _state([2])
	state.racks[0].pcs[1].light = RackModel.Light.BAD
	var world: OfficeWorld = _world(state)
	var meshes: Array[Mesh] = []
	for node: Node in world.find_children("*", "MeshInstance3D", true, false):
		meshes.append((node as MeshInstance3D).mesh)
	check(meshes.has(RackModel.front_mesh(state.racks[0].pcs[0].box, RackModel.Light.GOOD, "PC 0")), "a good PC")
	check(meshes.has(RackModel.front_mesh(state.racks[0].pcs[1].box, RackModel.Light.BAD, "PC 1")), "a PC with a dead part")
	world.free()


func test_the_power_of_the_room_and_of_one_rack() -> void:
	var state: OfficeWorld.State = _state([2, 2, 2])
	state.racks[0].has_ups = true
	state.racks[1].has_ups = true
	state.racks[1].breaker_on = false
	var world: OfficeWorld = _world(state)
	equal([world.rack_runs(0), world.rack_runs(1), world.rack_runs(2)], [true, false, true], "one rack is off")
	equal(world.shown_light(1, 0), RackModel.Light.OFF, "a PC with no power has no light")
	state.is_power_cut = true
	world.set_state(state)
	_finish(world)
	equal([world.rack_runs(0), world.rack_runs(1), world.rack_runs(2)], [true, false, false], "only the UPS helps in a power cut")
	equal(world.shown_light(0, 0), RackModel.Light.GOOD, "the UPS keeps the PC on")
	equal(world.shown_light(2, 0), RackModel.Light.OFF, "no UPS, no light")
	state.racks[0].ups_charge = 0.0
	world.set_state(state)
	_finish(world)
	check(not world.rack_runs(0), "an empty UPS gives no power")
	world.free()


func test_a_power_cut_comes_to_an_end() -> void:
	var state: OfficeWorld.State = _state([1])
	var world: OfficeWorld = _world(state)
	var before: String = world.key()
	for is_cut: bool in [true, false]:
		var next: OfficeWorld.State = _state([1])
		next.is_power_cut = is_cut
		world.set_state(next)
		_finish(world)
		equal(world.key() == before, not is_cut, "the pictures of the room with power come back after the cut")
		equal(_lights_on(world)[1] > 0, is_cut, "the emergency lamp works in the cut only")
	world.free()


func test_the_display_of_the_ups_shows_its_charge() -> void:
	var rack: OfficeWorld.RackState = OfficeWorld.RackState.new()
	equal(rack.ups_bars(), 0, "no UPS")
	rack.has_ups = true
	for part: Array in [[1.0, 5], [0.5, 3], [0.01, 1], [0.0, 0]]:
		rack.ups_charge = part[0]
		equal(rack.ups_bars(), part[1], "the bars at %s" % part[0])


## The lights that show in the layer of the lamps: the usual ones, and those of the emergency lamp.
func _lights_on(world: OfficeWorld) -> Array[int]:
	world.show_layer("power")
	var out: Array[int] = [0, 0]
	for node: Node in world.find_children("*", "Light3D", true, false):
		if (node as Light3D).visible:
			out[1 if node.has_meta("is_emergency") else 0] += 1
	return out


func test_the_emergency_lamp_works_only_in_a_power_cut() -> void:
	var state: OfficeWorld.State = _state([1])
	var world: OfficeWorld = _world(state)
	var on: Array[int] = _lights_on(world)
	check(on[0] > 0, "the lamps are on")
	equal(on[1], 0, "the emergency lamp waits")
	state.breaker_on = false
	world.set_state(state)
	_finish(world)
	on = _lights_on(world)
	equal(on[0], 0, "the lamps are off")
	check(on[1] > 0, "the emergency lamp is on")
	world.free()


func test_the_other_desks() -> void:
	var state: OfficeWorld.State = _state([1])
	state.desks = [OfficeWorld.Desk.FREE, OfficeWorld.Desk.NONE] as Array[OfficeWorld.Desk]
	var world: OfficeWorld = _world(state)
	check(world.pieces().has("desk 1") and not world.pieces().has("desk 2"), "one desk is there")
	var free_lights: int = _lights_on(world)[0]
	var next: OfficeWorld.State = _state([1])
	next.desks = [OfficeWorld.Desk.USED, OfficeWorld.Desk.USED] as Array[OfficeWorld.Desk]
	world.set_state(next)
	equal(_finish(world), 2, "two desks change")
	check(_lights_on(world)[0] > free_lights, "a person has a lamp and a monitor")
	world.set_state(state)
	_finish(world)
	equal(_lights_on(world)[0], free_lights, "the lights of a desk go with it")
	world.free()


func test_the_cooling_units() -> void:
	var state: OfficeWorld.State = _state([1, 1])
	state.racks[1].has_cooling = true
	var world: OfficeWorld = _world(state)
	check(world.pieces().has("cooling 1") and not world.pieces().has("cooling 0"), "only the second rack has a unit")
	world.set_state(_state([1, 1]))
	check(not world.pieces().has("cooling 1"), "the unit is not there")
	world.free()


## The settings of a material that make a new program for the graphics card.
const KIND: Array[String] = [
	"transparency", "blend_mode", "cull_mode", "depth_draw_mode", "no_depth_test", "shading_mode", "diffuse_mode", "specular_mode", "vertex_color_use_as_albedo",
	"normal_enabled", "emission_enabled", "emission_operator", "ao_enabled", "rim_enabled", "clearcoat_enabled", "anisotropy_enabled", "heightmap_enabled",
	"subsurf_scatter_enabled", "backlight_enabled", "refraction_enabled", "detail_enabled", "uv1_triplanar", "uv1_world_triplanar", "texture_filter", "texture_repeat",
	"metallic_texture_channel", "roughness_texture_channel", "ao_texture_channel", "billboard_mode", "grow", "proximity_fade_enabled", "distance_fade_mode",
	"disable_ambient_light", "disable_receive_shadows", "disable_fog",
]


func _kinds(world: Node3D) -> Dictionary[String, Color]:
	var out: Dictionary[String, Color] = {}
	for node: Node in world.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node
		for surface: int in mesh.mesh.get_surface_count():
			var made: StandardMaterial3D = mesh.get_active_material(surface) as StandardMaterial3D
			if made != null:
				var parts: PackedStringArray = PackedStringArray()
				for setting: String in KIND:
					parts.append("%s=%s" % [setting, made.get(setting)])
				out[" ".join(parts)] = made.albedo_color
	return out


## The graphics card compiles a program for each kind of material, and the first start waits for it. So the
## office uses only the kinds of the garage.
func test_the_office_adds_no_kind_of_material() -> void:
	var state: OfficeWorld.State = _state([6, 6, 6])
	state.has_dentist_chair = true
	state.racks[0].has_ups = true
	state.desks = [OfficeWorld.Desk.USED, OfficeWorld.Desk.USED] as Array[OfficeWorld.Desk]
	for rack: OfficeWorld.RackState in state.racks:
		rack.has_cooling = true
	var office: OfficeWorld = _world(state)
	var garage: GarageWorld = GarageWorld.new()
	garage.build()
	var known: Dictionary[String, Color] = _kinds(garage)
	var used: Dictionary[String, Color] = _kinds(office)
	check(used.size() > 3, "the test sees the kinds: %d" % used.size())
	for kind: String in used:
		check(known.has(kind), "a new kind for %s: %s" % [used[kind], kind])
	office.free()
	garage.free()
