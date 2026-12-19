extends Control
## Yaratık Hikâyesi (spec 15 backlog): a 4-page picture story starring the
## child's own creature in the current world. Each page is a short sentence read
## aloud and a little scene acted out by the creature: waking up, a habitat food
## (the word is learned), playing with a friend from the nest (or a toy), and
## falling asleep. ▶ turns the page; no reading needed.

const HOME_SCENE := "res://scenes/Home.tscn"
const PAGES := 4
const SHADOW := preload("res://scripts/minigames/ShadowMatch.gd")

var creature: Creature
var friend: Creature
var page := -1
var food := ""
var toy := ""
var habitat := "meadow"
var _busy := false
var _bg: HabitatBackground
var _text: Label
var _dots: Label
var _next: Button
var _prev: Button
var _prop: Label
var _night: ColorRect
var _end_row: HBoxContainer
var _ground := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	habitat = GameData.current_habitat()
	var vp := get_viewport_rect().size
	_bg = HabitatBackground.new()
	_bg.habitat = habitat
	_bg.ground_y = 0.72
	add_child(_bg)
	_ground = vp.y * 0.7

	var data := SaveManager.load_creature(get_tree().get_meta("play_creature", ""))
	var all := SaveManager.list_creatures()
	if data.is_empty():
		data = all[0] if not all.is_empty() else GameData.new_creature("blob")
	creature = _build(data, Vector2(vp.x * 0.42, _ground))
	var others := all.filter(func(d): return d.get("id", "") != data.get("id", ""))
	if not others.is_empty() and _rng.randf() < 0.75:
		friend = _build(others[_rng.randi() % others.size()], Vector2(vp.x + 200, _ground))
		friend.visible = false

	var foods: Array = GameData.habitat(habitat).get("foods", ["apple"])
	food = foods[_rng.randi() % foods.size()]
	var toys: Array = SHADOW.picture_words(habitat).filter(func(w): return not foods.has(w) and not GameData.habitat("meadow").get("foods", []).has(w))
	toy = toys[_rng.randi() % toys.size()] if not toys.is_empty() else "ball"

	_prop = Label.new()
	_prop.add_theme_font_size_override("font_size", 110)
	_prop.visible = false
	add_child(_prop)
	_night = ColorRect.new()
	_night.color = Color(0.06, 0.08, 0.28, 0.0)
	_night.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_night)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.box(Color(1, 1, 1, 0.94), 28, 4))
	panel.position = Vector2(150, vp.y - 196)
	panel.custom_minimum_size = Vector2(vp.x - 300, 150)
	add_child(panel)
	_text = Label.new()
	_text.add_theme_font_size_override("font_size", 32)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.custom_minimum_size = Vector2(vp.x - 340, 130)
	panel.add_child(_text)
	_dots = Label.new()
	_dots.add_theme_font_size_override("font_size", 26)
	_dots.position = Vector2(vp.x * 0.5 - 60, vp.y - 40)
	add_child(_dots)

	_prev = UiKit.round_button("◀", 104, Color.WHITE, 48)
	_prev.position = Vector2(26, vp.y - 176)
	_prev.pressed.connect(func(): go_to(page - 1))
	add_child(_prev)
	_next = UiKit.round_button("▶", 116, UiKit.GO, 54)
	_next.position = Vector2(vp.x - 142, vp.y - 182)
	_next.pressed.connect(func(): go_to(page + 1))
	add_child(_next)
	var home := UiKit.round_button("🏠", 84, Color.WHITE, 36)
	home.position = Vector2(20, 20)
	home.pressed.connect(_go_home)
	add_child(home)
	var title := Label.new()
	title.text = "📚 " + tr("STORY_TITLE") % creature.data.get("name", "")
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_stylebox_override("normal", UiKit.box(Color(1, 1, 1, 0.9), 22, 3))
	title.position = Vector2(124, 30)
	add_child(title)
	go_to(0)


func _build(d: Dictionary, pos: Vector2) -> Creature:
	var c := CreatureBuilder.build(d, true)
	c.auto_wander = false
	c.scale = Vector2.ONE * 0.75 / c.growth_scale()
	c.position = pos
	add_child(c)
	return c


func fields() -> Dictionary:
	return {
		"name": creature.data.get("name", ""),
		"where": tr("STORY_AT_" + habitat),
		"food": tr(food),
		"toy": tr(toy),
		"friend": friend.data.get("name", "") if friend else "",
	}


func page_text(i: int) -> String:
	var key: String = ["STORY_1", "STORY_2", "STORY_3_FRIEND" if friend else "STORY_3_TOY", "STORY_4"][i]
	return tr(key).format(fields())


func go_to(i: int) -> void:
	if _busy or i < 0:
		return
	if i >= PAGES:
		_the_end()
		return
	page = i
	_busy = true
	_prev.visible = page > 0
	_next.disabled = true
	_dots.text = " ".join(range(PAGES).map(func(k): return "●" if k == page else "○"))
	_text.text = page_text(page)
	var lang := "en" if Settings.language_mode == "en" else "tr"
	Speech.say(_text.text, lang)
	_reset_scene()
	await _act(page)
	_busy = false
	_next.disabled = false
	UiKit.pulse(_next).set_loops(2)


func _reset_scene() -> void:
	var vp := get_viewport_rect().size
	_prop.visible = false
	_night.color.a = 0.0
	if creature.state == Creature.State.SLEEP:
		creature.set_state(Creature.State.IDLE)
	creature.position = Vector2(vp.x * 0.42, _ground)
	if friend:
		friend.visible = false
		friend.position = Vector2(vp.x + 200, _ground)
	if _end_row:
		_end_row.queue_free()
		_end_row = null
		_next.visible = true


func _act(i: int) -> void:
	var vp := get_viewport_rect().size
	match i:
		0:  # waking up in this world
			creature.sleep()
			await _wait(0.9)
			creature.wake()
			await _wait(0.4)
			creature.jump(0.8)
			creature.be_happy()
		1:  # a habitat food falls from the sky, the creature eats it, learns the word
			_prop.text = GameData.word_icon(food)
			Art.word_label(_prop, food)
			_prop.position = Vector2(vp.x * 0.62, -140)
			_prop.visible = true
			creature.look_at_global(_prop.position + Vector2(55, 60))
			var t := create_tween()
			t.tween_property(_prop, "position:y", _ground - 150, 0.9).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			await t.finished
			creature.walk_to(vp.x * 0.55)
			await _wait(1.1)
			var e := create_tween()
			e.tween_property(_prop, "scale", Vector2.ZERO, 0.6)
			creature.eat()
			await e.finished
			_prop.visible = false
			_prop.scale = Vector2.ONE
			if CreatureBrain.learn(creature.data, food):
				creature.show_hint(GameData.word_icon(food), 2.0, food)
			CreatureBrain.add(creature.data, "hunger", 0.2)
			Speech.say_key(food, false)
			await _wait(0.6)
			creature.be_happy()
		2:
			if friend:  # a friend from the nest comes over, they hop in turns
				friend.visible = true
				friend.walk_to(vp.x * 0.68)
				await _wait(1.6)
				friend.look_at_global(creature.global_position)
				creature.look_at_global(friend.global_position)
				friend.say("hello")
				for k in 4:
					(creature if k % 2 == 0 else friend).jump(0.7)
					await _wait(0.45)
				creature.say("giggle")
			else:  # a toy bounces in, the creature jumps after it
				_prop.text = GameData.word_icon(toy)
				Art.word_label(_prop, toy)
				_prop.position = Vector2(vp.x + 40, _ground - 150)
				_prop.visible = true
				var t := create_tween()
				t.tween_property(_prop, "position:x", vp.x * 0.66, 1.0)
				t.parallel().tween_property(_prop, "rotation", -TAU, 1.0)
				await t.finished
				_prop.rotation = 0.0
				for k in 3:
					creature.jump(0.8)
					await _wait(0.5)
				creature.be_happy()
		3:  # evening: a yawn and off to sleep
			var n := create_tween()
			n.tween_property(_night, "color:a", 0.55, 1.4)
			await n.finished
			if friend:
				friend.visible = false
			creature.sleep()
			await _wait(1.2)


func _the_end() -> void:
	if _end_row:
		return
	_next.visible = false
	_text.text = tr("STORY_END")
	Speech.say(_text.text, "en" if Settings.language_mode == "en" else "tr")
	Journal.log_game("story")
	CreatureBrain.add(creature.data, "joy", 0.3)
	CreatureBrain.add_xp(creature.data, 2)
	SaveManager.save_creature(creature.data)
	var vp := get_viewport_rect().size
	_end_row = HBoxContainer.new()
	_end_row.add_theme_constant_override("separation", 30)
	var again := UiKit.round_button("🔁", 120, UiKit.GO, 56)
	again.pressed.connect(func():
		get_tree().set_meta("play_creature", creature.data["id"])
		get_tree().reload_current_scene())
	_end_row.add_child(again)
	var home := UiKit.round_button("🏠", 120, Color.WHITE, 56)
	home.pressed.connect(_go_home)
	_end_row.add_child(home)
	add_child(_end_row)
	_end_row.reset_size()
	_end_row.position = Vector2(vp.x * 0.76 - _end_row.size.x / 2, vp.y * 0.36)


func _wait(sec: float) -> void:
	await UiKit.wait(self, sec)


func _go_home() -> void:
	SaveManager.save_creature(creature.data)
	get_tree().change_scene_to_file(HOME_SCENE)


## Back button / Esc (see BackKey).
func go_back() -> void:
	_go_home()
