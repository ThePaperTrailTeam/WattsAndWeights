class_name Crowd
extends RefCounted
## The six groups of people who can subscribe. Together they are the users of `Market.target_users`, so a company
## with a usual name in a usual market has exactly these users. Each group looks at other things: a student at the
## price, a writer at the quality, and a large company at the trust. All functions are static.


class Group:
	var id: String
	var name: String
	## The part of all users at the fair price. The six parts are 1 together.
	var share: float
	## How strongly the group looks at the price, the quality beside the rivals, the trust, and the fame. 1 is usual.
	var price: float
	var quality: float
	var trust: float
	var fame: float


## A model this much better or worse than the usual one is still usual. In 2020, people forgive more.
const USUAL: float = 12.0
const FIRST_PATIENCE: float = 32.0
const PATIENCE_DAYS: float = 540.0
## Each point after that changes the users by this part.
const PER_POINT: float = 0.025
const FEWEST: float = 0.6
const MOST: float = 1.5
## The change of the users at the trust 0, at the trust 100, and at the fame 100.
const NO_TRUST: float = -0.5
const FULL_TRUST: float = 0.12
const FULL_FAME: float = 0.3

static var _groups: Array[Group] = []


static func all() -> Array[Group]:
	if _groups.is_empty():
		_groups = [
			_group("students", "Students", 0.22, 1.7, 0.6, 0.5, 1.3),
			_group("hobby", "Hobby users", 0.2, 1.3, 0.9, 0.7, 1.4),
			_group("programmers", "Programmers", 0.18, 0.8, 1.6, 0.8, 0.8),
			_group("writers", "Writers", 0.14, 0.9, 1.3, 0.9, 1.0),
			_group("small", "Small companies", 0.16, 0.7, 0.9, 1.4, 0.8),
			_group("large", "Large companies", 0.1, 0.3, 1.1, 2.0, 0.5),
		]
	return _groups


## The part of all users that each group has at this price. 1 is the fair price.
static func parts(price_ratio: float) -> Array[float]:
	var found: Array[float] = []
	var total: float = 0.0
	for group: Group in all():
		found.append(group.share * exp(-(price_ratio - 1.0) * (group.price - 1.0)))
		total += found[-1]
	for index: int in found.size():
		found[index] /= total
	return found


## What the quality beside the rivals does to a usual group. `usual` is the quality that people know from the market.
static func quality_factor(quality: float, usual: float, day: int) -> float:
	var patience: float = lerpf(FIRST_PATIENCE, USUAL, clampf(float(day) / PATIENCE_DAYS, 0.0, 1.0))
	var gap: float = quality - usual
	if gap >= 0.0:
		return minf(1.0 + maxf(gap - USUAL, 0.0) * PER_POINT, MOST)
	return maxf(1.0 + minf(gap + patience, 0.0) * PER_POINT, FEWEST)


## What the group does with these three values: the factor of `quality_factor`, the trust, and the fame.
static func factor(group: Group, quality: float, trust: float, fame: float) -> float:
	var by_quality: float = 1.0 + (quality - 1.0) * group.quality
	var up: float = (trust - Standing.START_TRUST) / (100.0 - Standing.START_TRUST)
	var down: float = (Standing.START_TRUST - trust) / Standing.START_TRUST
	var by_trust: float = 1.0 + group.trust * (up * FULL_TRUST if trust >= Standing.START_TRUST else down * NO_TRUST)
	var by_fame: float = 1.0 + group.fame * FULL_FAME * (fame - Standing.START_FAME) / (100.0 - Standing.START_FAME)
	return maxf(by_quality, 0.0) * maxf(by_trust, 0.0) * maxf(by_fame, 0.0)


## The factor of all groups together, for `users_wanted`.
static func wanted(price_ratio: float, quality: float, trust: float, fame: float) -> float:
	# A usual company has exactly the usual users, with no error of rounding.
	if quality == 1.0 and trust == Standing.START_TRUST and fame == Standing.START_FAME:
		return 1.0
	var total: float = 0.0
	var part: Array[float] = parts(price_ratio)
	for index: int in part.size():
		total += part[index] * factor(all()[index], quality, trust, fame)
	return clampf(total, FEWEST * 0.5, MOST)


static func _group(id: String, name: String, share: float, price: float, quality: float, trust: float, fame: float) -> Group:
	var made: Group = Group.new()
	made.id = id
	made.name = name
	made.share = share
	made.price = price
	made.quality = quality
	made.trust = trust
	made.fame = fame
	return made
