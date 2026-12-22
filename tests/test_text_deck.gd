extends TestCase


func test_the_fact_comes_first_then_one_joke() -> void:
	var deck: TextDeck = TextDeck.from_text(_deck(["d1", "d2"], ["a1"]))
	var rng: RandomNumberGenerator = _rng()
	for i: int in 20:
		var lines: PackedStringArray = deck.draw("k", {}, rng).split("\n")
		equal(lines.size(), 2, "two lines")
		equal(lines[0], "The fact.", "fact")
		check(lines[1] in ["d1", "d2", "a1"], "a joke of the entry")
	equal(deck.errors, PackedStringArray(), "no errors")


func test_each_joke_shows_before_one_repeats() -> void:
	var jokes: Array = ["d1", "d2", "d3", "d4", "d5", "d6"]
	var deck: TextDeck = TextDeck.from_text(_deck(jokes, []))
	var rng: RandomNumberGenerator = _rng()
	for round: int in 3:
		var seen: Array[String] = []
		for i: int in jokes.size():
			seen.append(_joke(deck.draw("k", {}, rng)))
		seen.sort()
		equal(seen, ["d1", "d2", "d3", "d4", "d5", "d6"] as Array[String], "round %d" % round)


func test_no_repeat_across_a_restart() -> void:
	var deck: TextDeck = TextDeck.from_text(_deck(["d1", "d2"], []))
	var rng: RandomNumberGenerator = _rng()
	var last: String = _joke(deck.draw("k", {}, rng))
	for i: int in 200:
		var next: String = _joke(deck.draw("k", {}, rng))
		check(next != last, "the same joke twice in a row")
		last = next


func test_one_joke_may_repeat_when_it_is_alone() -> void:
	var deck: TextDeck = TextDeck.from_text(_deck(["only"], []))
	var rng: RandomNumberGenerator = _rng()
	equal(_joke(deck.draw("k", {}, rng)), "only", "first")
	equal(_joke(deck.draw("k", {}, rng)), "only", "second")


func test_about_one_in_three_is_absurd() -> void:
	var dry: Array = []
	var absurd: Array = []
	for i: int in 50:
		dry.append("d%d" % i)
		absurd.append("a%d" % i)
	var deck: TextDeck = TextDeck.from_text(_deck(dry, absurd))
	var rng: RandomNumberGenerator = _rng()
	var count: int = 0
	for i: int in 3000:
		if _joke(deck.draw("k", {}, rng)).begins_with("a"):
			count += 1
	check(count >= 840 and count <= 1170, "absurd count %d of 3000" % count)


func test_an_empty_kind_uses_the_other() -> void:
	var rng: RandomNumberGenerator = _rng()
	var only_dry: TextDeck = TextDeck.from_text(_deck(["d1", "d2"], []))
	var only_absurd: TextDeck = TextDeck.from_text(_deck([], ["a1", "a2"]))
	for i: int in 50:
		check(_joke(only_dry.draw("k", {}, rng)).begins_with("d"), "dry only")
		check(_joke(only_absurd.draw("k", {}, rng)).begins_with("a"), "absurd only")


func test_an_unknown_key_gives_an_empty_text() -> void:
	var deck: TextDeck = TextDeck.from_text(_deck(["d1"], []))
	equal(deck.draw("no_such_key", {}, _rng()), "", "unknown key")
	equal(deck.errors, PackedStringArray(), "no error")


func test_a_key_with_no_jokes_gives_only_the_fact() -> void:
	var deck: TextDeck = TextDeck.from_text(_deck([], []))
	equal(deck.draw("k", {}, _rng()), "The fact.", "fact only")


func test_fields_are_filled() -> void:
	var json: String = JSON.stringify({"k": {
		"fact": "{name} drew {watts} W.", "dry": ["Yes, {name}."], "absurd": [],
	}})
	var deck: TextDeck = TextDeck.from_text(json)
	var text: String = deck.draw("k", {"name": "Rig", "watts": 4188}, _rng())
	equal(text, "Rig drew 4,188 W.\nYes, Rig.", "filled")
	equal(deck.errors, PackedStringArray(), "no error")


func test_a_missing_value_stays_visible_and_adds_one_error() -> void:
	var json: String = JSON.stringify({"k": {
		"fact": "{name} drew {watts} W.", "dry": [], "absurd": [],
	}})
	var deck: TextDeck = TextDeck.from_text(json)
	equal(deck.draw("k", {"name": "Rig"}, _rng()), "Rig drew {watts} W.", "visible field")
	equal(deck.errors.size(), 1, "one error")


func test_bad_json_gives_an_empty_deck_and_one_error() -> void:
	for bad: String in ["{]", "", "[]", '"text"']:
		var deck: TextDeck = TextDeck.from_text(bad)
		equal(deck.errors.size(), 1, "errors for '%s'" % bad)
		equal(deck.draw("k", {}, _rng()), "", "empty deck")


func test_a_bad_entry_is_skipped_with_one_error() -> void:
	var json: String = '{"bad": {"fact": 5, "dry": [], "absurd": []}, "no": 3, "ok": {"fact": "F", "dry": [], "absurd": []}}'
	var deck: TextDeck = TextDeck.from_text(json)
	equal(deck.errors.size(), 2, "two errors")
	equal(deck.draw("ok", {}, _rng()), "F", "good entry")
	equal(deck.draw("bad", {}, _rng()), "", "bad entry")


func test_save_remembers_the_seen_jokes() -> void:
	var jokes: Array = ["d1", "d2", "d3", "d4"]
	var first: TextDeck = TextDeck.from_text(_deck(jokes, []))
	var rng: RandomNumberGenerator = _rng()
	var seen: Array[String] = [_joke(first.draw("k", {}, rng)), _joke(first.draw("k", {}, rng))]
	var second: TextDeck = TextDeck.from_text(_deck(jokes, []))
	second.restore(JSON.parse_string(JSON.stringify(first.to_dict())))
	for i: int in 2:
		var joke: String = _joke(second.draw("k", {}, rng))
		check(not joke in seen, "%s was seen before the save" % joke)


func test_restore_ignores_bad_data() -> void:
	var deck: TextDeck = TextDeck.from_text(_deck(["d1", "d2"], []))
	for bad: Variant in [{}, {"seen": 5}, {"seen": {"k": "x"}}, {"seen": {"k": [1, 2]}},
			{"seen": {"gone": ["d1"]}}, {"seen": {"k": {"dry": 3, "absurd": ["zz"]}}}, {"last": 4}]:
		deck.restore(bad)
		var text: String = deck.draw("k", {}, _rng())
		check(text.begins_with("The fact.\n"), "still draws after bad data")
	equal(deck.errors, PackedStringArray(), "no error")


func _rng() -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	return rng


func _deck(dry: Array, absurd: Array) -> String:
	return JSON.stringify({"k": {"fact": "The fact.", "dry": dry, "absurd": absurd}})


## The joke is the part after the first newline.
func _joke(text: String) -> String:
	return text.get_slice("\n", 1)
