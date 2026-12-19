extends Node
## Device test numbers (debug builds only; nothing leaves the device): how
## long the bucket fill and a creature's build take, how smooth each screen
## runs and the most memory it needed, and the spec 12 closed-test goals
## (first creature alive in under 60 s, 2 or more in the first session). Kept in user://perf.json across sessions, so a morning of
## children playing on a test phone adds up; tools/pull_drawings.ps1 fetches
## it with the drawings and prints a summary.

const PATH_NAME := "perf.json"
const SAVE_EVERY := 60.0
const MAX_SAMPLES := 400   # per event, newest kept
const FRAME_BUCKETS := 101  # 0..99 ms, the last one is "100 ms or more"
const MEMORY_EVERY := 1.0   # seconds between memory samples

var enabled := OS.is_debug_build()
var _events := {}   # name -> Array of ms (float)
var _frames := {}   # scene -> Array[int] histogram of whole ms
var _memory := {}   # scene -> {"static_mb", "texture_mb"}: the most seen
## Spec 12 closed test: one entry per child profile whose first creature came
## alive on this device: seconds from the start of that child's turn to that
## moment (turn_seconds), and how many creatures that child brought to life
## in the same session.
var _firsts: Array = []   # [{"alive_s": float, "creatures": int}]
var _run_firsts := {}     # profile -> its entry in _firsts (this session only)
var _run_alive := {}      # creature ids that came alive this session
var _turn_ms := 0         # when the current child's turn began (ticks)
var _since_memory := 0.0
var _since_save := 0.0
var _path := ""


func _ready() -> void:
	SaveManager.profile_changed.connect(func(): _turn_ms = Time.get_ticks_msec())
	# six profiles for a class of ten: a child's profile removed and the next
	# child given its place (the same id) in one session has a first of their own
	SaveManager.profile_removed.connect(func(id): _run_firsts.erase(id))
	if not enabled:
		set_process(false)
		return
	_path = SaveManager.BASE.path_join(PATH_NAME)
	_load()


## One timing: `Perf.mark("fill", Time.get_ticks_usec() - t0)`.
func mark(event: String, usec: int) -> void:
	if not enabled:
		return
	var list: Array = _events.get(event, [])
	list.append(snappedf(usec / 1000.0, 0.01))
	if list.size() > MAX_SAMPLES:
		list = list.slice(list.size() - MAX_SAMPLES)
	_events[event] = list


## A drawn creature has just come alive (DrawStudio's birth moment).
## had_creatures: the child had some already, so this one is not their first;
## seconds: since their turn began (turn_seconds; a draft left from an
## earlier session only counts this one).
func creature_alive(profile: String, creature_id: String, had_creatures: bool, seconds: float) -> void:
	if not enabled or _run_alive.has(creature_id):
		return
	_run_alive[creature_id] = true
	if _run_firsts.has(profile):
		_run_firsts[profile]["creatures"] += 1
	elif not had_creatures:
		var e := {"alive_s": snappedf(seconds, 0.1), "creatures": 1}
		_firsts.append(e)
		_run_firsts[profile] = e
	else:
		return
	save()


## Seconds since the current child's turn began: the app opening, or this
## child taking over on "who's playing?". On a test tablet children take
## turns, and a brother or sister's first creature is timed from their own
## start, not from the first child's.
func turn_seconds() -> float:
	return (Time.get_ticks_msec() - _turn_ms) / 1000.0


## The closed-test goals over every child seen: how many reached their first
## creature in under 60 s, how many made 2 or more in that first session.
static func closed_test_stats(firsts: Array) -> Dictionary:
	if firsts.is_empty():
		return {"children": 0}
	var secs: Array = firsts.map(func(e): return float(e["alive_s"]))
	var made: Array = firsts.map(func(e): return int(e["creatures"]))
	secs.sort()
	made.sort()
	return {
		"children": firsts.size(),
		"alive_s_p50": secs[secs.size() / 2], "alive_s_max": secs[-1],
		"under_60s": secs.filter(func(v): return v < 60.0).size(),
		"creatures_p50": made[made.size() / 2],
		"two_or_more": made.filter(func(v): return v >= 2).size(),
	}


func _process(delta: float) -> void:
	var scene := get_tree().current_scene
	if scene != null:
		var key := scene.scene_file_path.get_file().get_basename()
		if key == "":
			key = scene.name
		var hist: Array = _frames.get(key, [])
		if hist.is_empty():
			hist.resize(FRAME_BUCKETS)
			hist.fill(0)
			_frames[key] = hist
		hist[mini(int(delta * 1000.0), FRAME_BUCKETS - 1)] += 1
		_since_memory += delta
		if _since_memory >= MEMORY_EVERY:
			_since_memory = 0.0
			note_memory(key)
	_since_save += delta
	if _since_save >= SAVE_EVERY:
		save()


## The most memory a screen has needed: all the engine has allocated, and
## the textures (creature parts, backgrounds) on the graphics side.
func note_memory(key: String) -> void:
	var m: Dictionary = _memory.get(key, {"static_mb": 0.0, "texture_mb": 0.0})
	m["static_mb"] = maxf(m["static_mb"], snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1))
	m["texture_mb"] = maxf(m["texture_mb"], snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1))
	_memory[key] = m


func _notification(what: int) -> void:
	if enabled and what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST]:
		save()


func save() -> void:
	_since_save = 0.0
	if not enabled:
		return
	var events := {}
	for k in _events:
		events[k] = {"stats": stats(_events[k]), "ms": _events[k]}
	var frames := {}
	for k in _frames:
		frames[k] = {"stats": frame_stats(_frames[k]), "hist": _frames[k]}
	var d := {
		"device": OS.get_model_name(),
		"os": "%s %s" % [OS.get_name(), OS.get_version()],
		"cpu": "%s ×%d" % [OS.get_processor_name(), OS.get_processor_count()],
		"screen": [DisplayServer.screen_get_size().x, DisplayServer.screen_get_size().y],
		# pixels left free on each side for a camera hole (SafeArea; 0: none)
		"safe_margin": SafeArea.margin,
		"godot": Engine.get_version_info()["string"],
		"saved": Time.get_datetime_string_from_system(),
		"events": events,
		"frames": frames,
		"memory": _memory,
		"closed_test": {"stats": closed_test_stats(_firsts), "firsts": _firsts},
	}
	SafeFile.write_json(_path, d, "\t")


## Earlier sessions on this device: samples and histograms add up.
func _load() -> void:
	var data: Variant = SafeFile.read_json(_path)
	if not (data is Dictionary):
		return
	# (parts of the wrong shape are skipped: an older log must not stop Perf)
	var events: Variant = data.get("events", {})
	if events is Dictionary:
		for k in events:
			var ms: Variant = events[k].get("ms", []) if events[k] is Dictionary else null
			if ms is Array:
				var nums: Array = ms.filter(func(v): return v is float or v is int)
				_events[k] = nums.slice(maxi(0, nums.size() - MAX_SAMPLES))
	var frames: Variant = data.get("frames", {})
	if frames is Dictionary:
		for k in frames:
			var h: Variant = frames[k].get("hist", []) if frames[k] is Dictionary else null
			if h is Array and h.size() == FRAME_BUCKETS:
				_frames[k] = h.map(func(v): return int(v))
	var ct: Variant = data.get("closed_test", {})
	var firsts: Variant = ct.get("firsts", []) if ct is Dictionary else null
	if firsts is Array:
		_firsts = []
		for e in firsts:
			if e is Dictionary and (e.get("alive_s") is float or e.get("alive_s") is int) \
					and (e.get("creatures") is float or e.get("creatures") is int):
				_firsts.append({"alive_s": float(e["alive_s"]), "creatures": int(e["creatures"])})
	var mem: Variant = data.get("memory", {})
	if mem is Dictionary:
		for k in mem:
			if mem[k] is Dictionary:
				_memory[k] = {"static_mb": _num(mem[k], "static_mb"), "texture_mb": _num(mem[k], "texture_mb")}


static func _num(d: Dictionary, key: String) -> float:
	var v: Variant = d.get(key, 0.0)
	return float(v) if v is float or v is int else 0.0


static func stats(ms: Array) -> Dictionary:
	if ms.is_empty():
		return {"n": 0}
	var s := ms.duplicate()
	s.sort()
	return {"n": s.size(), "p50": s[s.size() / 2], "p95": s[mini(s.size() - 1, int(s.size() * 0.95))], "max": s[-1]}


## Percentiles of a 1 ms histogram, and the share of frames slower than 33 ms
## (below 30 fps: a child sees those as stutter).
static func frame_stats(hist: Array) -> Dictionary:
	var n := 0
	for c in hist:
		n += int(c)
	if n == 0:
		return {"n": 0}
	var out := {"n": n}
	var seen := 0
	var slow := 0
	for ms in hist.size():
		seen += int(hist[ms])
		if ms > 33:
			slow += int(hist[ms])
		if not out.has("p50") and seen >= n * 0.5:
			out["p50"] = ms
		if not out.has("p95") and seen >= n * 0.95:
			out["p95"] = ms
	out["slow_pct"] = snappedf(100.0 * slow / n, 0.1)
	return out
