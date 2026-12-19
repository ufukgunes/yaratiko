extends Control
## Lav Zıplama — the Fire Mountain pack's own mini-game (spec 4). Cross the
## lava river stone by stone: each column has a hot rock and a cold ice
## block. Tap the cold one and the creature hops onto it; tapping the hot
## one just says "Sıcak!" (no falling, no fail). Teaches hot / cold.

const HOME_SCENE := "res://scenes/Home.tscn"
const COLUMNS := 4

var creature: Creature
var column := 0
var _stones: Array = []      # per column: [upper, lower] _Stone
var _busy := false
var _pit: PitPit
var _lanes := [0.0, 0.0]
var _start := Vector2.ZERO
var _end := Vector2.ZERO
var _rng := RandomNumberGenerator.new()


class _Stone:
	extends Control
	var cold := false
	var shake := 0.0
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		shake = maxf(0.0, shake - delta * 2.5)
		rotation = sin(_t * 40.0) * 0.08 * shake
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var ink := UiKit.INK
		if cold:
			var r := Rect2(6, 0, w - 12, h - 8)
			draw_rect(r, Color("#BFE6FA"))
			draw_rect(Rect2(6, 0, w - 12, 16), Color("#E6F6FF"))
			draw_rect(r, ink, false, 4.0)
			draw_line(Vector2(22, 26), Vector2(48, 14), Color(1, 1, 1, 0.9), 5.0, true)
			draw_line(Vector2(30, 40), Vector2(44, 32), Color(1, 1, 1, 0.7), 4.0, true)
		else:
			var pts := PackedVector2Array([Vector2(4, h - 6), Vector2(14, 10), Vector2(w * 0.4, 0), Vector2(w * 0.75, 6), Vector2(w - 6, 18), Vector2(w - 2, h - 6)])
			draw_colored_polygon(pts, Color("#4A3A3E"))
			pts.append(pts[0])
			draw_polyline(pts, ink, 4.0, true)
			var glow := Color(1.0, 0.5, 0.15, 0.7 + 0.3 * sin(_t * 4.0))
			draw_polyline(PackedVector2Array([Vector2(w * 0.2, h * 0.3), Vector2(w * 0.4, h * 0.55), Vector2(w * 0.6, h * 0.4), Vector2(w * 0.8, h * 0.62)]), glow, 6.0, true)
			for k in 3:
				var ph := fmod(_t * 0.7 + k * 0.33, 1.0)
				SoftShapes.disc(self, Vector2(w * (0.3 + k * 0.2), -ph * 40.0), 5.0 * (1.0 - ph), Color(0.5, 0.45, 0.45, 0.7 * (1.0 - ph)))


func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	var bg := HabitatBackground.new()
	bg.habitat = "lava"
	bg.ground_y = 0.9
	add_child(bg)
	var vp := get_viewport_rect().size
	_lanes = [vp.y * 0.66, vp.y * 0.85]

	var river := _River.new()
	river.position = Vector2(170, vp.y * 0.6)
	river.size = Vector2(vp.x - 340, vp.y * 0.4)
	add_child(river)

	_start = Vector2(95, vp.y * 0.62)
	_end = Vector2(vp.x - 95, vp.y * 0.62)
	for p in [_start, _end]:
		var ledge := ColorRect.new()
		ledge.color = Color("#5A4A4E")
		ledge.position = Vector2(p.x - 95, p.y)
		ledge.size = Vector2(190, vp.y - p.y)
		ledge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(ledge)

	var span := (_end.x - _start.x)
	for c in COLUMNS:
		var x := _start.x + span * (c + 1) / float(COLUMNS + 1)
		var cold_top := _rng.randf() < 0.5
		var pair: Array = []
		for lane in 2:
			var s := _Stone.new()
			s.cold = (lane == 0) == cold_top
			s.size = Vector2(150, 70)
			s.pivot_offset = s.size / 2
			s.position = Vector2(x - 75, float(_lanes[lane]) - 10)
			s.gui_input.connect(_on_stone_input.bind(c, s))
			add_child(s)
			pair.append(s)
		_stones.append(pair)

	var data := SaveManager.load_creature(get_tree().get_meta("play_creature", ""))
	if data.is_empty():
		var all := SaveManager.list_creatures()
		data = all[0] if not all.is_empty() else GameData.new_creature("blob")
	creature = CreatureBuilder.build(data, true)
	creature.auto_wander = false
	creature.scale = Vector2.ONE * 0.4 / creature.growth_scale()
	creature.position = _start
	add_child(creature)

	var back := UiKit.round_button("◀", 84, Color.WHITE, 36)
	back.position = Vector2(20, 20)
	back.pressed.connect(_go_home)
	add_child(back)
	_pit = PitPit.new()
	_pit.position = Vector2(vp.x - 200, 40)
	_pit.bubble_side = "left"
	add_child(_pit)
	_pit.say("PIT_LAVA", 5.0)
	_hint_next()


class _River:
	extends Control
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#FF6A1F"))
		for k in 6:
			var y := size.y * (0.1 + k * 0.16)
			var pts := PackedVector2Array()
			var x := 0.0
			while x <= size.x:
				pts.append(Vector2(x, y + sin(x * 0.02 + _t * 1.5 + k) * 8.0))
				x += 20.0
			draw_polyline(pts, Color(1.0, 0.85, 0.3, 0.6), 6.0, true)
		for k in 8:
			var ph := fmod(_t * 0.6 + k * 0.125, 1.0)
			SoftShapes.disc(self, Vector2(size.x * fmod(k * 0.37, 1.0), size.y * (0.2 + 0.7 * fmod(k * 0.53, 1.0))), 12.0 * sin(ph * PI), Color(1.0, 0.8, 0.3, 0.8))


func _hint_next() -> void:
	if column >= COLUMNS:
		return
	for s in _stones[column]:
		if s.cold:
			UiKit.pop(s, 1.08)
			get_tree().create_timer(0.2).timeout.connect(UiKit.pop.bind(s, 1.0))


func _on_stone_input(e: InputEvent, c: int, s: _Stone) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	tap_stone(c, s)


func tap_stone(c: int, s: _Stone) -> void:
	if _busy or c != column:
		return
	if not s.cold:
		s.shake = 1.0
		creature.say("babble")
		CreatureBrain.learn(creature.data, "hot")
		Speech.say_key("hot")
		_pit.say("PIT_LAVA_HOT", 2.5, [], false)   # (after the word)
		return
	_busy = true
	CreatureBrain.learn(creature.data, "cold")
	Speech.say_key("cold")
	await _hop_to(Vector2(s.position.x + s.size.x / 2, s.position.y + 12))
	column += 1
	if column >= COLUMNS:
		await _hop_to(_end)
		_win()
	else:
		_busy = false
		_hint_next()


func _hop_to(target: Vector2) -> void:
	var from := creature.position
	creature.facing = signf(target.x - from.x)
	creature.say("jump")
	var t := create_tween()
	t.tween_method(func(k: float):
		creature.position = from.lerp(target, k) + Vector2(0, -sin(k * PI) * 120.0), 0.0, 1.0, 0.55)
	await t.finished
	creature.position = target
	creature.be_happy()


func _win() -> void:
	CreatureBrain.add(creature.data, "joy", 0.4)
	Journal.log_game("lava")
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
	row.position = Vector2((vp.x - row.size.x) / 2, vp.y * 0.18)


func _go_home() -> void:
	SaveManager.save_creature(creature.data)
	get_tree().change_scene_to_file(HOME_SCENE)


## Back button / Esc (see BackKey).
func go_back() -> void:
	_go_home()
