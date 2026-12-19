extends SceneTree
## The device test log (Perf): percentiles, the stutter share, keeping the
## newest samples, and adding up across sessions.
## Run: godot --headless --path . -s res://tests/test_perf.gd -- --test

const ScriptErrors := preload("res://tests/ScriptErrors.gd")

var failures := 0
var script_errors := ScriptErrors.new()


func check(cond: bool, msg: String) -> void:
	print("  %s %s" % ["ok  " if cond else "FAIL", msg])
	if not cond:
		failures += 1


func _initialize() -> void:
	OS.add_logger(script_errors)
	await process_frame  # the autoloads are ready (Perf knows where to save)
	var perf_script: GDScript = load("res://scripts/autoload/Perf.gd")
	var s: Dictionary = perf_script.stats([5.0, 1.0, 3.0, 2.0, 4.0])
	check(s["n"] == 5 and s["p50"] == 3.0 and s["max"] == 5.0, "event stats: count, median, worst")
	check(perf_script.stats([])["n"] == 0, "no samples")
	var hist: Array = []
	hist.resize(101)
	hist.fill(0)
	hist[16] = 90   # 60 fps
	hist[40] = 8    # stutter
	hist[100] = 2   # 100 ms or more
	var f: Dictionary = perf_script.frame_stats(hist)
	check(f["n"] == 100 and f["p50"] == 16 and f["p95"] == 40, "frame percentiles from the histogram")
	check(is_equal_approx(f["slow_pct"], 10.0), "10 % of frames slower than 33 ms")

	var perf: Node = root.get_node("Perf")
	perf.enabled = true   # (debug builds only; the test binary is one anyway)
	var path: String = perf._path
	DirAccess.remove_absolute(path)
	perf._events.clear()
	perf._frames.clear()
	for i in 450:
		perf.mark("fill", 1000 * (i + 1))
	var fills: Array = perf._events["fill"]
	check(fills.size() == perf.MAX_SAMPLES and fills[-1] == 450.0 and fills[0] == 51.0, "keeps the newest %d samples" % perf.MAX_SAMPLES)
	perf._frames["Home"] = hist.duplicate()
	perf._memory.clear()
	perf.note_memory("Home")
	check(perf._memory["Home"]["static_mb"] > 0.0, "memory noted per screen")
	perf._memory["Home"]["static_mb"] = 9999.0
	perf.note_memory("Home")
	check(perf._memory["Home"]["static_mb"] == 9999.0, "the most it needed is kept")
	perf.save()
	var json := JSON.new()
	check(json.parse(FileAccess.get_file_as_string(path)) == OK, "saved as JSON")
	var d: Dictionary = json.data if json.data is Dictionary else {}
	check(d.get("events", {}).get("fill", {}).get("stats", {}).get("n", 0) == perf.MAX_SAMPLES, "saved with its stats")
	check(d.get("frames", {}).get("Home", {}).get("stats", {}).get("slow_pct", -1.0) == 10.0, "frame stats saved per screen")
	check(str(d.get("device", "")) != "" and str(d.get("godot", "")) != "", "device and engine noted")
	check(d.get("safe_margin") is float and d["safe_margin"] == 0.0, "the strips left for a camera hole noted (none on the desktop)")
	# a new session adds to what was saved
	perf._events.clear()
	perf._frames.clear()
	perf._memory.clear()
	perf._load()
	check(perf._memory.get("Home", {}).get("static_mb", 0.0) == 9999.0, "a new session keeps the earlier peak")
	perf._frames["Home"][16] += 10
	check(perf.frame_stats(perf._frames["Home"])["n"] == 110, "a new session adds to the earlier frames")
	check(perf._events.get("fill", []).size() == perf.MAX_SAMPLES, "and keeps the earlier samples")
	var odd := FileAccess.open(path, FileAccess.WRITE)
	odd.store_string("{\"events\": [1, 2], \"frames\": {\"Home\": 5, \"Nest\": {\"hist\": \"x\"}}, \"memory\": {\"Home\": {\"static_mb\": 7, \"texture_mb\": null}}}")
	odd.close()
	perf._events.clear()
	perf._frames.clear()
	perf._memory.clear()
	perf._load()
	check(perf._events.is_empty() and perf._frames.is_empty() and perf._memory.get("Home", {}).get("static_mb", 0.0) == 7.0, "a log of the wrong shape: its bad parts are skipped, the rest loads")
	_check_closed_test(perf, path)
	_check_turns(perf, root.get_node("SaveManager"))
	DirAccess.remove_absolute(path)
	failures += script_errors.report()
	print("PERF RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


## Spec 12 closed test: first creature alive (< 60 s), creatures in that first
## session (≥ 2), one entry per child, kept across sessions.
func _check_closed_test(perf: Node, path: String) -> void:
	DirAccess.remove_absolute(path)
	perf._firsts = []
	perf._run_firsts = {}
	perf._run_alive = {}
	perf.creature_alive("p0", "a", false, 41.04)
	perf.creature_alive("p0", "a", false, 50.0)   # the same creature again (back to the face step)
	perf.creature_alive("p0", "b", true, 90.0)
	perf.creature_alive("p1", "c", true, 95.0)    # had creatures from an earlier session: not a first
	perf.creature_alive("p2", "d", false, 130.0)
	check(perf._firsts == [{"alive_s": 41.0, "creatures": 2}, {"alive_s": 130.0, "creatures": 1}],
			"one entry per child's first session: %s" % [perf._firsts])
	var st: Dictionary = perf.closed_test_stats(perf._firsts)
	check(st["children"] == 2 and st["under_60s"] == 1 and st["two_or_more"] == 1 and st["alive_s_max"] == 130.0,
			"goals counted: %s" % [st])
	check(perf.closed_test_stats([])["children"] == 0, "no children yet")
	var json := JSON.new()
	json.parse(FileAccess.get_file_as_string(path))
	var d: Dictionary = json.data if json.data is Dictionary else {}
	check(d.get("closed_test", {}).get("stats", {}).get("under_60s", -1) == 1, "saved with the goals")
	# the next session (the app opened again) keeps them
	perf._firsts = []
	perf._run_firsts = {}
	perf._run_alive = {}
	perf._load()
	check(perf._firsts.size() == 2 and perf._firsts[0]["creatures"] == 2, "a new session keeps the earlier children")
	perf.creature_alive("p0", "e", true, 20.0)
	check(perf._firsts[0]["creatures"] == 2, "a later session does not add to a first session")
	var odd := FileAccess.open(path, FileAccess.WRITE)
	odd.store_string("{\"closed_test\": {\"firsts\": [{\"alive_s\": \"x\", \"creatures\": 1}, 5, {\"alive_s\": 30, \"creatures\": 3}]}}")
	odd.close()
	perf._load()
	check(perf._firsts == [{"alive_s": 30.0, "creatures": 3}], "entries of the wrong shape are skipped")


## Children take turns on a test tablet: each child's first creature is timed
## from their own turn (the app opening, or taking over on "who's playing?"),
## not from the first child's start.
func _check_turns(perf: Node, sm: Node) -> void:
	perf._turn_ms = Time.get_ticks_msec() - 90_000   # the first child has played a minute and a half
	check(perf.turn_seconds() >= 90.0, "the first child's turn: from the app opening (%.1f s)" % perf.turn_seconds())
	var was: String = sm.current_profile
	var other: String = sm.add_profile()
	check(other != "", "turns: there is room for another child")
	if other == "":
		return
	sm.switch_profile(other)
	check(perf.turn_seconds() < 5.0, "a brother or sister takes over: their time starts then (%.1f s)" % perf.turn_seconds())
	sm.switch_profile(was)
	# six profiles, more children: one is removed and the next child gets
	# their place (the same id), in the same session
	perf._firsts = []
	perf._run_firsts = {}
	perf._run_alive = {}
	perf.creature_alive(other, "zturn_a", false, 40.0)
	sm.remove_profile(other)
	var next: String = sm.add_profile()
	perf.creature_alive(next, "zturn_b", false, 25.0)
	check(next == other and perf._firsts == [{"alive_s": 40.0, "creatures": 1}, {"alive_s": 25.0, "creatures": 1}],
		"a new child in a removed child's place: a first of their own %s" % [perf._firsts])
	sm.remove_profile(next)
