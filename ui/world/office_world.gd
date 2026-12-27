class_name OfficeWorld
extends RoomWorld
## The 3D office: three racks, the desks, the workbench, the window, the cooling units, and the
## things that the dentist left. `OfficeLayout` has the places, and `OfficeProps` has the shapes.
## The room draws one light at a time, as `GarageWorld` does: each layer of `LAYERS` is a picture
## of the room in one light, and a still view keeps the pictures and mixes them.
##
## The room does not read the state of the game. Its owner gives it a `State`.

const STILLS: Array[String] = OfficeLayout.STILLS
## The light of the sky in each layer: the sky, its energy, and the color and the energy of the
## light from all sides.
const SKY_LIGHT: Dictionary[String, Array] = {
	"day": ["day", 3.0, Color(0.64, 0.73, 0.88), 0.32],
	"dusk": ["day", 0.6, Color(0.72, 0.5, 0.48), 0.08],
	"night": ["night", 0.25, Color(0.27, 0.36, 0.68), 0.07],
}

## A desk that is not there, one that is free, and one where a person works.
enum Desk {NONE, FREE, USED}


## One PC in a rack: the number of its machine, the name on its label, its case, and its light. A busy PC and
## one that waits are both `GOOD`. A PC with a dead part is `BAD`.
class RackPc:
	var id: int = -1
	var name: String = ""
	var box: Part
	var light: RackModel.Light = RackModel.Light.GOOD

	func _init(its_id: int, its_name: String, its_box: Part, its_light: RackModel.Light = RackModel.Light.GOOD) -> void:
		id = its_id
		name = its_name
		box = its_box
		light = its_light


## One rack. `pcs` has one entry for each place, and null is a free place. The place 0 is the lowest one.
class RackState:
	var pcs: Array[RackPc] = []
	var breaker_on: bool = true
	## The cooling unit of this rack.
	var has_cooling: bool = false
	var has_ups: bool = false
	## The charge of the UPS, from 0 to 1. The five bars of its display show it. With 0, the UPS gives no power.
	var ups_charge: float = 1.0
	## The network switch: 0 is the old one, 1 is a fast one, and 2 is the fastest one.
	var switch_level: int = 0

	func _init() -> void:
		pcs.resize(OfficeLayout.PC_PLACES)

	func ups_bars() -> int:
		return clampi(ceili(ups_charge * 5.0), 0, 5) if has_ups else 0


## All that the room needs to know.
class State:
	## True until the player opens the boxes of the move. After that, the workbench has its tools.
	var is_first_day: bool = false
	## The chair of the dentist, with the poster. It goes when the owner needs its place. Its mark on the
	## floor stays.
	var has_dentist_chair: bool = false
	## The main breaker.
	var breaker_on: bool = true
	## True while the street gives no power. The owner sets it to false when the power comes back.
	var is_power_cut: bool = false
	var racks: Array[RackState] = []
	## The two desks for other people.
	var desks: Array[Desk] = [Desk.NONE, Desk.NONE]

	## True if the cables of the room have power.
	func has_power() -> bool:
		return breaker_on and not is_power_cut


var _state: State = State.new()
## The lamp behind a window of the other house.
var _far_lamp: StandardMaterial3D


func _init() -> void:
	_sky_light = SKY_LIGHT
	_mirror_box = OfficeLayout.ROOM
	_mirror_at = Vector3(0.2, 1.4, 3.0)


func views() -> Array[String]:
	return STILLS


## Gives the room its state. The room keeps the object, so give a new one for each change.
func set_state(state: State) -> void:
	_state = state
	if _is_built:
		_find_work()


func has_power() -> bool:
	return _state.has_power()


## True if the PCs of a rack have power now: from the room, or from the UPS of the rack.
func rack_runs(rack: int) -> bool:
	if rack >= _state.racks.size():
		return false
	var it: RackState = _state.racks[rack]
	return it.breaker_on and (_state.has_power() or it.ups_bars() > 0)


## The light that a PC shows now. With no power, it is off.
func shown_light(rack: int, place: int) -> RackModel.Light:
	if rack >= _state.racks.size() or _state.racks[rack].pcs[place] == null or not rack_runs(rack):
		return RackModel.Light.OFF
	return _state.racks[rack].pcs[place].light


## The parts of the room that the state asks for, and a text for the state of each part.
func _wanted() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	out["boxes" if _state.is_first_day else "work"] = ""
	if _state.has_dentist_chair:
		out["dentist"] = ""
	for rack: int in mini(_state.racks.size(), OfficeLayout.RACKS):
		var it: RackState = _state.racks[rack]
		for place: int in OfficeLayout.PC_PLACES:
			var pc: RackPc = it.pcs[place]
			if pc != null:
				out["pc %d %d" % [rack, place]] = "%s/%s/%d" % [pc.name, pc.box.id, shown_light(rack, place)]
		out["rack %d" % rack] = "%s/%d/%d/%s/%s" % [it.has_ups, it.ups_bars(), it.switch_level, rack_runs(rack), _taken(rack)]
		if it.has_cooling:
			out["cooling %d" % rack] = ""
	for desk: int in _state.desks.size():
		if _state.desks[desk] != Desk.NONE:
			out["desk %d" % (desk + 1)] = str(_state.desks[desk])
	return out


## The places of a rack that have a PC, as a text: one letter for each place.
func _taken(rack: int) -> String:
	var out: String = ""
	for pc: RackPc in _state.racks[rack].pcs:
		out += "-" if pc == null else "x"
	return out


# ------------------------------------------------------------------- the build

func build() -> void:
	if not _is_built:
		_far_lamp = _lamp("far", Color(1.0, 0.7, 0.36), 1.5)
		_far_lamp.set_meta("layer", "night")
		_far_lamp.set_meta("is_free", true)
	super()


func _first_steps() -> Array[Callable]:
	return [
		_make_walls, _make_floor, _make_floor_marks, _make_wall_marks, _make_ceiling, _make_lamps, _make_window, _make_street, _make_bench,
		_make_bench_things, _make_bench_tools, _make_bench_lamp, _make_player_desk, _make_player_things, _make_player_computer, _make_small_things, _make_board, _make_emergency, _make_lights,
	]


func _make_piece(piece: Node3D, words: PackedStringArray) -> void:
	match words[0]:
		"dentist":
			_make_dentist(piece)
		"boxes":
			_make_boxes(piece)
		"work":
			_make_work(piece)
		"rack":
			_make_rack(piece, words[1].to_int())
		"pc":
			_make_pc(piece, words[1].to_int(), words[2].to_int())
		"desk":
			_make_desk(piece, words[1].to_int())
		"cooling":
			_make_cooling(piece, words[1].to_int())


func _make_walls() -> void:
	var room: AABB = OfficeLayout.ROOM
	var b: WorldBatch = WorldBatch.new()
	var high: StandardMaterial3D = OfficeProps.wall(Color(0.82, 0.81, 0.755))
	var low: StandardMaterial3D = OfficeProps.wall(Color(0.15, 0.37, 0.35), 0.72)
	var x0: float = room.position.x
	var x1: float = room.end.x
	var top: float = room.end.y + 0.45
	var w: Rect2 = OfficeLayout.WINDOW
	var band: float = OfficeLayout.BAND
	# The back wall has a hole for the window. The dark paint ends below it.
	OfficeProps.room_box(b, Vector3(x0, 0.0, -0.2), Vector3(x1, band, 0.0), low)
	OfficeProps.room_box(b, Vector3(x0, band, -0.2), Vector3(x1, w.position.y, 0.0), high)
	OfficeProps.room_box(b, Vector3(x0, w.end.y, -0.2), Vector3(x1, top, 0.0), high)
	OfficeProps.room_box(b, Vector3(x0, w.position.y, -0.2), Vector3(w.position.x, w.end.y, 0.0), high)
	OfficeProps.room_box(b, Vector3(w.end.x, w.position.y, -0.2), Vector3(x1, w.end.y, 0.0), high)
	for side: float in [x0 - 0.2, x1]:
		OfficeProps.room_box(b, Vector3(side, 0.0, -0.2), Vector3(side + 0.2, band, room.end.z), low)
		OfficeProps.room_box(b, Vector3(side, band, -0.2), Vector3(side + 0.2, top, room.end.z), high)
	# The wall behind the camera gives its light back, and its reflection shows in glass.
	OfficeProps.room_box(b, Vector3(x0, 0.0, room.end.z), Vector3(x1, top, room.end.z + 0.2), high)
	# The rail between the two paints, and the board at the floor.
	var wood: StandardMaterial3D = OfficeProps.white_wood()
	for part: Array in [[0.0, 0.11, 0.016, 0.004], [band - 0.005, 0.062, 0.022, 0.007], [band + 0.02, 0.02, 0.034, 0.006]]:
		var y: float = float(part[0]) + float(part[1]) / 2.0
		b.box(Vector3(room.size.x, part[1], part[2]), wood, Vector3(0.0, y, float(part[2]) / 2.0), part[3])
		b.box(Vector3(room.size.z, part[1], part[2]), wood, Vector3(x0 + float(part[2]) / 2.0, y, room.get_center().z), part[3], Vector3(0.0, 90.0, 0.0))
		b.box(Vector3(room.size.z, part[1], part[2]), wood, Vector3(x1 - float(part[2]) / 2.0, y, room.get_center().z), part[3], Vector3(0.0, -90.0, 0.0))
	b.node(self)


func _make_floor() -> void:
	var room: AABB = OfficeLayout.ROOM
	var b: WorldBatch = WorldBatch.new()
	# The tiles lie on old glue. No two of them have the same height, and some are newer than the others.
	b.box(Vector3(room.size.x + 0.2, 0.1, room.size.z + 0.4), WorldMats.ink(Color(0.035, 0.03, 0.024)), Vector3(0.0, -0.0535, room.get_center().z), 0.0)
	var tones: Array[StandardMaterial3D] = []
	for kind: int in 3:
		tones.append(OfficeProps.tile(Color(0.36, 0.385, 0.39), kind, 0.5))
	tones.append(OfficeProps.tile(Color(0.3, 0.325, 0.335), 1, 0.55))
	tones.append(OfficeProps.tile(Color(0.42, 0.435, 0.43), 2, 0.42))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4
	var side_long: float = 0.4
	for ix: int in ceili(room.size.x / side_long):
		for iz: int in ceili(room.size.z / side_long):
			var tone: int = rng.randi_range(0, 2)
			if rng.randf() < 0.3:
				tone = 3 if rng.randf() < 0.6 else 4
			b.box(Vector3(side_long - 0.0012, 0.004, side_long - 0.0012), tones[tone],
					Vector3(room.position.x + (float(ix) + 0.5) * side_long, -0.002 + rng.randf_range(-0.0004, 0.0), (float(iz) + 0.5) * side_long), 0.0008,
					Vector3(rng.randf_range(-0.06, 0.06), 90.0 * float(rng.randi_range(0, 3)), rng.randf_range(-0.06, 0.06)))
	b.node(self)


## The dirt of the floor, and the marks of shoes and of wheels.
func _make_floor_marks() -> void:
	var room: AABB = OfficeLayout.ROOM
	var marks: WorldBatch = WorldBatch.new()
	OfficeProps.sheet(marks, Vector2(room.size.x, room.size.z), OfficeProps.mark("floor dirt"), OfficeProps.lies(Vector3(0.0, 0.0008, room.get_center().z)))
	for place: Array in [
		[Vector3(-1.9, 0.0, 1.7), 1.5, 20.0], [Vector3(-1.8, 0.0, 3.6), 1.6, 130.0], [Vector3(0.2, 0.0, 1.9), 1.7, 70.0], [Vector3(2.0, 0.0, 2.3), 1.5, 200.0],
		[Vector3(-0.4, 0.0, 3.7), 1.8, 300.0], [Vector3(1.5, 0.0, 4.2), 1.7, 15.0], [Vector3(-0.9, 0.0, 5.0), 1.6, 100.0],
	]:
		OfficeProps.sheet(marks, Vector2(place[1], place[1]), OfficeProps.mark("scuffs"), OfficeProps.lies((place[0] as Vector3) + Vector3(0.0, 0.0014, 0.0), place[2]))
	# The foot of the chair of the dentist stood here. The mark is below the chair while it is there.
	OfficeProps.sheet(marks, Vector2(0.7, 0.7), OfficeProps.mark("foot ring"), OfficeProps.lies(OfficeLayout.DENTIST_AT + Vector3(0.0, 0.002, 0.0), 10.0))
	marks.node(self, false)


## The marks of the walls: dirt, places of old pictures, a crack, water, and filler that nobody painted.
func _make_wall_marks() -> void:
	var x1: float = OfficeLayout.ROOM.end.x
	var marks: WorldBatch = WorldBatch.new()
	for x: float in [-2.2, 0.4, 2.4]:
		OfficeProps.sheet(marks, Vector2(2.5, 0.72), OfficeProps.mark("wall low" if x < 0.0 else ("wall low 2" if x < 1.0 else "wall low 03")), Transform3D(Basis.IDENTITY, Vector3(x, 0.47, 0.0015)))
	for z: float in [1.3, 3.6]:
		for side: float in [-1.0, 1.0]:
			OfficeProps.sheet(marks, Vector2(2.5, 0.72), OfficeProps.mark("wall low 2" if z < 2.0 else "wall low 03"), WorldBatch.place(Vector3(side * (x1 - 0.0015), 0.47, z), Vector3(0.0, -90.0 * side, 0.0)))
	# Pictures hung here for years.
	OfficeProps.sheet(marks, Vector2(0.52, 0.7), OfficeProps.mark("pale"), Transform3D(Basis.IDENTITY, Vector3(1.72, 1.6, 0.0016)))
	OfficeProps.sheet(marks, Vector2(0.4, 0.4), OfficeProps.mark("pale"), WorldBatch.place(Vector3(2.32, 1.74, 0.0016), Vector3(0.0, 0.0, 1.0)))
	OfficeProps.sheet(marks, Vector2(0.9, 0.7), OfficeProps.mark("crack"), Transform3D(Basis.IDENTITY, Vector3(-3.02, 2.33, 0.0017)))
	OfficeProps.sheet(marks, Vector2(0.8, 0.62), OfficeProps.mark("crack"), WorldBatch.place(Vector3(-x1 + 0.0017, 2.36, 4.1), Vector3(0.0, 90.0, 0.0)))
	OfficeProps.sheet(marks, Vector2(1.3, 0.55), OfficeProps.mark("drips"), Transform3D(Basis.IDENTITY, Vector3(-0.75, 2.42, 0.0017)))
	for at: Vector3 in [Vector3(1.42, 1.95, 25.0), Vector3(2.38, 1.36, 130.0), Vector3(-0.95, 1.5, 80.0)]:
		OfficeProps.sheet(marks, Vector2(0.13, 0.1), OfficeProps.mark("filler"), WorldBatch.place(Vector3(at.x, at.y, 0.0018), Vector3(0.0, 0.0, at.z)))
	for at: Vector3 in [Vector3(1.5, 1.4, -10.0), Vector3(3.5, 1.6, 70.0)]:
		OfficeProps.sheet(marks, Vector2(0.13, 0.1), OfficeProps.mark("filler"), WorldBatch.place(Vector3(-x1 + 0.0018, at.y, at.x), Vector3(0.0, 90.0, 0.0)) * WorldBatch.place(Vector3.ZERO, Vector3(0.0, 0.0, at.z)))
	marks.node(self, false)


func _is_lamp(column: int, row: int) -> bool:
	return OfficeLayout.LAMP_COLUMNS.has(column) and OfficeLayout.LAMP_ROWS.has(row)


## The ceiling: panels of pressed fiber in a frame of steel. One is not there, and some hang low.
func _make_ceiling() -> void:
	var room: AABB = OfficeLayout.ROOM
	var b: WorldBatch = WorldBatch.new()
	var grid: StandardMaterial3D = WorldMats.paint(Color(0.66, 0.655, 0.61), 0.45, 0.1, 6.0, 0.05, 6.0)
	var size: float = OfficeLayout.PANEL
	var y: float = room.end.y
	b.box(Vector3(room.size.x + 0.4, 0.1, room.size.z + 0.4), OfficeProps.wall(Color(0.16, 0.15, 0.14)), Vector3(0.0, y + 0.5, room.get_center().z), 0.0)
	# A pipe and a cable show in the hole.
	b.rod(0.03, room.size.z, WorldMats.scan("rusty_metal_02", "1k", 0.5), Vector3(OfficeLayout.panel_at(9, 2).x + 0.1, y + 0.22, room.get_center().z), Vector3(90.0, 0.0, 0.0), 14)
	b.add(WorldKit.tube(PackedVector3Array([OfficeLayout.panel_at(8, 2) + Vector3(0.0, 0.2, 0.1), OfficeLayout.panel_at(9, 2) + Vector3(-0.1, 0.05, 0.0), OfficeLayout.panel_at(9, 2) + Vector3(0.12, 0.09, 0.12), OfficeLayout.panel_at(10, 2) + Vector3(0.0, 0.2, 0.2)]), 0.006, 6, 0.03), OfficeProps.black())
	var tones: Array[StandardMaterial3D] = [OfficeProps.ceiling_panel(1.0), OfficeProps.ceiling_panel(0.95), OfficeProps.ceiling_panel(0.89)]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 31
	var marks: WorldBatch = WorldBatch.new()
	for column: int in 12:
		var x: float = OfficeLayout.panel_at(column, 0).x
		b.box(Vector3(0.024, 0.01, room.size.z), grid, Vector3(x - size / 2.0, y - 0.005, room.get_center().z), 0.0015)
		b.box(Vector3(0.004, 0.03, room.size.z), grid, Vector3(x - size / 2.0, y + 0.015, room.get_center().z), 0.0)
		for row: int in 11:
			var at: Vector3 = OfficeLayout.panel_at(column, row)
			if column == 0:
				b.box(Vector3(room.size.x, 0.01, 0.024), grid, Vector3(0.0, y - 0.0048, at.z - size / 2.0), 0.0015)
				b.box(Vector3(room.size.x, 0.03, 0.004), grid, Vector3(0.0, y + 0.015, at.z - size / 2.0), 0.0)
			if _is_lamp(column, row) or (column == 9 and row == 2):
				continue
			var is_wet: bool = (column == 3 and row == 2) or (column == 6 and row == 5)
			var tone: int = 2 if is_wet else (rng.randi_range(0, 1) if rng.randf() < 0.85 else 2)
			# The panels lie loose on the frame, so each one has a small angle.
			var lean: Vector3 = Vector3(rng.randf_range(-0.25, 0.25), 180.0 * float(rng.randi_range(0, 1)), rng.randf_range(-0.25, 0.25))
			b.box(Vector3(size - 0.008, 0.014, size - 0.008), tones[tone], at + Vector3(0.0, 0.0085, 0.0), 0.001, lean)
			if is_wet:
				OfficeProps.sheet(marks, Vector2(size - 0.03, size - 0.03), OfficeProps.mark("water"), WorldBatch.place(at + Vector3(0.0, -0.0004, 0.0), Vector3(90.0, 90.0 * float(row), 0.0)))
	# The angle of steel at the walls.
	for z: float in [0.0]:
		b.box(Vector3(room.size.x, 0.022, 0.022), grid, Vector3(0.0, y - 0.004, z + 0.011), 0.002)
	for side: float in [-1.0, 1.0]:
		b.box(Vector3(0.022, 0.022, room.size.z), grid, Vector3(side * (room.end.x - 0.011), y - 0.004, room.get_center().z), 0.002)
	b.node(self)
	marks.node(self, false)


func _make_lamps() -> void:
	var size: float = OfficeLayout.PANEL
	# One of the lamps is old, and it is not as bright as the others.
	var lamps: WorldBatch = WorldBatch.new()
	var picture: Texture2D = OfficeProps.lamp_picture()
	for name: String in ["ceiling", "ceiling old"]:
		_lamp(name, COLD if name == "ceiling" else Color(1.0, 0.92, 0.78), 3.4 if name == "ceiling" else 0.9)
		_lamps[name].albedo_color = Color(0.5, 0.5, 0.48)
		# The picture has the color of the light, and it adds to black. A different way to mix is a new kind of material.
		_lamps[name].emission_texture = WorldMats.tinted(picture, _lamps[name].emission)
		_lamps[name].emission = Color.BLACK
	for column: int in OfficeLayout.LAMP_COLUMNS:
		for row: int in OfficeLayout.LAMP_ROWS:
			var name: String = "ceiling old" if column == 3 and row == 6 else "ceiling"
			OfficeProps.sheet(lamps, Vector2(size - 0.05, size - 0.05), _lamps[name], WorldBatch.place(OfficeLayout.panel_at(column, row) + Vector3(0.0, 0.003, 0.0), Vector3(90.0, 0.0, 0.0)))
	lamps.node(self, false)


func _make_window() -> void:
	var w: Rect2 = OfficeLayout.WINDOW
	var mid: Vector2 = w.get_center()
	var b: WorldBatch = WorldBatch.new()
	var frame: StandardMaterial3D = OfficeProps.white_wood()
	for y: float in [w.position.y + 0.02, w.end.y - 0.02]:
		b.box(Vector3(w.size.x, 0.05, 0.09), frame, Vector3(mid.x, y, -0.1), 0.005)
	for x: float in [w.position.x + 0.02, w.end.x - 0.02]:
		b.box(Vector3(w.size.y, 0.05, 0.09), frame, Vector3(x, mid.y, -0.1), 0.005, Vector3(0.0, 0.0, 90.0))
	b.box(Vector3(w.size.y, 0.06, 0.07), frame, Vector3(mid.x, mid.y, -0.1), 0.005, Vector3(0.0, 0.0, 90.0))
	# Each half has a frame of its own, and the right one has a handle.
	for half: float in [-1.0, 1.0]:
		var at: float = mid.x + half * w.size.x / 4.0
		for y: float in [w.position.y + 0.065, w.end.y - 0.065]:
			b.box(Vector3(w.size.x / 2.0 - 0.07, 0.045, 0.045), frame, Vector3(at, y, -0.085), 0.006)
		for side: float in [-1.0, 1.0]:
			b.box(Vector3(w.size.y - 0.09, 0.045, 0.045), frame, Vector3(at + side * (w.size.x / 4.0 - 0.055), mid.y, -0.085), 0.006, Vector3(0.0, 0.0, 90.0))
	b.box(Vector3(0.022, 0.07, 0.012), OfficeProps.chrome(), Vector3(mid.x + 0.075, mid.y - 0.05, -0.058), 0.003)
	b.box(Vector3(0.016, 0.1, 0.014), OfficeProps.chrome(), Vector3(mid.x + 0.075, mid.y - 0.09, -0.042), 0.004)
	b.box(Vector3(w.size.x + 0.16, 0.032, 0.3), frame, Vector3(mid.x, w.position.y - 0.016, -0.04), 0.006)
	# The blinds are half down. The people of the dentist bent two of the slats, and one hangs.
	var slat: StandardMaterial3D = WorldMats.paint(Color(0.66, 0.63, 0.53), 0.45, 0.0, 6.0, 0.04, 6.0)
	b.box(Vector3(w.size.x + 0.02, 0.045, 0.05), slat, Vector3(mid.x, w.end.y - 0.022, 0.03), 0.006)
	for index: int in 17:
		var tilt: Vector3 = Vector3(-36.0, 0.0, 0.0)
		if index == 12:
			tilt = Vector3(-30.0, 0.0, -4.0)
		elif index == 7:
			tilt = Vector3(-14.0, 0.0, 0.6)
		b.box(Vector3(w.size.x - 0.02, 0.0012, 0.028), slat, Vector3(mid.x, w.end.y - 0.07 - float(index) * 0.034, 0.03), 0.0003, tilt)
	b.box(Vector3(w.size.x - 0.02, 0.018, 0.026), slat, Vector3(mid.x, w.end.y - 0.07 - 17.0 * 0.034, 0.03), 0.004, Vector3(0.0, 0.0, -0.8))
	for x: float in [-0.55, 0.0, 0.55]:
		for z: float in [0.017, 0.043]:
			b.rod(0.0009, 17.0 * 0.034, slat, Vector3(mid.x + x, w.end.y - 0.045 - 17.0 * 0.017, z), Vector3.ZERO, 5)
	b.rod(0.0035, 0.62, WorldMats.paint(Color(0.6, 0.6, 0.56), 0.25), Vector3(w.end.x - 0.1, w.end.y - 0.36, 0.058), Vector3(0.0, 0.0, 1.5), 8)
	b.node(self)
	var pane: MeshInstance3D = MeshInstance3D.new()
	pane.mesh = WorldKit.bevel_box(Vector3(w.size.x - 0.1, w.size.y - 0.1, 0.004), 0.0)
	pane.material_override = WorldMats.glass(Color(0.6, 0.65, 0.66), 0.16, 0.12)
	pane.position = Vector3(mid.x, mid.y, -0.09)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pane)
	var dust: WorldBatch = WorldBatch.new()
	OfficeProps.sheet(dust, Vector2(w.size.x - 0.2, 0.34), OfficeProps.mark("drips"), Transform3D(Basis.IDENTITY, Vector3(mid.x, w.position.y - 0.03 - 0.17, 0.0016)))
	dust.box(Vector3(w.size.x, 0.0006, 0.17), WorldMats.dust(), Vector3(mid.x, w.position.y + 0.0006, 0.02), 0.0)
	dust.node(self, false)


## The house on the other side of the street. It has a light of its own, because its front is in the shade.
func _make_street() -> void:
	var b: WorldBatch = WorldBatch.new()
	var z: float = -8.0
	var brick: StandardMaterial3D = WorldMats.scan("painted_worn_brick", "2k", 2.2, Color(0.62, 0.37, 0.27))
	var stone: StandardMaterial3D = WorldMats.scan("concrete_wall_004", "1k", 1.6, Color(1.3, 1.25, 1.1))
	b.box(Vector3(26.0, 12.0, 0.4), brick, Vector3(-4.0, 2.0, z - 0.2), 0.0)
	b.box(Vector3(26.0, 0.22, 0.3), stone, Vector3(-4.0, 3.55, z), 0.02)
	b.box(Vector3(26.0, 0.22, 0.3), stone, Vector3(-4.0, 0.15, z), 0.02)
	var glass: StandardMaterial3D = WorldMats.paint(Color(0.05, 0.062, 0.075), 0.12, 0.0, 6.0, 0.05, 2.0)
	var frame: StandardMaterial3D = OfficeProps.white_wood()
	var curtain: StandardMaterial3D = OfficeProps.cloth(Color(0.5, 0.47, 0.4))
	for column: int in 9:
		for row: int in 3:
			var at: Vector3 = Vector3(-14.2 + float(column) * 2.15, -1.55 + float(row) * 3.4, z)
			var is_lit: bool = column == 3 and row == 1
			b.box(Vector3(1.05, 1.62, 0.02), _far_lamp if is_lit else glass, at + Vector3(0.0, 0.0, 0.012), 0.0)
			for side: float in [-1.0, 1.0]:
				b.box(Vector3(0.07, 1.62, 0.09), frame, at + Vector3(side * 0.5, 0.0, 0.03), 0.01)
				b.box(Vector3(1.05, 0.07, 0.09), frame, at + Vector3(0.0, side * 0.78, 0.03), 0.01)
				if (column + row) % 3 != 0:
					b.box(Vector3(0.24, 1.5, 0.02), curtain, at + Vector3(side * 0.34, 0.0, 0.024), 0.0)
			b.box(Vector3(1.0, 0.05, 0.07), frame, at + Vector3(0.0, 0.1, 0.03), 0.01)
			b.box(Vector3(1.3, 0.14, 0.24), stone, at + Vector3(0.0, -0.9, 0.06), 0.015)
			b.box(Vector3(1.35, 0.24, 0.1), stone, at + Vector3(0.0, 0.94, 0.02), 0.015)
	b.rod(0.06, 12.0, OfficeProps.zinc(), Vector3(-6.85, 2.0, z + 0.09), Vector3.ZERO, 12)
	var house: MeshInstance3D = b.node(self, false)
	house.layers = STREET_LAYER


func _make_bench() -> void:
	var box: AABB = OfficeLayout.bench_box()
	var mid: Vector3 = box.get_center()
	var b: WorldBatch = WorldBatch.new()
	var wood: StandardMaterial3D = WorldMats.scan("wood_table_worn", "1k", 0.55)
	var steel: StandardMaterial3D = WorldMats.paint(Color(0.06, 0.13, 0.2), 0.45, 0.25, 6.0, 0.14, 7.0)
	for plank: int in 3:
		var wide: float = box.size.x / 3.0
		b.box(Vector3(wide - 0.002, 0.045, box.size.z + (0.006 if plank == 1 else 0.0)), wood, Vector3(box.position.x + wide * (float(plank) + 0.5), box.end.y - 0.0225, mid.z), 0.004)
	for z: float in [box.position.z + 0.06, box.end.z - 0.06]:
		for x: float in [box.position.x + 0.06, box.end.x - 0.06]:
			b.box(Vector3(0.05, box.size.y - 0.05, 0.05), steel, Vector3(x, (box.size.y - 0.045) / 2.0 + 0.004, z), 0.005)
			b.box(Vector3(0.09, 0.006, 0.09), steel, Vector3(x, 0.003, z), 0.001)
			b.rod(0.009, 0.008, OfficeProps.zinc(), Vector3(x, 0.8, z + 0.027 * signf(z - mid.z)), Vector3(90.0, 0.0, 0.0), 6)
		b.box(Vector3(box.size.x - 0.16, 0.05, 0.03), steel, Vector3(mid.x, 0.83, z), 0.004)
		b.box(Vector3(box.size.x - 0.16, 0.04, 0.03), steel, Vector3(mid.x, 0.22, z), 0.004)
	for x: float in [box.position.x + 0.06, box.end.x - 0.06]:
		b.box(Vector3(0.03, 0.05, box.size.z - 0.16), steel, Vector3(x, 0.83, mid.z), 0.004)
		b.box(Vector3(0.03, 0.04, box.size.z - 0.16), steel, Vector3(x, 0.22, mid.z), 0.004)
	b.box(Vector3(box.size.x - 0.08, 0.018, box.size.z - 0.1), WorldMats.scan("plywood", "1k", 0.6, Color(0.8, 0.74, 0.65)), Vector3(mid.x, 0.249, mid.z), 0.002)
	# The board for the tools, and the shelf for the spare parts above it.
	var wall: float = OfficeLayout.ROOM.end.x
	for z: float in [-0.5, 0.5]:
		b.box(Vector3(0.98, 0.42, 0.012), WorldMats.holes(Color(0.42, 0.3, 0.18), 0.0254, 0.7, 0.0), Vector3(wall - 0.02, 1.505, mid.z + z), 0.002, Vector3(0.0, -90.0, 0.0))
		for y: float in [1.32, 1.68]:
			for end: float in [-0.45, 0.45]:
				b.rod(0.007, 0.005, OfficeProps.zinc(), Vector3(wall - 0.027, y, mid.z + z + end), Vector3(0.0, 0.0, 90.0), 10)
	b.box(Vector3(0.32, 0.024, 2.0), WorldMats.scan("plywood", "1k", 0.8, Color(0.75, 0.64, 0.5)), Vector3(wall - 0.17, 1.86, mid.z), 0.003)
	for z: float in [-0.8, 0.0, 0.8]:
		b.box(Vector3(0.28, 0.02, 0.026), OfficeProps.zinc(), Vector3(wall - 0.145, 1.837, mid.z + z), 0.002)
		b.box(Vector3(0.02, 0.22, 0.026), OfficeProps.zinc(), Vector3(wall - 0.012, 1.74, mid.z + z), 0.002)
		b.rod(0.008, 0.27, OfficeProps.zinc(), Vector3(wall - 0.11, 1.755, mid.z + z), Vector3(0.0, 0.0, -50.0), 8)
	# A board of wood behind the bench covers the rail and keeps screws from the gap at the wall.
	b.box(Vector3(box.size.z, 0.5, 0.036), WorldMats.scan("plywood", "1k", 0.9, Color(0.72, 0.62, 0.5)), Vector3(wall - 0.018, 1.035, mid.z), 0.002, Vector3(0.0, -90.0, 0.0))
	b.node(self)


func _make_bench_things() -> void:
	# The papers, the mat, and the switch box are those of the workshop in the garage.
	var things: WorldBatch = WorldBatch.new()
	WorldProps.bench_things(things)
	things.node(self).position = OfficeLayout.BENCH_WAY


func _make_bench_tools() -> void:
	var bench: AABB = OfficeLayout.bench_box()
	var top: float = bench.end.y
	_model("flathead_screwdriver", Vector3(bench.end.x - 0.17, top + 0.018, bench.end.z - 0.2), Vector3(90.0, 60.0, 0.0))
	_model("ratchet_wrench", Vector3(bench.end.x - 0.36, top + 0.012, bench.end.z - 0.24), Vector3(90.0, 120.0, 0.0))
	_model("bench_vice_01", Vector3.ZERO).transform = BenchLayout.vise_place().translated(OfficeLayout.BENCH_WAY)
	_model("wooden_stool_01", Vector3(2.35, 0.0, 2.75), Vector3(0.0, 24.0, 0.0))


func _make_bench_lamp() -> void:
	var bench: AABB = OfficeLayout.bench_box()
	var top: float = bench.end.y
	var lamp: Node3D = _desk_lamp(self, Vector3(bench.end.x - 0.16, top, bench.end.z - 0.012), 190.0, 0.85)
	var head: Vector3 = lamp.transform * Vector3(0.0, 0.72, -0.22)
	_spot("power", head, head + Vector3(-0.12, -1.0, -0.12), WARM, 3.0, 60.0, 2.6, 0.05, self)
	# A work lamp below the shelf lights the mat, where the player builds.
	_omni("power", Vector3(bench.position.x + 0.1, top + 0.7, bench.get_center().z), Color(1.0, 0.93, 0.8), 0.6, 1.4, false, 0.0, self).light_specular = 0.2


func _make_player_desk() -> void:
	var b: WorldBatch = WorldBatch.new()
	var base: Transform3D = OfficeLayout.desk_place(0)
	OfficeProps.desk(b, base, -0.42)
	b.node(self)


func _make_player_things() -> void:
	var b: WorldBatch = WorldBatch.new()
	var base: Transform3D = OfficeLayout.desk_place(0)
	var top: float = OfficeLayout.DESK.y
	WorldProps.chair(b, OfficeLayout.seat_place(0))
	WorldProps.mug(b, base * WorldBatch.place(Vector3(-0.36, top, 0.12), Vector3(0.0, 40.0, 0.0)))
	OfficeProps.papers(b, base * WorldBatch.place(Vector3(-0.42, top, -0.14), Vector3(0.0, 8.0, 0.0)), 6)
	b.rod(0.004, 0.14, WorldMats.paint(Color(0.05, 0.09, 0.3), 0.3), base * Vector3(-0.38, top + 0.0125, -0.1), Vector3(90.0, 118.0, 0.0), 8)
	OfficeProps.bin(b, base * Transform3D(Basis.IDENTITY, Vector3(-0.92, 0.0, -0.1)))
	b.node(self)


func _make_player_computer() -> void:
	_computer(self, OfficeLayout.monitor_place(0))


## The things at the walls and on the floor that are always there.
func _make_small_things() -> void:
	var room: AABB = OfficeLayout.ROOM
	var b: WorldBatch = WorldBatch.new()
	OfficeProps.radiator(b, Transform3D(Basis.IDENTITY, Vector3(-2.0, 0.0, 0.02)), 0.96)
	OfficeProps.extinguisher(b, Transform3D(Basis.IDENTITY, Vector3(3.1, 1.02, 0.0)))
	OfficeProps.socket(b, Transform3D(Basis.IDENTITY, Vector3(1.56, 0.3, 0.0)))
	OfficeProps.socket(b, WorldBatch.place(Vector3(room.position.x, 0.3, 2.42), Vector3(0.0, 90.0, 0.0)))
	OfficeProps.socket(b, WorldBatch.place(Vector3(room.end.x, 1.12, 3.35), Vector3(0.0, -90.0, 0.0)))
	# A white channel for cables goes from the board with the fuses to the sockets.
	b.box(Vector3(0.05, 1.1, 0.03), OfficeProps.white_plastic(), Vector3(2.86, 0.86, 0.019), 0.003)
	b.box(Vector3(1.36, 0.05, 0.03), OfficeProps.white_plastic(), Vector3(2.2, 0.36, 0.019), 0.003)
	b.box(Vector3(0.05, 0.72, 0.03), OfficeProps.white_plastic(), Vector3(2.86, 2.34, 0.019), 0.003)
	# The network cable and the cord of the desk go along the wall to the racks.
	var blue: StandardMaterial3D = WorldMats.paint(Color(0.05, 0.16, 0.4), 0.5, 0.0, 5.0, 0.05, 9.0)
	b.add(WorldKit.tube(PackedVector3Array([
		Vector3(-3.36, 0.7, 1.35), Vector3(-3.365, 0.3, 1.2), Vector3(-3.35, 0.012, 1.0), Vector3(-3.34, 0.01, 0.3), Vector3(-3.24, 0.01, 0.07), Vector3(-2.4, 0.01, 0.045),
		Vector3(-1.3, 0.01, 0.06), Vector3(-0.8, 0.01, 0.1), Vector3(-0.62, 0.02, 0.22),
	]), 0.0034, 6, 0.03), blue)
	b.add(WorldKit.tube(PackedVector3Array([
		Vector3(-3.36, 0.7, 1.5), Vector3(-3.34, 0.1, 1.7), Vector3(-3.3, 0.012, 1.95), Vector3(-3.32, 0.012, 2.3), Vector3(-3.37, 0.2, 2.4), Vector3(-3.38, 0.3, 2.42),
	]), 0.0042, 6, 0.03), OfficeProps.black())
	OfficeProps.door_mat(b, OfficeLayout.mat_place())
	b.node(self)
	_model("power_box_01", OfficeLayout.BREAKER.get_center())


## The white board on the left wall, with the words of the player.
func _make_board() -> void:
	var room: AABB = OfficeLayout.ROOM
	var b: WorldBatch = WorldBatch.new()
	# The white board on the left wall, with its shelf for the pens.
	var board: Transform3D = WorldBatch.place(Vector3(room.position.x + 0.002, 1.62, 2.52), Vector3(0.0, 90.0, 0.0))
	b.box(Vector3(1.2, 0.8, 0.014), WorldMats.paint(Color(0.76, 0.77, 0.75), 0.22, 0.0, 6.0, 0.02, 3.0), Vector3(0.0, 0.0, 0.007), 0.002, Vector3.ZERO, board)
	for side: float in [-1.0, 1.0]:
		b.box(Vector3(0.022, 0.84, 0.022), OfficeProps.zinc(), Vector3(side * 0.6, 0.0, 0.01), 0.004, Vector3.ZERO, board)
		b.box(Vector3(1.2, 0.022, 0.022), OfficeProps.zinc(), Vector3(0.0, side * 0.41, 0.01), 0.004, Vector3.ZERO, board)
	b.box(Vector3(0.4, 0.008, 0.06), OfficeProps.zinc(), Vector3(0.1, -0.42, 0.04), 0.002, Vector3.ZERO, board)
	for pen: int in 3:
		b.rod(0.008, 0.13, WorldMats.paint([Color(0.05, 0.08, 0.35), Color(0.4, 0.04, 0.03), Color(0.03, 0.03, 0.03)][pen], 0.35), board * Vector3(-0.02 + float(pen) * 0.12, -0.408, 0.04 + float(pen % 2) * 0.01), Vector3(90.0, 8.0 * float(pen), 0.0), 10)
	b.node(self)
	var words: Transform3D = board * Transform3D(Basis.IDENTITY, Vector3(-0.02, 0.06, 0.0152))
	_text(self, "promise less.\ndeliver it.", words, 0.00145, Color(0.04, 0.07, 0.28))
	_text(self, "do not erase", board * WorldBatch.place(Vector3(0.24, -0.28, 0.0152), Vector3(0.0, 0.0, 4.0)), 0.00095, Color(0.35, 0.04, 0.03))


## The emergency lamp has a battery. It hangs high at the right, and it shows the breaker box and the workbench
## when the power fails.
func _make_emergency() -> void:
	var b: WorldBatch = WorldBatch.new()
	OfficeProps.emergency_lamp(b, Transform3D(Basis.IDENTITY, OfficeLayout.EMERGENCY_AT), _emergency)
	b.node(self)
	# The light starts in front of the lamp, or the door of the breaker box hides one half of the wall.
	for part: Array in [[-1.0, Vector3(2.5, 0.9, 0.5)], [1.0, Vector3(2.9, 0.8, 2.2)]]:
		var from: Vector3 = OfficeLayout.EMERGENCY_AT + Vector3(float(part[0]) * 0.1, 0.085, 0.36)
		var light: SpotLight3D = _spot("power", from, part[1], Color(1.0, 0.88, 0.68), 1.0, 66.0, 5.0, 0.04, self)
		light.spot_angle_attenuation = 1.6
		light.set_meta("is_emergency", true)
		light.light_volumetric_fog_energy = 0.3


# ------------------------------------------------------------------- the parts of the state

## The first day: the boxes of the player.
func _make_boxes(piece: Node3D) -> void:
	var b: WorldBatch = WorldBatch.new()
	OfficeProps.carton(b, WorldBatch.place(Vector3(-0.95, 0.0, 3.0), Vector3(0.0, 22.0, 0.0)), Vector3(0.44, 0.32, 0.36), 0.75)
	OfficeProps.papers(b, WorldBatch.place(Vector3(-0.95, 0.19, 3.0), Vector3(0.0, 30.0, 0.0)), 3)
	WorldProps.keyboard(b, WorldBatch.place(Vector3(-0.93, 0.25, 3.0), Vector3(62.0, 30.0, 12.0)))
	OfficeProps.carton(b, WorldBatch.place(Vector3(1.82, 0.0, 0.5), Vector3(0.0, -8.0, 0.0)), Vector3(0.5, 0.36, 0.42))
	OfficeProps.carton(b, WorldBatch.place(Vector3(1.86, 0.36, 0.48), Vector3(0.0, 9.0, 0.0)), Vector3(0.44, 0.27, 0.36))
	OfficeProps.carton(b, WorldBatch.place(Vector3(2.4, 0.0, 0.42), Vector3(0.0, 14.0, 0.0)), Vector3(0.4, 0.3, 0.34))
	for ball: int in 4:
		OfficeProps.paper_ball(b, Vector3(-0.55 + float(ball) * 0.12, 0.0, 3.25 + sin(float(ball) * 2.2) * 0.14), 0.047 + 0.006 * float(ball % 2))
	b.node(piece)
	_text(piece, "desk stuff", WorldBatch.place(Vector3(-0.95, 0.0, 3.0), Vector3(0.0, 22.0, 0.0)) * WorldBatch.place(Vector3(0.07, 0.17, 0.1812), Vector3(0.0, 0.0, 3.0)), 0.0006, Color(0.03, 0.03, 0.04))


## The chair of the dentist, and the poster that nobody took down.
func _make_dentist(piece: Node3D) -> void:
	var b: WorldBatch = WorldBatch.new()
	OfficeProps.dentist_chair(b, WorldBatch.place(OfficeLayout.DENTIST_AT, Vector3(0.0, OfficeLayout.DENTIST_TURN, 0.0)))
	# The poster: it is loose at one corner.
	var at: Transform3D = WorldBatch.place(Vector3(1.72, 1.62, 0.004), Vector3(0.0, 0.0, -1.5))
	b.add(WorldProps.paper_sheet(Vector2(0.42, 0.58)), OfficeProps.paper(), at)
	for corner: Vector2 in [Vector2(-0.19, 0.275), Vector2(0.19, 0.275), Vector2(-0.19, -0.275)]:
		OfficeProps.sheet(b, Vector2(0.07, 0.022), WorldMats.masking_tape(), at * WorldBatch.place(Vector3(corner.x, corner.y, 0.0012), Vector3(0.0, 0.0, 40.0 * signf(corner.x * corner.y))))
	b.node(piece)
	_text(piece, "FLOSS.", at * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.13, 0.0012)), 0.0014, Color(0.07, 0.22, 0.2))
	_text(piece, "we can tell", at * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.03, 0.0012)), 0.00075, Color(0.12, 0.12, 0.12))
	_text(piece, "Dr. Amsel", at * Transform3D(Basis.IDENTITY, Vector3(0.05, -0.2, 0.0012)), 0.0005, Color(0.12, 0.12, 0.12))


## The things of a room where people work: tools, spare parts, coffee, and cords.
func _make_work(piece: Node3D) -> void:
	var b: WorldBatch = WorldBatch.new()
	var bench: AABB = OfficeLayout.bench_box()
	var wall: float = OfficeLayout.ROOM.end.x
	# The spare parts on the shelf.
	var z: float = bench.position.z + 0.2
	for index: int in 6:
		var size: Vector3 = [Vector3(0.26, 0.12, 0.2), Vector3(0.3, 0.2, 0.24), Vector3(0.24, 0.09, 0.22), Vector3(0.3, 0.17, 0.2), Vector3(0.22, 0.24, 0.2), Vector3(0.3, 0.1, 0.22)][index]
		OfficeProps.carton(b, WorldBatch.place(Vector3(wall - 0.17, 1.873, z), Vector3(0.0, -90.0 + float((index * 7) % 5) * 3.0 - 6.0, 0.0)), size)
		if index == 2:
			OfficeProps.carton(b, WorldBatch.place(Vector3(wall - 0.16, 1.965, z + 0.01), Vector3(0.0, -84.0, 0.0)), Vector3(0.22, 0.08, 0.2))
		z += size.x + 0.055
	OfficeProps.carton(b, WorldBatch.place(Vector3(bench.get_center().x + 0.04, 0.258, bench.position.z + 0.45), Vector3(0.0, -86.0, 0.0)), Vector3(0.46, 0.3, 0.42))
	OfficeProps.carton(b, WorldBatch.place(Vector3(bench.get_center().x + 0.02, 0.258, bench.end.z - 0.55), Vector3(0.0, -93.0, 0.0)), Vector3(0.4, 0.24, 0.36), 0.9)
	WorldProps.mug(b, WorldBatch.place(Vector3(bench.end.x - 0.12, bench.end.y, bench.position.z + 0.1), Vector3(0.0, 130.0, 0.0)))
	# The coffee machine stands on the desk of the player, at the wall.
	var base: Transform3D = OfficeLayout.desk_place(0)
	WorldProps.coffee_machine(b, base * WorldBatch.place(Vector3(0.55, OfficeLayout.DESK.y, -0.16), Vector3(0.0, -12.0, 0.0)), _lamp("coffee", Color(1.0, 0.4, 0.15), 3.0))
	# Two papers did not hit the bin.
	OfficeProps.paper_ball(b, Vector3(-2.62, 0.0, 2.68), 0.052)
	OfficeProps.paper_ball(b, Vector3(-2.35, 0.0, 2.42), 0.046)
	var at: Transform3D = WorldBatch.place(Vector3(1.5, 1.155, 0.004), Vector3(0.0, 0.0, 1.2))
	b.add(WorldProps.paper_sheet(Vector2(0.21, 0.297)), OfficeProps.paper(), at)
	OfficeProps.sheet(b, Vector2(0.06, 0.02), WorldMats.masking_tape(), at * WorldBatch.place(Vector3(0.0, 0.145, 0.0012), Vector3(0.0, 0.0, 3.0)))
	b.node(piece)
	_text(piece, "close the\nwindow!\nthe racks\npay for that", at * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.005, 0.0014)), 0.0004, Color(0.06, 0.06, 0.1))
	var tools: Vector3 = Vector3(wall - 0.05, 1.5, bench.get_center().z)
	_model("cross_pein_hammer", tools + Vector3(0.0, 0.03, -0.78), Vector3(0.0, -90.0, 3.0), piece)
	_model("pipe_wrench", tools + Vector3(0.0, 0.03, -0.56), Vector3(0.0, -90.0, -2.0), piece)
	_model("ratchet_wrench", tools + Vector3(0.0, 0.0, -0.36), Vector3(0.0, -90.0, 0.0), piece)
	_model("flathead_screwdriver", tools + Vector3(0.0, -0.04, -0.2), Vector3(180.0, -90.0, 0.0), piece)
	_model("flathead_screwdriver", tools + Vector3(0.0, -0.03, -0.12), Vector3(180.0, -90.0, 2.0), piece)
	_model("handsaw_wood", tools + Vector3(0.0, 0.05, 0.55), Vector3(0.0, 0.0, 0.0), piece)


func _make_rack(piece: Node3D, rack: int) -> void:
	var it: RackState = _state.racks[rack]
	var frame: MeshInstance3D = MeshInstance3D.new()
	frame.mesh = OfficeProps.rack_frame()
	frame.position = Vector3(OfficeLayout.RACK_X[rack], 0.0, OfficeLayout.RACK_FRONT)
	piece.add_child(frame)
	var runs: bool = rack_runs(rack)
	var b: WorldBatch = WorldBatch.new()
	var used: int = 0
	var highest: float = 0.0
	for place: int in OfficeLayout.PC_PLACES:
		if it.pcs[place] != null:
			used = place + 1
			highest = OfficeLayout.pc_box(rack, place).end.y
			OfficeProps.rack_cable(b, rack, place)
	var glow: String = "green" if runs else "none"
	OfficeProps.switch_box(b, OfficeLayout.unit_place(rack, OfficeLayout.SWITCH_UNIT), it.switch_level, used, _led(glow), _led("none"))
	if used > 0:
		OfficeProps.cable_ties(b, rack, 1.5)
	if it.has_ups:
		OfficeProps.ups(b, OfficeLayout.unit_place(rack, OfficeLayout.UPS_UNIT), _led("display"), _led("none"), it.ups_bars() if it.breaker_on else 0)
	OfficeProps.sheet(b, Vector2(0.56, 0.8), WorldMats.dust(), OfficeProps.lies(Vector3(OfficeLayout.RACK_X[rack], OfficeLayout.RACK.y + 0.0025, OfficeLayout.RACK_FRONT - OfficeLayout.RACK.z / 2.0)))
	# The letter of the rack on a piece of tape.
	var tape: Transform3D = WorldBatch.place(Vector3(OfficeLayout.RACK_X[rack] - 0.2, OfficeLayout.RACK.y - 0.029, OfficeLayout.RACK_FRONT - 0.0036), Vector3(0.0, 0.0, [1.5, -2.0, 0.8][rack]))
	OfficeProps.sheet(b, Vector2(0.09, 0.034), WorldMats.masking_tape(), tape)
	b.node(piece)
	_text(piece, "rack %s" % ["A", "B", "C"][rack], tape * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0009)), 0.00024)
	# A free place in a rack with PCs has a plate. An empty rack is open.
	for place: int in (OfficeLayout.PC_PLACES if used > 0 else 0):
		if it.pcs[place] == null:
			var plate: MeshInstance3D = MeshInstance3D.new()
			plate.mesh = OfficeProps.blank_plate()
			plate.transform = OfficeLayout.pc_place(rack, place)
			piece.add_child(plate)


## One PC in its rack: the front of its case, and the box behind it.
func _make_pc(piece: Node3D, rack: int, place: int) -> void:
	var pc: RackPc = _state.racks[rack].pcs[place]
	piece.transform = OfficeLayout.pc_front(rack, place)
	var body: MeshInstance3D = MeshInstance3D.new()
	body.mesh = OfficeProps.pc_body(pc.box.num("depth_mm") / 1000.0, RackModel.high(pc.box))
	piece.add_child(body)
	var light: RackModel.Light = shown_light(rack, place)
	var front: MeshInstance3D = MeshInstance3D.new()
	front.mesh = RackModel.front_mesh(pc.box, light, pc.name)
	piece.add_child(front)
	for surface: int in front.mesh.get_surface_count():
		var lamp: StandardMaterial3D = front.mesh.surface_get_material(surface) as StandardMaterial3D
		if lamp == null or not lamp.has_meta("energy") or float(lamp.get_meta("energy")) <= 0.0:
			continue
		# The lights of the case always burn. The room needs them in one of its layers only.
		front.set_surface_override_material(surface, _led_of(lamp))
		var points: PackedVector3Array = front.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		var at: AABB = AABB(points[0], Vector3.ZERO)
		for point: Vector3 in points:
			at = at.expand(point)
		var is_bad: bool = light == RackModel.Light.BAD
		_bloom("power", Transform3D(Basis.IDENTITY, at.get_center() + Vector3(0.0, 0.0, 0.004)), lamp.emission * (0.7 if is_bad else 0.3),
				Vector2(0.11, 0.11) if is_bad else Vector2(0.05, 0.05), null, piece)
	if pc.name.is_empty():
		return
	# The label of the case is too small to read from here, so the player also put a tape below the first fan.
	var tape: Transform3D = WorldBatch.place(Vector3(-0.143, -0.0725, 0.0036), Vector3(0.0, 0.0, (GaragePlan.chance(rack * 6 + place, 4) - 0.5) * 3.0))
	var b: WorldBatch = WorldBatch.new()
	OfficeProps.sheet(b, Vector2(0.104, 0.026), WorldMats.masking_tape(), tape)
	b.node(piece, false)
	var wide: float = ArtFonts.hand().get_string_size(pc.name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 96).x
	_text(piece, pc.name, tape * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0009)), minf(0.00026, 0.09 / maxf(wide, 1.0)))


## A desk for another person. A used one has a computer, a lamp, a mug, and a jacket on the chair.
func _make_desk(piece: Node3D, desk: int) -> void:
	var b: WorldBatch = WorldBatch.new()
	var base: Transform3D = OfficeLayout.desk_place(desk)
	var top: float = OfficeLayout.DESK.y
	OfficeProps.desk(b, base, -0.42 if desk == 1 else 0.42)
	WorldProps.chair(b, OfficeLayout.seat_place(desk))
	if _state.desks[desk - 1] == Desk.USED:
		_computer(piece, OfficeLayout.monitor_place(desk))
		OfficeProps.jacket(b, OfficeLayout.seat_place(desk), Color(0.25, 0.21, 0.16) if desk == 1 else Color(0.14, 0.17, 0.24))
		WorldProps.mug(b, base * WorldBatch.place(Vector3(-0.3, top, 0.2), Vector3(0.0, 70.0, 0.0)))
		OfficeProps.papers(b, base * WorldBatch.place(Vector3(-0.36, top, 0.02), Vector3(0.0, -12.0, 0.0)), 7)
		if desk == 1:
			WorldProps.plant(b, base * Transform3D(Basis.IDENTITY, Vector3(0.52, top, -0.2)))
		# The clamp of the lamp holds the end of the desk that has free air next to it.
		var side: float = -1.0 if desk == 1 else 1.0
		var lamp: Node3D = _desk_lamp(piece, base * Vector3(side * 0.688, top, 0.0 if desk == 1 else -0.12), OfficeLayout.DESK_TURN[desk] + side * 90.0, 0.8)
		var head: Vector3 = lamp.transform * Vector3(0.0, 0.72, -0.22)
		_spot("power", head, head + base.basis * Vector3(-0.25 * side, -1.0, 0.1), WARM, 2.4, 58.0, 2.0, 0.05, piece)
		_bloom("power", Transform3D(Basis.IDENTITY, head), WARM * 0.7, Vector2(0.5, 0.5), null, piece)
	b.node(piece)


func _make_cooling(piece: Node3D, rack: int) -> void:
	var b: WorldBatch = WorldBatch.new()
	OfficeProps.cooler(b, Transform3D(Basis.IDENTITY, Vector3(OfficeLayout.COOLER_X[rack], OfficeLayout.COOLER_Y, 0.0)), _lamp("cooler", Color(0.35, 1.0, 0.5), 3.0))
	b.node(piece)


# ------------------------------------------------------------------- the lights

func _make_lights() -> void:
	# The panels of the ceiling are wide, so their light has no hard edge on the walls.
	for column: int in OfficeLayout.LAMP_COLUMNS:
		for row: int in OfficeLayout.LAMP_ROWS:
			var is_old: bool = column == 3 and row == 6
			var at: Vector3 = OfficeLayout.panel_at(column, row) - Vector3(0.0, 0.012, 0.0)
			var light: AreaLight3D = AreaLight3D.new()
			light.area_size = Vector2(0.55, 0.55)
			light.area_range = 8.0
			light.set_meta("soft", 0.0)
			light.shadow_blur = 0.6
			light.light_specular = 0.6
			light.light_volumetric_fog_energy = 0.4
			light.shadow_normal_bias = 2.5
			_light("power", light, at, Color(1.0, 0.92, 0.78) if is_old else COLD, 1.0 if is_old else 3.6, true, self)
			light.look_at_from_position(at, at + Vector3.DOWN, Vector3.BACK)
	# The light that the floor and the walls give back.
	for at: Vector3 in [Vector3(-1.2, 0.7, 2.4), Vector3(1.3, 0.7, 4.0)]:
		_omni("power", at, Color(0.95, 0.95, 0.9), 1.1, 7.0, false, 0.1, self).light_specular = 0.0
	var w: Rect2 = OfficeLayout.WINDOW
	var inside: Vector3 = Vector3(w.get_center().x, w.get_center().y - 0.1, 0.45)
	_sun("day", Vector3(0.42, -0.62, 0.72), Color(1.0, 0.9, 0.74), 7.0, 0.6)
	_omni("day", inside, Color(0.75, 0.85, 1.0), 1.7, 8.0, true, 0.45, self).light_specular = 0.0
	_omni("day", Vector3(0.0, 2.2, 4.2), Color(0.8, 0.86, 0.95), 0.8, 9.0, false, 0.1, self).light_specular = 0.1
	_sun("dusk", Vector3(0.62, -0.3, 0.6), Color(1.0, 0.52, 0.22), 4.5, 0.8)
	_omni("dusk", inside, Color(1.0, 0.7, 0.55), 0.6, 7.0, true, 0.45, self).light_specular = 0.0
	_omni("dusk", Vector3(0.0, 2.2, 4.2), Color(0.7, 0.55, 0.6), 0.2, 9.0, false, 0.1, self).light_specular = 0.1
	# At night, a lamp of the street shines through the blinds.
	var street: SpotLight3D = _spot("night", Vector3(-5.2, 3.3, -4.2), Vector3(-1.2, 1.0, 1.2), Color(1.0, 0.62, 0.28), 6.0, 24.0, 14.0, 0.05, self)
	street.light_cull_mask = 0xFFFFF & ~STREET_LAYER
	_omni("night", inside, Color(0.42, 0.52, 0.9), 0.3, 7.0, true, 0.5, self).light_specular = 0.0
	# The other house has a light of its own in each layer.
	for part: Array in [["day", Color(0.95, 0.95, 1.0), 1.5], ["dusk", Color(1.0, 0.6, 0.4), 0.4], ["night", Color(0.9, 0.62, 0.4), 0.05]]:
		var far: DirectionalLight3D = DirectionalLight3D.new()
		_light(part[0], far, Vector3.ZERO, part[1], part[2], false, self)
		far.look_at_from_position(Vector3.ZERO, Vector3(-0.35, -0.7, -0.6), Vector3.UP)
		far.light_cull_mask = STREET_LAYER
		far.light_volumetric_fog_energy = 0.0
		far.light_specular = 0.2


# ------------------------------------------------------------------- the views and the layers


func has_view(view: String) -> bool:
	var rack: int = OfficeLayout.rack_of(view)
	return STILLS.has(view) and rack < _state.racks.size()


func view_key(_view: String) -> String:
	return ""


func view_eye(view: String, _near: int = -1) -> Transform3D:
	return OfficeLayout.view(view, view_aspect)


func view_fov(view: String, _near: int = -1) -> float:
	return OfficeLayout.view_fov(view, view_aspect)


## The areas that the player clicks in a view with this size, in pixels, by the name of the place to go to. The
## view of the office has the names of `OfficeLayout.SPOTS`, without a rack that is not there. The view of a
## rack has `office/<machine id>` for each of its PCs.
func areas(view: String, size: Vector2) -> Dictionary[String, Rect2]:
	var out: Dictionary[String, Rect2] = {}
	if view == "office":
		for name: String in OfficeLayout.SPOTS:
			if OfficeLayout.rack_of(name) < _state.racks.size():
				out[name] = OfficeLayout.spot_rect(name, size)
	var rack: int = OfficeLayout.rack_of(view)
	if rack >= 0 and has_view(view):
		for place: int in OfficeLayout.PC_PLACES:
			var pc: RackPc = _state.racks[rack].pcs[place]
			if pc != null:
				out["office/%d" % pc.id] = OfficeLayout.cell_rect(rack, place, size)
	return out


## The name of the area at a point, or an empty text.
func area_at(view: String, point: Vector2, size: Vector2) -> String:
	var found: Dictionary[String, Rect2] = areas(view, size)
	for name: String in found:
		if found[name].has_point(point):
			return name
	return ""


## The view of the rack that has the PC with this machine id, or an empty text.
func view_of(machine_id: int) -> String:
	for rack: int in _state.racks.size():
		for pc: RackPc in _state.racks[rack].pcs:
			if pc != null and pc.id == machine_id:
				return "rack_%d" % (rack + 1)
	return ""


# ------------------------------------------------------------------- the reflection
