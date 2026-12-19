extends SceneTree
## The play journal behind the parent report (Journal autoload). The "last 7
## days" are the family's own days: the journal is kept by local date, so
## the window must be too (counted in UTC, a Turkish evening's play vanished
## from the report between midnight and 3 am). A journal of the wrong shape
## (an older version, a cut write) still counts what it can and never stops
## the app.
## Run: godot --headless --path . -s res://tests/test_journal.gd -- --test

const ScriptErrors := preload("res://tests/ScriptErrors.gd")

var failures := 0
var script_errors := ScriptErrors.new()


func check(cond: bool, msg: String) -> void:
	print("  %s %s" % ["ok  " if cond else "FAIL", msg])
	if not cond:
		failures += 1


func _initialize() -> void:
	OS.add_logger(script_errors)
	await process_frame
	var j: Node = root.get_node("Journal")
	var path: String = j._path
	var kept := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	_test_week(j)
	_test_wrong_shape(j, path)
	_test_by_creature(j)
	if kept == "":
		DirAccess.remove_absolute(path)
	else:
		SafeFile.write_text(path, kept)
	j.reload()
	failures += script_errors.report()
	print("JOURNAL RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAILED", failures])
	quit(0 if failures == 0 else 1)


## The unix time when the clocks here show `local` (an ISO date and time).
func _when(local: String) -> float:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	return Time.get_unix_time_from_datetime_string(local) - bias


func _test_week(j: Node) -> void:
	print("-- the last 7 days are the family's own days")
	j._days = {
		"2026-03-10": {"creatures": 1, "minutes": 5, "words": ["apple"], "games": {"balloons": 2}},
		"2026-03-04": {"creatures": 2, "minutes": 7, "words": ["apple", "sun"], "games": {"hide": 3}},
		"2026-03-03": {"creatures": 40, "minutes": 400, "words": ["moon"], "games": {"dance": 9}},
	}
	for at in ["2026-03-10T00:30:00", "2026-03-10T12:00:00", "2026-03-10T23:30:00"]:
		var w: Dictionary = j.week_summary(_when(at))
		check(w["creatures"] == 3 and w["minutes"] == 12 and w["words"] == 2 and w["fav_game"] == "hide",
			"at %s: today and the 6 days before, not the 8th (%s)" % [at.substr(11, 5), w])
	var now: Dictionary = Time.get_datetime_dict_from_system()
	var mine: Dictionary = Time.get_datetime_dict_from_unix_time(j._local(Time.get_unix_time_from_system()))
	check(now["day"] == mine["day"] and now["hour"] == mine["hour"], "the journal's clock is the device's own")


func _test_by_creature(j: Node) -> void:
	print("-- which creature learned the words (spec 3.5: \"Bobo learned 18 words\")")
	j._days = {
		"2026-03-10": {"words": ["apple"], "by_creature": {"c_bobo": 3, "c_zuzu": 1}},
		"2026-03-05": {"by_creature": {"c_bobo": 15, "c_gone": 40}},
		"2026-03-03": {"by_creature": {"c_zuzu": 90}},   # the 8th day: not counted
		"2026-03-09": {"by_creature": [1, 2]},
		"2026-03-08": {"by_creature": {"c_zuzu": "many", "c_pipi": 2.0}},
	}
	var w: Dictionary = j.week_summary(_when("2026-03-10T12:00:00"))
	check(w["creature_words"] == {"c_bobo": 18, "c_zuzu": 1, "c_gone": 40, "c_pipi": 2}, "words per creature over 7 days, odd entries skipped (%s)" % w["creature_words"])
	var top: Dictionary = j.top_learner(w, ["c_zuzu", "c_bobo", "c_pipi"])
	check(top == {"id": "c_bobo", "words": 18}, "the top learner is one still in the nest, not a deleted one (%s)" % top)
	check(j.top_learner(w, ["c_new"]).is_empty(), "no one when none of them learned a word")
	check(j.top_learner({}, ["c_bobo"]).is_empty(), "no one in an old summary without the counts")
	j._days = {}
	# loaded now, after the autoloads (CreatureBrain writes to Journal)
	var brain: GDScript = load("res://scripts/creature/CreatureBrain.gd")
	var bobo := {"id": "c_bobo", "words": []}
	var zuzu := {"id": "c_zuzu", "words": ["apple"]}
	brain.learn(bobo, "apple")
	brain.learn(bobo, "apple")
	brain.learn(bobo, "sun")
	brain.learn(zuzu, "apple")   # already knew it
	brain.learn(zuzu, "moon")
	brain.learn({"words": []}, "star")   # no id: still a word of the day
	var t: Dictionary = j._days[j._day_key()]
	check(t["by_creature"] == {"c_bobo": 2, "c_zuzu": 1}, "learning counts each new word once per creature (%s)" % t["by_creature"])
	check(t["words"] == ["apple", "sun", "moon", "star"], "the day's words stay one list (%s)" % [t["words"]])


func _test_wrong_shape(j: Node, path: String) -> void:
	print("-- a journal of the wrong shape")
	SafeFile.write_text(path, JSON.stringify({"days": {
		"2026-03-10": 5,
		"2026-03-09": {"creatures": "two", "minutes": null, "words": 3, "games": [1]},
		"2026-03-08": {"creatures": 2, "minutes": 4.0, "words": ["sun", 7], "games": {"hide": 1, "dance": "lots"}},
	}}))
	j.reload()
	var w: Dictionary = j.week_summary(_when("2026-03-10T12:00:00"))
	check(w["creatures"] == 2 and w["minutes"] == 4 and w["words"] == 1 and w["fav_game"] == "hide",
		"what is right still counts (%s)" % w)
	SafeFile.write_text(path, "{\"days\": [1, 2]}")
	j.reload()
	check(j.week_summary()["creatures"] == 0, "days that are not days: an empty week")
	j._days = {j._day_key(): {"creatures": null, "minutes": "x", "words": 7, "games": "x"}}
	j.log_creature()
	j.log_word("apple")
	j.log_word("apple")
	j.log_game("hide")
	var t: Dictionary = j._days[j._day_key()]
	check(t["creatures"] == 1 and t["words"] == ["apple"] and t["games"] == {"hide": 1}, "playing on a day of the wrong shape starts it over (%s)" % t)
