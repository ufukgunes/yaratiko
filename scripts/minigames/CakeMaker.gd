extends Control
## Pasta Yapma — the Candy Town pack's own mini-game (spec 4). Pıtpıt asks for
## a colour ("Pembe kat!"); the child taps that colour and a cake layer drops
## onto the stack. Three layers, then a strawberry on top and the creature
## eats the cake. Teaches colour words. Wrong taps just wiggle.

const HOME_SCENE := "res://scenes/Home.tscn"
const LAYERS := 3
const COLORS := ["pink", "purple", "orange", "yellow", "blue", "green", "red"]

var creature: Creature
var layers: Array[String] = []
var target := ""
var _cake: _Cake
var _buttons: Array[Button] = []
var _row: HBoxContainer
var _pit: PitPit
var _busy := true
var _rng := RandomNumberGenerator.new()


class _Cake:
	extends Control
	var layers: Array = []      # color hexes, bottom first
	var drop := 0.0             # 0..1 the newest layer falling in
	var topping := false
	var eaten := 0.0            # 0..1 bites taken from the right

	func _draw() -> void:
		var base := Vector2(size.x / 2, size.y - 20)
		draw_set_transform(base + Vector2(0, 6), 0, Vector2(1.0, 0.18))
		SoftShapes.disc(self, Vector2.ZERO, 190, Color.WHITE)
		draw_arc(Vector2.ZERO, 190, 0, TAU, 48, Color("#D9C7D9"), 6.0, true)
		draw_set_transform(Vector2.ZERO)
		var lw := 300.0
		var lh := 70.0
		var y := base.y
		if eaten >= 0.99:
			return
		for i in layers.size():
			var w := lw - i * 34.0
			var off := 0.0
			if i == layers.size() - 1:
				off = -(1.0 - drop) * 400.0
			var col := Color(layers[i])
			var r := Rect2(base.x - w / 2, y - lh + off, w * (1.0 - eaten), lh)
			draw_rect(r, col)
			draw_rect(r, UiKit.INK, false, 4.0)
			# frosting drips
			var fr := col.lightened(0.55)
			draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 14), fr)
			var k := 0.0
			while k < r.size.x - 20:
				SoftShapes.disc(self, Vector2(r.position.x + k + 14, r.position.y + 14), 9, fr)
				k += 34.0
			y -= lh
		if topping and not layers.is_empty() and eaten < 0.5:
			var top := Vector2(base.x, y - 6)
			SoftShapes.disc(self, top + Vector2(0, -22), 24, Color("#E63946"))
			SoftShapes.disc(self, top + Vector2(-8, -30), 6, Color(1, 1, 1, 0.6))
			draw_line(top + Vector2(0, -44), top + Vector2(8, -60), Color("#3E9A4A"), 5.0, true)


func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	var bg := HabitatBackground.new()
	bg.habitat = "candy"
	bg.ground_y = 0.86
	add_child(bg)
	var vp := get_viewport_rect().size

	var data := SaveManager.load_creature(get_tree().get_meta("play_creature", ""))
	if data.is_empty():
		var all := SaveManager.list_creatures()
		data = all[0] if not all.is_empty() else GameData.new_creature("blob")
	creature = CreatureBuilder.build(data, true)
	creature.auto_wander = false
	creature.scale = Vector2.ONE * 0.55 / creature.growth_scale()
	creature.position = Vector2(vp.x * 0.17, vp.y * 0.78)
	add_child(creature)

	_cake = _Cake.new()
	_cake.size = Vector2(440, 420)
	_cake.position = Vector2(vp.x * 0.52 - 220, vp.y * 0.78 - 400)
	_cake.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cake)

	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 26)
	add_child(_row)
	for i in 4:
		var b := UiKit.round_button("", 120, Color.WHITE)
		b.pressed.connect(_on_color.bind(b))
		_row.add_child(b)
		_buttons.append(b)
	_row.reset_size()
	_row.position = Vector2(vp.x * 0.52 - _row.size.x / 2, vp.y - _row.size.y - 24)

	var back := UiKit.round_button("◀", 84, Color.WHITE, 36)
	back.position = Vector2(20, 20)
	back.pressed.connect(_go_home)
	add_child(back)
	_pit = PitPit.new()
	_pit.position = Vector2(vp.x - 200, 60)
	_pit.bubble_side = "left"
	add_child(_pit)
	_next_layer()


func _next_layer() -> void:
	var pool := COLORS.duplicate()
	pool.shuffle()
	var pick := pool.slice(0, 4)
	target = pick[_rng.randi() % 4]
	for i in 4:
		var b := _buttons[i]
		var c := Color(GameData.COLOR_WORDS[pick[i]])
		b.set_meta("color", pick[i])
		b.add_theme_stylebox_override("normal", UiKit.box(c, 60, 5))
		b.add_theme_stylebox_override("hover", UiKit.box(c, 60, 5))
		b.add_theme_stylebox_override("pressed", UiKit.box(c.darkened(0.1), 60, 5))
		b.rotation = 0.0
		b.pivot_offset = b.size / 2
	# the colour in the sentence's language (bilingual: the word on its own
	# says both); Pıtpıt waits for the word, not cutting it off
	_pit.say("PIT_CAKE_LAYER", 5.0, [GameData.word(target, "en" if Settings.language_mode == "en" else "tr")], false)
	Speech.say_key(target)
	_busy = false


func _on_color(b: Button) -> void:
	if _busy:
		return
	if b.get_meta("color") != target:
		var t := create_tween()
		for k in 4:
			t.tween_property(b, "rotation", 0.18 if k % 2 == 0 else -0.18, 0.06)
		t.tween_property(b, "rotation", 0.0, 0.06)
		creature.say("babble")
		Speech.say_key(target)
		return
	_busy = true
	layers.append(target)
	CreatureBrain.learn(creature.data, target)
	_cake.layers.append(GameData.COLOR_WORDS[target])
	_cake.drop = 0.0
	var t := create_tween()
	t.tween_property(_cake, "drop", 1.0, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	t.parallel().tween_method(func(_v): _cake.queue_redraw(), 0.0, 1.0, 0.45)
	await t.finished
	creature.jump(0.6)
	creature.say("happy")
	await UiKit.wait(self, 0.6)
	if layers.size() < LAYERS:
		_next_layer()
	else:
		_finish_cake()


func _finish_cake() -> void:
	_row.visible = false
	_cake.topping = true
	_cake.queue_redraw()
	var sp := UiKit.sparkles(40)
	sp.position = _cake.position + Vector2(_cake.size.x / 2, 80)
	add_child(sp)
	sp.emitting = true
	_pit.say("PIT_CAKE_DONE", 3.0, [], false)   # (after the word)
	CreatureBrain.learn(creature.data, "cake")
	Speech.say_key("cake")
	await UiKit.wait(self, 1.4)
	# the creature hops over and takes three bites
	var t := create_tween()
	t.tween_property(creature, "position:x", _cake.position.x + 20, 0.6)
	await t.finished
	for i in 3:
		creature.eat()
		_cake.eaten = (i + 1) / 3.0
		_cake.queue_redraw()
		await UiKit.wait(self, 0.55)
	_win()


func _win() -> void:
	CreatureBrain.add(creature.data, "hunger", 0.4)
	CreatureBrain.add(creature.data, "joy", 0.4)
	Journal.log_game("cake")
	Nest.add_stars(1)
	var grew := CreatureBrain.add_xp(creature.data, 3)
	SaveManager.save_creature(creature.data)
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
		layers.clear()
		_cake.layers.clear()
		_cake.topping = false
		_cake.eaten = 0.0
		_cake.queue_redraw()
		creature.position.x = vp.x * 0.17
		_row.visible = true
		_next_layer())
	row.add_child(again)
	var home := UiKit.round_button("🏠", 120, Color.WHITE, 56)
	home.pressed.connect(_go_home)
	row.add_child(home)
	add_child(row)
	row.reset_size()
	row.position = Vector2((vp.x - row.size.x) / 2, vp.y - row.size.y - 30)


func _go_home() -> void:
	SaveManager.save_creature(creature.data)
	get_tree().change_scene_to_file(HOME_SCENE)


## Back button / Esc (see BackKey).
func go_back() -> void:
	_go_home()
