class_name GameSetup
extends RefCounted
## What the player selects before a new game: the story, a free game, or a challenge, and how hard the world is.

const CAMPAIGN: String = "campaign"
const SANDBOX: String = "sandbox"
const CHALLENGE: String = "challenge"
const KINDS: Array[String] = [CAMPAIGN, SANDBOX, CHALLENGE]
const DIFFICULTIES: Array[String] = ["easy", "normal", "hard"]
const FIRST_YEAR: int = 2020
const LAST_YEAR: int = 2025
const CASH: Array[float] = [GameState.START_CASH, 10000.0, 100000.0, 1000000.0, 10000000.0]
## The places of a free game: the garage, and then the office, and then the hall.
const PLACES: Array[String] = [Site.GARAGE, Site.OFFICE, Site.HALL]

var kind: String = CAMPAIGN
var difficulty: String = "normal"
## An id of `HouseRules.CHALLENGES`.
var challenge: String = ""
var year: int = FIRST_YEAR
var cash: float = GameState.START_CASH
var place: String = Site.GARAGE
var has_faults: bool = true


static func of_challenge(id: String) -> GameSetup:
	var made: GameSetup = GameSetup.new()
	made.kind = CHALLENGE
	made.challenge = id
	return made


## The days from the first day of the game to the first day of the year.
static func days_to(new_year: int) -> int:
	return (int(Time.get_unix_time_from_datetime_string("%d-01-01" % new_year)) - GameState.START_UNIX) / 86400
