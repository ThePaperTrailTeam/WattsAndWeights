class_name PowerTest
extends RefCounted
## The test bench: it turns the PC on at full load for two seconds. `BenchTest` gives the
## result, so the rack gives the same one. The 3D bench has the switch and the lamps.

signal changed

enum Step { WAIT, RUN, DONE }

const SECONDS: float = 2.0
## A power supply that is too small, or a dead part, stops the PC after this time.
const EARLY_SECONDS: float = 0.7

var step: Step = Step.WAIT
## The result in plain words, or what the player can do.
var note: String = ""
## Why the test cannot start, or an empty text.
var problem: String = ""
## One or two words for the stamp on the list: `PASSED`, `HOT`, `TOO WEAK`, or `DEAD PART`.
var stamp: String = ""

var _seconds: float = 0.0
var _issues: Array[BuildIssue] = []


## Says if this PC can start. `why` is a reason of the garage, such as the breaker.
func look_at(build: PcBuild, why: String) -> void:
	if step != Step.WAIT:
		return
	var missing: int = 0
	for slot: String in PcBuild.REQUIRED:
		missing += 1 if build.parts_in(slot).is_empty() else 0
	problem = why
	if missing > 0:
		problem = "The test needs 1 more part." if missing == 1 else "The test needs %d more parts." % missing


## A part changed, so the old result is not correct any more.
func reset() -> void:
	if step == Step.WAIT:
		return
	step = Step.WAIT
	note = ""
	stamp = ""
	_issues.clear()
	changed.emit()


## Turns this PC on. `room_c` is the temperature of the garage without it, `heat_change` and
## `machine_cut` are the ones of the state, and `dead` has the ids of the dead parts.
func start(build: PcBuild, room_c: float, heat_change: float = 0.0, machine_cut: float = 0.0,
		dead: Array[String] = []) -> void:
	reset()
	step = Step.RUN
	_seconds = 0.0
	_issues = BenchTest.run(build, room_c, heat_change, machine_cut, dead)
	note = "The PC works at full load now."
	changed.emit()


## What the lamps show: a value of `WorldBench.TESTS`.
func lamp() -> String:
	if step == Step.WAIT:
		return ""
	if step == Step.RUN:
		return "run"
	return "good" if _issues.is_empty() else "bad"


func advance(delta: float) -> void:
	if step != Step.RUN:
		return
	_seconds += delta
	var is_early: bool = not _issues.is_empty() and _issues[0].code != "too_hot"
	if _seconds < (EARLY_SECONDS if is_early else SECONDS):
		return
	step = Step.DONE
	stamp = "PASSED"
	note = "The PC works at full load, and it stays cool."
	if not _issues.is_empty():
		var messages: PackedStringArray = PackedStringArray()
		for issue: BuildIssue in _issues:
			messages.append(issue.message)
		note = " ".join(messages)
		stamp = {"too_hot": "HOT", "supply_too_small": "TOO WEAK", "dead_part": "DEAD PART"}.get(
				_issues[0].code, "FAILED")
	changed.emit()
