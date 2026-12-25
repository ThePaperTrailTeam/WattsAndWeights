class_name ProgramEnd
extends RefCounted
## The last step before the program ends.
##
## Godot 4.7 can hang when it ends. The graphics card compiles its programs in tasks of low
## priority. At its end, the engine wakes each worker thread one time, and it counts a thread
## only if no task waits. A thread that wakes while tasks wait sleeps again, and nobody wakes it
## a second time. Then the engine waits for ever. This occurs soon after the first start, when
## many of these tasks wait.


## Waits until each task that is in the queue now has started. The tasks start in their order,
## so an empty task at the end of the queue tells when the queue is empty. The engine also does
## all of these tasks at its end, so this makes the end no longer.
static func empty_queue() -> void:
	WorkerThreadPool.wait_for_task_completion(WorkerThreadPool.add_task(OS.delay_msec.bind(0), false))
