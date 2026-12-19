extends Node
## On-device play journal for the parent report (spec 8.2). Nothing leaves the
## device; no analytics SDK. Also tracks the current session for the time
## reminder ("creatures go to sleep after 15/30/45 min").

signal bedtime
## The creatures were asleep and play goes on: a grown-up's OK, or a new day.
signal woke_up
## The child came back after LONG_AWAY to the app still open: the nest on
## screen wakes everyone, glad (take_welcome()).
signal came_back_long

const HOME := "res://scenes/Home.tscn"
## Away this long before time is up: the next play is a new session. Once the
## creatures have gone to bed they sleep till the next day (Pıtpıt: "see you
## tomorrow!") or a grown-up's OK, and closing and reopening the app, or
## Android killing it in the background, does not wake them.
const BREAK_SECONDS := 30 * 60
## Away this long, a child finds their creatures asleep when the nest opens,
## and they wake up glad to see them (spec 1, principle 2: "uzun süre
## gelinmezse sadece uyuyor olur ve çocuk gelince sevinir").
const LONG_AWAY := 6 * 3600

var _path := ""
var _days := {}
var session_seconds := 0.0
var _minute_acc := 0.0
var _bedtime_sent := false
var _going_to_bed := false
var _bed_day := ""  # the day the creatures went to bed
var _left_at := 0.0  # when the app went to the background (unix time)
var _last_seen := 0.0  # when this child was last here (unix time; 0: never)
var _welcome := false  # back after LONG_AWAY: the next nest wakes everyone glad
## Tests: the welcome only when a test asks for it (a journal left by an
## earlier run would bring it to any test that opens the nest).
var welcomes := not "--test" in OS.get_cmdline_user_args()


func _ready() -> void:
	reload()
	_restore_session()
	process_mode = Node.PROCESS_MODE_ALWAYS


## (Re)reads the current child profile's journal. The session timer keeps running.
func reload() -> void:
	var path := SaveManager.ROOT.path_join("journal.json")
	if _path != "" and _path != path:
		_save()  # (the child who played until now: when they were last here)
	_path = path
	_days = {}
	var d: Variant = SafeFile.read_json(_path)
	if d is Dictionary and d.get("days") is Dictionary:
		for key in d["days"]:
			if d["days"][key] is Dictionary:  # (the rest of a day is checked where it is read)
				_days[str(key)] = d["days"][key]
	var seen: Variant = d.get("last_seen") if d is Dictionary else null
	_last_seen = float(seen) if seen is float or seen is int else 0.0
	_arrived()


## The child is here: the app opened, or it is their turn. Away LONG_AWAY
## or more, their creatures napped meanwhile (take_welcome).
func _arrived() -> void:
	var now := Time.get_unix_time_from_system()
	_welcome = welcomes and _last_seen > 0.0 and now - _last_seen >= LONG_AWAY
	_last_seen = now


## The nest opening: whether everyone napped while the child was away and
## wakes up glad now. Once: the next nest is an ordinary one.
func take_welcome() -> bool:
	var w := _welcome
	_welcome = false
	return w


func _process(delta: float) -> void:
	session_seconds += delta
	_minute_acc += delta
	if _minute_acc >= 60.0:
		_minute_acc -= 60.0
		if not is_bedtime():  # (the sleep screen left on is not play)
			var t := _today()
			t["minutes"] = _num(t.get("minutes")) + 1
			_save()
		if _bedtime_sent and _bed_day != _day_key():
			reset_session()  # slept through midnight with the app on screen
		else:
			_save_session()
	var limit := Settings.session_limit_min
	if limit > 0 and not _bedtime_sent and session_seconds >= limit * 60.0:
		_bedtime_sent = true
		_bed_day = _day_key()
		_save_session()
		bedtime.emit()
	if is_bedtime():
		_send_to_bed()


## Time is up away from the nest (a game, the drawing, the map, a story):
## back to the nest, where everyone falls asleep until a grown-up unlocks
## (Home._bedtime). Checked every frame, so a game started at that very
## moment goes too. A drawing waits for the next ✏️ (the studio saves it on
## the way out).
func _send_to_bed() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return  # between two scenes
	if scene.scene_file_path == HOME:
		_going_to_bed = false
	elif not _going_to_bed:
		_going_to_bed = true
		get_tree().change_scene_to_file.call_deferred(HOME)


## (A reminder switched off is never bedtime: the parent zone also starts a
## new session then.)
func is_bedtime() -> bool:
	return _bedtime_sent and Settings.session_limit_min > 0


## A grown-up lets the child go on, or a new day came: a fresh session.
func reset_session() -> void:
	var slept := _bedtime_sent
	session_seconds = 0.0
	_bedtime_sent = false
	_going_to_bed = false
	_bed_day = ""
	_save_session()
	if slept:
		woke_up.emit()


# --- the session outlives the app -----------------------------------------------

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			if _left_at == 0.0:
				_left_at = Time.get_unix_time_from_system()
			_save_session()
			_save()  # (when the child was last here)
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			_came_back()


## Back from the background with the app still in memory.
func _came_back() -> void:
	if _left_at == 0.0:
		return
	var away := Time.get_unix_time_from_system() - _left_at
	_left_at = 0.0
	_last_seen = Time.get_unix_time_from_system()
	if _bedtime_sent:
		if _bed_day != _day_key():
			reset_session()  # good morning (waking from their night is the welcome)
	elif away >= BREAK_SECONDS:
		session_seconds = 0.0
		_save_session()
		if welcomes and away >= LONG_AWAY:
			_welcome = true
			came_back_long.emit()


## A new process: carry on with the session the last one saved (once a
## minute, at bedtime and when the app went to the background).
func _restore_session() -> void:
	var d: Variant = SafeFile.read_json(_session_path())
	if not d is Dictionary:
		return
	var secs: Variant = d.get("seconds")
	var seen: Variant = d.get("seen")
	var bed: Variant = d.get("bed_day", "")
	if not (secs is float or secs is int) or not (seen is float or seen is int) or not bed is String:
		return
	if bed != "":
		if bed == _day_key() and Settings.session_limit_min > 0:
			session_seconds = maxf(0.0, float(secs))
			_bedtime_sent = true
			_bed_day = bed
		return  # (went to bed another day: everyone is awake)
	if Time.get_unix_time_from_system() - float(seen) < BREAK_SECONDS:
		session_seconds = maxf(0.0, float(secs))


## One for the device, like the limit itself: the timer keeps running when
## another child takes over.
func _session_path() -> String:
	return SaveManager.BASE.path_join("session.json")


func _save_session() -> void:
	SafeFile.write_json(_session_path(), {"seconds": snappedf(session_seconds, 0.1),
		"seen": Time.get_unix_time_from_system(), "bed_day": _bed_day if _bedtime_sent else ""})


func _day_key() -> String:
	return Time.get_date_string_from_system()


## A unix time as the clocks here show it, for the journal's keys (local
## dates; Time.get_date_string_from_unix_time reads a time as UTC).
func _local(unix: float) -> int:
	return int(unix) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60


## A count from the file: anything but a number is none.
func _num(v: Variant) -> int:
	return int(v) if v is int or v is float else 0


func log_creature() -> void:
	var t := _today()
	t["creatures"] = _num(t.get("creatures")) + 1
	_save()


## A word a creature learned. creature_id: which one (each creature learns a
## word once), for the parent report's "Bobo learned 18 words" (spec 3.5).
func log_word(key: String, creature_id: String = "") -> void:
	var t := _today()
	var w: Variant = t.get("words")
	if not w is Array:
		w = []
	if not w.has(key):
		w.append(key)
		t["words"] = w
	if creature_id != "":
		var by: Variant = t.get("by_creature")
		if not by is Dictionary:
			by = {}
		by[creature_id] = _num(by.get(creature_id)) + 1
		t["by_creature"] = by
	_save()


func log_game(id: String) -> void:
	var t := _today()
	var g: Variant = t.get("games")
	if not g is Dictionary:
		g = {}
	g[id] = _num(g.get(id)) + 1
	t["games"] = g
	_save()


## {"creatures": n, "words": n, "minutes": n, "fav_game": id or "",
## "creature_words": {creature id: words it learned}} over the last 7 days,
## today included. `now`: a unix time (tests).
func week_summary(now: float = -1.0) -> Dictionary:
	var creatures := 0
	var minutes := 0
	var words := {}
	var games := {}
	var by_creature := {}
	var today := _local(now if now >= 0.0 else Time.get_unix_time_from_system())
	for i in 7:
		var key := Time.get_date_string_from_unix_time(today - i * 86400)
		var d: Dictionary = _days.get(key, {})
		creatures += _num(d.get("creatures"))
		minutes += _num(d.get("minutes"))
		var w: Variant = d.get("words")
		if w is Array:
			for word in w:
				if word is String:
					words[word] = true
		var g: Variant = d.get("games")
		if g is Dictionary:
			for k in g:
				games[k] = _num(games.get(k)) + _num(g[k])
		var by: Variant = d.get("by_creature")
		if by is Dictionary:
			for k in by:
				by_creature[str(k)] = _num(by_creature.get(str(k))) + _num(by[k])
	var fav := ""
	var best := 0
	for k in games:
		if int(games[k]) > best:
			best = int(games[k])
			fav = k
	return {"creatures": creatures, "words": words.size(), "minutes": minutes, "fav_game": fav, "creature_words": by_creature}


## The creature (of `creatures`, the ones still here) that learned the most
## words in a week_summary(): {"id", "words"}, or {} when none learned any.
static func top_learner(week: Dictionary, creature_ids: Array) -> Dictionary:
	var by: Dictionary = week.get("creature_words", {})
	var best := {}
	for id in creature_ids:
		var n := int(by.get(str(id), 0))
		if n > 0 and (best.is_empty() or n > int(best["words"])):
			best = {"id": str(id), "words": n}
	return best


func _today() -> Dictionary:
	var key := _day_key()
	if not _days.has(key):
		_days[key] = {}
	return _days[key]


func reset_all() -> void:
	_days = {}
	_welcome = false  # (a child starting over meets their first egg)
	reset_session()
	_save()


func _save() -> void:
	if _path == "":
		return  # (not read yet)
	# keep ~2 months
	if _days.size() > 62:
		var keys := _days.keys()
		keys.sort()
		for k in keys.slice(0, keys.size() - 62):
			_days.erase(k)
	_last_seen = Time.get_unix_time_from_system()  # (a save is the child playing)
	SafeFile.write_json(_path, {"days": _days, "last_seen": _last_seen})
