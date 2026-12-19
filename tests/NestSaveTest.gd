extends Node
## The nest writes its creatures' files a little at a time (Home.SAVE_STEP):
## a file only when something in it changed, a word learned or a need moved
## a step; leaving the nest writes only those and hands the others' needs
## over (SaveManager.carry_needs); going to the background writes them all.
## Run: godot --headless --path . --audio-driver Dummy res://tests/NestSaveTest.tscn -- --test
## Exit code 0 = all checks passed.

const ScriptErrors := preload("res://tests/ScriptErrors.gd")
const COUNT := 4

var failures := 0
var script_errors := ScriptErrors.new()
var ids: Array[String] = []
var _marks := {}   # creature id -> the mark last put in its file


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
	SaveManager.switch_profile("p0")
	for c in SaveManager.list_creatures():
		SaveManager.delete_creature(c["id"])
	Settings.onboarding_done = true
	Settings.first_meal_done = true
	Settings.session_limit_min = 0
	Settings.habitat = "meadow"
	Settings.voice = false
	Settings.sound = false
	Journal.reset_session()
	var fake := FakeDrawings.new(9)
	var skels := ["blob", "biped", "quadruped", "flyer"]
	for i in COUNT:
		var d := fake.creature(skels[i], i)
		# each need in the middle of a step: a few seconds' fading moves none
		d["needs"] = {"hunger": 0.725, "energy": 0.825, "joy": 0.775}
		SaveManager.save_creature(d)
		ids.append(d["id"])
	await _run()
	for id in ids:
		SaveManager.delete_creature(id)
	failures += script_errors.report()
	print("NEST SAVE RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAILED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _run() -> void:
	var home := await _open("res://scenes/Home.tscn")
	var by_id := {}
	for c in home.creatures:
		by_id[c.data["id"]] = c
	check(by_id.size() == COUNT, "the nest has its %d creatures" % COUNT)
	# a mark on every file: a file the nest writes loses it
	for id in ids:
		_mark_file(id)
	await _wait(1.0)   # every creature looked at twice
	check(ids.all(_marked), "nothing changed: no file written")
	var a: Creature = by_id[ids[0]]
	CreatureBrain.learn(a.data, "bubble")   # (as in the bath: no save of its own)
	await _wait(home.SAVE_STEP * COUNT + 0.3)
	check(not _marked(ids[0]) and "bubble" in _on_disk(ids[0]).get("words", []), "a word learned is written within a round")
	var b: Creature = by_id[ids[1]]
	b.data["needs"]["hunger"] -= 0.06
	await _wait(home.SAVE_STEP * COUNT + 0.3)
	check(not _marked(ids[1]) and absf(float(_on_disk(ids[1])["needs"]["hunger"]) - float(b.data["needs"]["hunger"])) < 0.01,
		"a need moved a step is written")
	check(_marked(ids[2]) and _marked(ids[3]), "the others are left alone")
	# leaving at once: a need moved less than a step, a new name
	_mark_file(ids[0])
	_mark_file(ids[1])
	var c: Creature = by_id[ids[2]]
	var d: Creature = by_id[ids[3]]
	c.data["needs"]["hunger"] -= 0.01
	var hunger := float(c.data["needs"]["hunger"])
	d.data["name"] = "Zuzu"
	await _open("res://scenes/WorldMap.tscn")
	check(_marked(ids[2]) and float(_on_disk(ids[2])["needs"]["hunger"]) == 0.725, "leaving: a need moved less than a step is not written...")
	check(is_equal_approx(float(SaveManager.load_creature(ids[2])["needs"]["hunger"]), hunger), "...but read back with the creature")
	check(not _marked(ids[3]) and _on_disk(ids[3]).get("name") == "Zuzu", "leaving: any other change is written")
	check(_marked(ids[0]) and _marked(ids[1]), "leaving: unchanged creatures are not written")
	home = await _open("res://scenes/Home.tscn")
	var back: Array = home.creatures.filter(func(k): return k.data["id"] == ids[2])
	check(back.size() == 1 and absf(float(back[0].data["needs"]["hunger"]) - hunger) < 0.005, "back in the nest: it has the needs it left with")
	for id in ids:
		_mark_file(id)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
	check(ids.all(func(id): return not _marked(id)), "going to the background: every file written")
	check(absf(float(_on_disk(ids[2])["needs"]["hunger"]) - hunger) < 0.005 and SaveManager._needs.is_empty(), "with the needs it left with")
	await _open("res://scenes/WorldMap.tscn")   # (out of the nest before its creatures go)


func _open(path: String) -> Node:
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	return get_tree().current_scene


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _path(id: String) -> String:
	return "%s/%s.json" % [SaveManager.CREATURE_DIR, id]


func _on_disk(id: String) -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(_path(id)))
	return d if d is Dictionary else {}


## Puts a new mark in the file itself, behind the nest's back: a file the
## nest writes holds what the nest has, never this mark.
func _mark_file(id: String) -> void:
	var d := _on_disk(id)
	_marks[id] = randi()
	d["test_mark"] = _marks[id]
	var f := FileAccess.open(_path(id), FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()


func _marked(id: String) -> bool:
	return _on_disk(id).get("test_mark", -1) == _marks.get(id, -2)
