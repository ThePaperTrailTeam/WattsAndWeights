class_name WorldShelf
extends Control
## The rack of the stage: the areas of the PCs and of the free places on the screen, and
## a near view of one PC. All rectangles are in the units of this control, in the view
## that shows now: the full rack, or one PC.

## The angle of the camera in the near view.
const NEAR_FOV: float = 34.0

## The near view changed: one PC is near now, or the full rack shows again.
signal near_changed

var _state: GameState
var _near_id: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows a game, a new one or one from a save.
func bind(state: GameState) -> void:
	_state = state
	_near_id = 0


## The place in the rack of one PC, from 0, or -1.
func place_of(machine_id: int) -> int:
	if _state != null:
		for index: int in mini(_pcs().size(), GarageLayout.place_count()):
			if _pcs()[index].id == machine_id:
				return index
	return -1


## Looks at one PC from near. An id that is not in the rack shows the full rack.
func look_at(machine_id: int) -> void:
	var before: int = near_id()
	_near_id = machine_id if place_of(machine_id) >= 0 else 0
	if near_id() != before:
		near_changed.emit()


## Looks at the full rack again.
func look_at_all() -> void:
	look_at(0)


## The PC of the near view, or 0 for the full rack.
func near_id() -> int:
	return _near_id if place_of(_near_id) >= 0 else 0


## The camera of the view that shows now.
func eye() -> Transform3D:
	var place: int = place_of(_near_id)
	return GarageLayout.view("rack") if place < 0 else GarageLayout.near_eye(place, _body(place))


func fov() -> float:
	return GarageLayout.view_fov("rack") if place_of(_near_id) < 0 else NEAR_FOV


## The area of one PC on the screen. It is empty for a PC that is not in the rack.
func machine_rect(machine_id: int) -> Rect2:
	var place: int = place_of(machine_id)
	if place < 0:
		return Rect2()
	return _box_rect(AABB(Vector3(-_body(place).x / 2.0, 0.0, -_body(place).z / 2.0), _body(place)), GarageLayout.pc_place(place))


## The area of one place of the rack that has no PC: where a new PC goes.
func free_rect(index: int) -> Rect2:
	if index < 0 or index >= GarageLayout.place_count() or (_state != null and index < _pcs().size()):
		return Rect2()
	var body: Vector3 = BenchLayout.USUAL_CASE
	return _box_rect(AABB(Vector3(-body.x / 2.0, 0.0, -body.z / 2.0), body), GarageLayout.pc_place(index))


## The area of the PC of the near view, or an empty rectangle.
func near_rect() -> Rect2:
	return machine_rect(near_id()) if near_id() != 0 else Rect2()


## The PCs of the garage, in the order of their places.
func _pcs() -> Array[Machine]:
	return _state.machines_in(Site.GARAGE)


func _body(place: int) -> Vector3:
	var model: PcModel = PcModel.new()
	model.set_build(_pcs()[place].build)
	var body: Vector3 = model.size_m()
	model.free()
	return body


func _box_rect(box: AABB, base: Transform3D) -> Rect2:
	var out: Rect2 = Rect2()
	for index: int in 8:
		var at: Vector2 = GarageLayout.project_from(eye(), fov(), base * box.get_endpoint(index), size)
		out = Rect2(at, Vector2.ZERO) if index == 0 else out.expand(at)
	return out
