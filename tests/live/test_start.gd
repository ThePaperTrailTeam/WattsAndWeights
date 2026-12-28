extends LiveCase
## The first scene of the program: the flat picture of the door, and then the game in its place.


func test_the_game_takes_the_place_of_the_first_scene_in_one_step() -> void:
	# A node takes the place of the game, because the game opens the saves of the player.
	var node: Node = Node.new()
	node.name = "Game"
	var game: PackedScene = PackedScene.new()
	equal(game.pack(node), OK, "a scene")
	node.free()
	var before: Node = tree.current_scene
	var start: StartScreen = StartScreen.new()
	tree.root.add_child(start)
	start.set_process(false)
	equal(start.size, Vector2(tree.root.get_visible_rect().size), "it fills the window")
	check(start.loading.visible and start.loading.is_waiting(), "the picture of the door shows")
	var made: Node = start.open_game(game)
	check(made.is_inside_tree() and start.is_inside_tree(), "no frame is empty between the two")
	equal(tree.current_scene, made, "the game is the scene now")
	await frames(2)
	check(not is_instance_valid(start), "the first scene is gone")
	tree.current_scene = before
	made.queue_free()
	await frames(1)


## The engine crashes at its end if it still holds a translation with a script.
func test_the_end_of_the_game_gives_the_language_back() -> void:
	var main: Main = await start()
	check(main.settings.choose("language", "sq"), "the game changes its language")
	check(Language.active != null, "and shows it")
	await close(main)
	check(Language.active == null, "the game holds no translation after its end")
	equal(TranslationServer.get_locale().left(2), Language.ENGLISH, "and the engine is in English")
