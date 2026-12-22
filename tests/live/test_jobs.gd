extends LiveCase
## Odd Jobs and the line with the goal, with a real pointer.


func test_clicks_take_a_job_and_hide_the_goal() -> void:
	var main: Main = await start()
	var state: GameState = main.state
	state.repair_book = RepairBook.from_text(JSON.stringify([{"id": "a", "parts": PcBuild.SLOTS,
		"dead": ["memory"], "open": ["memory"], "min_tflops": 1, "min_vram_gb": 1, "pay": 90}]))
	state.hour = RepairBook.DAYS * 24
	main._guide_memory = {"done": true}
	var screen: ComputerScene = computer(main)
	for id: String in screen.desktop.open_ids():
		screen.desktop.close_app(id)
	main.set_speed(1)
	await frames(3)
	main.set_speed(0)
	equal(screen.desktop.badges.get("jobs", 0), 1, "the icon has a number")
	await click(screen.desktop.icons["jobs"])
	await click(screen.jobs.take_button)
	check(state.repair != null, "the player has the job")
	await frames(3)
	equal(screen.desktop.badges["jobs"], 0, "the number is away")
	await click_note(main)
	equal(screen.desktop.front(), "goals", "the line leads to the goals")
	await frames(3)
	await click_at(main.stage.get_global_transform() * main.stage.room.hide_area().get_center())
	check(main.stage.room.note_text().is_empty(), "the line is hidden")
	await click(screen.goals.line_box)
	check(not main.stage.room.note_text().is_empty(), "the program shows it again")
	await close(main)
