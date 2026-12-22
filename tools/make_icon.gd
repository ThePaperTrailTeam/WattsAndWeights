extends SceneTree
## Makes the icon of the app, `assets/icon.png`: a sticky note with tape on a dark wall,
## and on it a weight with a bolt of lightning. It uses the paper and the tape of the game.
## Run it with a window, not headless:
##     godot --path . --script tools/make_icon.gd -- out=/full/path/to/icon.png
## It also writes a copy of 32 pixels, made larger, to examine the small size.

class Art:
	extends Control

	func _round(rect: Rect2, r: float) -> PackedVector2Array:
		var points: PackedVector2Array = PackedVector2Array()
		for corner: int in 4:
			var middle: Vector2 = [rect.position + Vector2(r, r), Vector2(rect.end.x - r, rect.position.y + r), rect.end - Vector2(r, r), Vector2(rect.position.x + r, rect.end.y - r)][corner]
			for step: int in 17:
				points.append(middle + Vector2.from_angle(PI + PI / 2.0 * float(corner) + PI / 2.0 * float(step) / 16.0) * r)
		return points

	## How far the round corner of the body is in from its side, at a height.
	func _inset(y: float, rect: Rect2, r: float) -> float:
		var from_edge: float = minf(y - rect.position.y, rect.end.y - y)
		if from_edge >= r:
			return 0.0
		return r - sqrt(maxf(r * r - (r - from_edge) * (r - from_edge), 0.0))

	func _draw() -> void:
		var body: Rect2 = Rect2(56.0, 56.0, 912.0, 912.0)
		var shape: PackedVector2Array = _round(body, 200.0)
		var tones: PackedColorArray = PackedColorArray()
		for point: Vector2 in shape:
			# A lamp at the top left: the wall is warmer and lighter there.
			var near: float = clampf(1.0 - point.distance_to(Vector2(180.0, 120.0)) / 1250.0, 0.0, 1.0)
			tones.append(Color(0.07, 0.075, 0.1).lerp(Color(0.3, 0.25, 0.2), near * near))
		draw_polygon(shape, tones)
		# The lines of the blocks of the wall.
		for row: int in 5:
			var y: float = 150.0 + float(row) * 190.0
			draw_line(Vector2(body.position.x + _inset(y, body, 200.0) + 4.0, y), Vector2(body.end.x - _inset(y, body, 200.0) - 4.0, y), Color(0.0, 0.0, 0.0, 0.22), 7.0, true)
			for column: int in 3:
				var x: float = 190.0 + float(column) * 330.0 + (165.0 if row % 2 == 0 else 0.0)
				var low: float = minf(y + 190.0, body.end.y - _inset(x, Rect2(body.position.y, body.position.x, body.size.y, body.size.x), 200.0) - 4.0)
				if x < 930.0 and low > y:
					draw_line(Vector2(x, y), Vector2(x, low), Color(0.0, 0.0, 0.0, 0.18), 7.0, true)
		draw_polyline(shape + PackedVector2Array([shape[0]]), Color(0.0, 0.0, 0.0, 0.5), 6.0, true)
		# The note: its shadow, the paper, and the tape.
		var side: float = 640.0
		var middle: Vector2 = Vector2(512.0, 548.0)
		draw_set_transform(middle, deg_to_rad(-4.0), Vector2.ONE)
		for step: int in 10:
			var grow: float = float(step) * 5.0
			draw_rect(Rect2(-side / 2.0 - grow + 14.0, -side / 2.0 - grow + 30.0, side + grow * 2.0, side + grow * 2.0), Color(0.0, 0.0, 0.0, 0.05))
		var paper: Texture2D = WorldMats.note_paper().albedo_texture
		draw_texture_rect(paper, Rect2(-side / 2.0, -side / 2.0, side, side), false)
		var ink: Color = Color(0.06, 0.06, 0.1)
		var note: Color = Color(0.96, 0.87, 0.42)
		# The weight: a round body with a flat base, and a thick handle.
		var at: Vector2 = Vector2(0.0, 78.0)
		var outline: PackedVector2Array = PackedVector2Array()
		for step: int in 64:
			var point: Vector2 = at + Vector2.from_angle(TAU * float(step) / 64.0) * 196.0
			outline.append(Vector2(point.x, minf(point.y, at.y + 158.0)))
		draw_colored_polygon(outline, ink)
		draw_arc(at + Vector2(0.0, -146.0), 132.0, PI * 0.99, TAU * 1.005, 48, ink, 54.0, true)
		var bolt: PackedVector2Array = PackedVector2Array([Vector2(34.0, -150.0), Vector2(-84.0, 18.0), Vector2(-12.0, 18.0), Vector2(-46.0, 148.0), Vector2(88.0, -34.0), Vector2(10.0, -34.0)])
		var moved: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in bolt:
			moved.append(at + point * 0.92 + Vector2(0.0, -8.0))
		draw_colored_polygon(moved, note)
		var tape: Texture2D = WorldMats.masking_tape().albedo_texture
		draw_set_transform(middle + Vector2(-30.0, -side / 2.0 + 6.0).rotated(deg_to_rad(-4.0)), deg_to_rad(-9.0), Vector2.ONE)
		draw_rect(Rect2(-196.0, -50.0, 400.0, 124.0), Color(0.0, 0.0, 0.0, 0.1))
		draw_texture_rect(tape, Rect2(-200.0, -62.0, 400.0, 124.0), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _initialize() -> void:
	var args: Dictionary[String, String] = {}
	for arg: String in OS.get_cmdline_user_args():
		args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	var view: SubViewport = SubViewport.new()
	view.size = Vector2i(1024, 1024)
	view.transparent_bg = true
	view.msaa_2d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var art: Art = Art.new()
	art.size = Vector2(1024.0, 1024.0)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	view.add_child(art)
	for frame: int in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = view.get_texture().get_image()
	image.save_png(args["out"])
	var small: Image = image.duplicate()
	small.resize(32, 32, Image.INTERPOLATE_LANCZOS)
	small.resize(256, 256, Image.INTERPOLATE_NEAREST)
	small.save_png(args["out"].replace(".png", "-32.png"))
	print("icon: wrote ", args["out"])
	quit()
