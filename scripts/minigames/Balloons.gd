extends Control
## Balon Yakala (spec 3.3): move the creature under the falling balloons and
## catch the ones of the announced colour. Counts out loud (numbers + colours,
## TR/EN). Wrong colours just bounce away — no fail state, no timer.

const HOME_SCENE := "res://scenes/Home.tscn"
const GOAL := 5
const SPAWN_EVERY := 1.15
## The colours asked for, each with its dot on the count: the meadow's four
## colour words. (Candy Town's pink, purple and orange are its own, for its
## cake game; GameData.COLOR_WORDS has all seven.)
const DOTS := {"red": "🔴", "blue": "🔵", "yellow": "🟡", "green": "🟢"}

var creature: Creature
var target := "red"
var caught := 0
var balloons: Array[Balloon] = []
var _spawn_t := 0.5
var _done := false
var _pit: PitPit
var _count_label: Label
var _layer: Node2D
var _ground := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	var bg := HabitatBackground.new()
	bg.ground_y = 0.88
	add_child(bg)
	_layer = Node2D.new()
	add_child(_layer)
	var vp := get_viewport_rect().size
	_ground = vp.y * 0.86

	var id: String = get_tree().get_meta("play_creature", "")
	var data := SaveManager.load_creature(id)
	if data.is_empty():
		var all := SaveManager.list_creatures()
		data = all[0] if not all.is_empty() else GameData.new_creature("blob")
	creature = CreatureBuilder.build(data, true)
	creature.auto_wander = false
	creature.scale = Vector2.ONE * 0.8
	creature.position = Vector2(vp.x / 2, _ground)
	creature.wander_bounds = Vector2(80, vp.x - 80)
	creature._speed = 520.0
	_layer.add_child(creature)

	var back := UiKit.round_button("◀", 84, Color.WHITE, 36)
	back.position = Vector2(20, 20)
	back.pressed.connect(_go_home)
	add_child(back)

	_count_label = Label.new()
	_count_label.add_theme_font_size_override("font_size", 44)
	_count_label.add_theme_stylebox_override("normal", UiKit.box(Color.WHITE, 30, 4))
	_count_label.position = Vector2(vp.x - 330, 24)
	add_child(_count_label)

	_pit = PitPit.new()
	_pit.position = Vector2(120, 60)
	add_child(_pit)
	_new_round()


func _new_round() -> void:
	caught = 0
	_done = false
	var keys := DOTS.keys()
	target = keys[_rng.randi() % keys.size()]
	_update_count()
	var color_word := GameData.word(target, "en" if Settings.language_mode == "en" else "tr")
	if Settings.language_mode == "bi":
		# the sentence is Turkish: the colour first on its own, in both
		# languages (as the cake game says it), and the sentence after it
		Speech.say_key(target)
	_pit.say("PIT_BALLOON_TARGET", 4.0, [color_word], false)


func _update_count() -> void:
	_count_label.text = " %s  %d / %d " % [DOTS[target], caught, GOAL]


func _unhandled_input(e: InputEvent) -> void:
	if _done:
		return
	if (e is InputEventMouseButton and e.pressed) or (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		creature.walk_to(e.position.x)


func _process(delta: float) -> void:
	if _done:
		return
	var vp := get_viewport_rect().size
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = SPAWN_EVERY * _rng.randf_range(0.8, 1.2)
		_spawn(vp)
	var catch_y := _ground - creature.height * creature.scale.y * creature.growth_scale()
	for b: Balloon in balloons.duplicate():
		if b.position.y > vp.y + 120:
			_remove(b)
			continue
		var near_x := absf(b.position.x - creature.position.x) < 110.0
		var near_y := b.position.y + b.radius > catch_y - 30.0 and b.position.y < _ground - 20.0
		if near_x and near_y and b.velocity.y > 0.0:
			if b.color_key == target:
				_catch(b)
			else:
				b.velocity = Vector2(signf(b.position.x - creature.position.x) * 220.0, -260.0)
				creature.say("giggle")


func _spawn(vp: Vector2) -> void:
	var b := Balloon.new()
	var keys := DOTS.keys()
	# keep the target colour common so small children succeed
	b.color_key = target if _rng.randf() < 0.5 else keys[_rng.randi() % keys.size()]
	b.color = Color(GameData.COLOR_WORDS[b.color_key])
	b.position = Vector2(_rng.randf_range(90, vp.x - 90), -80)
	b.velocity = Vector2(0, _rng.randf_range(85, 130))
	_layer.add_child(b)
	balloons.append(b)


func _remove(b: Balloon) -> void:
	balloons.erase(b)
	b.queue_free()


func _catch(b: Balloon) -> void:
	caught += 1
	UiKit.sound("pop")
	var sp := UiKit.sparkles(30, [b.color, Color.WHITE])
	sp.position = b.position
	_layer.add_child(sp)
	sp.emitting = true
	_remove(b)
	creature.jump(0.8)
	creature.be_happy()
	_update_count()
	UiKit.pop(_count_label, 1.0)
	var num: String = GameData.NUMBER_WORDS[clampi(caught - 1, 0, 4)]
	Speech.say_key(num)
	var big := Label.new()
	big.text = "%d" % caught
	big.add_theme_font_size_override("font_size", 120)
	big.add_theme_color_override("font_color", b.color)
	big.add_theme_color_override("font_outline_color", UiKit.INK)
	big.add_theme_constant_override("outline_size", 14)
	big.position = b.position - Vector2(40, 80)
	add_child(big)
	var t := big.create_tween().set_parallel(true)
	t.tween_property(big, "position:y", big.position.y - 120, 0.9)
	t.tween_property(big, "modulate:a", 0.0, 0.9).set_delay(0.3)
	t.chain().tween_callback(big.queue_free)
	if caught >= GOAL:
		_win()


func _win() -> void:
	_done = true
	for b in balloons.duplicate():
		_remove(b)
	creature.walk_to(get_viewport_rect().size.x / 2)
	var d := creature.data
	for w in [target, "balloon"] + GameData.NUMBER_WORDS:
		CreatureBrain.learn(d, w)
	CreatureBrain.add(d, "joy", 0.4)
	Journal.log_game("balloons")
	Nest.add_stars(1)
	var grew := CreatureBrain.add_xp(d, 3)
	SaveManager.save_creature(d)
	await UiKit.wait(self, 0.8)
	_pit.say("PIT_BALLOON_DONE", 4.0)
	var sp := UiKit.sparkles(90)
	sp.position = Vector2(get_viewport_rect().size.x / 2, 260)
	add_child(sp)
	sp.emitting = true
	var star := Label.new()
	star.text = "⭐"
	star.add_theme_font_size_override("font_size", 160)
	Art.word_label(star, "star")   # (the word's drawn star, once it comes)
	star.position = Vector2(get_viewport_rect().size.x / 2 - 90, 160)
	star.pivot_offset = Vector2(90, 90)
	star.scale = Vector2.ZERO
	add_child(star)
	var t := star.create_tween()
	t.tween_property(star, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK)
	t.tween_property(star, "rotation", TAU, 0.8)
	if grew > 0:
		creature.grow_to(grew)
	await UiKit.wait(self, 2.2)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	var again := UiKit.round_button("🔁", 120, UiKit.GO, 56)
	again.pressed.connect(func():
		row.queue_free()
		star.queue_free()
		_new_round())
	row.add_child(again)
	var home := UiKit.round_button("🏠", 120, Color.WHITE, 56)
	home.pressed.connect(_go_home)
	row.add_child(home)
	add_child(row)
	row.reset_size()
	row.position = Vector2(get_viewport_rect().size.x * 0.68, 300)


func _go_home() -> void:
	SaveManager.save_creature(creature.data)
	get_tree().change_scene_to_file(HOME_SCENE)


## Back button / Esc (see BackKey).
func go_back() -> void:
	_go_home()
