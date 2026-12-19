extends Node
## Driver for tests/Monkey.tscn (lives on the root, survives scene changes).

class ErrorCounter extends Logger:
	var errors: Array[String] = []
	var _mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var where := ""
		for bt in script_backtraces:
			if bt.get_frame_count() > 0:
				where += " <- %s:%d %s()" % [bt.get_frame_file(0), bt.get_frame_line(0), bt.get_frame_function(0)]
		_mutex.lock()
		errors.append("%s:%d %s() %s %s%s" % [file, line, function, code, rationale, where])
		_mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass


const HOP_EVERY := 12.0
const HOPS := [
	"res://scenes/Home.tscn", "res://scenes/WorldMap.tscn", "res://scenes/Story.tscn", "res://scenes/DrawStudio.tscn",
	"res://scenes/minigames/Balloons.tscn", "res://scenes/minigames/CakeMaker.tscn", "res://scenes/minigames/DanceParty.tscn",
	"res://scenes/minigames/DinoTracks.tscn", "res://scenes/minigames/HideSeek.tscn", "res://scenes/minigames/LavaJump.tscn",
	"res://scenes/minigames/OceanHide.tscn", "res://scenes/minigames/ShadowMatch.tscn", "res://scenes/minigames/SnowSlide.tscn",
	"res://scenes/minigames/StarJump.tscn", "res://scenes/Intro.tscn",
]

var fake := FakeDrawings.new(11)
var _rng := RandomNumberGenerator.new()
var _log := ErrorCounter.new()
var _actions := {}
var _scenes := {}
var _last := ""
var _hops := 0
var _samples: Array = []   # on the nest: [creatures, nodes, orphans, objects, MB]
var _beds := 0             # --bedtime: how often time ran out
var _asleep := 0           # and the nest was found asleep when a grown-up came
var _tent_opens := 0       # --creatures past the nest's 12: the tent was opened
var _tent_picks := 0       # and one was brought out of it
var _turns := 0            # --children: another child took over ("who's playing?")
var _aways := 0            # the app left in the background for hours (Journal.LONG_AWAY)
var _naps := {}            # nests seen napping after that (instance ids)
const HOME := "res://scenes/Home.tscn"
var _last_pos := Vector2.ZERO


func _ready() -> void:
	var seconds := 60.0
	var fresh := false
	var bedtime := false
	var sound := false
	var count := 4
	var lang := "tr"
	var children := 1
	_rng.seed = 7
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seconds="):
			seconds = float(a.get_slice("=", 1))
		elif a.begins_with("--seed="):
			_rng.seed = int(a.get_slice("=", 1))
		elif a == "--fresh":
			fresh = true  # first launch: no creatures, onboarding, intro
		elif a == "--bedtime":
			bedtime = true  # the time reminder runs out now and then, wherever the child is
		elif a.begins_with("--creatures="):
			count = maxi(1, int(a.get_slice("=", 1)))  # past Home.MAX_OUT the rest wait in the tent
		elif a == "--sound":
			sound = true  # creature voices, music and the little sounds play (to the Dummy driver)
		elif a.begins_with("--lang="):
			lang = a.get_slice("=", 1)  # tr, en or bi (both): the words and Pıtpıt's lines
		elif a.begins_with("--children="):
			# brothers and sisters, new ones: "who's playing?" now and then, a new child's egg
			children = clampi(int(a.get_slice("=", 1)), 1, SaveManager.MAX_PROFILES)
		elif a.begins_with("--art="):
			Art.root = a.get_slice("=", 1).trim_suffix("/") + "/"  # drawn pictures (tests/fake_art.gd)
	OS.add_logger(_log)
	# a child with a few creatures; sound off so headless runs stay quiet
	SaveManager.switch_profile("p0")
	for c in SaveManager.list_creatures():
		SaveManager.delete_creature(c["id"])
	SaveManager.clear_draft()
	GameData.draft = {}
	if not fresh:
		for i in count:
			SaveManager.save_creature(fake.creature(["blob", "biped", "quadruped", "flyer"][i % 4], i))
	for pr in SaveManager.profiles.duplicate():
		SaveManager.remove_profile(pr["id"])   # (all but the first child)
	for i in children - 1:
		SaveManager.add_profile()
	SaveManager.profile_changed.connect(func(): _turns += 1)
	Settings.onboarding_done = not fresh
	Settings.voice = false   # (no speech: on a desktop that is the system's own voice)
	Settings.sound = sound
	Settings.music = sound
	Settings.session_limit_min = 1 if bedtime else 0
	Settings.language_mode = lang
	Settings.apply_locale()
	Journal.reset_session()
	Journal.welcomes = true   # (off in tests unless asked: the app left for hours, below)
	get_tree().change_scene_to_file("res://scenes/Main.tscn")
	await wait(1.5)
	var t0 := Time.get_ticks_msec()
	var n := 0
	var next_hop := HOP_EVERY
	var next_bed := _rng.randf_range(5.0, 15.0)
	var wake_at := -1.0
	var next_away := _rng.randf_range(8.0, 20.0)
	while Time.get_ticks_msec() - t0 < seconds * 1000.0:
		var now := (Time.get_ticks_msec() - t0) / 1000.0
		if bedtime and wake_at < 0.0 and now > next_bed:
			Journal.session_seconds = 60.0  # time is up, on whatever screen this is
			wake_at = now + _rng.randf_range(3.0, 8.0)
			_beds += 1
		elif bedtime and wake_at >= 0.0 and now > wake_at:
			var sc := get_tree().current_scene
			if sc != null and sc.scene_file_path == HOME and is_instance_valid(sc.get("_bed_blocker")):
				_asleep += 1
			Journal.reset_session()  # a grown-up's OK
			wake_at = -1.0
			next_bed = now + _rng.randf_range(5.0, 15.0)
		if now > next_away:
			# the app left in the background for hours, on whatever screen: the
			# creatures napped and wake up glad (now, or when the nest next opens)
			next_away = now + _rng.randf_range(15.0, 35.0)
			Journal._left_at = Time.get_unix_time_from_system() - 7 * 3600.0
			Journal._came_back()
			_aways += 1
		var shown := get_tree().current_scene
		if shown != null and shown.scene_file_path == HOME and shown.get("_napping"):
			_naps[shown.get_instance_id()] = true
		# random taps rarely reach the mini-games: hop to a random screen now and then
		if (Time.get_ticks_msec() - t0) / 1000.0 > next_hop:
			next_hop += HOP_EVERY
			var cs := SaveManager.list_creatures()
			if children > 1 and (cs.is_empty() or _rng.randi() % 4 == 0):
				# another child's turn (the taps choose whose): a child with
				# nothing to hop with yet is handed on too
				get_tree().change_scene_to_file("res://scenes/Profiles.tscn")
				await wait(1.0)
			elif not cs.is_empty():
				get_tree().set_meta("play_creature", cs[_rng.randi() % cs.size()]["id"])
				# every other hop lands on the nest: a leak sample there
				_hops += 1
				var home := _hops % 2 == 0
				get_tree().change_scene_to_file(HOME if home else HOPS[_rng.randi() % HOPS.size()])
				await wait(1.0)
				if home:
					await wait(0.5)
					_samples.append([cs.size(), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
						Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
						Performance.get_monitor(Performance.OBJECT_COUNT),
						Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
		var scene := get_tree().current_scene
		if scene == null:
			await wait(0.3)
			continue
		_scenes[scene.scene_file_path.get_file()] = _scenes.get(scene.scene_file_path.get_file(), 0) + 1
		var before := _log.errors.size()
		await act()
		_watch_tent(scene)
		if _log.errors.size() > before:
			print("  after %s at %s in %s: %s" % [_last, _last_pos, scene.scene_file_path.get_file() if is_instance_valid(scene) else "?", _log.errors[-1]])
		n += 1
	var errs := _log.errors.duplicate()
	print("MONKEY: %d actions in %.0f s, scenes %s" % [n, seconds, _scenes])
	print("MONKEY actions: %s" % _actions)
	if _tent_opens > 0 or count > 12:
		print("MONKEY tent: opened %d times, %d brought out" % [_tent_opens, _tent_picks])
	if children > 1:
		var made := SaveManager.profiles.filter(func(pr): return pr["id"] != "p0" and SaveManager.count_creatures(pr["id"]) > 0).size()
		print("MONKEY children: %d, another took over %d times, %d of the %d new ones drew a creature" % [children, _turns, made, children - 1])
	if bedtime:
		print("MONKEY bedtime: time ran out %d times, the nest was asleep %d of %d times a grown-up came" % [_beds, _asleep, _beds - (1 if wake_at >= 0.0 else 0)])
	print("MONKEY away: the app left for hours %d times, %d nests napped and woke glad" % [_aways, _naps.size()])
	var uniq := {}
	for e in errs:
		uniq[e] = uniq.get(e, 0) + 1
	for e in uniq:
		print("  ERROR x%d: %s" % [uniq[e], e])
	# leaks: the nest should look the same every time we come back to it
	# (same creature count -> about the same nodes; orphans must not pile up)
	var leak := false
	if _samples.size() >= 3:
		for smp in _samples:
			print("  nest: %d creatures, %d nodes, %d orphans, %d objects, %.1f MB" % smp)
		var a: Array = _samples[1]   # skip the first visit (caches warming up)
		var b: Array = _samples[-1]
		var per := float(b[1] - a[1]) / maxf(1.0, float(a[1]))
		print("MONKEY LEAK: nodes %+d (%.0f%%), orphans %d -> %d, objects %+d, memory %+.1f MB (creatures %d -> %d)" % [
			b[1] - a[1], per * 100.0, a[2], b[2], b[3] - a[3], b[4] - a[4], a[0], b[0]])
		leak = b[2] > a[2] + 20 or (a[0] == b[0] and per > 0.15)
	var ok := errs.is_empty() and not leak
	print("MONKEY RESULT: %s (%d errors%s)" % ["OK" if ok else "FAIL", errs.size(), ", leak" if leak else ""])
	if children > 1:   # the open screen saves into its own child's folder first
		get_tree().unload_current_scene()
		await get_tree().process_frame
		SaveManager.switch_profile("p0")
		for pr in SaveManager.profiles.duplicate():
			SaveManager.remove_profile(pr["id"])
	# the 1-minute reminder and a bedtime are saved: the next test must not wake up in bed
	# (nor in another language)
	Settings.session_limit_min = 0
	Settings.language_mode = "tr"
	Settings.apply_locale()
	Settings.save()
	Journal.reset_session()
	if sound:   # what still plays is let go first, or it is reported as leaked
		Settings.sound = false   # (nothing new starts meanwhile; not saved)
		for p in get_tree().root.find_children("*", "AudioStreamPlayer", true, false):
			p.stop()
		await wait(0.3)
	get_tree().quit(0 if ok else 1)


func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func vp() -> Vector2:
	return get_viewport().get_visible_rect().size


func rand_point() -> Vector2:
	return Vector2(_rng.randf() * vp().x, _rng.randf() * vp().y)


## Buttons live along the edges: bias some taps there.
func edge_point() -> Vector2:
	var s := vp()
	match _rng.randi() % 4:
		0: return Vector2(_rng.randf() * s.x, _rng.randf_range(0, 130))
		1: return Vector2(_rng.randf() * s.x, s.y - _rng.randf_range(0, 130))
		2: return Vector2(_rng.randf_range(0, 160), _rng.randf() * s.y)
		_: return Vector2(s.x - _rng.randf_range(0, 160), _rng.randf() * s.y)


## Counts the tent's openings and the creatures brought out of it (a crowded
## nest, --creatures past Home.MAX_OUT).
func _watch_tent(scene) -> void:   # (untyped: it may have been freed by the action)
	if not is_instance_valid(scene) or scene.scene_file_path != HOME:
		return
	for p in scene.get_children():
		if p is TentPanel and not p.has_meta("monkey_seen"):
			p.set_meta("monkey_seen", true)
			_tent_opens += 1
			p.picked.connect(func(_d): _tent_picks += 1)


func act() -> void:
	var r := _rng.randf()
	var kind: String
	if r < 0.35:
		kind = "tap"
		await tap(rand_point())
	elif r < 0.6:
		kind = "edge_tap"
		await tap(edge_point())
	elif r < 0.8:
		kind = "drag"
		await drag(rand_point(), rand_point())
	elif r < 0.88:
		kind = "creature"
		var cs := get_tree().current_scene.find_children("*", "Creature", true, false)
		if cs.is_empty():
			await tap(rand_point())
		else:
			var c: Creature = cs[_rng.randi() % cs.size()]
			if is_instance_valid(c) and c.is_inside_tree():
				await tap(get_viewport().get_canvas_transform() * c.body_center_global())
	elif r < 0.93:
		kind = "hold"
		var p := rand_point()
		press(p, true)
		await wait(_rng.randf_range(0.5, 2.5))
		press(p, false)
	else:
		kind = "back"
		BackKey.go_back()
	_actions[kind] = _actions.get(kind, 0) + 1
	_last = kind
	await wait(_rng.randf_range(0.03, 0.35))


func tap(p: Vector2) -> void:
	press(p, true)
	await wait(0.05)
	press(p, false)


func drag(a: Vector2, b: Vector2) -> void:
	press(a, true)
	var steps := _rng.randi_range(4, 14)
	for i in steps:
		await get_tree().process_frame
		move(a.lerp(b, float(i + 1) / steps))
	press(b, false)


func press(p: Vector2, down: bool) -> void:
	_last_pos = p
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = get_viewport().get_final_transform() * p
	e.global_position = e.position
	Input.parse_input_event(e)


func move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = get_viewport().get_final_transform() * p
	e.global_position = e.position
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(e)
