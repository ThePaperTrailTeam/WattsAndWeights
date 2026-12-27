class_name HallWalk
extends RefCounted
## The way of the camera between two views of the hall. A wall is between the control room and the hall, so a
## way between them goes through the left glass of the window: up from the computer, above the monitor, through
## the glass, past the end of the racks, and around to the goal. The way back is the same way in reverse.

## The middle of the left glass, and a little higher than that. The cart and the monitor stay below it.
const GLASS_AT: Vector3 = Vector3(2.35, 1.74, -0.06)
## Above the chair. A person who stands up from the computer comes to this point.
const STAND_AT: Vector3 = Vector3(2.42, 1.62, -1.45)
## In front of the row, where the view to the racks is free.
const TURN_AT: Vector3 = Vector3(2.1, 1.6, 2.5)
## The camera stays this far away from the racks.
const FREE: float = 0.2
## An eye below this height is at the computer, and the monitor is in front of it.
const LOW_Y: float = 1.4
const THROUGH_SECONDS: float = 1.2
## A round path has this part of the distance to the next point as its handle.
const ROUND: float = 0.3

var _from: Transform3D
var _to: Transform3D
var _curve: Curve3D = Curve3D.new()
## The part of the way where the head starts to turn, and the part where the turn is complete.
var _turn_from: float = 0.0
var _turn_to: float = 1.0
var _is_through: bool = false


func _init(from: Transform3D, to: Transform3D) -> void:
	_from = from
	_to = to
	_is_through = is_inside(from.origin) != is_inside(to.origin)
	var leaves: bool = is_inside(from.origin)
	# The points go from the control room to the hall. For the way back, they turn around.
	var inner: Vector3 = from.origin if leaves or not _is_through else to.origin
	var outer: Vector3 = to.origin if leaves or not _is_through else from.origin
	var points: Array[Vector3] = [inner]
	if _is_through:
		if inner.y < LOW_Y:
			points.append(STAND_AT)
		points.append(GLASS_AT)
	if _row().grow(FREE).intersects_segment(points[-1], outer):
		points.append(TURN_AT)
	points.append(outer)
	if _is_through and not leaves:
		points.reverse()
	for index: int in points.size():
		var handle: Vector3 = Vector3.ZERO
		if index > 0 and index < points.size() - 1:
			handle = (points[index + 1] - points[index - 1]).normalized()
			if points[index] == GLASS_AT:
				# Straight through the glass, so that the frame stays away.
				handle = Vector3(0.0, 0.0, 1.0 if leaves else -1.0)
		var before: float = points[index].distance_to(points[index - 1]) * ROUND if index > 0 else 0.0
		var after: float = points[index].distance_to(points[index + 1]) * ROUND if index < points.size() - 1 else 0.0
		_curve.add_point(points[index], -handle * before, handle * after)
	if _is_through and _curve.get_baked_length() > 0.0:
		# In the control room, the head looks through the window. It turns to the goal in the hall.
		var glass: float = _curve.get_closest_offset(GLASS_AT) / _curve.get_baked_length()
		if leaves:
			_turn_from = glass
		else:
			_turn_to = glass


## True if a point is in the control room.
static func is_inside(at: Vector3) -> bool:
	return at.z < GLASS_AT.z


## The box of all racks that the row has place for.
static func _row() -> AABB:
	return HallLayout.rack_box(0).merge(HallLayout.rack_box(HallLayout.RACKS - 1))


func is_through() -> bool:
	return _is_through


## The seconds of the way. A way inside one room takes the time of each other turn.
func seconds() -> float:
	return THROUGH_SECONDS if _is_through else WorldStage.TURN_SECONDS


## The eye at a part of the way, from 0 to 1. The head never leans, so the horizon stays level.
func eye(part: float) -> Transform3D:
	if part <= 0.0:
		return _from
	if part >= 1.0:
		return _to
	var turned: float = smoothstep(_turn_from, _turn_to, part) if _is_through else part
	var head: Transform3D = WorldStage.eye_between(_from, _to, turned)
	if _is_through:
		var side: float = lerpf(_side(_from), _side(_to), turned)
		head.basis = Basis.from_euler(Vector3(head.basis.get_euler().x, side, 0.0))
	if not _from.origin.is_equal_approx(_to.origin):
		head.origin = _curve.sample_baked(part * _curve.get_baked_length(), true)
	return head


## The angle of the head. The turn between the window and the racks always goes along the row, and never
## over the empty wall. So the angle starts at the right wall, and it has no jump on the side of the racks.
static func _side(from: Transform3D) -> float:
	var angle: float = atan2(from.basis.z.x, from.basis.z.z)
	return angle + TAU if angle < -PI / 4.0 else angle
