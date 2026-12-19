extends Control
## Saklambaç (spec 3.3): the creature hides behind / in / under something;
## the child taps to find it and hears the place word (TR/EN).
## Wrong guesses just wiggle; the hidden spot gives a little hint now and then.

const HOME_SCENE := "res://scenes/Home.tscn"
const ROUNDS := 3
const KINDS := ["bush", "box", "table", "tree"]
const SEA_KINDS := ["coral", "shell", "rock", "seaweed"]
## Ocean pack variant (spec 4: "su altı saklambaç").
@export var sea := false

var creature: Creature
var spots: Array[HideSpot] = []
var hidden_in: HideSpot
var round_i := 0
var _searching := false
var _hint_t := 0.0
var _layer: Node2D
var _pit: PitPit
var _word_label: Label
var _ground := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	var bg := HabitatBackground.new()
	bg.habitat = "ocean" if sea else "meadow"
	bg.ground_y = 0.86
	add_child(bg)
	_layer = Node2D.new()
	add_child(_layer)
	var vp := get_viewport_rect().size
	_ground = vp.y * 0.84

	var data := SaveManager.load_creature(get_tree().get_meta("play_creature", ""))
	if data.is_empty():
		var all := SaveManager.list_creatures()
		data = all[0] if not all.is_empty() else GameData.new_creature("blob")
	creature = CreatureBuilder.build(data, true)
	creature.auto_wander = false
	# same on-screen size whatever its growth stage, so it fits behind things
	creature.scale = Vector2.ONE * 0.5 / creature.growth_scale()
	creature.wander_bounds = Vector2(60, vp.x - 60)
	creature._speed = 300.0
	_layer.add_child(creature)  # first child: drawn behind the hiding spots

	var xs := [0.16, 0.39, 0.62, 0.85]
	var kinds := (SEA_KINDS if sea else KINDS).duplicate()
	kinds.shuffle()
	for i in 4:
		var s := HideSpot.new(kinds[i])
		s.position = Vector2(vp.x * xs[i], _ground)
		_layer.add_child(s)
		spots.append(s)

	var back := UiKit.round_button("◀", 84, Color.WHITE, 36)
	back.position = Vector2(20, 20)
	back.pressed.connect(_go_home)
	add_child(back)
	_word_label = Label.new()
	_word_label.add_theme_font_size_override("font_size", 64)
	_word_label.add_theme_stylebox_override("normal", UiKit.box(Color.WHITE, 36, 4))
	_word_label.visible = false
	add_child(_word_label)
	_pit = PitPit.new()
	_pit.position = Vector2(120, 40)
	add_child(_pit)
	_hide()


func _hide() -> void:
	_searching = false
	var options := spots.filter(func(s): return s != hidden_in)
	hidden_in = options[_rng.randi() % options.size()]
	for s in spots:
		s.open = 0.0
	# creature runs off-screen, then sneaks into its spot
	creature.visible = true
	var vp := get_viewport_rect().size
	creature.position = Vector2(vp.x / 2, _ground + 10)
	creature.jump()
	creature.say("giggle")
	await UiKit.wait(self, 0.6)
	var t := create_tween()
	t.tween_property(creature, "modulate:a", 0.0, 0.35)
	await t.finished
	creature.position = Vector2(hidden_in.position.x, _ground)
	creature.modulate.a = 1.0
	_pit.say("PIT_HIDE_SEEK", 3.5)
	_searching = true
	_hint_t = 4.0


func _process(delta: float) -> void:
	if not _searching:
		return
	_hint_t -= delta
	if _hint_t <= 0.0:
		_hint_t = 3.5
		hidden_in.wiggle()
		creature.say("giggle")


func _unhandled_input(e: InputEvent) -> void:
	if not _searching:
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for s in spots:
			if s.contains(e.position):
				if s == hidden_in:
					_found()
				else:
					s.wiggle()
				return


func _found() -> void:
	_searching = false
	var s := hidden_in
	var t := create_tween()
	t.tween_property(s, "open", 1.0, 0.4).set_trans(Tween.TRANS_BACK)
	await t.finished
	# pop out in front of the spot
	_layer.move_child(creature, _layer.get_child_count() - 1)
	creature.position.y = _ground + 20
	creature.jump(1.2)
	creature.be_happy()
	var sp := UiKit.sparkles(40)
	sp.position = s.position + Vector2(0, -150)
	_layer.add_child(sp)
	sp.emitting = true
	var w := s.word()
	CreatureBrain.learn(creature.data, w)
	_word_label.text = " %s " % GameData.word_call(w)
	_word_label.reset_size()
	var vp := get_viewport_rect().size
	_word_label.position = Vector2(clampf(s.position.x - _word_label.size.x / 2, 10, vp.x - _word_label.size.x - 10), 150)
	_word_label.visible = true
	Speech.say_key(w)
	await UiKit.wait(self, 2.2)
	_word_label.visible = false
	_layer.move_child(creature, 0)
	round_i += 1
	if round_i < ROUNDS:
		_hide()
	else:
		_win()


func _win() -> void:
	CreatureBrain.add(creature.data, "joy", 0.4)
	Journal.log_game("sea_hide" if sea else "hide")
	Nest.add_stars(1)
	var grew := CreatureBrain.add_xp(creature.data, 3)
	SaveManager.save_creature(creature.data)
	_pit.say("PIT_WOW", 3.0)
	var vp := get_viewport_rect().size
	creature.position = Vector2(vp.x / 2, _ground + 20)
	_layer.move_child(creature, _layer.get_child_count() - 1)
	creature.be_happy()
	if grew > 0:
		creature.grow_to(grew)
	var star := Label.new()
	star.text = "⭐"
	star.add_theme_font_size_override("font_size", 150)
	Art.word_label(star, "star")
	star.position = Vector2(vp.x / 2 - 85, 120)
	add_child(star)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	var again := UiKit.round_button("🔁", 120, UiKit.GO, 56)
	again.pressed.connect(func():
		row.queue_free()
		star.queue_free()
		round_i = 0
		_hide())
	row.add_child(again)
	var home := UiKit.round_button("🏠", 120, Color.WHITE, 56)
	home.pressed.connect(_go_home)
	row.add_child(home)
	add_child(row)
	row.reset_size()
	row.position = Vector2(vp.x * 0.68, 140)


func _go_home() -> void:
	SaveManager.save_creature(creature.data)
	get_tree().change_scene_to_file(HOME_SCENE)


## Back button / Esc (see BackKey).
func go_back() -> void:
	_go_home()
