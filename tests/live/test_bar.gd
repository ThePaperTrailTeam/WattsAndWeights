extends LiveCase


## At 100x an hour passes in almost each frame, so the bar draws only what changed.
func test_a_new_hour_does_not_draw_the_speed_buttons_again() -> void:
	var main: Main = await start()
	main.set_speed(3)
	await frames(3)
	var drawn: Array[int] = []
	for index: int in main.status_bar.speed_buttons.size():
		main.status_bar.speed_buttons[index].draw.connect(func() -> void: drawn.append(index))
	main.status_bar.refresh()
	await frames(3)
	equal(drawn, [] as Array[int], "the same speed")
	main.set_speed(4)
	await frames(3)
	check(drawn.has(3) and drawn.has(4), "the old speed and the new speed")
	await close(main)
