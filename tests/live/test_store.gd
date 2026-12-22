extends LiveCase
## The store with a real pointer: a purchase.


func test_a_click_buys_an_item_one_time() -> void:
	var main: Main = await start()
	main.go("computer/store")
	await frames(3)
	var store: StoreApp = computer(main).store
	var cash: float = main.state.cash
	await click_row(store.list, "wall_brick")
	equal(store.item().id, "wall_brick", "the row under the pointer")
	await click(store.buy_button)
	equal(main.state.items, ["wall_brick"] as Array[String], "the player owns it")
	equal(main.state.cash, cash - 5.0, "the price")
	equal(main.state.active["wallpaper"], "wall_brick", "the look is active")
	equal(computer(main).desktop.wallpaper.id, "wall_brick", "and it shows")
	await click(store.buy_button)
	equal(main.state.cash, cash - 5.0, "a second click pays nothing")
	equal(main.state.items.size(), 1, "and it gives nothing")
	check(store.reason_label.is_visible_in_tree(), "the store says why")
	await close(main)
