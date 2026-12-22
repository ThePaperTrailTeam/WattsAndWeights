extends LiveCase
## One full repair with a real pointer: the job, the fault, the new part, and the pay.


func test_a_player_repairs_the_pc_of_a_customer() -> void:
	var main: Main = await start()
	var s: GameState = main.state
	s.cash = 1000.0
	main.catalog.add(TestParts.make("memory", {"id": "new_memory", "launch": PAST}))
	s.repair_book = RepairBook.from_text(JSON.stringify([{"id": "a", "parts": PcBuild.SLOTS,
		"dead": ["memory"], "open": ["memory"], "min_tflops": 1, "min_vram_gb": 1, "pay": 90}]))
	s.hour = RepairBook.DAYS * 24
	main.go("computer/jobs")
	await arrive(main)
	await click(computer(main).jobs.take_button)
	await click(computer(main).jobs.workshop_button)
	await arrive(main)
	var scene: WorkshopScene = main.scenes["workshop"]
	check(scene.desk.is_repair, "the PC of the customer is on the bench")
	await click(scene.switch)
	await wait_until(func() -> bool: return scene.bench.step == PowerTest.Step.DONE, "the test")
	equal(scene.bench.stamp, "DEAD PART", "the bench finds the fault")
	equal(main.stage.bench.test_shown(), "bad", "the red lamp")
	var from: Vector2 = main.stage.bench.slot_rect("memory", 1).get_center()
	await click_at(from)
	check(scene.desk.hand != null, "the dead memory is in the hand")
	await click_at(Vector2(300.0, 300.0))
	equal(scene.desk.build.parts_in("memory").size(), 0, "it is out of the PC")
	equal(s.buy("new_memory"), "", "a new part")
	main.set_speed(4)
	await wait_until(func() -> bool: return s.inventory.has("new_memory"), "the delivery")
	main.set_speed(0)
	await frames(3)
	await move_part(main, "new_memory")
	await click(scene.switch)
	await wait_until(func() -> bool: return scene.bench.step == PowerTest.Step.DONE, "the second test")
	check(scene.bench.stamp in ["PASSED", "HOT"], scene.bench.stamp)
	var cash: float = s.cash
	await click(scene.finish_button)
	equal(s.cash, cash + 90.0, "the pay")
	equal(s.repairs_done, 1, "one repair")
	check(not scene.desk.is_repair, "the bench is free for the player")
	await close(main)


## A cooler hides the processor, so a click on the middle of it takes the cooler.
func test_a_click_on_the_cooler_takes_the_cooler() -> void:
	var main: Main = await start()
	main.go("workshop/%d" % main.state.machines[1].id)
	await arrive(main)
	var scene: WorkshopScene = main.scenes["workshop"]
	var middle: Vector2 = main.stage.bench.slot_rect("cpu").get_center()
	await click_at(middle)
	check(scene.desk.hand != null and scene.desk.hand.type == "cooler", scene.message_label.text)
	await click_at(Vector2(300.0, 300.0))
	await click_at(middle)
	check(scene.desk.hand != null and scene.desk.hand.type == "cpu", "then the processor")
	await press(KEY_ESCAPE)
	await close(main)


## The slots cover most of a board, and a customer can need a new one.
func test_a_click_on_an_empty_board_takes_the_board() -> void:
	var main: Main = await start()
	main.go("workshop/%d" % main.state.machines[1].id)
	await arrive(main)
	var scene: WorkshopScene = main.scenes["workshop"]
	for type: String in ["gpu", "cooler", "cpu", "memory", "motherboard"]:
		var slot: int = scene.desk.first_place(type, 0)
		await click_at(main.stage.bench.slot_rect(type, slot).get_center())
		check(scene.desk.hand != null and scene.desk.hand.type == type, "%s: %s" % [type, scene.message_label.text])
		await click_at(Vector2(330.0, 108.0))
		equal(scene.desk.hand, null, "%s lies on the bench" % type)
	await close(main)
