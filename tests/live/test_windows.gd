extends LiveCase
## The windows on the screen of the monitor, which is 4:3.


## The player can make each window as small as `smallest`. Then all of it must still show.
func test_the_content_fits_in_the_smallest_window() -> void:
	var main: Main = await start()
	main.go("computer")
	await arrive(main)
	var desktop: OsDesktop = computer(main).desktop
	for id: String in desktop.apps:
		var app: OsApp = desktop.apps[id]
		desktop.set_installed(id, true)
		desktop.open_app(id)
		desktop.resize_window(id, app.smallest)
		await frames(3)
		for child: Node in app.get_children():
			var part: Control = child as Control
			if part != null and part.visible:
				var need: Vector2 = part.get_combined_minimum_size()
				check(need.x <= app.size.x + 0.5 and need.y <= app.size.y + 0.5,
						"%s needs %s, and it has %s" % [id, need, app.size])
	await close(main)


func test_the_models_and_the_chat_fit_beside_each_other() -> void:
	var main: Main = await start()
	main.go("computer")
	await arrive(main)
	var screen: ComputerScene = computer(main)
	check(screen.models.smallest.x + screen.chat.smallest.x <= screen.desktop.area().size.x,
			"both are on the screen, and none covers the other")
	await close(main)
