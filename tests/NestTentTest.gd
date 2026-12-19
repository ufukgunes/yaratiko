extends Node
## A full nest (Home.MAX_OUT): the creatures cared for last are out, the rest
## rest in the tent (⛺); a tap there brings one out and the one cared for
## longest ago goes in, and the nest is the same when opened again; Pıtpıt
## tells of the tent once (not at bedtime); one coming out as night falls
## sleeps with the others. The grown-ups' corner
## lists every creature, the tent's too, its pictures coming one a frame, and
## deletes one there; the word book's names wrap, its ✕ stays on the screen;
## a word on screen keeps clear of Pıtpıt's bubble under the open food tray.
## A reset there starts this child over, firsts too; a brother or sister on
## the device keeps theirs, and the warning says so.
## Run: godot --headless --path . --audio-driver Dummy res://tests/NestTentTest.tscn -- --test
## Exit code 0 = all checks passed.

const ScriptErrors := preload("res://tests/ScriptErrors.gd")
const COUNT := 15

var failures := 0
var script_errors := ScriptErrors.new()
var ids: Array[String] = []   # by when they were cared for, longest ago first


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
	for pr in SaveManager.profiles.duplicate():
		SaveManager.remove_profile(pr["id"])   # (all but the first child)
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
	var skels := ["blob", "biped", "quadruped", "flyer", "swimmer"]
	for i in COUNT:
		var d := fake.creature(skels[i % skels.size()], i)
		d["needs"] = {"hunger": 0.725, "energy": 0.825, "joy": 0.775}
		d["played"] = 1_700_000_000 + i * 60
		SaveManager.save_creature(d)
		ids.append(d["id"])
	await _run()
	await _open("res://scenes/WorldMap.tscn")   # (out of the nest before its creatures go)
	for c in SaveManager.list_creatures():
		SaveManager.delete_creature(c["id"])
	failures += script_errors.report()
	print("NEST TENT RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAILED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _run() -> void:
	var home := await _open("res://scenes/Home.tscn")
	var max_out: int = home.MAX_OUT
	var resting := COUNT - max_out
	check(home.creatures.size() == max_out and _out(home) == _as_set(ids.slice(resting)), "%d out: the ones cared for last" % max_out)
	check(_resting(home) == _as_set(ids.slice(0, resting)) and home._resting[0]["id"] == ids[resting - 1],
		"%d in the tent, the one cared for last first" % resting)
	check(home._tent_btn.visible and home._tent_badge.text.strip_edges() == str(resting), "the tent shows, counting them")
	var screen: Rect2 = home.get_viewport_rect()
	check(screen.encloses(home._tent_btn.get_global_rect()) and screen.encloses(home._tent_badge.get_global_rect()),
		"the tent and its count stay on the screen (%s)" % home._tent_badge.get_global_rect())
	# a tap on ⛺ opens it: a page of them, each drawn in turn
	await _tap(home._tent_btn.get_global_rect().get_center())
	await _wait(0.5)
	var tent: TentPanel = _child(home, "TentPanel")
	var cells: Array = _cells(tent) if tent else []
	check(cells.size() == resting and cells.all(func(c): return c.find_child("Still", false, false) != null), "the tent shows the %d, each as it looks" % resting)
	check(BackKey.go_back() == "panel" and tent.is_queued_for_deletion(), "back closes the tent")
	await _wait(0.2)
	# one comes out; the one cared for longest ago of those out goes in
	home.open_tent()
	await _wait(0.2)
	tent = _child(home, "TentPanel")
	var first: String = ids[0]
	var cell: Button = _cells(tent).filter(func(c): return tent.resting[c.get_index()]["id"] == first)[0]
	cell.pressed.emit()
	await _wait(1.0)
	var gone: String = ids[resting]
	check(home.creatures.size() == max_out and first in _out(home) and not gone in _out(home), "a tap: it comes out, and the one cared for longest ago goes in")
	check(home._resting[0]["id"] == gone and home._tent_badge.text.strip_edges() == str(resting) and _child(home, "TentPanel") == null,
		"it is first in the tent now, the tent closed")
	check(home.world.get_children().filter(func(n): return n is Creature and n.data["id"] == gone).is_empty(), "and it has left the nest")
	await _wait(0.6)
	check(home._tent_btn.scale.is_equal_approx(Vector2.ONE), "the tent nodded once as it went in, and is still now (%s)" % home._tent_btn.scale)
	check(home._focus != null and home._focus.data["id"] == first and home.creatures[0].data["id"] == first, "the one that came out is the child's now, and wanders")
	# the same nest next time, at bedtime: Pıtpıt keeps quiet of the tent (as
	# if one went in unseen), and tells of it the next time the nest opens
	home = await _open("res://scenes/WorldMap.tscn")
	var gone_name: String = SaveManager.load_creature(gone).get("name", "")
	Settings.tent_told = false
	Settings.session_limit_min = 1
	Journal.session_seconds = 60.0   # (time is up: off to the nest)
	await _wait(1.0)
	home = get_tree().current_scene
	check(home.scene_file_path == "res://scenes/Home.tscn" and first in _out(home) and gone in _resting(home), "opened again: the same ones out")
	await _wait(4.0)
	check(is_instance_valid(home._bed_blocker) and home._pit._last_key == "PIT_BEDTIME" and not Settings.tent_told,
		"at bedtime Pıtpıt says nothing of the tent (%s)" % home._pit._last_key)
	Journal.reset_session()   # (a grown-up's OK)
	Settings.session_limit_min = 0
	await _wait(0.2)
	home = await _open("res://scenes/WorldMap.tscn")
	home = await _open("res://scenes/Home.tscn")
	var tap_line: String = home._pit._last_key
	await _wait(4.2)
	check(tap_line == "PIT_TAP_CREATURE" and home._resting[0]["id"] == gone and home._pit._last_key == "PIT_TENT"
		and home._pit._last_args == [gone_name] and Settings.tent_told,
		"the next time: Pıtpıt tells of it, naming the one that went in last (%s, then %s %s)" % [tap_line, home._pit._last_key, home._pit._last_args])
	# care keeps one out
	var pat: Creature = home.creatures.filter(func(c): return c.data["id"] == ids[resting + 1])[0]
	var before := int(pat.data.get("played", 0))
	home._on_pet(pat)
	check(int(pat.data.get("played", 0)) > before, "a pat: cared for just now")
	# night falls while one flies out of the tent: it sleeps with the others
	var late: Dictionary = home._resting[0]
	home.bring_out(late)
	home.toggle_night()
	await _wait(1.0)
	var owl: Creature = home._find(late["id"])
	check(owl != null and owl.state == Creature.State.SLEEP and not owl.auto_wander,
		"night falls as one comes out: it sleeps with the others (%s)" % (Creature.State.keys()[owl.state] if owl else "gone"))
	home.toggle_night()
	await _wait(0.9)
	# a game played with one is care too: it stays out
	var player: Creature = home.creatures.back()
	var pid: String = player.data["id"]
	var was := int(player.data.get("played", 0))
	home._focus = player
	home._start_game(home.BALLOON_SCENE)
	await _wait(1.0)
	check(int(SaveManager.load_creature(pid).get("played", 0)) > was, "a game played with one: cared for just now")
	home = await _open("res://scenes/Home.tscn")
	check(home._find(pid) != null and home.creatures[0].data["id"] == pid, "and back in the nest it is out, first")
	# the grown-ups' corner: everyone, the tent's too
	home.open_parent_zone()
	await get_tree().process_frame
	await get_tree().process_frame
	var zone: ParentZone = _child(home, "ParentZone")
	check(zone != null and zone.creatures.size() == COUNT, "the grown-ups' corner lists all %d" % COUNT)
	var lone_stats: Label = zone.find_child("Stats", true, false) if zone else null
	check(lone_stats != null and not lone_stats.text.begins_with(SaveManager.profile_icon()),
		"an only child's report needs no animal (%s)" % (lone_stats.text if lone_stats else "no report"))
	zone._exported("", true)
	check(zone._status.text == tr("EXPORT_FAILED"), "an export the device had no room for says so (%s)" % zone._status.text)
	# its pictures fill in one a frame, not all in the frame it opens
	var queued: int = zone._thumbs.size() if zone else 0
	for i in 600:
		if zone == null or (zone._thumbs.is_empty() and not zone._drawing_thumbs):
			break
		await get_tree().process_frame
	var thumbs: Array = zone.find_children("Thumb", "", true, false) if zone else []
	check(queued >= COUNT - 4 and thumbs.size() == COUNT and thumbs.all(func(t): return t.get_child_count() == 1),
		"its pictures come one a frame (%d of %d still to draw after two frames), then all %d there" % [queued, COUNT, thumbs.size()])
	var rest_d: Dictionary = home._resting.back()
	var rest_name := str(rest_d.get("name", "?"))
	var del := _delete_button(zone, rest_d["id"])
	del.pressed.emit()
	check(del.text == "❓" and rest_d["id"] in _resting(home) and zone._status.text == tr("PARENT_CREATURE_DELETE_INFO") % rest_name,
		"🗑 once: it only asks, saying what goes (%s)" % zone._status.text)
	del.pressed.emit()
	check(not rest_d["id"] in _resting(home) and not FileAccess.file_exists("%s/%s.json" % [SaveManager.CREATURE_DIR, rest_d["id"]])
		and home._tent_badge.text.strip_edges() == str(resting - 1), "twice: one in the tent is gone from it and from the device")
	check(zone._status.text == tr("PARENT_CREATURE_DELETED") % rest_name and _delete_button(zone, rest_d["id"]) == null,
		"and the corner says so, its row gone (%s)" % zone._status.text)
	var gone_out: String = home.creatures.back().data["id"]
	var next_out: String = home._resting[0]["id"]
	zone.creature_deleted.emit(gone_out)
	await get_tree().process_frame
	check(home.creatures.size() == max_out and next_out in _out(home) and not gone_out in _out(home) and home._resting.size() == resting - 2
		and home._tent_badge.text.strip_edges() == str(resting - 2), "deleting one that is out: the tent's next comes out to its place")
	zone.queue_free()
	await _wait(0.2)
	# a full nest's word book: the names wrap, ✕ stays on the screen
	var book := WordBook.new(home.creatures)
	home.add_child(book)
	await _wait(0.3)
	var vp: Rect2 = home.get_viewport_rect()
	var close: Button = book.find_children("*", "Button", true, false).filter(func(b): return b.text == "✕")[0]
	check(vp.encloses(close.get_global_rect()), "the word book of a full nest: ✕ on the screen (%s)" % close.get_global_rect())
	book.queue_free()
	await _wait(0.2)
	# a word on screen keeps clear of Pıtpıt's bubble: under the open food
	# tray the bubble comes up where a long word stands (bilingual, the
	# creature on the left), as when a food it dislikes is eaten
	Settings.language_mode = "bi"
	home._show_tray(home._food_panel)
	await _wait(0.5)   # (Pıtpıt steps down under the tray)
	var eater: Creature = home.creatures[0]
	eater.auto_wander = false
	# (a headless screen is square, 1280×1280: the creature is lifted to
	# where a 16:9 screen has it, its word at Pıtpıt's height)
	eater.position += Vector2(330.0, home._pit.position.y + 230.0) - eater.face.global_position
	home._show_word("apple", eater)
	home._pit.say("PIT_YUCK", 3.0, [], false)
	await _wait(0.5)
	var word_r := Rect2(home._word_label.position, home._word_label.size)
	var bubble_r := Rect2(home._pit.position + home._pit.bubble.position, home._pit.bubble.size)
	check(home._word_label.visible and home._pit.bubble.visible and not word_r.intersects(bubble_r) and vp.encloses(word_r),
		"a word on screen keeps clear of Pıtpıt's bubble under the open tray (word %s, bubble %s)" % [word_r, bubble_r])
	Settings.language_mode = "tr"
	home._show_tray(null)
	await _wait(0.4)
	# a new one arrives (just drawn): it is welcomed with one more out, then
	# the one cared for longest ago walks into the tent, in sight
	var newbie := FakeDrawings.new(3).creature("biped", 40)
	newbie["played"] = int(Time.get_unix_time_from_system()) + 5
	SaveManager.save_creature(newbie)
	get_tree().set_meta("new_creature", newbie["id"])
	Settings.tent_told = false   # (as for a child none of whose creatures has rested yet)
	home = await _open("res://scenes/Home.tscn")
	var crowd: int = home.creatures.size()
	var oldest: Creature = null
	for c in home.creatures:
		if c.data["id"] != newbie["id"] and (oldest == null or int(c.data.get("played", 0)) < int(oldest.data.get("played", 0))):
			oldest = c
	var oldest_id: String = oldest.data["id"] if oldest else ""
	var oldest_name: String = oldest.data.get("name", "") if oldest else ""   # (it leaves the nest: freed)
	await _wait(3.2)
	check(crowd == max_out + 1 and home.creatures.size() == max_out and newbie["id"] in _out(home)
		and home._resting[0]["id"] == oldest_id and not oldest_id in _out(home),
		"a new one arrives: welcomed with one more out (%d), then the one cared for longest ago walks into the tent" % crowd)
	var first_line: String = home._pit._last_key
	await _wait(2.8)
	check(first_line == "PIT_HUNGRY" and home._pit._last_key == "PIT_TENT" and home._pit._last_args == [oldest_name] and Settings.tent_told,
		"Pıtpıt says where it went, the first time, after the newcomer's \"hungry\" (%s, then %s %s)" % [first_line, home._pit._last_key, home._pit._last_args])
	# a fresh start from the grown-ups' corner, some resting in the tent; a
	# brother or sister on the device keeps theirs (made in one go: the nest
	# must not save while the other child is in)
	var sib := SaveManager.add_profile()
	SaveManager.switch_profile(sib)
	var theirs := FakeDrawings.new(4).creature("blob", 1)
	SaveManager.save_creature(theirs)
	Settings.onboarding_done = true
	Settings.first_meal_done = true
	Settings.tent_told = true
	Settings.habitat = "ocean"
	Settings.save()
	SaveManager.switch_profile("p0")
	Settings.habitat = "space"   # (where this child's nest went: the reset brings it home)
	home.open_parent_zone()
	await _wait(0.3)
	var rz: ParentZone = _child(home, "ParentZone")
	var rz_stats: Label = rz.find_child("Stats", true, false)
	check(rz_stats.text.begins_with(SaveManager.profile_icon() + " "),
		"with a brother or sister, the report starts with whose it is (%s)" % rz_stats.text)
	rz.reset_button.pressed.emit()
	await _wait(0.2)
	check(sib != "" and SaveManager.profile_icon() in rz._status.text and rz._status.text != tr("PARENT_RESET_INFO"),
		"with a brother or sister, the warning says only this child's go (%s)" % rz._status.text)
	rz.reset_button.pressed.emit()
	await _wait(1.0)
	check(SaveManager.list_creatures().is_empty() and get_tree().current_scene.scene_file_path != "res://scenes/Home.tscn",
		"a fresh start with some in the tent: every creature gone, the app starts over (%s)" % get_tree().current_scene.scene_file_path)
	check(not Settings.onboarding_done and not Settings.first_meal_done and not Settings.tent_told and Settings.habitat == "meadow",
		"and this child's firsts start over, their nest back in the meadow (%s)" % Settings.habitat)
	SaveManager.switch_profile(sib)
	var kept := SaveManager.list_creatures()
	check(kept.size() == 1 and kept[0]["id"] == theirs["id"] and Settings.onboarding_done and Settings.first_meal_done and Settings.tent_told
		and Settings.habitat == "ocean", "the other child's creatures, firsts and world stay as they were")
	SaveManager.delete_creature(theirs["id"])
	SaveManager.switch_profile("p0")
	SaveManager.remove_profile(sib)
	Settings.onboarding_done = true   # (as the other tests expect it)
	Settings.first_meal_done = true
	Settings.save()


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


## The tent's creatures on its page (one button each).
func _cells(tent: TentPanel) -> Array:
	return tent._grid.get_children().filter(func(c): return not c.is_queued_for_deletion())


## The 🗑 on a creature's row in the grown-ups' corner (null: no such row).
func _delete_button(zone: ParentZone, id: String) -> Button:
	for row in zone._list.get_children():
		if row.get_meta("creature_id", "") == id and not row.is_queued_for_deletion():
			return row.find_child("Delete", false, false)
	return null


func _out(home: Node) -> Dictionary:
	return _as_set(home.creatures.map(func(c): return c.data["id"]))


func _resting(home: Node) -> Dictionary:
	return _as_set(home._resting.map(func(d): return d["id"]))


func _as_set(a: Array) -> Dictionary:
	var s := {}
	for x in a:
		s[x] = true
	return s


func _child(n: Node, cls: String) -> Node:
	for c in n.get_children():
		if c.get_script() and c.get_script().get_global_name() == cls and not c.is_queued_for_deletion():
			return c
	return null


func _open(path: String) -> Node:
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	return get_tree().current_scene


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout
