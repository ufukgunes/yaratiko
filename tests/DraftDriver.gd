extends Node
## Drives DraftTest (see DraftTest.gd). Lives on the root, so it outlives the
## scene changes it makes.

const STUDIO := "res://scenes/DrawStudio.tscn"
const HOME := "res://scenes/Home.tscn"
const ScriptErrors := preload("res://tests/ScriptErrors.gd")

var fake := FakeDrawings.new(3)
var failures := 0
var script_errors := ScriptErrors.new()


func check(cond: bool, msg: String) -> void:
	print("  %s %s" % ["ok  " if cond else "FAIL", msg])
	if not cond:
		failures += 1


func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func goto(path: String, settle: float = 0.8) -> Node:
	get_tree().change_scene_to_file(path)
	await wait(settle)
	return get_tree().current_scene


## What a new process does: the old screen is simply gone, GameData starts
## empty, SaveManager reads the file and Main picks the first screen.
func relaunch() -> Node:
	get_tree().unload_current_scene()
	await get_tree().process_frame
	GameData.draft = {}
	SaveManager.reload_draft()
	return await goto("res://scenes/Main.tscn", 1.2)


## What a new process starts with, before Journal reads session.json.
func forget_session() -> void:
	Journal.session_seconds = 0.0
	Journal._bedtime_sent = false
	Journal._bed_day = ""
	Journal._going_to_bed = false


## Journal._restore_session on what an earlier process saved.
func _saved_sessions() -> void:
	print("-- the session outlives the app")
	var path: String = Journal._session_path()
	var now := Time.get_unix_time_from_system()
	var cases := [
		[{"seconds": 600.0, "seen": now - 120, "bed_day": ""}, 600.0, "closed for two minutes: the minutes keep counting"],
		[{"seconds": 600.0, "seen": now - Journal.BREAK_SECONDS - 60, "bed_day": ""}, 0.0, "closed for half an hour: a new session"],
		[{"seconds": 1800.0, "seen": now - 60, "bed_day": "2000-01-01"}, 0.0, "went to bed another day: everyone is awake"],
		[{"seconds": "lots", "seen": now, "bed_day": 3}, 0.0, "a file of the wrong shape: a new session"],
	]
	Settings.session_limit_min = 30
	for c in cases:
		SafeFile.write_json(path, c[0])
		forget_session()
		Journal._restore_session()
		check(absf(Journal.session_seconds - c[1]) < 0.01 and not Journal.is_bedtime(), c[2])
	Journal.session_seconds = 600.0
	Journal.notification(NOTIFICATION_APPLICATION_PAUSED)
	Journal.notification(NOTIFICATION_APPLICATION_RESUMED)
	check(Journal.session_seconds >= 600.0, "kept in memory, back after a moment: the minutes keep counting")
	Journal.notification(NOTIFICATION_APPLICATION_PAUSED)
	Journal._left_at -= Journal.BREAK_SECONDS + 60  # (as if half an hour went by)
	Journal.notification(NOTIFICATION_APPLICATION_RESUMED)
	check(Journal.session_seconds < 1.0, "kept in memory, back after half an hour: a new session")
	Settings.session_limit_min = 0
	Journal.reset_session()


func strokes(d: Dictionary, kind: String) -> int:
	return d.get("parts", {}).get(kind, {}).get("strokes", []).size()


## The grown-ups' corner open on a screen (it puts a new one in its place
## after each change).
func _zone(screen: Node) -> ParentZone:
	for n in screen.get_children():
		if n is ParentZone and not n.is_queued_for_deletion():
			return n
	return null


func _ready() -> void:
	OS.add_logger(script_errors)
	SaveManager.switch_profile("p0")
	for pr in SaveManager.profiles.duplicate():
		SaveManager.remove_profile(pr["id"])
	for c in SaveManager.list_creatures():
		SaveManager.delete_creature(c["id"])
	SaveManager.clear_draft()
	GameData.draft = {}
	Store.reset_mock()
	Settings.onboarding_done = true
	Settings.save()   # (the first child's firsts: back with them after another child's turn)
	Settings.voice = false
	Settings.sound = false
	Settings.music = false
	Settings.session_limit_min = 0
	SaveManager.save_creature(fake.creature("blob", 1))  # a nest to go back to
	await _run()
	SaveManager.clear_draft()
	failures += script_errors.report()
	print("DRAFT RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAILED", failures])
	get_tree().quit(0 if failures == 0 else 1)


func _run() -> void:
	var ref := fake.creature("biped", 2)
	var body: Array = ref["parts"]["body"]["strokes"]
	var head: Array = ref["parts"]["head"]["strokes"]

	print("-- drawing; the app goes to the background")
	var s: Node = await goto(STUDIO)
	check(s.step == "picker", "nothing waiting: the picker")
	s.start_skeleton("biped")
	await wait(0.2)
	s._canvas.set_ops(body)
	s._canvas.changed.emit()
	await wait(1.3)
	var d := SaveManager.load_draft()
	check(strokes(d, "body") == body.size(), "saved a second after a stroke")
	s._on_next()
	await wait(0.2)
	check(s.part_index == 1, "on to the head")
	s._canvas.set_ops(head)
	s.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
	d = SaveManager.load_draft()
	check(d.get("_open", false) == true, "paused: saved as still open")
	check(str(d.get("_step", "")) == "draw" and int(d.get("_part", -1)) == 1, "paused: on the second part")
	check(strokes(d, "head") == head.size(), "paused: the canvas being drawn on is saved too")
	var id := str(d.get("id", ""))

	print("-- the app is killed in the background, then opened again")
	s._finished = true  # a killed app runs no more code: the pause save is all there is
	s = await relaunch()
	check(s.scene_file_path == STUDIO, "it opens straight into the drawing")
	check(s.step == "draw" and s.part_index == 1, "on the same part")
	check(s._canvas.ops.size() == head.size(), "with the same strokes")
	check(str(s.draft.get("id", "")) == id and strokes(s.draft, "body") == body.size(), "same creature, the earlier part kept")
	check(s._pit.label.text == tr("PIT_DRAW_RESUME"), "Pıtpıt: your drawing waited for you")

	print("-- the child walks away: the drawing waits for the next ✏️")
	s._on_back()  # head -> body
	await wait(0.2)
	s._on_back()  # body -> picker
	await wait(0.2)
	s._on_back()  # picker -> nest
	await wait(0.8)
	d = SaveManager.load_draft()
	check(strokes(d, "body") == body.size() and d.get("_open", true) == false, "left: kept, but not open")
	s = await relaunch()
	check(s.scene_file_path == HOME, "so a relaunch goes to the nest")

	print("-- every child has their own drawing")
	var pid := SaveManager.add_profile()
	SaveManager.switch_profile(pid)
	check(GameData.draft.is_empty(), "a new child: no drawing")
	SaveManager.switch_profile("p0")
	check(str(GameData.draft.get("id", "")) == id, "back to the first child: their drawing")
	SaveManager.remove_profile(pid)

	s = await goto(STUDIO)
	check(s.step == "draw" and str(s.draft.get("id", "")) == id, "✏️ opens on the waiting drawing")

	print("-- the time reminder runs out while drawing")
	Settings.session_limit_min = 1
	Journal.session_seconds = 60.0
	await wait(0.8)
	s = get_tree().current_scene
	check(s.scene_file_path == HOME and Journal.is_bedtime(), "time is up: off to the nest")
	check(s._pit.label.text == tr("PIT_BEDTIME"), "where everyone falls asleep")
	d = SaveManager.load_draft()
	check(str(d.get("id", "")) == id and strokes(d, "body") == body.size(), "and the drawing is kept for later")
	await goto(STUDIO, 0.4)
	check(get_tree().current_scene.scene_file_path == HOME, "no way round it: the studio sends it back to bed")

	print("-- they sleep till tomorrow: closing the app does not wake them")
	var saved: Dictionary = SafeFile.read_json(Journal._session_path())
	saved["seen"] = Time.get_unix_time_from_system() - 2 * 3600  # (opened again two hours later)
	SafeFile.write_json(Journal._session_path(), saved)
	forget_session()  # (a new process knows only what was saved)
	Journal._restore_session()
	s = await relaunch()
	check(s.scene_file_path == HOME and Journal.is_bedtime() and is_instance_valid(s._bed_blocker), "closed and opened again hours later, the same day: still asleep")
	Journal._bed_day = "2000-01-01"  # (as if they went to bed yesterday)
	Journal.notification(NOTIFICATION_APPLICATION_PAUSED)
	Journal.notification(NOTIFICATION_APPLICATION_RESUMED)
	await wait(0.2)
	check(not Journal.is_bedtime() and not is_instance_valid(s._bed_blocker) and not s._night_on, "the app kept in memory overnight: in the morning everyone is awake")
	Journal.session_seconds = 60.0
	await wait(0.5)
	check(is_instance_valid(s._bed_blocker), "time is up again")
	s._bed_blocker.find_children("*", "Button", true, false)[0].button_down.emit()  # a child holds the lock...
	Journal.reset_session()  # ...as a grown-up's OK wakes everyone (ParentGate.passed; or midnight)
	Settings.session_limit_min = 0
	await wait(0.2)
	check(not is_instance_valid(s._bed_blocker) and not s._night_on, "a grown-up's OK wakes them too")
	await wait(2.0)
	check(not s.get_children().any(func(n): return n is ParentGate), "and the lock held meanwhile opens nothing")
	get_tree().change_scene_to_file(STUDIO)  # (out of the tree at once, freed at the end of the frame)
	s._bedtime()  # what a deferred call or the bedtime signal does to a nest on its way out
	check(not s.is_inside_tree() and s._bed_blocker == null, "a nest on its way out puts no one to bed")
	await wait(0.8)
	s = get_tree().current_scene
	check(s.step == "draw" and str(s.draft.get("id", "")) == id, "and ✏️ opens on the drawing again")
	_saved_sessions()

	print("-- the face step; the window is closed (desktop)")
	s._store_canvas()
	s.goto_face()
	await wait(0.5)
	s.draft["face"]["eyes"] = "googly"
	s.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	s = await relaunch()
	check(s.scene_file_path == STUDIO and s.step == "face", "back on the face step")
	check(str(s.draft["face"].get("eyes", "")) == "googly", "with the eyes it had")

	print("-- it comes alive: the child's first creature (spec 12 closed test)")
	for c in SaveManager.list_creatures():
		SaveManager.delete_creature(c["id"])  # (the nest goes: this is the child's first)
	Perf._firsts = []
	Perf._run_firsts = {}
	Perf._run_alive = {}
	s.goto_birth()
	for i in 40:
		if s.step == "name":
			break
		await wait(0.25)
	check(s.step == "name", "after the birth, the name")
	check(Perf._firsts.size() == 1 and Perf._firsts[0]["creatures"] == 1 and Perf._firsts[0]["alive_s"] > 0.0,
			"the first creature's time is noted: %s" % [Perf._firsts])

	print("-- born: nothing left behind")
	var on_stage: Array = [s._creature.body.image, s._creature.head.image]
	var stale := FileAccess.open(SaveManager.draft_path() + ".tmp", FileAccess.WRITE)
	stale.store_string(JSON.stringify(s.draft))  # a save cut between close and rename
	stale.close()
	s._finish()
	await wait(1.0)
	check(SaveManager.cached_part(id, "body") == on_stage[0] and SaveManager.cached_part(id, "head") == on_stage[1],
			"the nest gets the pictures from the stage, not drawn a second time")
	check(not FileAccess.file_exists(SaveManager.draft_path()), "no draft file")
	check(SaveManager.load_draft().is_empty(), "nor a copy from a save cut short, to bring the drawing back")
	check(GameData.draft.is_empty(), "no draft in memory")
	var born := SaveManager.load_creature(id)
	check(not born.is_empty(), "the creature is saved")
	check(not (born.has("_open") or born.has("_step") or born.has("_part")), "without the studio's bookkeeping")
	check(strokes(born, "body") == body.size() and strokes(born, "head") == head.size(), "with every stroke")

	print("-- nothing drawn: nothing kept")
	s = await goto(STUDIO)
	check(s.step == "picker", "after a birth the studio starts fresh")
	s.start_skeleton("quadruped")
	await wait(1.3)
	check(not FileAccess.file_exists(SaveManager.draft_path()), "an empty drawing is not saved")
	s = await goto(HOME, 0.5)
	check(not FileAccess.file_exists(SaveManager.draft_path()), "nor when the child leaves it")

	print("-- what is not reopened")
	var fish := fake.creature("swimmer", 4)  # the Ocean pack is not owned
	fish["_open"] = true
	SaveManager.save_draft(fish)
	s = await relaunch()
	check(s.scene_file_path == HOME, "a locked world's drawing: the nest")
	s = await goto(STUDIO)
	check(s.step == "picker", "and the studio does not open it")
	s = await goto(HOME, 0.5)
	var f := FileAccess.open(SaveManager.draft_path(), FileAccess.WRITE)
	f.store_string("{\"parts\": {\"body\"")
	f.close()
	s = await relaunch()
	check(s.scene_file_path == HOME, "a broken file: the nest")

	print("-- who's playing? only the child whose drawing was cut short goes back to it")
	var pid2 := SaveManager.add_profile()
	var bird := fake.creature("flyer", 5)
	bird["_open"] = true
	SaveManager.save_draft(bird)  # the first child's
	s = await relaunch()
	check(s.scene_file_path == "res://scenes/Profiles.tscn", "two children: who's playing?")
	s.choose(pid2)
	await wait(0.8)
	check(get_tree().current_scene.scene_file_path == "res://scenes/Intro.tscn" and not Settings.onboarding_done,
		"the other child, new: their own egg hatches (every child has their own firsts)")
	s = await relaunch()
	s.choose("p0")
	await wait(0.8)
	s = get_tree().current_scene
	check(s.scene_file_path == STUDIO and str(s.draft.get("id", "")) == bird["id"], "the first child: back to the drawing")
	check(Settings.onboarding_done, "and to their own firsts")
	await goto(HOME, 0.5)
	SaveManager.remove_profile(pid2)

	print("-- six children: every animal on the screen")
	var extra: Array = []
	while SaveManager.profiles.size() < SaveManager.MAX_PROFILES:
		extra.append(SaveManager.add_profile())
	s = await goto("res://scenes/Profiles.tscn")
	var screen := Rect2(Vector2.ZERO, s.get_viewport_rect().size)
	var off: Array = s.buttons.keys().filter(func(k): return not screen.encloses(s.buttons[k].get_global_rect()))
	check(s.buttons.size() == SaveManager.MAX_PROFILES and off.is_empty(),
		"%d animals, none off the screen %s" % [s.buttons.size(), off])

	print("-- the grown-ups' corner: a child's animal tapped twice deletes that child; the first tap says what goes")
	s = await goto(HOME, 0.5)
	s.open_parent_zone()
	await wait(0.3)
	var gone: String = extra.pop_back()
	var zone := _zone(s)
	zone.profile_buttons[gone].pressed.emit()
	await wait(0.1)
	check(not SaveManager.profile(gone).is_empty() and zone.profile_buttons[gone].text == "🗑"
		and zone._status.text == tr("PARENT_PROFILE_DELETE_INFO") % SaveManager.profile_icon(gone),
		"the first tap only arms it, and says that child and all theirs go (%s)" % zone._status.text)
	zone.profile_buttons[gone].pressed.emit()
	await wait(0.3)
	zone = _zone(s)
	check(SaveManager.profile(gone).is_empty() and zone != null and not zone.profile_buttons.has(gone)
		and zone.profile_buttons.size() == SaveManager.MAX_PROFILES - 1, "the second deletes that child (%d left)" % SaveManager.profiles.size())
	zone.queue_free()
	await wait(0.2)
	for e in extra:
		SaveManager.remove_profile(e)
