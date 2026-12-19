extends Control
## Kartopu Kaydırağı — the Ice Land pack's own mini-game (spec 4: "kayma").
## Snowballs slide across the ice toward the creature; tap to jump over
## them. Every snowball jumped slides on and stacks into a snowman (big,
## medium, small). Bumping one is harmless: the creature giggles and the
## snowball comes again. Words: snow, snowman, big / small.

const HOME_SCENE := "res://scenes/Home.tscn"
const SIZES := [62.0, 48.0, 36.0]     # big, medium, small
const SPEED := 230.0

var creature: Creature
var built := 0
var _ball: _Snowball
var _stack: Array[_Snowball] = []
var _ground := 0.0
var _crossed := false
var _done := false
var _pit: PitPit
var _snowman_x := 150.0


class _Snowball:
	extends Node2D
	var radius := 50.0
	var spin := 0.0

	func _draw() -> void:
		SoftShapes.disc(self, Vector2.ZERO, radius + 4, Color("#A9CDE6"))
		SoftShapes.disc(self, Vector2.ZERO, radius, Color.WHITE)
		for k in 3:
			var a := spin + k * TAU / 3.0
			draw_arc(Vector2(cos(a), sin(a)) * radius * 0.45, radius * 0.25, a, a + 2.0, 8, Color("#D6E9F5"), 4.0, true)


func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := HabitatBackground.new()
	bg.habitat = "ice"
	bg.ground_y = 0.82
	add_child(bg)
	var vp := get_viewport_rect().size
	_ground = vp.y * 0.86

	var data := SaveManager.load_creature(get_tree().get_meta("play_creature", ""))
	if data.is_empty():
		var all := SaveManager.list_creatures()
		data = all[0] if not all.is_empty() else GameData.new_creature("blob")
	creature = CreatureBuilder.build(data, true)
	creature.auto_wander = false
	creature.scale = Vector2.ONE * 0.5 / creature.growth_scale()
	creature.position = Vector2(vp.x * 0.5, _ground)
	creature.facing = 1.0
	add_child(creature)

	var back := UiKit.round_button("◀", 84, Color.WHITE, 36)
	back.position = Vector2(20, 20)
	back.pressed.connect(_go_home)
	add_child(back)
	_pit = PitPit.new()
	_pit.position = Vector2(vp.x - 200, 40)
	_pit.bubble_side = "left"
	add_child(_pit)
	_pit.say("PIT_SNOW", 4.0)
	await UiKit.wait(self, 1.5)
	_send_ball()


func _send_ball() -> void:
	var vp := get_viewport_rect().size
	_ball = _Snowball.new()
	_ball.radius = SIZES[built]
	_ball.position = Vector2(vp.x + 80, _ground - _ball.radius)
	add_child(_ball)
	_crossed = false
	CreatureBrain.learn(creature.data, "snow")


func _unhandled_input(e: InputEvent) -> void:
	if _done:
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if not creature.is_airborne():
			# same jump for every creature: no personal jumpiness, and the
			# shrink that keeps grown-ups screen-sized doesn't lower it
			creature.jump(1.3 * sqrt(creature.growth_scale()), false)


func _process(delta: float) -> void:
	if _done or _ball == null:
		return
	_ball.position.x -= SPEED * delta
	_ball.spin -= SPEED * delta / _ball.radius
	_ball.queue_redraw()
	if not _crossed and _ball.position.x <= creature.position.x:
		_crossed = true
		var lift := creature.jump_height_global()
		if lift > _ball.radius * 1.1:
			_jumped()
		else:
			_bumped()


func _jumped() -> void:
	creature.say("happy")
	var b := _ball
	_ball = null
	# slide on to the snowman and stack up
	var y := _ground
	for s in _stack:
		y -= s.radius * 1.75
	var target := Vector2(_snowman_x, y - b.radius)
	var t := create_tween()
	t.tween_property(b, "position", target, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await t.finished
	_stack.append(b)
	built += 1
	Speech.say_key("big" if built == 1 else ("small" if built == 3 else "snow"))
	if built >= SIZES.size():
		_finish_snowman()
	else:
		await UiKit.wait(self, 0.6)
		_send_ball()


func _bumped() -> void:
	creature.bump()
	var b := _ball
	_ball = null
	var t := create_tween()
	t.tween_property(b, "position:x", b.position.x - 260.0, 0.5)
	t.parallel().tween_property(b, "modulate:a", 0.0, 0.5)
	t.tween_callback(b.queue_free)
	_pit.say("PIT_SNOW_AGAIN", 2.5)
	await UiKit.wait(self, 1.2)
	if not _done:
		_send_ball()


func _finish_snowman() -> void:
	_done = true
	var head: _Snowball = _stack[_stack.size() - 1]
	var face := Label.new()
	face.text = "🎩"
	face.add_theme_font_size_override("font_size", 56)
	face.position = head.position + Vector2(-34, -head.radius - 52)
	add_child(face)
	var eyes := Label.new()
	eyes.text = "• ▸ •"
	eyes.add_theme_font_size_override("font_size", 22)
	eyes.add_theme_color_override("font_color", UiKit.INK)
	eyes.position = head.position + Vector2(-26, -14)
	add_child(eyes)
	var sp := UiKit.sparkles(40)
	sp.position = head.position
	add_child(sp)
	sp.emitting = true
	CreatureBrain.learn(creature.data, "snowman")
	Speech.say_key("snowman")
	creature.be_happy()
	await UiKit.wait(self, 1.0)
	_win()


func _win() -> void:
	CreatureBrain.add(creature.data, "joy", 0.4)
	Journal.log_game("snow")
	Nest.add_stars(1)
	var grew := CreatureBrain.add_xp(creature.data, 3)
	SaveManager.save_creature(creature.data)
	_pit.say("PIT_WOW", 3.0)
	if grew > 0:
		creature.grow_to(grew)
	var vp := get_viewport_rect().size
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	var again := UiKit.round_button("🔁", 120, UiKit.GO, 56)
	again.pressed.connect(func(): get_tree().reload_current_scene())
	row.add_child(again)
	var home := UiKit.round_button("🏠", 120, Color.WHITE, 56)
	home.pressed.connect(_go_home)
	row.add_child(home)
	add_child(row)
	row.reset_size()
	row.position = Vector2((vp.x - row.size.x) / 2, vp.y * 0.2)


func _go_home() -> void:
	SaveManager.save_creature(creature.data)
	get_tree().change_scene_to_file(HOME_SCENE)


## Back button / Esc (see BackKey).
func go_back() -> void:
	_go_home()
