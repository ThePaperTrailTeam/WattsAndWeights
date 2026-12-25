class_name LinePlan
extends RefCounted
## One internet line that a provider sells. `LineCatalog` checks the values.

## Each user of the model needs 0.1 Mbit/s.
const USERS_PER_MBIT: float = 10.0

var id: String
## The company.
var provider: String
## The name of the line, such as "Fiber 30".
var name: String
var mbit: float
## Dollars for each month of 720 hours, and the dollars for the technician.
var fee: float
var install: float
## One outage comes in each part of this many days. 0 is a line that never fails.
var outage_days: int
## The hours of the shortest and of the longest outage.
var outage_low: int
var outage_high: int
## True for the line that works only while the first one does not.
var is_second: bool


static func from_dict(d: Dictionary) -> LinePlan:
	var plan: LinePlan = LinePlan.new()
	plan.id = d["id"]
	plan.provider = d["provider"]
	plan.name = d["name"]
	plan.mbit = d["mbit"]
	plan.fee = d["fee"]
	plan.install = d["install"]
	plan.outage_days = int(d.get("outage_days", 0))
	plan.outage_low = int(d.get("outage_low", 0))
	plan.outage_high = int(d.get("outage_high", 0))
	plan.is_second = d.get("is_second", false)
	return plan


## The users that this line can carry.
func users() -> float:
	return mbit * USERS_PER_MBIT


func fee_per_hour() -> float:
	return fee / Market.HOURS_PER_MONTH
