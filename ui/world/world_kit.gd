class_name WorldKit
extends RefCounted
## The shapes that the 3D scenes build themselves: boxes with round edges, tubes, bodies
## from sections, fan frames, and fan blades. All functions are static. A shape has its
## UV in meters, so one material has the same grain on each object.

## The name of the data of a mesh that holds a copy of its points. See `finish`.
const POINTS: StringName = &"points"

static var _boxes: Dictionary[String, ArrayMesh] = {}
static var _rods: Dictionary[String, ArrayMesh] = {}


## A copy of the points of one shape, in the memory of the program. It is a mesh that
## no scene draws: `SurfaceTool.append_from` reads it as it reads each mesh.
class Points extends Mesh:
	var arrays: Array = []


	func _get_surface_count() -> int:
		return 1


	func _surface_get_array_len(_surface: int) -> int:
		return (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()


	func _surface_get_array_index_len(_surface: int) -> int:
		return 0


	func _surface_get_arrays(_surface: int) -> Array:
		return arrays


	func _surface_get_blend_shape_arrays(_surface: int) -> Array[Array]:
		return []


	func _surface_get_lods(_surface: int) -> Dictionary:
		return {}


	func _surface_get_format(_surface: int) -> int:
		return Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_TEX_UV


	func _surface_get_primitive_type(_surface: int) -> int:
		return Mesh.PRIMITIVE_TRIANGLES


## Makes the mesh of a shape. The mesh keeps a copy of its points, and `source` gives it.
## A batch joins many shapes. With no copy, it asks the graphics card for the points of
## each shape again, and one answer needs 0.4 ms.
static func finish(st: SurfaceTool, with_tangents: bool = true) -> ArrayMesh:
	if with_tangents:
		st.generate_tangents()
	var copy: Points = Points.new()
	copy.arrays = st.commit_to_arrays()
	var made: ArrayMesh = ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, copy.arrays)
	made.set_meta(POINTS, copy)
	return made


## The mesh from which a batch reads the points of a shape: the copy, if the shape has one.
static func source(mesh: Mesh) -> Mesh:
	return mesh.get_meta(POINTS, mesh)


## Adds one triangle that faces the side of its normals.
static func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var face: Vector3 = na + nb + nc
	var axis: Vector3 = face.normalized().abs()
	# The place in a material comes from the two axes that the face does not look along.
	var plane: int = 0 if axis.x > axis.y and axis.x > axis.z else (1 if axis.y > axis.z else 2)
	_point(st, a, na, plane)
	if (b - a).cross(c - a).dot(face) > 0.0:
		_point(st, c, nc, plane)
		_point(st, b, nb, plane)
	else:
		_point(st, b, nb, plane)
		_point(st, c, nc, plane)


static func _point(st: SurfaceTool, point: Vector3, normal: Vector3, plane: int) -> void:
	st.set_normal(normal.normalized())
	if plane == 0:
		st.set_uv(Vector2(point.z, -point.y))
	elif plane == 1:
		st.set_uv(Vector2(point.x, point.z))
	else:
		st.set_uv(Vector2(point.x, -point.y))
	st.add_vertex(point)


static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3) -> void:
	tri(st, a, b, c, na, nb, nc)
	tri(st, a, c, d, na, nc, nd)


static func _corner(h: Vector3, r: float, face: int, s: Vector3) -> Vector3:
	var p: Vector3 = Vector3(s.x * (h.x - r), s.y * (h.y - r), s.z * (h.z - r))
	p[face] = s[face] * h[face]
	return p


## A box with round edges. `r` is the radius of an edge. With 0, the edges are sharp.
static func bevel_box(size: Vector3, r: float = 0.002) -> ArrayMesh:
	var key: String = "%.4f %.4f %.4f %.4f" % [size.x, size.y, size.z, r]
	if _boxes.has(key):
		return _boxes[key]
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h: Vector3 = size / 2.0
	r = minf(r, minf(h.x, minf(h.y, h.z)) * 0.9)
	var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	for face: int in 3:
		var u: int = (face + 1) % 3
		var v: int = (face + 2) % 3
		for side: float in [-1.0, 1.0]:
			var n: Vector3 = axes[face] * side
			var corners: Array[Vector3] = []
			for uv: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]:
				var s: Vector3 = Vector3.ZERO
				s[face] = side
				s[u] = uv.x
				s[v] = uv.y
				corners.append(_corner(h, r, face, s))
			quad(st, corners[0], corners[1], corners[2], corners[3], n, n, n, n)
	if r > 0.0:
		for face: int in 3:
			var other: int = (face + 1) % 3
			var along: int = (face + 2) % 3
			for sa: float in [-1.0, 1.0]:
				for sb: float in [-1.0, 1.0]:
					var na: Vector3 = axes[face] * sa
					var nb: Vector3 = axes[other] * sb
					var p: Array[Vector3] = []
					for end: float in [-1.0, 1.0]:
						var s: Vector3 = Vector3.ZERO
						s[face] = sa
						s[other] = sb
						s[along] = end
						p.append(_corner(h, r, face, s))
						p.append(_corner(h, r, other, s))
					quad(st, p[0], p[1], p[3], p[2], na, nb, nb, na)
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					var s: Vector3 = Vector3(sx, sy, sz)
					tri(st, _corner(h, r, 0, s), _corner(h, r, 1, s), _corner(h, r, 2, s),
							axes[0] * sx, axes[1] * sy, axes[2] * sz)
	var made: ArrayMesh = finish(st)
	_boxes[key] = made
	return made


## A row of equal boxes, as the plates of a cooler or the contacts of a card. The middle
## of the first box is at the origin, and each next box is `step` further. A batch joins
## one row much faster than it joins each box.
static func box_row(size: Vector3, count: int, step: Vector3, r: float = 0.0) -> ArrayMesh:
	var key: String = "row %.4f %.4f %.4f %.4f %d %.5f %.5f %.5f" % [size.x, size.y, size.z, r, count, step.x, step.y, step.z]
	if _boxes.has(key):
		return _boxes[key]
	var box: Mesh = source(bevel_box(size, r))
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in count:
		st.append_from(box, 0, Transform3D(Basis.IDENTITY, step * float(index)))
	_boxes[key] = finish(st, false)
	return _boxes[key]


## A tube along some points. The curve is smooth.
static func tube(points: PackedVector3Array, radius: float, sides: int = 8, step: float = 0.01, rib: float = 0.0) -> ArrayMesh:
	var curve: Curve3D = Curve3D.new()
	for index: int in points.size():
		var before: Vector3 = points[maxi(index - 1, 0)]
		var after: Vector3 = points[mini(index + 1, points.size() - 1)]
		var way: Vector3 = (after - before) * 0.25
		curve.add_point(points[index], -way, way)
	curve.bake_interval = step
	var path: PackedVector3Array = curve.get_baked_points()
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	var up: Vector3 = Vector3.UP
	for index: int in path.size():
		var way: Vector3 = (path[mini(index + 1, path.size() - 1)] - path[maxi(index - 1, 0)]).normalized()
		if absf(way.dot(up)) > 0.95:
			up = Vector3.RIGHT if absf(way.dot(Vector3.RIGHT)) < 0.9 else Vector3.BACK
		var side: Vector3 = way.cross(up).normalized()
		up = side.cross(way).normalized()
		var ring: PackedVector3Array = PackedVector3Array()
		var ring_n: PackedVector3Array = PackedVector3Array()
		for k: int in sides:
			var a: float = TAU * float(k) / float(sides)
			var n: Vector3 = side * cos(a) + up * sin(a)
			# A hose has ribs: each second ring is wider.
			ring.append(path[index] + n * radius * (1.0 + (rib if index % 2 == 0 else 0.0)))
			ring_n.append(n)
		rings.append(ring)
		normals.append(ring_n)
	for index: int in rings.size() - 1:
		for k: int in sides:
			var j: int = (k + 1) % sides
			quad(st, rings[index][k], rings[index][j], rings[index + 1][j], rings[index + 1][k],
					normals[index][k], normals[index][j], normals[index + 1][j], normals[index + 1][k])
	return finish(st)


## The points of a rectangle with round corners, around the Z axis.
static func round_rect(size: Vector2, r: float, steps: int = 5) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	r = minf(r, minf(size.x, size.y) / 2.0 - 0.0001)
	var h: Vector2 = size / 2.0 - Vector2(r, r)
	for corner: int in 4:
		var middle: Vector2 = Vector2(h.x if corner == 0 or corner == 3 else -h.x, h.y if corner < 2 else -h.y)
		for step: int in steps + 1:
			var a: float = PI / 2.0 * (float(corner) + float(step) / float(steps))
			points.append(middle + Vector2.from_angle(a) * r)
	return points


## A body from sections along the Z axis. Each section is a rectangle with round corners:
## x and y are its size, z is its place, and `radii` has the radius of its corners. The
## first and the last section are closed.
static func loft(sections: Array[Vector3], radii: PackedFloat32Array, offsets: PackedVector2Array = PackedVector2Array()) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for index: int in sections.size():
		var flat: PackedVector2Array = round_rect(Vector2(sections[index].x, sections[index].y), radii[index])
		var move: Vector2 = offsets[index] if index < offsets.size() else Vector2.ZERO
		var ring: PackedVector3Array = PackedVector3Array()
		for point: Vector2 in flat:
			ring.append(Vector3(point.x + move.x, point.y + move.y, sections[index].z))
		rings.append(ring)
	var count: int = rings[0].size()
	for index: int in rings.size() - 1:
		# The normals are smooth around the body, and each part between two sections is flat
		# along the body.
		var normals: PackedVector3Array = PackedVector3Array()
		for k: int in count:
			var around: Vector3 = rings[index][(k + 1) % count] - rings[index][(k + count - 1) % count]
			var along: Vector3 = rings[index + 1][k] - rings[index][k]
			var n: Vector3 = around.cross(along).normalized()
			var middle: Vector3 = Vector3(0.0, 0.0, rings[index][k].z)
			normals.append(n if n.dot(rings[index][k] - middle) >= 0.0 else -n)
		for k: int in count:
			var j: int = (k + 1) % count
			quad(st, rings[index][k], rings[index][j], rings[index + 1][j], rings[index + 1][k],
					normals[k], normals[j], normals[j], normals[k])
	for end: int in [0, rings.size() - 1]:
		var n: Vector3 = Vector3(0.0, 0.0, -1.0 if end == 0 else 1.0)
		var middle: Vector3 = Vector3.ZERO
		for point: Vector3 in rings[end]:
			middle += point / float(count)
		for k: int in count:
			tri(st, middle, rings[end][k], rings[end][(k + 1) % count], n, n, n)
	return finish(st)


## A body of turn around the Y axis. Each point of the profile is a radius (x) and a height (y).
static func lathe(profile: PackedVector2Array, sides: int = 32) -> ArrayMesh:
	var key: String = "lathe %d %s" % [sides, profile]
	if _boxes.has(key):
		return _boxes[key]
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in profile.size() - 1:
		var a: Vector2 = profile[index]
		var b: Vector2 = profile[index + 1]
		var slope: Vector2 = (b - a).orthogonal().normalized()
		if slope.x < 0.0 and a.x + b.x > 0.0001 and (b - a).y > 0.0:
			slope = -slope
		for k: int in sides:
			var a0: float = TAU * float(k) / float(sides)
			var a1: float = TAU * float(k + 1) / float(sides)
			var d0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
			var d1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
			var n0: Vector3 = d0 * slope.x + Vector3.UP * slope.y
			var n1: Vector3 = d1 * slope.x + Vector3.UP * slope.y
			quad(st, d0 * a.x + Vector3.UP * a.y, d1 * a.x + Vector3.UP * a.y,
					d1 * b.x + Vector3.UP * b.y, d0 * b.x + Vector3.UP * b.y, n0, n1, n1, n0)
	_boxes[key] = finish(st)
	return _boxes[key]


## The frame of a fan: a square plate with a round hole. The axis of the fan is Z.
static func fan_frame(side: float, depth: float, hole: float) -> ArrayMesh:
	var key: String = "frame %.4f %.4f %.4f" % [side, depth, hole]
	if _boxes.has(key):
		return _boxes[key]
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: float = side / 2.0
	var steps: int = 40
	var back: Vector3 = Vector3(0.0, 0.0, -depth / 2.0)
	var front: Vector3 = Vector3(0.0, 0.0, depth / 2.0)
	for index: int in steps:
		var a0: float = TAU * float(index) / float(steps)
		var a1: float = TAU * float(index + 1) / float(steps)
		var d0: Vector3 = Vector3(cos(a0), sin(a0), 0.0)
		var d1: Vector3 = Vector3(cos(a1), sin(a1), 0.0)
		var s0: Vector3 = d0 / maxf(absf(d0.x), absf(d0.y)) * half
		var s1: Vector3 = d1 / maxf(absf(d1.x), absf(d1.y)) * half
		for off: Vector3 in [back, front]:
			var n: Vector3 = Vector3(0.0, 0.0, signf(off.z))
			quad(st, d0 * hole + off, d1 * hole + off, s1 + off, s0 + off, n, n, n, n)
		quad(st, d0 * hole + back, d1 * hole + back, d1 * hole + front, d0 * hole + front, -d0, -d1, -d1, -d0)
		var mid: Vector3 = (s0 + s1) / 2.0
		var out: Vector3 = Vector3(signf(mid.x), 0.0, 0.0) if absf(mid.x) > absf(mid.y) else Vector3(0.0, signf(mid.y), 0.0)
		quad(st, s0 + back, s1 + back, s1 + front, s0 + front, out, out, out, out)
	_boxes[key] = finish(st)
	return _boxes[key]


## The blades of a fan around the Z axis.
static func fan_blades(count: int, inner: float, outer: float, pitch: float) -> ArrayMesh:
	var key: String = "blades %d %.4f %.4f %.4f" % [count, inner, outer, pitch]
	if _boxes.has(key):
		return _boxes[key]
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: int = 4
	for blade: int in count:
		var base: float = TAU * float(blade) / float(count)
		var lead: PackedVector3Array = PackedVector3Array()
		var trail: PackedVector3Array = PackedVector3Array()
		for row: int in rows + 1:
			var t: float = float(row) / float(rows)
			var r: float = lerpf(inner, outer, t)
			var mid: float = base + t * 0.55
			var wide: float = lerpf(0.30, 0.36, t) * TAU / float(count) * 1.25
			lead.append(Vector3(cos(mid + wide) * r, sin(mid + wide) * r, pitch))
			trail.append(Vector3(cos(mid - wide) * r, sin(mid - wide) * r, -pitch))
		for row: int in rows:
			var n: Vector3 = (trail[row] - lead[row]).cross(lead[row + 1] - lead[row]).normalized()
			if n.z < 0.0:
				n = -n
			quad(st, lead[row], trail[row], trail[row + 1], lead[row + 1], n, n, n, n)
	_boxes[key] = finish(st)
	return _boxes[key]


## The flat shape of the blades of a fan, for a 2D picture: one triangle list around (0, 0).
static func blade_shape(count: int, inner: float, outer: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for blade: int in count:
		var base: float = TAU * float(blade) / float(count)
		var wide: float = TAU / float(count) * 0.36
		var a: Vector2 = Vector2.from_angle(base - wide * 0.8) * inner
		var b: Vector2 = Vector2.from_angle(base + wide * 0.8) * inner
		var c: Vector2 = Vector2.from_angle(base + 0.5 + wide) * outer
		var d: Vector2 = Vector2.from_angle(base + 0.5 - wide) * outer
		points.append_array([a, b, c, a, c, d])
	return points


## A sheet that is a little round, as the glass of a tube monitor. It looks to +Z.
static func round_sheet(size: Vector2, bulge: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps: int = 8
	var points: Array[Vector3] = []
	for row: int in steps + 1:
		for column: int in steps + 1:
			var u: float = float(column) / float(steps)
			var v: float = float(row) / float(steps)
			var p: Vector2 = Vector2(u - 0.5, v - 0.5) * 2.0
			points.append(Vector3((u - 0.5) * size.x, (0.5 - v) * size.y, bulge * (1.0 - 0.5 * (p.x * p.x + p.y * p.y))))
	for row: int in steps:
		for column: int in steps:
			var i: int = row * (steps + 1) + column
			for index: int in [i, i + 1, i + steps + 1, i + 1, i + steps + 2, i + steps + 1]:
				var p: Vector3 = points[index]
				st.set_normal(Vector3(p.x * 0.3, p.y * 0.3, 1.0).normalized())
				st.set_uv(Vector2(p.x / size.x + 0.5, 0.5 - p.y / size.y))
				st.add_vertex(p)
	return finish(st)


## A rod along the Y axis. It has no index list, as all shapes of this file, so that a
## batch can join it with them. Its places in a material go one time around the rod, as
## those of a cylinder of the engine. A cylinder of the engine gives its points only
## through the graphics card, and that needs more than one millisecond.
static func rod(radius: float, height: float, sides: int = 16) -> ArrayMesh:
	var key: String = "%.4f %.4f %d" % [radius, height, sides]
	if not _rods.has(key):
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var top: Vector3 = Vector3.UP * height / 2.0
		for side: int in sides:
			var u0: float = float(side) / float(sides)
			var u1: float = float(side + 1) / float(sides)
			var d0: Vector3 = Vector3(sin(u0 * TAU), 0.0, cos(u0 * TAU))
			var d1: Vector3 = Vector3(sin(u1 * TAU), 0.0, cos(u1 * TAU))
			_rod_tri(st, [d0 * radius + top, d1 * radius + top, d1 * radius - top], [d0, d1, d1], [Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.5)])
			_rod_tri(st, [d0 * radius + top, d1 * radius - top, d0 * radius - top], [d0, d1, d0], [Vector2(u0, 0.0), Vector2(u1, 0.5), Vector2(u0, 0.5)])
			for end: float in [1.0, -1.0]:
				var normal: Vector3 = Vector3.UP * end
				var middle: Vector2 = Vector2(0.25 if end > 0.0 else 0.75, 0.75)
				_rod_tri(st, [top * end, d0 * radius + top * end, d1 * radius + top * end], [normal, normal, normal],
						[middle, middle + Vector2(d0.x, d0.z) * 0.25, middle + Vector2(d1.x, d1.z) * 0.25])
		_rods[key] = finish(st)
	return _rods[key]


## Adds one triangle of a rod, with its places in a material. It faces the side of its normals.
static func _rod_tri(st: SurfaceTool, points: Array[Vector3], normals: Array[Vector3], places: Array[Vector2]) -> void:
	var order: Array[int] = [0, 1, 2]
	if (points[1] - points[0]).cross(points[2] - points[0]).dot(normals[0] + normals[1] + normals[2]) > 0.0:
		order = [0, 2, 1]
	for index: int in order:
		st.set_normal(normals[index])
		st.set_uv(places[index])
		st.add_vertex(points[index])


## The radius of the round edge of a cover, and of its corners as a person sees them from above.
const COVER_EDGE: float = 0.005
const COVER_CORNER: float = 0.007
## The lip of an opening of a cover, from the flat top to the wall of the opening. Each
## point is a distance from the wall and a depth below the top.
const COVER_LIP: Array[Vector2] = [
	Vector2(0.0042, 0.0), Vector2(0.0038, 0.0006), Vector2(0.0016, 0.0006), Vector2(0.0006, 0.0011), Vector2(0.0, 0.0024),
]


## The cover of a card: a flat top at the height `high` with a round edge, and sides that
## go down to `low`. It has `holes` round openings of the radius `hole` in a row along X,
## each in the middle of its part of the length. An opening has a lip and a wall. `shift`
## moves the openings along X. `steps` is the number of sides of an opening, and a
## cover that is far from the eye needs fewer. `edge` is the radius of the round edge
## of the top, and `corner` the radius of the corners of the flat top. The cover has no bottom.
static func cover(size: Vector2, low: float, high: float, holes: int, hole: float, shift: float = 0.0, steps: int = 64,
		edge: float = COVER_EDGE, corner: float = COVER_CORNER) -> ArrayMesh:
	var key: String = "cover %.4f %.4f %.4f %.4f %d %.4f %.4f %d %.4f %.4f" % [size.x, size.y, low, high, holes, hole, shift, steps, edge, corner]
	if _boxes.has(key):
		return _boxes[key]
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The flat part of the top ends where the round edge starts.
	var flat: Vector2 = size / 2.0 - Vector2(edge, edge)
	var turns: int = 8 if steps >= 48 else 4
	var cells: int = maxi(holes, 1)
	var cell: float = flat.x * 2.0 / float(cells)
	for index: int in cells:
		var from: float = -flat.x + cell * float(index)
		var to: float = from + cell
		var middle: Vector2 = Vector2(clampf((from + to) / 2.0 + shift, from + hole + 0.005, to - hole - 0.005), 0.0)
		# The line around this part of the top: the corners of the cover, and the cuts to the next parts.
		var line: PackedVector2Array = PackedVector2Array()
		for quarter: int in 4:
			var side: Vector2 = [Vector2(1.0, 1.0), Vector2(-1.0, 1.0), Vector2(-1.0, -1.0), Vector2(1.0, -1.0)][quarter]
			var is_end: bool = (side.x > 0.0 and index == cells - 1) or (side.x < 0.0 and index == 0)
			if not is_end:
				line.append(Vector2(to if side.x > 0.0 else from, side.y * flat.y))
				continue
			for turn: int in turns + 1:
				var angle: float = (float(quarter) + float(turn) / float(turns)) * PI / 2.0
				line.append(side * (flat - Vector2(corner, corner)) + Vector2.from_angle(angle) * corner)
		# The ring at the start of the lip, or the middle point of a part with no opening.
		var ring: PackedVector2Array = PackedVector2Array()
		var count: int = steps if holes > 0 else 1
		for step: int in count:
			ring.append(middle + Vector2.from_angle(TAU * float(step) / float(count)) * (hole + COVER_LIP[0].x if holes > 0 else 0.0))
		_fill_between(st, ring, line, middle, high)
		for step: int in line.size():
			var a: Vector2 = line[step]
			var b: Vector2 = line[(step + 1) % line.size()]
			# A cut between two parts of the top has no edge.
			if is_equal_approx(a.x, b.x) and absf(a.x) < flat.x - corner:
				continue
			_cover_edge(st, a, b, flat, low, high, edge, corner)
		if holes == 0:
			continue
		var rings: Array[Vector2] = []
		for point: Vector2 in COVER_LIP:
			rings.append(Vector2(hole + point.x, high - point.y))
		rings.append(Vector2(hole, low))
		for step: int in steps:
			var d0: Vector2 = Vector2.from_angle(TAU * float(step) / float(steps))
			var d1: Vector2 = Vector2.from_angle(TAU * float(step + 1) / float(steps))
			for part: int in rings.size() - 1:
				var a: Vector2 = rings[part]
				var b: Vector2 = rings[part + 1]
				# The normal looks up and to the middle of the opening.
				var slope: Vector2 = Vector2(b.y - a.y, a.x - b.x).normalized()
				var n0: Vector3 = Vector3(d0.x * slope.x, slope.y, d0.y * slope.x)
				var n1: Vector3 = Vector3(d1.x * slope.x, slope.y, d1.y * slope.x)
				quad(st, _flat(middle + d0 * a.x, a.y), _flat(middle + d1 * a.x, a.y), _flat(middle + d1 * b.x, b.y), _flat(middle + d0 * b.x, b.y), n0, n1, n1, n0)
	_boxes[key] = finish(st)
	return _boxes[key]


static func _flat(point: Vector2, y: float) -> Vector3:
	return Vector3(point.x, y, point.y)


## Fills the flat area between an inner ring and an outer line around `middle`, at the
## height `y`. The two go around `middle` in the same direction, the ring starts at the
## angle 0, and the line has no hollow part. They have different numbers of points. A
## ring of one point gives an area with no opening.
static func _fill_between(st: SurfaceTool, ring: PackedVector2Array, line: PackedVector2Array, middle: Vector2, y: float) -> void:
	var inner: int = ring.size()
	var outer: int = line.size()
	var up: Vector3 = Vector3.UP
	if inner == 1:
		for index: int in outer:
			tri(st, _flat(ring[0], y), _flat(line[index], y), _flat(line[(index + 1) % outer], y), up, up, up)
		return
	# The fill starts at the first point of the line, and at the point of the ring that is nearest to it.
	var step: float = TAU / float(inner)
	var base: float = fposmod((line[0] - middle).angle(), TAU)
	var start: int = roundi(base / step) % inner
	var lead: float = float(roundi(base / step)) * step - base
	var i: int = 0
	var j: int = 0
	while i < inner or j < outer:
		var a: Vector2 = ring[(start + i) % inner]
		var next: Vector2 = ring[(start + i + 1) % inner]
		var b: Vector2 = line[j % outer]
		var after: Vector2 = line[(j + 1) % outer]
		# A triangle must not go through the opening. One with two points of the ring needs
		# its point of the line at the outer side of that part of the ring. One with two
		# points of the line needs the new point at the outer side of the ring at `a`.
		var can_turn: bool = i < inner and _is_outside(a, next, b)
		var can_follow: bool = j < outer and (_is_outside(a, next, after) or _is_outside(ring[(start + i + inner - 1) % inner], a, after))
		# The side whose next point has the smaller angle goes on, if it can.
		var after_angle: float = TAU if j + 1 >= outer else fposmod((after - middle).angle() - base, TAU)
		var wants_turn: bool = lead + float(i + 1) * step <= after_angle
		var turns: bool = j >= outer or (i < inner and ((wants_turn and can_turn) or not can_follow))
		if turns:
			tri(st, _flat(a, y), _flat(b, y), _flat(next, y), up, up, up)
			i += 1
		else:
			tri(st, _flat(a, y), _flat(b, y), _flat(after, y), up, up, up)
			j += 1


## True if `point` is at the outer side of the part from `a` to `b` of a ring that goes
## around its middle against the clock.
static func _is_outside(a: Vector2, b: Vector2, point: Vector2) -> bool:
	return (b - a).cross(point - a) < 0.0


## The round edge and the side of a cover, between two points of the line around its top.
static func _cover_edge(st: SurfaceTool, a: Vector2, b: Vector2, flat: Vector2, low: float, high: float, edge: float, corner: float) -> void:
	var out: Array[Vector2] = []
	for point: Vector2 in [a, b]:
		# In a corner, the normal comes from the middle of the corner. On a side, it is the side.
		var over: Vector2 = point.abs() - (flat - Vector2(corner, corner))
		if over.x > 0.000001 and over.y > 0.000001:
			out.append((over * point.sign()).normalized())
		elif over.x > over.y:
			out.append(Vector2(signf(point.x), 0.0))
		else:
			out.append(Vector2(0.0, signf(point.y)))
	var parts: int = 5
	for part: int in parts:
		var a0: float = float(part) / float(parts) * PI / 2.0
		var a1: float = float(part + 1) / float(parts) * PI / 2.0
		var points: Array[Vector3] = []
		var normals: Array[Vector3] = []
		for end: Array in [[0, a0], [1, a0], [1, a1], [0, a1]]:
			var which: int = end[0]
			var angle: float = end[1]
			var base: Vector2 = a if which == 0 else b
			points.append(_flat(base + out[which] * edge * sin(angle), high - edge + edge * cos(angle)))
			normals.append(_flat(out[which] * sin(angle), cos(angle)))
		quad(st, points[0], points[1], points[2], points[3], normals[0], normals[1], normals[2], normals[3])
	var na: Vector3 = _flat(out[0], 0.0)
	var nb: Vector3 = _flat(out[1], 0.0)
	quad(st, _flat(a + out[0] * edge, high - edge), _flat(b + out[1] * edge, high - edge),
			_flat(b + out[1] * edge, low), _flat(a + out[0] * edge, low), na, nb, nb, na)


## A point of the middle sheet of one blade of a rotor. `across` goes from the edge that
## leads (0) to the edge that follows (1), and `along` from the hub (0) to the tip (1).
static func _blade_point(count: int, inner: float, outer: float, rise: float, across: float, along: float) -> Vector3:
	var radius: float = lerpf(inner, outer, along)
	var angle: float = 0.62 * along * along + 0.1 * along + (across - 0.5) * lerpf(0.62, 0.66, along) * TAU / float(count) * 1.3
	# The blade is high at the edge that leads, and it has a small bulge in its middle.
	var height: float = (0.5 - across) * rise * lerpf(1.0, 0.72, along) + 0.0044 * across * (1.0 - across)
	return Vector3(cos(angle) * radius, height, sin(angle) * radius)


## The blades of a fan around the Y axis. Each blade is a bent sheet with a thickness.
## `rise` is the height from the low edge to the high edge of a blade. `steps` is the
## number of parts of a blade in each direction.
static func rotor(count: int, inner: float, outer: float, rise: float, steps: int = 8) -> ArrayMesh:
	var key: String = "rotor %d %.4f %.4f %.4f %d" % [count, inner, outer, rise, steps]
	if _boxes.has(key):
		return _boxes[key]
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: float = 0.0005
	var points: Array[Vector3] = []
	var normals: Array[Vector3] = []
	for i: int in steps + 1:
		for j: int in steps + 1:
			var across: float = float(i) / float(steps)
			var along: float = float(j) / float(steps)
			points.append(_blade_point(count, inner, outer, rise, across, along))
			var n: Vector3 = (_blade_point(count, inner, outer, rise, across + 0.01, along) - _blade_point(count, inner, outer, rise, across - 0.01, along)).cross(
					_blade_point(count, inner, outer, rise, across, along + 0.01) - _blade_point(count, inner, outer, rise, across, along - 0.01)).normalized()
			normals.append(n if n.y > 0.0 else -n)
	for i: int in steps:
		for j: int in steps:
			var at: Array[int] = [i * (steps + 1) + j, (i + 1) * (steps + 1) + j, (i + 1) * (steps + 1) + j + 1, i * (steps + 1) + j + 1]
			var p: Array[Vector3] = []
			var n: Array[Vector3] = []
			for corner: int in at:
				p.append(points[corner])
				n.append(normals[corner])
			quad(st, p[0] + n[0] * half, p[1] + n[1] * half, p[2] + n[2] * half, p[3] + n[3] * half, n[0], n[1], n[2], n[3])
			quad(st, p[0] - n[0] * half, p[1] - n[1] * half, p[2] - n[2] * half, p[3] - n[3] * half, -n[0], -n[1], -n[2], -n[3])
			# The thin faces at the two long edges and at the tip.
			for side: Array in [[i == 0, 0, 3, p[0] - p[1]], [i == steps - 1, 1, 2, p[1] - p[0]], [j == steps - 1, 3, 2, p[3] - p[0]]]:
				if side[0]:
					var out: Vector3 = (side[3] as Vector3).normalized()
					var a: int = side[1]
					var b: int = side[2]
					quad(st, p[a] + n[a] * half, p[b] + n[b] * half, p[b] - n[b] * half, p[a] - n[a] * half, out, out, out, out)
	# All blades are copies of the first one.
	st.generate_tangents()
	var blade: Points = Points.new()
	blade.arrays = st.commit_to_arrays()
	var all: SurfaceTool = SurfaceTool.new()
	all.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in count:
		all.append_from(blade, 0, Transform3D(Basis(Vector3.UP, TAU * float(index) / float(count)), Vector3.ZERO))
	_boxes[key] = finish(all, false)
	return _boxes[key]


## A plate between two round openings that are `gap` apart, from middle to middle. Its
## two long sides are hollow, because each follows an opening of the radius `hole`. The
## top of the plate is at Y = 0, the plate is `deep`, and it goes from `near` to `far`
## along Z. Its long edges have a small slope.
static func waist(gap: float, hole: float, deep: float, near: float, far: float, steps: int = 24) -> ArrayMesh:
	var key: String = "waist %.4f %.4f %.4f %.4f %.4f %d" % [gap, hole, deep, near, far, steps]
	if _boxes.has(key):
		return _boxes[key]
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var slope: float = 0.0003
	var up: Vector3 = Vector3.UP
	var wide: PackedFloat32Array = PackedFloat32Array()
	for step: int in steps + 1:
		var z: float = lerpf(near, far, float(step) / float(steps))
		wide.append(minf(gap / 2.0 - sqrt(maxf(hole * hole - z * z, 0.0)), 0.027))
	for step: int in steps:
		var a: float = lerpf(near, far, float(step) / float(steps))
		var b: float = lerpf(near, far, float(step + 1) / float(steps))
		var wa: float = wide[step]
		var wb: float = wide[step + 1]
		quad(st, Vector3(-wa + slope, 0.0, a), Vector3(wa - slope, 0.0, a), Vector3(wb - slope, 0.0, b), Vector3(-wb + slope, 0.0, b), up, up, up, up)
		for side: float in [-1.0, 1.0]:
			var tilt: Vector3 = Vector3(side, 1.0, 0.0).normalized()
			quad(st, Vector3(side * (wa - slope), 0.0, a), Vector3(side * (wb - slope), 0.0, b), Vector3(side * wb, -slope, b), Vector3(side * wa, -slope, a), tilt, tilt, tilt, tilt)
			var out: Vector3 = Vector3(side, 0.0, 0.0)
			quad(st, Vector3(side * wa, -slope, a), Vector3(side * wb, -slope, b), Vector3(side * wb, -deep, b), Vector3(side * wa, -deep, a), out, out, out, out)
	for end: Array in [[near, 0, -1.0], [far, steps, 1.0]]:
		var z: float = end[0]
		var w: float = wide[end[1]]
		var out: Vector3 = Vector3(0.0, 0.0, end[2])
		quad(st, Vector3(-w, 0.0, z), Vector3(w, 0.0, z), Vector3(w, -deep, z), Vector3(-w, -deep, z), out, out, out, out)
	_boxes[key] = finish(st)
	return _boxes[key]
