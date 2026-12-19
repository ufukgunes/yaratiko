extends Node
## Back after a long time (Journal.LONG_AWAY; spec 1, principle 2: "uzun süre
## gelinmezse sadece uyuyor olur ve çocuk gelince sevinir"): the nest opens
## with everyone asleep and Pıtpıt whispering to tap them; a tap wakes one at
## once, glad (a hop and hearts), the rest wake by themselves a moment later,
## and Pıtpıt says how glad they are. Once: the nest opened again is an
## ordinary one, and an hour away is no welcome at all. The app left open on
## the nest wakes them the same when the child is back. The light turned off
## and the time-up sleep screen win over it. Each child has their own time
## away: a brother's or sister's turn does not count, and Pıtpıt speaks of
## one creature as one. Tests leave it off unless they ask (Journal.welcomes).
## Run: godot --headless --path . --audio-driver Dummy res://tests/WelcomeTest.tscn -- --test
## Exit code 0 = all checks passed.

const ScriptErrors := preload("res://tests/ScriptErrors.gd")
const HOME := "res://scenes/Home.tscn"
const HOUR := 3600.0

var failures := 0
var script_errors := ScriptErrors.new()


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
	print("  %s %s" % ["ok  " if cond else "FAIL", msg])


func _ready() -> void:
	if get_tree().current_scene == self:
		# survive the scene changes: hand over to a copy living under root
		var driver := Node.new()
		driver.set_script(get_script())
		get_tree().root.add_child.call_deferred(driver)
		return
	OS.add_logger(script_errors)
	check(not Journal.welcomes, "tests leave the welcome off unless they ask (a journal left by an earlier run would bring it anywhere)")
	SaveManager.switch_profile("p0")
	for pr in SaveManager.profiles.duplicate():
		SaveManager.remove_profile(pr["id"])   # (all but the first child)
	for c in SaveManager.list_creatures():
		SaveManager.delete_creature(c["id"])
	Settings.onboarding_done = true
	Settings.first_meal_done = true
	Settings.tent_told = true
	Settings.session_limit_min = 0
	Settings.habitat = "meadow"
	Settings.voice = false
	Settings.sound = false
	Journal.reset_session()
	Journal.welcomes = true
	var fake := FakeDrawings.new(5)
	for i in 3:
		SaveManager.save_creature(fake.creature(["blob", "biped", "quadruped"][i], i))
	await _run(fake)
	Journal.welcomes = false
	await _open("res://scenes/WorldMap.tscn")   # (out of the nest before its creatures go)
	SaveManager.switch_profile("p0")
	for pr in SaveManager.profiles.duplicate():
		SaveManager.remove_profile(pr["id"])
	for c in SaveManager.list_creatures():
		SaveManager.delete_creature(c["id"])
	failures += script_errors.report()
	print("WELCOME RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAILED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _run(fake: FakeDrawings) -> void:
	print("an hour away")
	_away(1.0)
	var home := await _open(HOME)
	check(_asleep(home) == 0 and not home._napping and home._pit._last_key == "PIT_TAP_CREATURE", "everyone awake, as always")

	print("seven hours away")
	_away(7.0)
	home = await _open(HOME)
	check(home.creatures.size() == 3 and _asleep(home) == 3 and home._napping, "everyone is asleep when the nest opens")
	check(home._pit._last_key == "PIT_ASLEEP", "Pıtpıt whispers that they sleep, and to tap them (%s)" % home._pit._last_key)
	var dreams: Array = home.creatures.map(func(c): return home.dream_icon(c.data))
	check(dreams.all(func(t): return t.begins_with("💭") and t.length() > 1),
		"they dream of something, of their favourite food while they know no word yet (%s)" % " ".join(dreams))
	await _tap(home.creatures[0].body_center_global())
	var awake: Array = home.creatures.filter(func(c): return c.state != Creature.State.SLEEP)
	check(awake.size() == 1, "a tap wakes one at once, the others sleep on")
	var first: Creature = awake[0] if awake.size() == 1 else home.creatures[0]
	check(await _until(func(): return _hearts(first) > 0, 2.0), "glad to see the child: hearts rise around it")
	check(await _until(func(): return _asleep(home) == 0, home.NAP_SECONDS + 3.0), "a moment later the rest wake by themselves")
	var late: Array = home.creatures.filter(func(c): return c != first)
	check(await _until(func(): return late.all(func(c): return _hearts(c) > 0 or c.state == Creature.State.HAPPY), 2.0),
		"each of them glad too")
	check(await _until(func(): return not home._napping, 3.0) and home._pit._last_key == "PIT_WELCOME_BACK",
		"then Pıtpıt says how glad they are to see the child (%s)" % home._pit._last_key)
	check(home.creatures.all(func(c): return c.auto_wander), "and they wander off again")

	print("once")
	home = await _open(HOME)
	check(_asleep(home) == 0 and not home._napping, "the nest opened again is an ordinary one")

	print("the app left open on the nest")
	Journal._left_at = Time.get_unix_time_from_system() - 2 * HOUR
	Journal._came_back()
	await get_tree().process_frame
	check(_asleep(home) == 0 and not home._napping, "back after two hours: no nap")
	Journal._left_at = Time.get_unix_time_from_system() - 7 * HOUR
	Journal._came_back()
	await get_tree().process_frame
	check(_asleep(home) == 3 and home._napping, "back after seven hours: they had napped too")
	check(await _until(func(): return not home._napping and _asleep(home) == 0, home.NAP_SECONDS + 4.0), "and wake up glad")
	home = await _open(HOME)
	check(not home._napping, "and the next nest is an ordinary one")

	print("the light turned off, the time-up sleep screen")
	_away(7.0)
	home = await _open(HOME)
	check(home._napping, "napping")
	home.toggle_night()
	await _wait(home.NAP_SECONDS + 2.0)
	check(_asleep(home) == 3 and not home._napping, "the light turned off: they sleep for the night, nobody wakes them")
	home.toggle_night()
	await _wait(0.2)
	Settings.session_limit_min = 15
	Journal._bedtime_sent = true
	Journal._bed_day = Journal._day_key()
	_away(7.0)
	home = await _open(HOME)
	await _wait(0.3)
	check(is_instance_valid(home._bed_blocker) and not home._napping and home._pit._last_key == "PIT_BEDTIME",
		"time is up: the sleep screen, no glad wake-up")
	Journal.reset_session()
	Settings.session_limit_min = 0
	await _wait(0.2)

	print("each child their own time away")
	await _open("res://scenes/WorldMap.tscn")   # (turns change off the nest: it writes its creatures as it goes)
	var other := SaveManager.add_profile()
	SaveManager.switch_profile(other)
	Settings.onboarding_done = true
	Settings.first_meal_done = true
	Settings.tent_told = true
	SaveManager.save_creature(fake.creature("blob", 4))
	_away(7.0)
	home = await _open(HOME)
	check(home.creatures.size() == 1 and home._napping and home._pit._last_key == "PIT_ASLEEP_ONE",
		"the other child's one creature naps: Pıtpıt speaks of one (%s)" % home._pit._last_key)
	check(await _until(func(): return not home._napping, home.NAP_SECONDS + 3.0) and home._pit._last_key == "PIT_WELCOME_BACK_ONE",
		"and of one glad to see them (%s)" % home._pit._last_key)
	var left := Time.get_unix_time_from_system()
	await _open("res://scenes/WorldMap.tscn")
	SaveManager.switch_profile("p0")
	var mine: Variant = SafeFile.read_json(Journal._path)
	check(mine is Dictionary and absf(float(mine.get("last_seen", 0.0)) - left) < 60.0,
		"the first child was here until the other's turn: their journal says so")
	home = await _open(HOME)
	check(not home._napping, "so back to the first child right away is no welcome")
	var path := SaveManager.profile_root(other).path_join("journal.json")
	var theirs: Variant = SafeFile.read_json(path)
	check(theirs is Dictionary and absf(float(theirs.get("last_seen", 0.0)) - left) < 60.0, "and the other child's says when they left")


## This child was last here `hours` ago: their journal says so, read again
## (as when the app opens or it is their turn).
func _away(hours: float) -> void:
	var path: String = Journal._path
	var d: Variant = SafeFile.read_json(path)
	var j: Dictionary = d if d is Dictionary else {"days": {}}
	j["last_seen"] = Time.get_unix_time_from_system() - hours * HOUR
	SafeFile.write_json(path, j)
	Journal.reload()


func _asleep(home: Node) -> int:
	return home.creatures.filter(func(c): return c.state == Creature.State.SLEEP).size()


func _hearts(c: Creature) -> int:
	return c.get_children().filter(func(n): return n is Label and n.text == "❤️" and not n.is_queued_for_deletion()).size()


## Waits until `cond` holds, up to `sec` seconds; whether it did.
func _until(cond: Callable, sec: float) -> bool:
	var t := 0.0
	while not cond.call():
		if t >= sec:
			return false
		await get_tree().create_timer(0.05).timeout
		t += 0.05
	return true


## A finger on the screen, through the input system (as the monkey taps).
func _tap(p: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = get_viewport().get_final_transform() * p
		e.global_position = e.position
		Input.parse_input_event(e)
		await get_tree().process_frame


func _open(path: String) -> Node:
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	return get_tree().current_scene


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout
