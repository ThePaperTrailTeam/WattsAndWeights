extends TestCase
## The engine stops for ever at its end if tasks of low priority wait in its queue at that time.


func test_the_end_leaves_no_task_in_the_queue() -> void:
	var tasks: PackedInt64Array = PackedInt64Array()
	# More tasks than the engine starts at one time, so most of them wait.
	for i: int in OS.get_processor_count() * 4:
		tasks.append(WorkerThreadPool.add_task(OS.delay_msec.bind(5), false))
	check(not WorkerThreadPool.is_task_completed(tasks[-1]), "the last task waits")
	ProgramEnd.empty_queue()
	# The tasks start in their order. Those that still run are the last ones, one for each thread.
	var still_waits: int = 0
	for i: int in tasks.size() - OS.get_processor_count():
		still_waits += 0 if WorkerThreadPool.is_task_completed(tasks[i]) else 1
	equal(still_waits, 0, "each task that waited has started")
	for id: int in tasks:
		WorkerThreadPool.wait_for_task_completion(id)


func test_an_empty_queue_costs_no_time() -> void:
	var start: int = Time.get_ticks_msec()
	ProgramEnd.empty_queue()
	check(Time.get_ticks_msec() - start < 200, "the end of the program does not wait")
