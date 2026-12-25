extends SceneTree
## Makes `assets/start/door.png`: the closed door at night, as the game shows it before it can draw
## in 3D, with one line of text. Run it again after each change of the door or of its light.
##
## Use: godot --path . --script res://tools/door_picture.gd -- [file]
## Do not use `--headless`, because it draws nothing.

const FILE: String = "res://assets/start/door.png"


func _initialize() -> void:
	# The size and the shape come from the screen that shows the picture.
	var size: Vector2i = LoadingScreen.PICTURE_SIZE
	var view: SubViewport = SubViewport.new()
	view.size = size
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var stage: WorldStage = WorldStage.new()
	stage.size = Vector2(size)
	view.add_child(stage)
	stage.bind(GameState.create(Catalog.new(), 1))
	stage.set_door_save(false, 0)
	stage.go_to("door", true)
	# The ink on the papers belongs to the menu.
	stage.door_sheet.modulate.a = 0.0
	var words: Control = Control.new()
	words.size = Vector2(size)
	words.draw.connect(func() -> void: LoadingScreen.write(words, LoadingScreen.LINE, LoadingScreen.LINE_AT, Vector2(size)))
	view.add_child(words)
	var still: StillView = stage.room.still()
	while stage.is_moving() or not still.is_ready():
		await process_frame
	for frame: int in 60:
		await process_frame
	await RenderingServer.frame_post_draw
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var file: String = args[0] if not args.is_empty() else FILE
	var image: Image = view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	var problem: Error = image.save_png(file)
	print("door_picture: %s, %s" % [file, error_string(problem)])
	quit(0 if problem == OK else 1)
