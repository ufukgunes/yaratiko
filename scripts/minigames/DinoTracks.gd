extends Control
## Dev Ayak İzi — the Dino Valley pack's own mini-game (spec 4). A trail of
## footprint pairs crosses the valley: one big, one small. Follow the BIG
## ones (tap) and the creature stomps along; at the end an egg hatches a
## baby dinosaur. Teaches big / small. Wrong taps just say "Küçük!".

const HOME_SCENE := "res://scenes/Home.tscn"
const STEPS := 5

var creature: Creature
var step := 0
var _pairs: Array = []        # per step: [print_a, print_b]
var _busy := false
var _pit: PitPit
var _egg: Label
var _rng := RandomNumberGenerator.new()


class _Print:
	extends Control
	var big := false
	var done := false
	var shake := 0.0
	var flip := false
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		shake = maxf(0.0, shake - delta * 2.5)
		rotation = sin(_t * 40.0) * 0.1 * shake
		queue_redraw()

	func _draw() -> void:
		var c := size / 2
		var s := 1.0 if big else 0.45
		var col := Color("#5E7F2E") if not done else Color("#3E5A1C")
		var sx := -1.0 if flip else 1.0
		draw_set_transform(c, 0, Vector2(sx * s, s * 0.8))
		SoftShapes.disc(self, Vector2(0, 20), 44, col)
		for t in [[-40.0, -40.0], [0.0, -58.0], [40.0, -40.0]]:
			SoftShapes.disc(self, Vector2(t[0], t[1]), 17, col)
		draw_set_transform(Vector2.ZERO)


func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	var bg := HabitatBackground.new()
	bg.habitat = "dino"
	bg.ground_props = false
	bg.ground_y = 0.62
	add_child(bg)
	var vp := get_viewport_rect().size

	var x0 := 230.0
	var x1 := vp.x - 260.0
	for i in STEPS:
		var x := lerpf(x0, x1, float(i) / (STEPS - 1))
		var big_top := _rng.randf() < 0.5
		var pair: Array = []
		for lane in 2:
			var p := _Print.new()
			p.big = (lane == 0) == big_top
			p.flip = i % 2 == 1
			p.size = Vector2(150, 140)
			p.pivot_offset = p.size / 2
			p.position = Vector2(x - 75, vp.y * (0.5 if lane == 0 else 0.74) - 70 + (i % 2) * 24.0)
			p.gui_input.connect(_on_print_input.bind(i, p))
			add_child(p)
			pair.append(p)
		_pairs.append(pair)

	_egg = Label.new()
	_egg.text = "🥚"
	_egg.add_theme_font_size_override("font_size", 110)
	_egg.position = Vector2(vp.x - 175, vp.y * 0.55)
	_egg.pivot_offset = Vector2(60, 110)
	_egg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_egg)

	var data := SaveManager.load_creature(get_tree().get_meta("play_creature", ""))
	if data.is_empty():
		var all := SaveManager.list_creatures()
		data = all[0] if not all.is_empty() else GameData.new_creature("blob")
	creature = CreatureBuilder.build(data, true)
	creature.auto_wander = false
	creature.scale = Vector2.ONE * 0.42 / creature.growth_scale()
	creature.position = Vector2(90, vp.y * 0.72)
	add_child(creature)

	var back := UiKit.round_button("◀", 84, Color.WHITE, 36)
	back.position = Vector2(20, 20)
	back.pressed.connect(_go_home)
	add_child(back)
	_pit = PitPit.new()
	_pit.position = Vector2(vp.x - 200, 40)
	_pit.bubble_side = "left"
	add_child(_pit)
	_pit.say("PIT_TRACKS", 5.0, [], false)   # (after the word)
	Speech.say_key("big")


func _on_print_input(e: InputEvent, i: int, p: _Print) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		tap_print(i, p)


func tap_print(i: int, p: _Print) -> void:
	if _busy or i != step:
		return
	if not p.big:
		p.shake = 1.0
		CreatureBrain.learn(creature.data, "small")
		Speech.say_key("small")
		_pit.say("PIT_TRACKS_SMALL", 2.5, [], false)   # (after the word)
		creature.say("giggle")
		return
	_busy = true
	CreatureBrain.learn(creature.data, "big")
	Speech.say_key("big")
	p.done = true
	await _stomp_to(Vector2(p.position.x + p.size.x / 2, p.position.y + p.size.y * 0.8))
	step += 1
	if step >= STEPS:
		await _hatch()
		_win()
	else:
		_busy = false


func _stomp_to(target: Vector2) -> void:
	var from := creature.position
	creature.facing = signf(target.x - from.x) if target.x != from.x else 1.0
	creature.say("jump")
	var t := create_tween()
	t.tween_method(func(k: float):
		creature.position = from.lerp(target, k) + Vector2(0, -sin(k * PI) * 70.0), 0.0, 1.0, 0.45)
	await t.finished
	creature.position = target
	# stomp: screen-ish shake of the prints
	for pair in _pairs:
		for q in pair:
			q.shake = maxf(q.shake, 0.3)


func _hatch() -> void:
	await _stomp_to(_egg.position + Vector2(-40, 130))
	var t := create_tween()
	for k in 6:
		t.tween_property(_egg, "rotation", 0.25 if k % 2 == 0 else -0.25, 0.1)
	t.tween_property(_egg, "rotation", 0.0, 0.1)
	await t.finished
	_egg.text = "🐣"
	await UiKit.wait(self, 0.4)
	_egg.text = "🦕"
	UiKit.pop(_egg, 1.3)
	var sp := UiKit.sparkles(40)
	sp.position = _egg.position + Vector2(60, 60)
	add_child(sp)
	sp.emitting = true
	CreatureBrain.learn(creature.data, "dinosaur")
	Speech.say_key("dinosaur")
	creature.be_happy()
	await UiKit.wait(self, 0.8)


func _win() -> void:
	CreatureBrain.add(creature.data, "joy", 0.4)
	Journal.log_game("tracks")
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
	row.position = Vector2((vp.x - row.size.x) / 2, vp.y * 0.12)


func _go_home() -> void:
	SaveManager.save_creature(creature.data)
	get_tree().change_scene_to_file(HOME_SCENE)


## Back button / Esc (see BackKey).
func go_back() -> void:
	_go_home()
