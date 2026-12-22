extends TestCase
## Tests of the news that the seed of a game selects.


func _entry(id: String, from: String = "2020-01", to: String = "") -> Dictionary:
	return {"id": id, "from": from, "to": to, "source": "Wire", "headline": id, "text": "Text."}


func _entries(count: int) -> Array[Dictionary]:
	var made: Array[Dictionary] = []
	for index: int in count:
		made.append(_entry("n%d" % index))
	return made


func _heads(news: Array[Dictionary]) -> Array[String]:
	var made: Array[String] = []
	for item: Dictionary in news:
		made.append(item["headline"])
	return made


func test_one_item_comes_each_3_days() -> void:
	var feed: NewsFeed = NewsFeed.new(_entries(20), 1)
	equal(feed.until(3 * 24 - 1).size(), 0, "the first days have no news")
	equal(feed.until(3 * 24).size(), 1, "day 3")
	equal(feed.until(6 * 24 - 1).size(), 1, "day 5")
	equal(feed.until(30 * 24).size(), 10, "day 30")
	equal(feed.until(30 * 24)[9]["hour"], 30 * 24, "the hour of the newest one")


func test_the_same_seed_gives_the_same_news() -> void:
	var slow: NewsFeed = NewsFeed.new(_entries(40), 7)
	for hour: int in 90 * 24:
		slow.until(hour)
	var fast: NewsFeed = NewsFeed.new(_entries(40), 7)
	equal(_heads(fast.until(90 * 24)), _heads(slow.until(90 * 24)), "in one step or in many")
	var other: NewsFeed = NewsFeed.new(_entries(40), 8)
	check(_heads(other.until(90 * 24)) != _heads(slow.until(90 * 24)), "a different seed")
	equal(_heads(slow.until(9 * 24)), _heads(fast.until(90 * 24)).slice(0, 3), "an earlier day")


func test_no_item_comes_again_before_all_others() -> void:
	var heads: Array[String] = _heads(NewsFeed.new(_entries(5), 3).until(30 * 24))
	for start: int in [0, 5]:
		var round: Dictionary[String, bool] = {}
		for head: String in heads.slice(start, start + 5):
			round[head] = true
		equal(round.size(), 5, "five different ones from %d on" % start)


func test_an_item_comes_only_in_its_months() -> void:
	var entries: Array[Dictionary] = [
		_entry("january", "2020-01", "2020-01"), _entry("march", "2020-03", "2020-03")]
	var feed: NewsFeed = NewsFeed.new(entries, 1)
	for item: Dictionary in feed.until(120 * 24):
		var day: int = int(item["hour"]) / 24
		check(day < 31 if item["headline"] == "january" else day >= 60 and day < 91,
				"%s on day %d" % [item["headline"], day])
	check(_heads(feed.until(120 * 24)).has("march"), "March has news")


func test_no_news_is_no_error() -> void:
	equal(NewsFeed.new([], 1).until(100 * 24).size(), 0, "an empty file")
