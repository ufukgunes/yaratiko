extends Control
## Spec 7 "Açılış": on the very first launch Pıtpıt shows an egg; it cracks
## and a scribbly creature hatches, jumps and waves, then Pıtpıt says "now
## draw your own!". About 6 seconds; any tap speeds it up, and after the
## hatch a tap (or a short wait) goes to the drawing studio.

const NEXT_SCENE := "res://scenes/DrawStudio.tscn"
const CRACK_EVERY := 0.9
const STAY_AFTER := 3.5

var egg: FamilyEgg
var creature: Creature
var go_button: Button
var _pit: PitPit
var _t := 0.0
var _next_crack := 1.4
var _hatched_at := -1.0
var _leaving := false


func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Music.play_habitat("meadow")
	var bg := HabitatBackground.new()
	bg.habitat = "meadow"
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var vp := get_viewport_rect().size
	egg = FamilyEgg.new()
	egg.colors = [Color("#FF7A3D"), Color("#7BD389"), Color("#7B61FF")]
	egg.position = Vector2(vp.x * 0.55, vp.y * 0.8)
	egg.scale = Vector2.ONE * 1.4
	egg.hatched.connect(_on_hatched)
	add_child(egg)
	_pit = PitPit.new()
	_pit.position = Vector2(24, 24)
	add_child(_pit)
	_pit.say("PIT_HELLO", 3.0)
	go_button = UiKit.round_button("✏️", 150, UiKit.GO, 70)
	go_button.position = Vector2(vp.x - 190, vp.y - 190)
	go_button.visible = false
	go_button.pressed.connect(leave)
	add_child(go_button)


func _process(delta: float) -> void:
	_t += delta
	if _hatched_at < 0.0 and _t >= _next_crack:
		crack()
	elif _hatched_at >= 0.0 and _t - _hatched_at >= STAY_AFTER:
		leave()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if _hatched_at < 0.0:
			crack()
		elif _t - _hatched_at > 0.8:
			leave()


func crack() -> void:
	_next_crack = _t + CRACK_EVERY
	egg.tap()


func _on_hatched() -> void:
	_hatched_at = _t
	var at := egg.position
	var tw := egg.create_tween()
	tw.tween_property(egg, "scale", egg.scale * 1.25, 0.12)
	tw.tween_property(egg, "modulate:a", 0.0, 0.15)
	tw.tween_callback(egg.queue_free)
	creature = CreatureBuilder.build(demo_creature(), false)
	creature.auto_wander = false
	creature.position = at
	creature.scale = Vector2.ONE * 0.2
	add_child(creature)
	var grow := creature.create_tween()
	grow.tween_property(creature, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	grow.tween_callback(func():
		creature.jump(1.2, false)
		creature.be_happy())
	_pit.say("PIT_INTRO_DRAW", 4.0)
	go_button.visible = true
	go_button.pivot_offset = go_button.size / 2
	var pulse := go_button.create_tween().set_loops()
	pulse.tween_property(go_button, "scale", Vector2.ONE * 1.12, 0.45)
	pulse.tween_property(go_button, "scale", Vector2.ONE, 0.45)


func leave() -> void:
	if _leaving:
		return
	_leaving = true
	get_tree().change_scene_to_file.call_deferred(NEXT_SCENE)


func go_back() -> void:  # Android back: skip the intro
	leave()


## A hand-drawn-looking Zıpzıp: wobbly outline with a little overshoot,
## a fill, a few spots. Never saved.
static func demo_creature() -> Dictionary:
	var data := GameData.new_creature("blob")
	data["id"] = "intro_demo"
	var pts: Array = []
	for i in 41:
		var a := TAU * i / 38.0
		var k := 1.0 + 0.1 * sin(a * 3.0 + 0.7) + 0.05 * sin(a * 5.0)
		pts.append([0.5 + cos(a) * 0.33 * k, 0.54 + sin(a) * 0.3 * k])
	var ops: Array = [
		{"brush": "round", "color": "#2E2335", "width": 0.035, "points": pts},
		{"brush": "fill", "color": "#7BD389", "seed": [0.5, 0.54]},
	]
	for p in [[0.38, 0.66], [0.6, 0.7], [0.5, 0.78]]:
		ops.append({"brush": "round", "color": "#2E2335", "width": 0.05, "points": [p, [p[0] + 0.01, p[1] + 0.005]]})
	data["parts"] = {"body": {"strokes": ops}}
	data["face"]["eyes"] = "round"
	data["face"]["mouth"] = "smile"
	return data
