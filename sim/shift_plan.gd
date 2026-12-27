class_name ShiftPlan
extends RefCounted
## The two shifts of the racks in the hall. The servers of a rack with a shift serve the live model in the day,
## and at night they train one model together. The run waits in the day and loses nothing.
## At each change of the shift, every server of the rack that is free, serves, or works on the night job gets
## its place. A server that somebody rents, or that trains a different model, comes back when it is free.
## `GameState` has the commands, and this class has their rules.


## True in the hours in which the customers of the API want less than the mean of the day.
static func is_night(hour: int) -> bool:
	return ApiDesk.curve(hour) < ApiDesk.MIDDLE


## The hour of the day at which the night starts, and the one at which it ends.
static func night_start() -> int:
	for hour: int in range(ApiDesk.NOON, ApiDesk.NOON + ApiDesk.DAY):
		if is_night(hour):
			return hour % ApiDesk.DAY
	return 0


static func night_end() -> int:
	return (night_start() + night_hours()) % ApiDesk.DAY


## The length of one night.
static func night_hours() -> int:
	return range(ApiDesk.DAY).filter(is_night).size()


## True if a shift starts in this hour.
static func is_change(hour: int) -> bool:
	return is_night(hour) != is_night(hour + ApiDesk.DAY - 1)
