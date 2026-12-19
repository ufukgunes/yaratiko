extends Node
## Promo video (spec 13: "my child's drawing came to life" is the content that
## spreads). About 35 seconds of the real game: a scribble is drawn stroke by
## stroke, it comes alive and yawns, eats its first apple and learns the
## word, catches balloons, visits space. A finger shows every touch, and a
## caption in the store language says what is happening. It opens and closes
## on the name, the line and the "No ads · No internet · Safe" badge.
##
## Rendered frame by frame by Godot's Movie Maker, so a slow machine still
## gives a smooth 30 fps; the game's own music and sounds are in it. Spoken
## lines are the device's text-to-speech, which a movie cannot hear, so they
## are off: Pıtpıt's bubbles and the captions carry them.
## Run tools/make_promo.ps1: it makes build/promo/yaratiko_tanitim_tr.avi and
## yaratiko_promo_en.avi at 1920x1080. (Movie Maker takes the video's size
## from the project's window size, not from --resolution, so the script puts
## a window size override in a temporary override.cfg; by hand, without it:
##   godot --path . --fixed-fps 30 --write-movie build/promo/x.avi res://tests/Promo.tscn -- --test --lang=tr
## gives 1280x720.) An .avi (MJPEG + PCM sound): YouTube takes it as it is,
## and Google Play's promo video is a YouTube link.
## Uses the test data (--test), never a child's creatures.

const Shots := preload("res://tests/StoreShots.gd")
const FPS := 30.0
const CAPTIONS := {
	"draw": {"tr": "Kendi yaratığını çiz...", "en": "Draw your own creature..."},
	"alive": {"tr": "...ve canlansın!", "en": "...and watch it come alive!"},
	"care": {"tr": "Besle, sev, kelimeleri birlikte öğrenin", "en": "Feed it, love it, learn words together"},
	"play": {"tr": "Birlikte oynayın", "en": "Play together"},
	"worlds": {"tr": "Yeni dünyalara git", "en": "Visit new worlds"},
}

var lang := "tr"
var fake := FakeDrawings.new(11)
var _layer: CanvasLayer
var _caption: PanelContainer
var _caption_label: Label
var _finger: Label
var _curtain: ColorRect
var _bold: FontVariation


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang="):
			lang = a.get_slice("=", 1)
	Settings.language_mode = lang
	Settings.apply_locale()
	# fresh test data: the first child only, two friends in the nest
	SaveManager.switch_profile("p0")
	for pr in SaveManager.profiles.duplicate():
		SaveManager.remove_profile(pr["id"])
	for c in SaveManager.list_creatures():
		SaveManager.delete_creature(c["id"])
	SaveManager.clear_draft()
	GameData.draft = {}
	Settings.onboarding_done = true
	Settings.first_meal_done = true
	Settings.session_limit_min = 0
	Journal.reset_session()
	Settings.habitat = "meadow"
	Store.reset_mock()
	Settings.voice = false   # the device's speech runs in real time: a movie cannot keep it
	Settings.sound = true
	Settings.music = true
	_bold = FontVariation.new()
	_bold.base_font = ThemeDB.fallback_font
	_bold.variation_embolden = 0.9
	_build_overlay()
	_run()


func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _run() -> void:
	SaveManager.save_creature(fake.creature("blob", 3))
	SaveManager.save_creature(fake.creature("flyer", 2))
	var friends := SaveManager.list_creatures()
	get_tree().change_scene_to_file("res://scenes/DrawStudio.tscn")
	var card := _card([load("res://scripts/ui/Intro.gd").demo_creature()], false)
	await wait(2.0)
	var studio = get_tree().current_scene
	studio.start_skeleton("biped")
	var out := card.create_tween()
	out.tween_property(card, "modulate:a", 0.0, 0.35)
	out.tween_callback(card.queue_free)
	await wait(0.5)

	# 1. a scribble, stroke by stroke
	_say("draw")
	var data := fake.creature("biped", 1)
	var times := {"body": 2.2, "head": 1.4, "leg": 0.8, "arm": 0.7}
	for kind in studio.parts:
		await _draw_part(studio._canvas, data["parts"][kind]["strokes"], float(times.get(kind, 0.8)))
		await wait(0.15)
		await _finger_tap(studio._next_btn)
		await wait(0.25)
	# googly eyes
	await _finger_tap(studio._face_buttons["eyes"]["googly"])
	await wait(0.4)
	await _finger_tap(studio._next_btn)
	_finger.visible = false

	# 2. it comes alive: assembles, opens its eyes, yawns, says hello
	_say("alive")
	await wait(4.6)
	while studio.step != "name":
		await wait(0.1)
	await wait(0.9)
	while studio._busy:
		await wait(0.1)
	var new_id: String = studio.draft["id"]
	await _cut(func(): studio._on_next())

	# 3. the nest: its first apple, the word, little hearts
	var home = get_tree().current_scene
	var c: Creature = home._find(new_id)
	# apples are its favourite (a creature made up on the spot might not like
	# them, and its "bleh" is not the first meal a video should show)
	c.data["personality"]["fav_food"] = "apple"
	await wait(0.6)
	_say("care")
	var apple: FoodItem = null
	for f in home._food_tray.get_children():
		if f is FoodItem and f.food_id == "apple":
			apple = f
	while c and c.is_airborne():   # (its welcome jump)
		await get_tree().process_frame
	if apple and c:
		await _finger_drag(apple.get_global_rect().get_center(), c.face.global_position, 0.9)
	await wait(1.9)   # it munches, then says the word...
	if is_instance_valid(c):
		c.float_hearts()
	await wait(2.3)   # ...and shows how strong fruit makes it

	# 4. play: catch the balloons of the colour Pıtpıt asks for
	Store.purchase("hab_space")   # (for part 5; the mock store answers after a moment)
	get_tree().set_meta("play_creature", new_id)
	await _cut(func(): get_tree().change_scene_to_file("res://scenes/minigames/Balloons.tscn"))
	_say("play")
	var game = get_tree().current_scene
	# half of the game's own balloons are the colour asked for, but a short
	# video cannot wait for luck: two of them come first, one on each side
	var gx: float = game.creature.position.x
	_target_balloon(game, gx + 230.0, 150.0)
	_target_balloon(game, gx - 260.0, -40.0)
	var t := 0.0
	while t < 4.2:
		var aim := _balloon_aim(game)
		if aim != Vector2.INF:
			await _finger_tap_at(aim)
		await wait(0.35)
		t += 0.75

	# 5. worlds: space, where everyone jumps so high
	while not Store.owns_habitat("space"):
		await get_tree().process_frame
	Settings.habitat = "space"
	get_tree().set_meta("arrived_habitat", "space")
	await _cut(func(): get_tree().change_scene_to_file("res://scenes/Home.tscn"))
	_say("worlds")
	var space_home = get_tree().current_scene
	for k in 3:
		for sc in space_home.creatures:
			sc.jump(1.1)
		await wait(1.0)

	# the end: the name, the line, the badge, and everyone who was in it
	_caption_out()
	var cast: Array = [SaveManager.load_creature(new_id)]
	cast.append_array(friends)
	_card(cast, true)
	await wait(4.0)
	Settings.habitat = "meadow"
	Settings.save()
	get_tree().quit()


# --- the overlay: captions, the finger, the curtain, the cards ------------------

func _build_overlay() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 120
	add_child(_layer)
	_curtain = ColorRect.new()
	_curtain.color = Color(UiKit.CREAM, 0.0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_curtain)
	_caption = PanelContainer.new()
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := UiKit.box(Color.WHITE, 40, 5)
	box.content_margin_left = 34
	box.content_margin_right = 34
	box.content_margin_top = 6
	box.content_margin_bottom = 8
	_caption.add_theme_stylebox_override("panel", box)
	_caption.modulate.a = 0.0
	_layer.add_child(_caption)
	_caption_label = Label.new()
	_caption_label.add_theme_font_override("font", _bold)
	_caption_label.add_theme_font_size_override("font_size", 44)
	_caption_label.add_theme_color_override("font_color", UiKit.INK)
	_caption.add_child(_caption_label)
	_finger = Label.new()
	_finger.text = "👆"
	_finger.add_theme_font_size_override("font_size", 72)
	_finger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_finger.visible = false
	_layer.add_child(_finger)


func _say(key: String) -> void:
	_caption_label.text = CAPTIONS[key][lang if lang == "en" else "tr"]
	_caption.reset_size()
	var vp := get_viewport().get_visible_rect().size
	_caption.position = Vector2((vp.x - _caption.size.x) / 2, vp.y - _caption.size.y - 18)
	_caption.modulate.a = 0.0
	var t := _caption.create_tween()
	t.tween_property(_caption, "modulate:a", 1.0, 0.25)


func _caption_out() -> void:
	_caption.create_tween().tween_property(_caption, "modulate:a", 0.0, 0.2)


## Cream curtain down (the caption goes with it), the change, up again.
func _cut(change: Callable) -> void:
	_finger.visible = false
	_caption_out()
	var down := _curtain.create_tween()
	down.tween_property(_curtain, "color:a", 1.0, 0.22)
	await down.finished
	change.call()
	await wait(0.55)
	var up := _curtain.create_tween()
	up.tween_property(_curtain, "color:a", 0.0, 0.25)
	await up.finished


## The title card (and the end card with `badge`): cream, the name, the line,
## creatures hopping in front.
func _card(cast: Array, badge: bool) -> Control:
	var vp := get_viewport().get_visible_rect().size
	var card := Control.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size = vp
	_layer.add_child(card)
	_layer.move_child(card, _finger.get_index())
	var bg := ColorRect.new()
	bg.color = UiKit.CREAM
	bg.size = vp
	card.add_child(bg)
	var title := _big(card, "Yaratiko", 132, Vector2(0, vp.y * 0.1), vp.x)
	title.add_theme_color_override("font_color", UiKit.ACCENT)
	_big(card, Shots.FEATURE_LINE[lang if lang == "en" else "tr"], 52, Vector2(0, vp.y * 0.1 + 170), vp.x)
	if badge:
		var b := _big(card, Shots.BADGE[lang if lang == "en" else "tr"], 34, Vector2(0, vp.y - 92), vp.x)
		b.add_theme_color_override("font_color", Color("#3E8E4C"))
	var n := cast.size()
	for i in n:
		var cr := CreatureBuilder.build(cast[i], true)
		cr.auto_wander = false
		cr.voice.muted = true
		cr.scale = Vector2.ONE * (0.62 if n > 1 else 0.7)
		cr.position = Vector2(vp.x * (0.5 if n == 1 else 0.26 + 0.48 * i / float(n - 1)), vp.y * (0.86 if badge else 0.9))
		card.add_child(cr)
		_hop(cr, 0.25 * i)
	if not badge:
		return card
	card.modulate.a = 0.0
	card.create_tween().tween_property(card, "modulate:a", 1.0, 0.35)
	return card


func _hop(cr: Creature, delay: float) -> void:
	await UiKit.wait(cr, 0.3 + delay)   # (its own clock: it stops with it)
	while cr.is_inside_tree():
		cr.jump(0.9)
		cr.be_happy()
		await UiKit.wait(cr, 1.3)


func _big(parent: Control, text: String, size: int, pos: Vector2, width: float) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _bold)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", UiKit.INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = pos
	l.size = Vector2(width, size * 1.4)
	parent.add_child(l)
	return l


# --- the finger -------------------------------------------------------------------

## Fingertip at `p` (the emoji's tip is a little right of its corner).
func _finger_to(p: Vector2) -> void:
	_finger.visible = true
	_finger.position = p - Vector2(22, 6)


func _finger_glide(to: Vector2, seconds: float) -> void:
	var from := _finger.position + Vector2(22, 6) if _finger.visible else to + Vector2(60, 140)
	var n := maxi(1, int(seconds * FPS))
	for i in n:
		_finger_to(from.lerp(to, ease(float(i + 1) / n, -1.8)))
		await get_tree().process_frame


func _finger_tap(c: Control) -> void:
	await _finger_tap_at(c.get_global_rect().get_center())


## real: a touch the game feels; otherwise only the finger shows it (a fill
## or a dot that _draw_part puts down itself).
func _finger_tap_at(at: Vector2, real: bool = true) -> void:
	await _finger_glide(at, 0.35)
	if real:
		_mouse_button(at, true)
	_finger.scale = Vector2.ONE * 0.9
	await get_tree().process_frame
	await get_tree().process_frame
	if real:
		_mouse_button(at, false)
	_finger.scale = Vector2.ONE


func _finger_drag(from: Vector2, to: Vector2, seconds: float) -> void:
	await _finger_glide(from, 0.4)
	_mouse_button(from, true)
	await get_tree().process_frame
	var n := maxi(1, int(seconds * FPS))
	for i in n:
		var p := from.lerp(to, ease(float(i + 1) / n, -1.6))
		_finger_to(p)
		_mouse_move(p)
		await get_tree().process_frame
	_mouse_button(to, false)
	await wait(0.25)
	_finger.visible = false


## A part drawn the way a child would: each stroke grows from its start, the
## finger on its tip; fills and dots land at once.
func _draw_part(cv: PartCanvas, ops: Array, seconds: float) -> void:
	var total := 0
	for op in ops:
		total += op.get("points", []).size()
	var per_frame := maxi(1, ceili(total / (seconds * FPS)))
	var done: Array = []
	var rect := cv.get_global_rect()
	for op in ops:
		var pts: Array = op.get("points", [])
		if pts.size() < 3:
			var at: Array = op["seed"] if op.has("seed") else pts[0] if not pts.is_empty() else []
			if not at.is_empty():
				await _finger_tap_at(rect.position + Vector2(at[0], at[1]) * rect.size, false)
			done.append(op)
			cv.set_ops(done)
			await get_tree().process_frame
			continue
		await _finger_glide(rect.position + Vector2(pts[0][0], pts[0][1]) * rect.size, 0.2)
		var k := 1
		while k < pts.size():
			k = mini(k + per_frame, pts.size())
			var part: Dictionary = op.duplicate()
			part["points"] = pts.slice(0, k)
			cv.set_ops(done + [part])
			_finger_to(rect.position + Vector2(pts[k - 1][0], pts[k - 1][1]) * rect.size)
			await get_tree().process_frame
		done.append(op)
	cv.set_ops(ops)


func _target_balloon(game, x: float, y: float) -> void:
	var b := Balloon.new()
	b.color_key = game.target
	b.color = Color(GameData.COLOR_WORDS[game.target])
	b.position = Vector2(x, y)
	b.velocity = Vector2(0, 135)
	game._layer.add_child(b)
	game.balloons.append(b)


## Where to tap so the creature walks under a balloon of the colour asked for.
func _balloon_aim(game) -> Vector2:
	var best: Balloon = null
	for b: Balloon in game.balloons:
		if b.color_key == game.target and b.velocity.y > 0.0 and (best == null or b.position.y > best.position.y):
			best = b
	if best == null:
		return Vector2.INF
	return Vector2(best.position.x, game._ground + 40.0)


# --- input, as the tour sends it ----------------------------------------------------

func _to_window(pos: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * pos


func _mouse_button(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = _to_window(pos)
	e.global_position = e.position
	Input.parse_input_event(e)


func _mouse_move(pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = _to_window(pos)
	e.global_position = e.position
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(e)
