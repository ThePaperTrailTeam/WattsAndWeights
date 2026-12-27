class_name WorldBench
extends Control
## The workshop of the stage: the open case on the bench, the free parts at its sides,
## and the part in the hand of the player. The owner gives the build and the free parts,
## reads the areas on the screen, and tells what the hand does. The bench changes no
## build itself.
##
## The room behind the bench is a still picture of the stage. The bench draws only the
## case, the parts, and the hand, in a small world of its own with a clear background.
## It draws a new picture only after a change, and in each frame only while a part moves.
##
## A slot is a name of `PcBuild.SLOTS` and a number. The memory, the drives, and the
## cards have more than one place. All rectangles are in the units of this control.

## The part from the hand is in its slot now. The owner then puts it into the build.
signal snapped(slot: String, index: int)

const HOLE: Shader = preload("res://ui/world/bench_hole.gdshader")
const FREE_PLACES: int = BenchLayout.FREE_PLACES
## The marks of a slot: no mark, a free place for the part in the hand, the place below
## the pointer, and a place that refuses the part.
const MARKS: Array[String] = ["", "free", "over", "refused"]
## The order in which `slot_at` looks at the slots: the small parts first.
const PICK_ORDER: Array[String] = ["cpu", "memory", "storage", "gpu", "cooler", "psu", "motherboard", "case"]
## The seconds of the move of a part into its slot.
const SNAP_SECONDS: float = 0.28
## The height of the part in the hand above the bench, and the seconds in which the
## cables come after a part.
const HAND_HEIGHT: float = 0.34
const CABLE_SECONDS: float = 0.32

## The still view of the room. It gives the light of the hour. The stage sets it.
var light_source: StillView
## True if the free places are the ones beside a long case.
var _is_long: bool = false
## False with the setting for less motion: no mark pulses.
var motion: bool = true
## The way from the bench of the garage to the bench of the room that shows. All shapes of this class are at
## the place of the garage.
var way: Vector3 = Vector3.ZERO:
	set(value):
		_has_new_eye = _has_new_eye or way != value
		way = value
## How much power the lamps of the room have, from 0 to 1.
var lamp_power: float = 1.0
## The part of the control that shows the bench. The stage makes it smaller while the player is outside of
## the door.
var window: Rect2 = Rect2():
	set(value):
		if value == window:
			return
		window = value
		_clip.position = value.position
		_clip.size = value.size
		_show.position = -value.position
		_over.position = -value.position
## False if the hand does not follow the mouse: a test or a probe gives the pointer with
## `move_hand`.
var reads_mouse: bool = true
## The results that `show_test` takes: no lamp, the green lamp blinks while the test
## runs, the green lamp is on, or the red lamp is on. The two lamps are at different places.
## The bench draws again for a new light of the room after this time, or at once if one
## part of the light changes by this much.
const LIGHT_SECONDS: float = 0.5
const LIGHT_STEP: float = 0.3
const TESTS: Array[String] = ["", "run", "good", "bad"]
## The bracket and the lip of a card make its shape this much longer than the card of the data, in meters.
const BRACKET: float = 0.0047
## A person at the bench can read a print of this height, in meters: 7 pixels in a view of 720 lines.
const READABLE_PRINT: float = 0.007
## The weight of the lamps or of the day from which a person can read a print.
const READABLE_LIGHT: float = 0.35
## The way of the camera from the bench, in meters, in which the tags fade.
const TAG_FADE: float = 0.3
## The color of the mark of a slot that takes the part in the hand.
const FREE_TONE: Color = Color(0.45, 1.0, 0.6)
## The number of pictures that the bench drew. A probe reads it.
var pictures: int = 0

var _build: PcBuild
var _model: PcModel
var _free: Array[Part] = []
var _absent: int = -1
var _marks: Dictionary[String, String] = {}
var _held: Part
var _hand: Vector2 = Vector2.ZERO
var _snap_slot: String = ""
var _snap_index: int = 0
var _snap_left: float = 0.0
var _snap_from: Vector3 = Vector3.ZERO
var _view: SubViewport
var _show: TextureRect
var _clip: Control
var _over: Marks
var _env: Environment
var _lamp: SpotLight3D
var _sky: DirectionalLight3D
var _fill: OmniLight3D
var _rim: OmniLight3D
var _camera: Camera3D
var _case_node: Node3D
var _free_holder: Node3D
## The bench draws above the room. The vise and the posts of the rack can be nearer to the camera than the
## things on the bench, so the picture of the bench has holes there. A person at the bench does not see them.
var _near_things: Node3D
var _posts: Array[Node3D] = []
var _hand_node: Node3D
var _hand_part: Part
var _slot_nodes: Dictionary[String, MeshInstance3D] = {}
var _free_models: Dictionary[String, Node3D] = {}
var _blob: Texture2D
var _is_dirty: bool = true
var _light: PackedFloat32Array = PackedFloat32Array()
var _light_at: float = 0.0
## The low light quality has no reflections.
var _is_low: bool = false
var _cable_left: float = 0.0
var _seconds: float = 0.0
var _test: String = ""
## For each free part: its first place, its rows, and its columns. Then the empty places.
var _spans: Array[Vector3i] = []
## True during a move of the camera. Then the bench draws for this eye, and not for a person at the bench.
var _is_followed: bool = false
var _eye: Transform3D
var _fov: float = 0.0
var _has_new_eye: bool = false


## The marks of the slots. They lie above the picture of the bench.
class Marks:
	extends Control
	var bench: WorldBench

	func _draw() -> void:
		bench.paint_marks(self)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_model = PcModel.new()
	_model.set_build(PcBuild.new())
	_show = TextureRect.new()
	_show.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_show.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_show.stretch_mode = TextureRect.STRETCH_SCALE
	_clip = Control.new()
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.clip_contents = true
	add_child(_clip)
	_clip.add_child(_show)
	_over = Marks.new()
	_over.bench = self
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.add_child(_over)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if is_instance_valid(_model) and not _model.is_inside_tree():
			_model.free()
		for model: Node3D in _free_models.values():
			if is_instance_valid(model) and not model.is_inside_tree():
				model.free()
	elif what == NOTIFICATION_RESIZED and _show != null:
		_show.size = size
		_over.size = size
		window = Rect2(Vector2.ZERO, size)
		_is_dirty = true


func _process(delta: float) -> void:
	advance(delta)
	if can_draw():
		_draw_scene()
	elif _view != null and _view.size != DrawnFrame.IDLE_SIZE:
		# The player is not at the bench: its picture gives the video memory back.
		DrawnFrame.rest(_view)
		_view.positional_shadow_atlas_size = 0
		_is_dirty = true


## True if a case, a part, or a hand is on the bench.
func has_things() -> bool:
	return _build != null or not _free.is_empty() or _held != null


# ------------------------------------------------------------------- the eye

## Draws the bench as the camera of a move sees it. The stage calls this in each frame of a move. The
## areas for the pointer stay those of a person at the bench.
func follow(room_eye: Transform3D, fov: float) -> void:
	var eye: Transform3D = Transform3D(room_eye.basis, room_eye.origin - way)
	if _is_followed and _eye == eye and _fov == fov:
		return
	_is_followed = true
	_eye = eye
	_fov = fov
	_has_new_eye = true
	_over.queue_redraw()


## Draws the bench for a person at the bench again.
func stand() -> void:
	if _is_followed:
		_is_followed = false
		_has_new_eye = true
		_over.queue_redraw()


## The place of a point of the room on the screen, as the bench draws it now.
func see(point: Vector3) -> Vector2:
	if _is_followed:
		return GarageLayout.project_from(_eye, _fov, point, size)
	return BenchLayout.project(point, size)


## False for a point behind the camera of a move, or far outside of its picture.
func shows(point: Vector3) -> bool:
	return not _is_followed or GarageLayout.in_view(_eye, _fov, size.x / maxf(size.y, 1.0), point)


## The change of a flat thing on the bench at a point, from its place at rest to its place in the view of
## the camera now. The thing turns and gets smaller with the top of the bench.
func lay(point: Vector3) -> Transform2D:
	if not _is_followed:
		return Transform2D.IDENTITY
	var right: Vector3 = point + Vector3(0.0, 0.0, 0.01)
	var back: Vector3 = point + Vector3(0.01, 0.0, 0.0)
	var rest: Vector2 = BenchLayout.project(point, size)
	var now: Vector2 = see(point)
	var from: Transform2D = Transform2D(BenchLayout.project(right, size) - rest, BenchLayout.project(back, size) - rest, rest)
	return Transform2D(see(right) - now, see(back) - now, now) * from.affine_inverse()


# ------------------------------------------------------------------- the case and the parts

## Shows the PC that the player builds. Null is a bench with no case.
func show_build(build: PcBuild) -> void:
	_build = build
	_model.set_build(build if build != null else PcBuild.new())
	if _is_long != _has_long_case():
		_lay_out()
	_is_dirty = true


## True if the case is so long, as the case of a server, that it covers the free places that are
## next to it.
func _has_long_case() -> bool:
	return _build != null and not _build.parts_in("case").is_empty() and _model.depth > BenchLayout.LONG_CASE


func shown_build() -> PcBuild:
	return _build


## Shows the free parts on the bench. The part with the number `index` lies at the place
## `index`. The bench has `FREE_PLACES` places, and it shows no part after them.
## The part with the number `absent` is in the hand: its place stays empty, and no other part moves.
func show_free(parts: Array[Part], absent: int = -1) -> void:
	_free = parts.duplicate()
	_absent = absent
	_lay_out()
	_is_dirty = true


## Gives each free part its places on the bench. A part takes the first places that are
## free. A large part, such as a board, takes more than one place, so that it covers no
## other part. A long card takes the two places of its row. A part that finds no place does not show.
func _lay_out() -> void:
	_spans.clear()
	var used: Array[bool] = []
	used.resize(FREE_PLACES)
	used.fill(false)
	_is_long = _has_long_case()
	if _is_long:
		for place: int in range(1, FREE_PLACES, 2):
			used[place] = true
	for part: Part in _free:
		var body: Vector3 = PartModel.free_size(part)
		var rows: int = clampi(ceili((body.x - 0.03) / BenchLayout.FREE_CELL.y), 1, FREE_PLACES / 2)
		var columns: int = 2 if body.z + BRACKET > BenchLayout.FREE_CELL.x else 1
		var first: int = _first_free(used, rows, columns)
		if first < 0:
			rows = 1
			columns = 1
			first = _first_free(used, 1, 1)
		if first < 0:
			_spans.append(Vector3i(-1, 0, 0))
			continue
		for row: int in rows:
			for column: int in columns:
				used[first + row * 2 + column] = true
		_spans.append(Vector3i(first, rows, columns))
	# The places that no part takes follow, so that each number has a place.
	for place: int in FREE_PLACES:
		if not used[place]:
			_spans.append(Vector3i(place, 1, 1))


## The first place from which a part of some rows and columns has room, or -1.
func _first_free(used: Array[bool], rows: int, columns: int) -> int:
	for first: int in FREE_PLACES:
		if first % 2 + columns > 2 or first + (rows - 1) * 2 >= FREE_PLACES:
			continue
		var is_free: bool = true
		for row: int in rows:
			for column: int in columns:
				is_free = is_free and not used[first + row * 2 + column]
		if is_free:
			return first
	return -1


## The places of the free part with a number: the first place, the rows, and the columns.
## A number with no place has zero rows.
func _span(index: int) -> Vector3i:
	if _spans.is_empty():
		_lay_out()
	return _spans[index] if index >= 0 and index < _spans.size() else Vector3i(-1, 0, 0)


func free_parts() -> Array[Part]:
	return _free.duplicate()


## The number of places of one slot in this case and on this board.
func slot_count(slot: String) -> int:
	return _model.slot_count(slot)


## The area of one place for a part on the screen. It is also the click area.
func slot_rect(slot: String, index: int = 0) -> Rect2:
	if slot == "memory":
		# The slots are near to each other, and the view makes them lean. The area is
		# upright, around the middle of the slot, and as wide as the space of one slot,
		# so two areas do not overlap. `slot_at` uses the line of the slot, not this area.
		var line: PackedVector2Array = _stick_line(index)
		var wide: float = _stick_wide(index) - 0.5
		return Rect2((line[0].x + line[1].x - wide) / 2.0, minf(line[0].y, line[1].y), wide, absf(line[1].y - line[0].y))
	return BenchLayout.box_rect(_model.slot_box(slot, index), size, BenchLayout.case_place(_model.size_m()))


## The line in the middle of one memory slot on the screen, from one end to the other end.
func _stick_line(index: int) -> PackedVector2Array:
	var box: AABB = _model.slot_box("memory", index)
	var base: Transform3D = BenchLayout.case_place(_model.size_m())
	var middle: Vector3 = box.get_center()
	return PackedVector2Array([
		BenchLayout.project(base * Vector3(middle.x, box.position.y, middle.z), size),
		BenchLayout.project(base * Vector3(middle.x, box.end.y, middle.z), size),
	])


## The space of one memory slot on the screen, from its neighbor at one side to its
## neighbor at the other side.
func _stick_wide(index: int) -> float:
	var box: AABB = _model.slot_box("memory", index)
	var base: Transform3D = BenchLayout.case_place(_model.size_m())
	var half: Vector3 = Vector3(PartSizes.STICK_PITCH / 2000.0, 0.0, 0.0)
	return BenchLayout.project(base * (box.get_center() + half), size).distance_to(BenchLayout.project(base * (box.get_center() - half), size))


## The slot at a point of the screen, as `gpu/1`, or an empty text. If two slots are at
## the point, the first one of `PICK_ORDER` is the answer: the processor is below its
## cooler, and each part is on the board. Of two places of one slot, the nearer one wins.
func slot_at(point: Vector2) -> String:
	for slot: String in PICK_ORDER:
		var best: int = -1
		var least: float = INF
		if slot == "memory":
			# The nearest slot line wins. A point a little out of the first or the last slot is that slot.
			for index: int in slot_count(slot):
				var line: PackedVector2Array = _stick_line(index)
				var far: float = Geometry2D.get_closest_point_to_segment(point, line[0], line[1]).distance_to(point)
				if far < least and far <= maxf(_stick_wide(index), 8.0):
					least = far
					best = index
			if best >= 0:
				return "%s/%d" % [slot, best]
			continue
		for index: int in slot_count(slot):
			var area: Rect2 = slot_rect(slot, index)
			if area.has_point(point) and area.get_center().distance_to(point) < least:
				least = area.get_center().distance_to(point)
				best = index
		if best >= 0:
			return "%s/%d" % [slot, best]
	return ""


## The area of one place for a free part on the screen.
func free_rect(index: int) -> Rect2:
	if index == 0 and _is_first_case():
		var body: Vector3 = PartModel.free_size(_free[0])
		return BenchLayout.box_rect(AABB(BenchLayout.first_case_place() - Vector3(body.x / 2.0, 0.0, body.z / 2.0), Vector3(body.x, 0.0, body.z)), size)
	var span: Vector3i = _span(index)
	return BenchLayout.span_rect(span.x, span.y, span.z, size) if span.y > 0 else Rect2()


## True if a case is the only free part here and the PC has no case yet.
func _is_first_case() -> bool:
	return _free.size() == 1 and _free[0].type == "case" \
			and (_build == null or _build.parts_in("case").is_empty())


## The area of the slip of paper in front of the case. The owner puts the actions on it.
func slip_rect() -> Rect2:
	return BenchLayout.box_rect(BenchLayout.slip_box(), size)


## The place for a free part at a point of the screen, or -1.
func free_at(point: Vector2) -> int:
	for index: int in FREE_PLACES:
		if free_rect(index).has_point(point):
			return index
	return -1


## The area of the tag with the values of the free part at one place.
func tag_rect(index: int) -> Rect2:
	if index == 0 and _is_first_case():
		var area: Rect2 = free_rect(0)
		return Rect2(area.get_center().x - 80.0, area.end.y - 40.0, 160.0, 20.0)
	var span: Vector3i = _span(index)
	return BenchLayout.span_tag(span.x, span.y, span.z, size) if span.y > 0 else Rect2()


## How much the tags show, from 0 to 1. They draw above the parts, which is wrong from the side. So they go
## while the camera is still near to the eyes of a person at the bench.
func tag_alpha() -> float:
	if not _is_followed:
		return 1.0
	return 1.0 - smoothstep(0.0, TAG_FADE, _eye.origin.distance_to(BenchLayout.eye(size.x / maxf(size.y, 1.0)).origin))


## True if a free part needs its tag: its print is too small to read, it has no print, or the light is off.
func needs_tag(part: Part) -> bool:
	if light_source != null and maxf(light_source.weight("power").r, light_source.weight("day").r) < READABLE_LIGHT:
		return true
	return float(_free_shape(part).get_meta("print")) < READABLE_PRINT


## The point of the bench where the tag of a free part lies.
func _tag_point(index: int) -> Vector3:
	if index == 0 and _is_first_case():
		return BenchLayout.first_case_place() - Vector3(PartModel.free_size(_free[0]).x / 2.0, 0.0, 0.0)
	var span: Vector3i = _span(index)
	return BenchLayout.tag_point(span.x, span.y, span.z)


## The area of the paper at the right of the case. The owner writes the list of the
## parts and the result of the test on it.
func list_rect() -> Rect2:
	return BenchLayout.list_rect(size)


## The area of the wide sheet on the wall above the bench that the view shows. The owner
## writes the name and the values of the PC on it.
func sheet_rect() -> Rect2:
	return BenchLayout.wall_sheet_rect(size)


## The space that the tape takes from the left side and from the right side of `sheet_rect`.
func tape_room() -> Vector2:
	return BenchLayout.wall_tape_room(size)


## The area of the power switch of the test bench. A click on it starts the test.
func switch_rect() -> Rect2:
	return BenchLayout.box_rect(BenchLayout.switch_box(), size)


## Shows the state of the test on the two lamps of the switch box: a word of `TESTS`.
func show_test(result: String) -> void:
	_test = result if TESTS.has(result) else ""
	_over.queue_redraw()


func test_shown() -> String:
	return _test


# ------------------------------------------------------------------- the marks

## Gives one place a mark of `MARKS`. An empty text removes the mark.
func mark_slot(slot: String, index: int, mark: String) -> void:
	var key: String = "%s/%d" % [slot, index]
	if mark.is_empty() or not MARKS.has(mark):
		_marks.erase(key)
	else:
		_marks[key] = mark
	_over.queue_redraw()


func mark_of(slot: String, index: int = 0) -> String:
	return _marks.get("%s/%d" % [slot, index], "")


func clear_marks() -> void:
	_marks.clear()
	_over.queue_redraw()


# ------------------------------------------------------------------- the hand

## Takes a part into the hand. It follows the pointer.
func hold(part: Part) -> void:
	_held = part
	_snap_left = 0.0
	_snap_slot = ""
	_is_dirty = true


## The part in the hand, or null.
func held() -> Part:
	return _held


## Tells the bench where the pointer is. The bench also reads the mouse itself in each
## frame, so only a test needs this.
func move_hand(point: Vector2) -> void:
	_hand = point


func hand_point() -> Vector2:
	return _hand


## Moves the part from the hand into a slot, with a short move. `snapped` comes at the
## end, and then the hand is empty. The bench does not check if the part fits.
func drop_into(slot: String, index: int = 0) -> void:
	if _held == null:
		return
	_snap_from = hand_transform().origin
	_snap_slot = slot
	_snap_index = index
	_snap_left = SNAP_SECONDS


## Empties the hand. The owner puts the part back to its place.
func put_back() -> void:
	_held = null
	_snap_left = 0.0
	_snap_slot = ""
	_is_dirty = true


## True while a part moves into its slot.
func is_snapping() -> bool:
	return _snap_left > 0.0


## Moves the bench by some seconds.
func advance(delta: float) -> void:
	_seconds += delta
	_cable_left = maxf(_cable_left - delta, 0.0)
	if _snap_left <= 0.0:
		return
	_snap_left -= delta
	if _snap_left <= 0.0:
		var slot: String = _snap_slot
		_held = null
		_snap_slot = ""
		_snap_left = 0.0
		_is_dirty = true
		snapped.emit(slot, _snap_index)


# ------------------------------------------------------------------- the picture

## True if the bench is on a real screen. A test with no screen makes no picture.
func can_draw() -> bool:
	return is_inside_tree() and is_visible_in_tree() and DisplayServer.get_name() != "headless" and size.x > 8.0 and size.y > 8.0


## The place of the part in the hand above the bench, in the room.
func hand_place() -> Vector3:
	var point: Vector2 = _hand
	if reads_mouse and is_inside_tree() and Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position()):
		point = get_local_mouse_position()
		_hand = point
	return BenchLayout.hand_place(point, size, HAND_HEIGHT)


## The place and the turn of the part in the hand now. During the move into a slot, the
## part falls faster and faster, lands, and goes up a little one time, as a thing with weight.
func hand_transform() -> Transform3D:
	# The hand holds the part at its right end, so the part is at the left of the
	# pointer and hides no slot that the pointer is on.
	var long: float = PartModel.free_size(_held).z if _held != null else 0.1
	var rest: Vector3 = hand_place() + Vector3(0.03, 0.0, -(long / 2.0 + 0.035))
	if _snap_left <= 0.0 or _held == null:
		return Transform3D(Basis.IDENTITY, rest)
	var part: float = clampf(1.0 - _snap_left / SNAP_SECONDS, 0.0, 1.0)
	var base: Transform3D = BenchLayout.case_place(_model.size_m())
	var goal: Vector3 = base * _model.slot_box(_snap_slot, _snap_index).get_center()
	var side: float = 1.0 - pow(1.0 - minf(part / 0.7, 1.0), 3.0)
	var fall: float = pow(part / 0.8, 2.0) if part < 0.8 else 1.0 - 0.07 * sin((part - 0.8) / 0.2 * PI)
	var at: Vector3 = Vector3(lerpf(_snap_from.x, goal.x, side), lerpf(_snap_from.y, goal.y, fall), lerpf(_snap_from.z, goal.z, side))
	# The part turns from how it lies in the hand to how it sits in the case.
	var last: Basis = base.basis * PartModel.free_turn(_held).inverse()
	return Transform3D(Basis(Quaternion.IDENTITY.slerp(last.get_rotation_quaternion(), smoothstep(0.0, 1.0, part))), at)


func _set_up() -> void:
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.positional_shadow_atlas_size = 2048
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	var world: Node3D = Node3D.new()
	_view.add_child(world)
	_env = WorldLook.environment(Color(0.7, 0.76, 0.9))
	_env.ssao_enabled = true
	_env.ssao_radius = 0.2
	_env.ssao_intensity = 2.0
	var camera: Camera3D = Camera3D.new()
	camera.environment = _env
	camera.transform = BenchLayout.eye()
	camera.fov = BenchLayout.fov()
	camera.near = 0.05
	_camera = camera
	camera.far = 10.0
	world.add_child(camera)
	camera.current = true
	# The lamp of the bench, the light of the window, and a weak light from the room.
	var bench: AABB = GarageLayout.BENCH
	# The lamp is above the left shoulder of the person and shines into the open case.
	_lamp = SpotLight3D.new()
	_lamp.light_color = Color(1.0, 0.95, 0.86)
	_lamp.spot_range = 3.0
	_lamp.spot_angle = 50.0
	_lamp.spot_attenuation = 0.6
	_lamp.shadow_enabled = true
	_lamp.shadow_blur = 2.0
	_lamp.light_size = 0.08
	world.add_child(_lamp)
	var case_middle: Vector3 = BenchLayout.case_middle() + Vector3(0.0, 0.05, 0.0)
	_lamp.look_at_from_position(Vector3(bench.position.x - 0.05, bench.end.y + 1.05, BenchLayout.case_z() - 0.3), case_middle, Vector3.UP)
	# A weak light from the side of the wall gives the dark parts light edges.
	_rim = OmniLight3D.new()
	_rim.light_color = Color(0.8, 0.88, 1.0)
	_rim.omni_range = 2.0
	_rim.light_specular = 1.5
	_rim.position = Vector3(bench.end.x + 0.05, bench.end.y + 0.5, BenchLayout.case_z() + 0.5)
	world.add_child(_rim)
	_sky = DirectionalLight3D.new()
	_sky.light_color = Color(0.8, 0.88, 1.0)
	world.add_child(_sky)
	_sky.look_at_from_position(Vector3.ZERO, Vector3(0.5, -1.0, -0.6), Vector3.UP)
	_fill = OmniLight3D.new()
	_fill.light_color = Color(0.95, 0.93, 0.9)
	_fill.omni_range = 4.0
	_fill.light_specular = 0.1
	# It is above the case, at the side of the person, so that the inside of the case shows.
	_fill.position = Vector3(bench.position.x + 0.1, bench.end.y + 0.8, BenchLayout.case_z() + 0.15)
	world.add_child(_fill)
	_case_node = Node3D.new()
	world.add_child(_case_node)
	_free_holder = Node3D.new()
	world.add_child(_free_holder)
	_near_things = Node3D.new()
	_near_things.add_child(make_vise())
	_posts = make_posts()
	for post: Node3D in _posts:
		_near_things.add_child(post)
	_near_things.visible = _is_followed
	world.add_child(_near_things)
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(0.0, 0.0, 0.0, 0.55))
	gradient.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
	gradient.add_point(0.6, Color(0.0, 0.0, 0.0, 0.42))
	var blob: GradientTexture2D = GradientTexture2D.new()
	blob.gradient = gradient
	blob.fill = GradientTexture2D.FILL_RADIAL
	blob.fill_from = Vector2(0.5, 0.5)
	blob.fill_to = Vector2(1.0, 0.5)
	blob.width = 64
	blob.height = 64
	_blob = blob
	_show.texture = _view.get_texture()
	_show.material = WorldLook.show_light(_view)


## A hole with the shape and the place of the vise. The vise of the room shows through it, with its own light.
static func make_vise() -> Node3D:
	var made: Node3D = (load(WorldMats.ROOT + "bench_vice_01/bench_vice_01_1k.gltf") as PackedScene).instantiate()
	made.transform = BenchLayout.vise_place()
	var hole: ShaderMaterial = _hole()
	for node: Node in made.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(node as MeshInstance3D).material_override = hole
	return made


## Holes with the shape and the place of the two posts of the rack at the side of the bench.
static func make_posts() -> Array[Node3D]:
	var out: Array[Node3D] = []
	var rack: AABB = GarageLayout.RACK
	var hole: ShaderMaterial = _hole()
	for z: float in [rack.position.z + 0.02, rack.end.z - 0.02]:
		var post: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(0.04, rack.size.y, 0.04)
		post.mesh = box
		post.position = Vector3(rack.end.x - 0.02, rack.size.y / 2.0, z)
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		post.material_override = hole
		out.append(post)
	return out


static func _hole() -> ShaderMaterial:
	var hole: ShaderMaterial = ShaderMaterial.new()
	hole.shader = HOLE
	# The hole comes after each other thing that is not solid, such as the soft shadows.
	hole.render_priority = Material.RENDER_PRIORITY_MAX
	return hole


## A soft dark spot on the bench below a thing, so that the thing stands on the bench.
func _shadow(parent: Node3D, at: Vector3, size: Vector2) -> void:
	var made: MeshInstance3D = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size
	quad.orientation = PlaneMesh.FACE_Y
	made.mesh = quad
	var dark: StandardMaterial3D = StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.albedo_texture = _blob
	made.material_override = dark
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.position = at
	parent.add_child(made)


## Uses the light of the room: the lamp needs power, and the window gives the day.
func _use_light() -> void:
	# The shader of the picture does not read `modulate`, so a fade must come here too.
	(_show.material as ShaderMaterial).set_shader_parameter("alpha", modulate.a)
	var power: float = 1.0
	var day: float = 0.0
	var dusk: float = 0.0
	var night: float = 1.0
	if light_source != null:
		power = light_source.weight("power").r * lamp_power
		day = light_source.weight("day").r
		dusk = light_source.weight("dusk").r
		night = light_source.weight("night").r
		# The eye at the bench is as open as the eye in the room. This needs no new picture.
		(_show.material as ShaderMaterial).set_shader_parameter("exposure", light_source.exposure())
	var light: PackedFloat32Array = PackedFloat32Array([power, day, dusk, night])
	var is_low: bool = light_source != null and light_source.is_low
	if is_low == _is_low and not light_changes(_light, light, _seconds - _light_at):
		return
	_is_low = is_low
	_light = light
	_light_at = _seconds
	_lamp.light_energy = 7.0 * power
	_rim.light_energy = 1.2 * power + 0.4 * day
	_fill.light_energy = 3.0 * power + 1.8 * day + 0.4 * dusk + 0.03 * night
	_sky.light_energy = 1.3 * day + 0.4 * dusk + 0.05 * night
	_env.ambient_light_energy = 0.7 * power + 1.0 * day + 0.25 * dusk + 0.04 * night
	WorldLook.reflect(_env, not is_low, WorldLook.reflection(power, day, dusk, night))
	_over.queue_redraw()
	_is_dirty = true


## True if the bench must draw again for a new light of the room. The light of the day
## changes a little in each frame at a high speed of the game. The bench then draws again
## only each `LIGHT_SECONDS`, and at once after a large change, such as a breaker trip.
## `waited` is the time in seconds from the last picture for a new light.
static func light_changes(from: PackedFloat32Array, to: PackedFloat32Array, waited: float) -> bool:
	if from.size() != to.size():
		return true
	var most: float = 0.0
	for index: int in to.size():
		most = maxf(most, absf(to[index] - from[index]))
	return most >= LIGHT_STEP or (most >= 0.005 and waited >= LIGHT_SECONDS)


## Makes the shapes of the bench equal to the build, the free parts, and the hand.
func _sync() -> void:
	var body: Vector3 = _model.size_m()
	_case_node.transform = BenchLayout.case_place(body)
	var wanted: Dictionary[String, ArrayMesh] = {}
	for slot: String in ["case", "motherboard", "cpu", "cooler", "memory", "cables"]:
		wanted[slot + "/0"] = PartModel.slot_mesh(_model, slot)
	for slot: String in ["gpu", "storage", "psu"]:
		for index: int in (_build.parts_in(slot).size() if _build != null else 0):
			wanted["%s/%d" % [slot, index]] = PartModel.slot_mesh(_model, slot, index)
	for name: String in _slot_nodes.keys():
		if wanted.get(name) != _slot_nodes[name].mesh:
			_slot_nodes[name].queue_free()
			_slot_nodes.erase(name)
	for name: String in wanted:
		if wanted[name] != null and not _slot_nodes.has(name):
			var made: MeshInstance3D = MeshInstance3D.new()
			made.mesh = wanted[name]
			_case_node.add_child(made)
			_slot_nodes[name] = made
			if name == "cables/0":
				# The cables come after the part: they start above their place.
				_cable_left = CABLE_SECONDS
	for child: Node in _free_holder.get_children():
		_free_holder.remove_child(child)
		child.queue_free()
	if _slot_nodes.has("case/0"):
		_shadow(_free_holder, BenchLayout.case_middle(body) + Vector3(0.0, 0.005, 0.0), Vector2(body.y + 0.14, body.x + 0.14))
	for index: int in mini(_free.size(), FREE_PLACES):
		var span: Vector3i = _span(index)
		if span.y <= 0 or index == _absent:
			continue
		var model: Node3D = _free_model(_free[index])
		model.position = BenchLayout.first_case_place() if _is_first_case() \
				else BenchLayout.span_place(span.x, span.y, span.z)
		_free_holder.add_child(model)
		var size: Vector3 = model.get_meta("size")
		_shadow(_free_holder, model.position + Vector3(0.0, 0.004, 0.0), Vector2(size.x + 0.05, size.z + 0.05))
	if _hand_part != _held:
		_hand_part = _held
		if _hand_node != null:
			_hand_node.queue_free()
			_hand_node = null
		if _held != null:
			_hand_node = _free_model(_held)
			_case_node.get_parent().add_child(_hand_node)


## A copy of the free shape of a part. The bench makes each shape one time.
func _free_model(part: Part) -> Node3D:
	var copy: Node3D = _free_shape(part).duplicate()
	copy.set_meta("size", _free_shape(part).get_meta("size"))
	return copy


func _free_shape(part: Part) -> Node3D:
	if not _free_models.has(part.origin_id):
		_free_models[part.origin_id] = PartModel.make(part, false)
	return _free_models[part.origin_id]


func _draw_scene() -> void:
	if _view == null:
		_set_up()
	# The engine tells nothing about a size that came before the bench is in the tree.
	if _show.size != size:
		_show.size = size
		_over.size = size
	var pixels: Vector2i = Vector2i((size * get_viewport().get_stretch_transform().get_scale().y).round())
	if _view.size != pixels:
		# A large picture has less need for smooth edges, and it must not need much video memory.
		_view.msaa_3d = Viewport.MSAA_2X if pixels.x * pixels.y > 2200000 else Viewport.MSAA_4X
		_view.positional_shadow_atlas_size = 2048
		_view.size = pixels
		_is_dirty = true
	_near_things.visible = _is_followed
	for post: Node3D in _posts:
		# Only the rack of the garage is at the side of the bench.
		post.visible = way == Vector3.ZERO
	_camera.fov = _fov if _is_followed else BenchLayout.fov(size.x / size.y)
	_camera.transform = _eye if _is_followed else BenchLayout.eye(size.x / size.y)
	_use_light()
	if _is_dirty:
		_sync()
	var is_moving: bool = _held != null or _snap_left > 0.0 or _cable_left > 0.0
	if _hand_node != null:
		_hand_node.transform = hand_transform()
	if _slot_nodes.has("cables/0"):
		_slot_nodes["cables/0"].position.z = 0.07 * pow(_cable_left / CABLE_SECONDS, 2.0)
	if is_moving or _is_dirty or _has_new_eye:
		pictures += 1
		_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if is_moving else SubViewport.UPDATE_ONCE
	elif _view.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_is_dirty = false
	_has_new_eye = false
	if not _marks.is_empty() or _test == "run" or is_moving:
		_over.queue_redraw()


## Draws the things that lie above the picture of the bench: the tag of each free part that needs one,
## the two lamps of the switch box, and the mark of each slot that has one.
func paint_marks(item: CanvasItem) -> void:
	var font: Font = ArtFonts.typed_bold()
	var px: int = maxi(roundi(13.0 * size.y / 720.0), 8)
	var alpha: float = tag_alpha()
	for index: int in mini(_free.size(), FREE_PLACES):
		var text: String = PartModel.label_text(_free[index]).replace("\n", "  ")
		if alpha <= 0.0 or text.is_empty() or _span(index).y <= 0 or index == _absent or not shows(_tag_point(index)) \
				or not needs_tag(_free[index]):
			continue
		item.draw_set_transform_matrix(lay(_tag_point(index)))
		var tag: Rect2 = tag_rect(index)
		var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x + float(px)
		var paper: Rect2 = Rect2(roundf(tag.get_center().x - wide / 2.0), tag.position.y, roundf(wide), tag.size.y)
		item.draw_rect(Rect2(paper.position + Vector2(1.0, 2.0), paper.size), Color(0.0, 0.0, 0.0, 0.3 * alpha))
		item.draw_rect(paper, Color(0.93, 0.91, 0.82, alpha))
		item.draw_string(font, Vector2(paper.position.x + float(px) * 0.5, roundf(paper.position.y + paper.size.y * 0.5 + float(px) * 0.36)), text,
				HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, Color(0.07, 0.07, 0.1, alpha))
	# The lamps of the switch box: green at one place, red at the other place.
	var scale: float = size.y / 720.0
	for kind: String in ["good", "bad"]:
		var top: Vector3 = BenchLayout.lamp_point(kind) + Vector3(0.0, 0.004, 0.0)
		if not shows(top):
			continue
		item.draw_set_transform_matrix(lay(top))
		var at: Vector2 = BenchLayout.project(top, size)
		var level: float = 0.0
		if kind == "good" and _test == "good":
			level = 1.0
		elif kind == "good" and _test == "run":
			level = 1.0 if not motion or LampLook.is_steady or fposmod(_seconds, 0.6) < 0.3 else 0.15
		elif kind == "bad" and _test == "bad":
			level = 1.0
		var tone: Color = LampLook.of(Color(0.3, 1.0, 0.45), LampLook.GOOD) if kind == "good" else LampLook.of(Tone.RED, LampLook.BAD)
		item.draw_circle(at, 6.0 * scale, Color(0.03, 0.03, 0.035))
		if level > 0.0:
			item.draw_circle(at, 17.0 * scale, Color(tone.r, tone.g, tone.b, 0.16 * level))
			item.draw_circle(at, 10.0 * scale, Color(tone.r, tone.g, tone.b, 0.3 * level))
			item.draw_circle(at, 5.5 * scale, Color(tone.r, tone.g, tone.b, 0.4 + 0.6 * level))
	item.draw_set_transform_matrix(Transform2D.IDENTITY)
	var base: Transform3D = BenchLayout.case_place(_model.size_m())
	if not shows(base.origin):
		return
	for key: String in _marks:
		var box: AABB = _model.slot_box(key.get_slice("/", 0), key.get_slice("/", 1).to_int())
		var points: PackedVector2Array = PackedVector2Array()
		for corner: Vector2 in [Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0), Vector2(0.0, 0.0)]:
			points.append(see(base * (box.position + box.size * Vector3(corner.x, corner.y, 1.0))))
		# A dark line below each mark, because some slots are pale and some are dark.
		item.draw_polyline(points, Color(0.0, 0.0, 0.0, 0.6), 4.6 * scale, true)
		match _marks[key]:
			"free":
				# A place for the part in the hand: a green line that pulses slowly.
				var level: float = 0.75 + 0.25 * sin(_seconds * TAU / 1.6) if motion else 0.9
				item.draw_polyline(points, Color(FREE_TONE.r, FREE_TONE.g, FREE_TONE.b, level), 2.2 * scale, true)
			"over":
				item.draw_colored_polygon(points.slice(0, 4), Color(Tone.SPOT.r, Tone.SPOT.g, Tone.SPOT.b, 0.3))
				item.draw_polyline(points, Tone.SPOT, 3.0 * scale, true)
			"refused":
				# Red, and a cross: the part does not go here.
				item.draw_polyline(points, Tone.RED, 3.0 * scale, true)
				item.draw_line(points[0], points[2], Tone.RED, 2.4 * scale, true)
				item.draw_line(points[1], points[3], Tone.RED, 2.4 * scale, true)
