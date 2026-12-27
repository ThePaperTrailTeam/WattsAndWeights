extends TestCase
## Tests of the way of the camera through the window of the control room.

const STEPS: int = 200


func _eye(view: String) -> Transform3D:
	return HallLayout.view(view)


func _hall_views() -> Array[String]:
	return HallLayout.STILLS.filter(func(view: String) -> bool: return view != "computer" and view != "control")


func test_each_way_starts_and_ends_at_its_views() -> void:
	for view: String in _hall_views():
		var walk: HallWalk = HallWalk.new(_eye("computer"), _eye(view))
		check(walk.is_through(), "computer to %s goes through the window" % view)
		check(walk.eye(0.0).is_equal_approx(_eye("computer")) and walk.eye(1.0).is_equal_approx(_eye(view)), "the two ends, %s" % view)
	check(not HallWalk.new(_eye("computer"), _eye("control")).is_through(), "the control room is one room")
	check(not HallWalk.new(_eye("hall"), _eye("hall_3")).is_through(), "the hall is one room")


func test_the_camera_touches_nothing() -> void:
	var glass: Rect2 = Rect2(HallLayout.WINDOW.position, HallLayout.WINDOW.size * Vector2(0.5, 1.0)).grow(-0.15)
	var monitor: AABB = AABB(HallLayout.MONITOR_AT + Vector3(-0.22, 0.0, -0.2), Vector3(0.44, 0.45, 0.42))
	for start: String in ["computer", "control"]:
		for view: String in _hall_views():
			var walk: HallWalk = HallWalk.new(_eye(start), _eye(view))
			var before: Vector3 = walk.eye(0.0).origin
			for step: int in range(1, STEPS + 1):
				var at: Vector3 = walk.eye(float(step) / STEPS).origin
				var what: String = "%s to %s at %s" % [start, view, at]
				if (before.z < -0.06) != (at.z < -0.06):
					check(glass.has_point(Vector2(at.x, at.y)), "through the left glass, " + what)
				if monitor.has_point(at) or HallLayout.CART.has_point(at) or at.y > 2.4 or at.y < 0.8:
					check(false, "a thing is in the way, " + what)
				for rack: int in HallLayout.RACKS:
					if HallLayout.rack_box(rack).grow(0.1).has_point(at):
						check(false, "a rack is in the way, " + what)
				check(at.distance_to(before) < 0.12, "no jump, " + what)
				before = at


func test_the_way_back_is_the_same_way() -> void:
	for view: String in ["hall_1", "hall_8", "hall", "workshop"]:
		var there: HallWalk = HallWalk.new(_eye("computer"), _eye(view))
		var back: HallWalk = HallWalk.new(_eye(view), _eye("computer"))
		for step: int in STEPS + 1:
			var part: float = float(step) / STEPS
			var a: Transform3D = there.eye(part)
			var b: Transform3D = back.eye(1.0 - part)
			if a.origin.distance_to(b.origin) > 0.02 or a.basis.z.distance_to(b.basis.z) > 0.03:
				check(false, "%s at %.2f: %s and %s" % [view, part, a, b])


func test_the_head_looks_through_the_window_and_then_along_the_racks() -> void:
	var walk: HallWalk = HallWalk.new(_eye("computer"), _eye("hall_1"))
	var sees_row: bool = false
	var last: float = -1.0
	for step: int in STEPS + 1:
		var eye: Transform3D = walk.eye(float(step) / STEPS)
		var ahead: Vector3 = -eye.basis.z
		check(absf(eye.basis.x.y) < 0.001, "the horizon is level")
		if eye.origin.z < -0.06:
			check(ahead.z > 0.7, "the head looks through the window: %s" % ahead)
		else:
			check(ahead.x < 0.3, "the head never looks at the right wall: %s" % ahead)
			check(-ahead.z >= last - 0.01 or step < 3, "one turn, and no way back")
			last = -ahead.z
		sees_row = sees_row or ahead.x < -0.9
	check(sees_row, "the head goes along the row")


## A new goal in the middle of the way: the camera starts where it is.
func test_a_new_goal_on_the_way_does_not_go_through_a_rack() -> void:
	var at: Transform3D = HallWalk.new(_eye("computer"), _eye("hall")).eye(0.4)
	at.origin = Vector3(2.3, 1.7, 0.5)
	var walk: HallWalk = HallWalk.new(at, _eye("hall_2"))
	for step: int in STEPS + 1:
		var point: Vector3 = walk.eye(float(step) / STEPS).origin
		for rack: int in HallLayout.RACKS:
			if HallLayout.rack_box(rack).has_point(point):
				check(false, "a rack is in the way at %s" % point)
	check(HallWalk.new(at, at).eye(0.5).is_finite(), "a way with no length")
