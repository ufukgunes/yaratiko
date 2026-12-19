extends Control
## Yıldız Zıplatma — the Space pack's own mini-game (spec 4: "yer çekimsiz
## zıplama mini oyunu"). Tap where to go: the creature floats up in low
## gravity and drifts toward the tap. Each star caught is counted aloud
## (one…five), so numbers are learned too. No timer, no fail.

const HOME_SCENE := "res://scenes/Home.tscn"
const GOAL := 5
const ON_SCREEN := 3
const LOW_G := 0.45
const CATCH_PX := 80.0

var creature: Creature
var caught := 0
var _stars: Array[Label] = []
var _target_x := 0.0
var _drift := 360.0
var _ground := 0.0
var _done := false
var _pit: PitPit
var _count_label: Label
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	var bg := HabitatBackground.new()
	bg.habitat = "space"
	bg.ground_y = 0.86
	add_child(bg)
	var vp := get_viewport_rect().size
	_ground = vp.y * 0.84

	var data := SaveManager.load_creature(get_tree().get_meta("play_creature", ""))
	if data.is_empty():
		var all := SaveManager.list_creatures()
		data = all[0] if not all.is_empty() else GameData.new_creature("blob")
	creature = CreatureBuilder.build(data, true)
	creature.auto_wander = false
	creature.gravity_scale = LOW_G
	creature.scale = Vector2.ONE * 0.5 / creature.growth_scale()
	creature.wander_bounds = Vector2(80, vp.x - 80)
	creature.position = Vector2(vp.x * 0.5, _ground)
	_target_x = creature.position.x
	add_child(creature)

	for i in ON_SCREEN:
		_spawn_star()

	var back := UiKit.round_button("◀", 84, Color.WHITE, 36)
	back.position = Vector2(20, 20)
	back.pressed.connect(_go_home)
	add_child(back)
	_count_label = Label.new()
	_count_label.add_theme_font_size_override("font_size", 44)
	_count_label.add_theme_stylebox_override("normal", UiKit.box(Color.WHITE, 30, 4))
	add_child(_count_label)
	_update_count()
	_pit = PitPit.new()
	_pit.position = Vector2(vp.x - 200, 150)
	_pit.bubble_side = "left"
	add_child(_pit)
	_pit.say("PIT_STARJUMP", 4.0)


func _spawn_star() -> void:
	var vp := get_viewport_rect().size
	var s := Label.new()
	s.text = "⭐"
	s.add_theme_font_size_override("font_size", 70)
	Art.word_label(s, "star")
	s.size = Vector2(96, 96)
	s.pivot_offset = s.size / 2
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# keep stars apart and inside jump reach
	var pos := Vector2.ZERO
	for attempt in 20:
		pos = Vector2(_rng.randf_range(140, vp.x - 140), _rng.randf_range(vp.y * 0.22, _ground - 190))
		var ok := true
		for o in _stars:
			if o.position.distance_to(pos) < 200:
				ok = false
		if ok:
			break
	s.position = pos - s.size / 2
	s.set_meta("base_y", s.position.y)
	s.scale = Vector2.ZERO
	add_child(s)
	move_child(s, 1)
	_stars.append(s)
	s.create_tween().tween_property(s, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK)


func _unhandled_input(e: InputEvent) -> void:
	if _done:
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_target_x = clampf(e.position.x, 80, get_viewport_rect().size.x - 80)
		if not creature.is_airborne():
			creature.facing = signf(_target_x - creature.position.x) if _target_x != creature.position.x else creature.facing
			var power := jump_power_for(e.position.y)
			creature.jump(power, false)  # jump_power_for assumes no personal factor
			# drift so the creature arrives above the tap right at the peak
			var t_peak := 0.11 + 820.0 * power / (Creature.GRAVITY * LOW_G)
			_drift = clampf(absf(_target_x - creature.position.x) / t_peak, 120.0, 1200.0)


## Jump power so the body peaks around the tapped height (low gravity).
func jump_power_for(tap_y: float) -> float:
	var s := creature.scale.y
	var want := maxf(40.0, (_ground - tap_y) / s - creature.height * creature.growth_scale() * 0.5)
	var v := sqrt(2.0 * Creature.GRAVITY * LOW_G * want)
	return clampf(v / 820.0, 0.5, 1.7)


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for s in _stars:
		s.position.y = float(s.get_meta("base_y")) + sin(t * 2.0 + s.position.x * 0.01) * 8.0
		s.rotation = sin(t * 1.5 + s.position.x) * 0.15
	if _done:
		return
	if creature.is_airborne():
		creature.position.x = move_toward(creature.position.x, _target_x, _drift * delta)
	var body := creature.body_center_global()
	for s in _stars.duplicate():
		if s.position.distance_to(body - s.size / 2) < CATCH_PX:
			_catch(s)


func _catch(s: Label) -> void:
	_stars.erase(s)
	caught += 1
	UiKit.sound("star", 1.3)   # (lighter than a win's star)
	var sp := UiKit.sparkles(30)
	sp.position = s.position + s.size / 2
	add_child(sp)
	sp.emitting = true
	var t := s.create_tween().set_parallel(true)
	t.tween_property(s, "scale", Vector2.ONE * 1.8, 0.25)
	t.tween_property(s, "modulate:a", 0.0, 0.25)
	t.chain().tween_callback(s.queue_free)
	var n: String = GameData.NUMBER_WORDS[mini(caught, GameData.NUMBER_WORDS.size()) - 1]
	CreatureBrain.learn(creature.data, n)
	Speech.say_key(n)
	creature.say("happy")
	_update_count()
	if caught >= GOAL:
		_win()
	elif _stars.size() < ON_SCREEN and caught + _stars.size() < GOAL:
		_spawn_star()


func _update_count() -> void:
	_count_label.text = " ⭐ %d / %d " % [caught, GOAL]
	_count_label.reset_size()
	_count_label.position = Vector2((get_viewport_rect().size.x - _count_label.size.x) / 2, 20)
	UiKit.pop(_count_label, 1.0)


func _win() -> void:
	_done = true
	CreatureBrain.learn(creature.data, "star")
	CreatureBrain.add(creature.data, "joy", 0.4)
	Journal.log_game("starjump")
	Nest.add_stars(1)
	var grew := CreatureBrain.add_xp(creature.data, 3)
	SaveManager.save_creature(creature.data)
	for s in _stars:
		s.queue_free()
	_stars.clear()
	_pit.say("PIT_WOW", 3.0)
	creature.be_happy()
	if grew > 0:
		creature.grow_to(grew)
	var vp := get_viewport_rect().size
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	var again := UiKit.round_button("🔁", 120, UiKit.GO, 56)
	again.pressed.connect(func():
		row.queue_free()
		caught = 0
		_done = false
		_update_count()
		for i in ON_SCREEN:
			_spawn_star())
	row.add_child(again)
	var home := UiKit.round_button("🏠", 120, Color.WHITE, 56)
	home.pressed.connect(_go_home)
	row.add_child(home)
	add_child(row)
	row.reset_size()
	row.position = Vector2((vp.x - row.size.x) / 2, vp.y * 0.35)


func _go_home() -> void:
	SaveManager.save_creature(creature.data)
	get_tree().change_scene_to_file(HOME_SCENE)


## Back button / Esc (see BackKey).
func go_back() -> void:
	_go_home()
