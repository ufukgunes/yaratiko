extends Control
## Gölge Eşle (spec 3.3): a shadow appears in the creature's thought bubble;
## the child taps the matching thing. The shadow fills with colour, the word is
## spoken (TR/EN) and the creature learns it. Wrong taps just wiggle — no fail.

const HOME_SCENE := "res://scenes/Home.tscn"
const ROUNDS := 5
const SILHOUETTE := preload("res://shaders/silhouette.gdshader")
const CHOICES := 3
## Words that make poor silhouettes (colours, numbers, places, body parts).
const NOT_PICTURES := ["head", "body", "leg", "arm", "tail", "wing", "fin", "sleep", "behind", "in", "under",
	"red", "blue", "yellow", "green", "pink", "purple", "orange", "sweet", "sour", "hot", "cold", "big", "small", "one", "two", "three", "four", "five", "dance", "music"]

## Pictures whose shadows look alike: a round offers one of each group at most.
const LOOK_ALIKE := [
	["cat", "dog", "tiger", "wolf", "cow", "lion", "small", "fox"], ["tiger", "leopard"], ["horse", "zebra"],
	["bird", "parrot", "duck", "phoenix"], ["fish", "tropical_fish", "blowfish"], ["whale", "dolphin"],
	["octopus", "squid", "jellyfish"], ["crab", "lobster", "shrimp", "scorpion"], ["seal", "otter"],
	["lizard", "crocodile"], ["rhino", "hippo", "mammoth", "big"], ["deer", "goat"], ["ladybug", "ant", "spider"],
	["apple", "tangerine", "tomato", "peach", "sour_apple", "swamp_melon", "coconut", "dino_egg",
		"star_cookie", "gingerbread", "moon_cheese", "dark", "ball", "earth", "yarn",
		"crystal_ball", "curling_stone"],
	["pearl_berry", "sea_grape"], ["carrot", "corn", "crayon"], ["pear", "light_bulb"], ["moon", "banana"],
	["pizza", "watermelon", "coral_cake", "cheese"], ["ice_cream", "snow_cone", "sundae"],
	["hot_cocoa", "warm_tea", "space_milk", "milkshake"], ["space_noodles", "warm_soup", "rice_pudding", "stew", "leaf_salad"],
	["star", "shooting_star"], ["shooting_star", "comet"], ["planet", "ufo"], ["fireworks", "explosion"],
	["mountain", "snowy_mountain", "volcano"], ["cloud", "rain", "snow", "storm", "fog"], ["wind", "smoke"],
	["sunrise", "night", "galaxy"], ["desert", "beach", "island"], ["camera", "radio"],
	["shoe", "boot", "sock"], ["hand", "mitten"], ["car", "bus", "fire_truck"],
	["flower", "sunflower"], ["tulip", "rose"], ["leaf", "seaweed", "sprout", "palm_tree"], ["magnifier", "lollipop"],
	["telescope", "microscope"], ["arm", "robot_arm"], ["mermaid", "fairy"], ["swim", "surf"], ["ship", "sailboat", "canoe"],
	["airplane", "helicopter"], ["tree", "pine_tree"], ["hat", "rescue_helmet"],
]

var creature: Creature
var round_i := 0
var answer := ""
var _pool: Array = []
var _busy := true
var _shadow: Label
var _bubble: Panel
var _buttons: Array[Button] = []
var _choice_row: HBoxContainer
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
	bg.habitat = GameData.current_habitat()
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
	creature.scale = Vector2.ONE * 0.6 / creature.growth_scale()
	creature.position = Vector2(vp.x * 0.2, _ground)
	add_child(creature)

	# thought bubble with the shadow
	_bubble = Panel.new()
	_bubble.add_theme_stylebox_override("panel", UiKit.box(Color.WHITE, 120, 6))
	_bubble.size = Vector2(300, 260)
	_bubble.position = Vector2(vp.x * 0.5 - 150, 60)
	_bubble.pivot_offset = _bubble.size / 2
	add_child(_bubble)
	for d in [[Vector2(-40, 250), 26.0], [Vector2(-90, 300), 16.0]]:
		var dot := Panel.new()
		var r: float = d[1]
		dot.add_theme_stylebox_override("panel", UiKit.box(Color.WHITE, int(r), 4))
		dot.size = Vector2(r, r) * 2
		dot.position = _bubble.position + Vector2(0, 0) + d[0]
		add_child(dot)
	_shadow = Label.new()
	_shadow.add_theme_font_size_override("font_size", 170)
	_shadow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shadow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_shadow.size = _bubble.size
	_shadow.pivot_offset = _bubble.size / 2
	var ink := ShaderMaterial.new()
	ink.shader = SILHOUETTE
	_shadow.material = ink
	_bubble.add_child(_shadow)

	_choice_row = HBoxContainer.new()
	_choice_row.add_theme_constant_override("separation", 40)
	add_child(_choice_row)
	for i in CHOICES:
		var b := UiKit.round_button("", 150, Color.WHITE, 96)
		b.pressed.connect(_on_choice.bind(b))
		_choice_row.add_child(b)
		_buttons.append(b)
	_choice_row.reset_size()
	_choice_row.position = Vector2(vp.x * 0.58 - _choice_row.size.x / 2, vp.y - _choice_row.size.y - 120)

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
	_pit.position = Vector2(vp.x - 200, 40)
	_pit.bubble_side = "left"
	add_child(_pit)

	_pool = picture_words(GameData.current_habitat())
	_pit.say("PIT_SHADOW", 3.5)
	_next_round()


## Things with a recognisable picture, from this habitat plus the meadow.
static func picture_words(habitat_id: String) -> Array:
	var out: Array = []
	for hid in ["meadow", habitat_id]:
		for w in GameData.habitat(hid).get("words", []):
			if not NOT_PICTURES.has(w) and not out.has(w) and GameData.WORD_ICONS.has(w):
				out.append(w)
	return out


## n different pictures from the pool, no two of them look-alikes.
static func pick_choices(pool: Array, n: int, rng: RandomNumberGenerator) -> Array:
	var order := pool.duplicate()
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = order[i]
		order[i] = order[j]
		order[j] = t
	var out: Array = []
	for w in order:
		if out.size() == n:
			break
		if not out.any(func(o): return looks_like(o, w)):
			out.append(w)
	return out


static func looks_like(a: String, b: String) -> bool:
	if a == b:
		return false
	for group: Array in LOOK_ALIKE:
		if group.has(a) and group.has(b):
			return true
	return false


func _next_round() -> void:
	_busy = true
	var pick := pick_choices(_pool, CHOICES, _rng)
	answer = pick[_rng.randi() % pick.size()]
	_shadow.text = GameData.word_icon(answer)
	Art.word_label(_shadow, answer)
	_shadow.material.set_shader_parameter("shadow", 1.0)
	_shadow.scale = Vector2.ONE
	UiKit.pop(_bubble, 1.0)
	for i in CHOICES:
		var b := _buttons[i]
		b.set_meta("word", pick[i])
		Art.word_button(b, pick[i], GameData.word_icon(pick[i]))
		b.modulate = Color.WHITE
		b.scale = Vector2.ONE
		b.pivot_offset = b.size / 2
		b.disabled = false
	creature.look_at_global(_bubble.global_position + _bubble.size / 2)
	_busy = false


func _on_choice(b: Button) -> void:
	if _busy:
		return
	if b.get_meta("word") != answer:
		var t := create_tween()
		for k in 4:
			t.tween_property(b, "rotation", 0.18 if k % 2 == 0 else -0.18, 0.06)
		t.tween_property(b, "rotation", 0.0, 0.06)
		creature.say("babble")
		return
	_busy = true
	_match(b)


func _match(b: Button) -> void:
	# the picture flies into the shadow and colours it in
	var fly := Label.new()
	fly.text = GameData.word_icon(answer)
	fly.add_theme_font_size_override("font_size", 96)
	Art.word_label(fly, answer)   # (a choice with a drawn picture has no text)
	fly.position = b.global_position + Vector2(18, 4)
	add_child(fly)
	b.modulate.a = 0.25
	var target := _bubble.global_position + _bubble.size / 2 - Vector2(60, 70)
	var t := create_tween()
	t.tween_property(fly, "position", target, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	await t.finished
	fly.queue_free()
	var t2 := create_tween()
	t2.tween_property(_shadow.material, "shader_parameter/shadow", 0.0, 0.25)
	t2.parallel().tween_property(_shadow, "scale", Vector2.ONE * 1.15, 0.12)
	t2.tween_property(_shadow, "scale", Vector2.ONE, 0.15)
	var sp := UiKit.sparkles(36)
	sp.position = _bubble.position + _bubble.size / 2
	add_child(sp)
	sp.emitting = true
	creature.jump()
	creature.be_happy()
	CreatureBrain.learn(creature.data, answer)
	_word_label.text = " %s %s " % [GameData.word_icon(answer), GameData.word_call(answer)]
	_word_label.reset_size()
	var vp := get_viewport_rect().size
	_word_label.position = Vector2((vp.x - _word_label.size.x) / 2, _bubble.position.y + _bubble.size.y + 30)
	_word_label.visible = true
	Speech.say_key(answer)
	await UiKit.wait(self, 2.0)
	_word_label.visible = false
	round_i += 1
	if round_i < ROUNDS:
		_next_round()
	else:
		_win()


func _win() -> void:
	CreatureBrain.add(creature.data, "joy", 0.4)
	Journal.log_game("shadow")
	Nest.add_stars(1)
	var grew := CreatureBrain.add_xp(creature.data, 3)
	SaveManager.save_creature(creature.data)
	_pit.say("PIT_WOW", 3.0)
	_choice_row.visible = false
	creature.be_happy()
	if grew > 0:
		creature.grow_to(grew)
	var vp := get_viewport_rect().size
	_shadow.text = "⭐"
	Art.word_label(_shadow, "star")   # (not the last answer's picture)
	_shadow.material.set_shader_parameter("shadow", 0.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	var again := UiKit.round_button("🔁", 120, UiKit.GO, 56)
	again.pressed.connect(func():
		row.queue_free()
		round_i = 0
		_choice_row.visible = true
		_next_round())
	row.add_child(again)
	var home := UiKit.round_button("🏠", 120, Color.WHITE, 56)
	home.pressed.connect(_go_home)
	row.add_child(home)
	add_child(row)
	row.reset_size()
	row.position = Vector2(vp.x * 0.58 - row.size.x / 2, vp.y - row.size.y - 140)


func _go_home() -> void:
	SaveManager.save_creature(creature.data)
	get_tree().change_scene_to_file(HOME_SCENE)


## Back button / Esc (see BackKey).
func go_back() -> void:
	_go_home()
