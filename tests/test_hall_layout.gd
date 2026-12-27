extends TestCase
## The places of the things in the 3D hall and in its control room, and the areas that the player clicks.

const WINDOWS: Array[Vector2] = [Vector2(1280.0, 720.0), Vector2(1280.0, 800.0), Vector2(1706.67, 720.0), Vector2(2560.0, 1440.0)]


func test_no_large_thing_overlaps_another_one() -> void:
	var boxes: Dictionary[String, AABB] = {"bench": HallLayout.bench_box(), "breaker": HallLayout.BREAKER, "cart": HallLayout.CART,
			"generator": HallLayout.GENERATOR, "pump": HallLayout.PUMP}
	for rack: int in HallLayout.RACKS:
		boxes["rack %d" % rack] = HallLayout.rack_box(rack)
	for index: int in HallLayout.COOLERS:
		boxes["cooler %d" % index] = HallLayout.cooler_box(index)
	var names: Array[String] = boxes.keys()
	for index: int in names.size():
		check(HallLayout.ROOM.grow(0.001).encloses(boxes[names[index]]), "%s is in the hall: %s" % [names[index], boxes[names[index]]])
		for other: int in index:
			check(not boxes[names[index]].intersects(boxes[names[other]]), "%s and %s do not overlap" % [names[index], names[other]])
	check(HallLayout.CONTROL.encloses(HallLayout.desk_box()), "the desk is in the control room")
	check(HallLayout.CONTROL.has_point(HallLayout.CONTROL_AT), "the person is in the control room")


func test_the_rules_and_the_room_have_the_same_places() -> void:
	var kind: SiteKind = SiteKind.of(Site.HALL)
	equal(HallLayout.RACKS, kind.max_racks, "the racks")
	equal(HallLayout.PLACES, kind.rack_places, "the places of a rack")


func test_each_server_fits_between_the_ups_and_the_switch() -> void:
	for rack: int in HallLayout.RACKS:
		var frame: AABB = HallLayout.rack_box(rack)
		for place: int in HallLayout.PLACES:
			var box: AABB = HallLayout.server_box(rack, place)
			check(frame.grow(0.001).encloses(box), "the server %d is in the rack %d" % [place, rack])
			check(HallLayout.server_unit(place) >= OfficeLayout.UPS_UNIT + OfficeLayout.UPS_UNITS, "the server %d is above the UPS" % place)
			check(HallLayout.server_unit(place) + OfficeLayout.PC_UNITS <= HallLayout.SWITCH_UNIT, "the server %d is below the switch" % place)
			if place > 0:
				check(box.position.y >= HallLayout.server_box(rack, place - 1).end.y, "the server %d is above the server %d" % [place, place - 1])


## The pipes of the water go up to the ceiling. Nothing of them is above a rack or in a cooler.
func test_the_pipes_of_the_water_have_their_place() -> void:
	var thick: float = 0.05
	for x: float in PowerProps.RISER_X:
		var pipe: AABB = AABB(Vector3(x - thick, 0.0, 0.0), Vector3(thick * 2.0, HallLayout.ROOM.end.y, PowerProps.RISER_Z + thick))
		for rack: int in HallLayout.RACKS:
			check(HallLayout.rack_box(rack).end.x < pipe.position.x, "the pipe at %.2f is beside the rack %d" % [x, rack])
		for index: int in HallLayout.COOLERS:
			check(not HallLayout.cooler_box(index).intersects(pipe), "the pipe at %.2f and the cooler %d do not overlap" % [x, index])
	for z: float in PowerProps.PIPE_Z:
		check(z - PowerProps.PIPE > HallLayout.RACK_FRONT, "the pipe on the floor is in front of the racks")
		check(z + PowerProps.PIPE < HallLayout.DRAIN_Z - HallLayout.DRAIN_WIDE, "and behind the gutter")


func test_the_gutter_does_not_go_below_a_rack() -> void:
	for rack: int in HallLayout.RACKS:
		check(HallLayout.rack_box(rack).end.z < HallLayout.DRAIN_Z - HallLayout.DRAIN_WIDE, "the rack %d is behind the gutter" % rack)


func test_each_thing_that_the_player_clicks_is_in_its_view() -> void:
	for window: Vector2 in WINDOWS:
		for names: Array[String] in [HallLayout.SPOTS, HallLayout.CONTROL_SPOTS]:
			for name: String in names:
				var area: Rect2 = HallLayout.spot_rect(name, window)
				check(area.size.x >= 40.0 and area.size.y >= 40.0, "%s has an area at %s: %s" % [name, window, area])
				check(Rect2(Vector2.ZERO, window).encloses(area), "%s is in the view at %s" % [name, window])


func test_the_things_of_the_hall_have_their_own_areas() -> void:
	for window: Vector2 in WINDOWS:
		for name: String in HallLayout.SPOTS:
			for other: String in HallLayout.SPOTS:
				# The bench covers a small corner of the window.
				if other < name and not (other == "control" and name == "workshop"):
					check(not HallLayout.spot_rect(name, window).grow(-2.0).intersects(HallLayout.spot_rect(other, window).grow(-2.0)), "%s and %s have their own areas at %s" % [name, other, window])


func test_each_place_is_in_the_view_of_its_rack() -> void:
	for window: Vector2 in WINDOWS:
		for rack: int in HallLayout.RACKS:
			for place: int in HallLayout.PLACES:
				var cell: Rect2 = HallLayout.cell_rect(rack, place, window)
				check(Rect2(Vector2.ZERO, window).encloses(cell), "the place %d of the rack %d is in its view at %s: %s" % [place, rack, window, cell])
				if place > 0:
					check(not cell.intersects(HallLayout.cell_rect(rack, place - 1, window)), "the places %d and %d do not overlap" % [place, place - 1])


func test_the_glass_is_at_the_same_place_of_the_screen_as_in_the_garage() -> void:
	for window: Vector2 in WINDOWS:
		var glass: Rect2 = GarageLayout.glass_rect(window)
		var corners: Array[Vector2] = [glass.position, Vector2(glass.end.x, glass.position.y), glass.end, Vector2(glass.position.x, glass.end.y)]
		for index: int in 4:
			var at: Vector2 = HallLayout.project("computer", HallLayout.glass_corners()[index], window)
			check(at.distance_to(corners[index]) < 1.5, "corner %d at %s: %s and %s" % [index, window, at, corners[index]])


func test_the_person_in_the_control_room_sees_the_racks_through_the_window() -> void:
	var size: Vector2 = WINDOWS[0]
	var pane: Rect2 = HallLayout.spot_rect("hall", size)
	check(pane.intersects(HallLayout.box_rect("control", HallLayout.rack_box(7), size)), "the last rack is in the window")


func test_a_narrow_window_shows_all_racks_and_the_generator() -> void:
	for size: Vector2 in [Vector2(1280.0, 720.0), Vector2(1152.0, 720.0), Vector2(960.0, 720.0)]:
		for thing: AABB in [HallLayout.rack_box(0), HallLayout.rack_box(HallLayout.RACKS - 1), HallLayout.GENERATOR]:
			var rect: Rect2 = HallLayout.box_rect("hall", thing, size)
			check(Rect2(Vector2.ZERO, size).encloses(rect), "%s in a window of %s" % [rect, size])
