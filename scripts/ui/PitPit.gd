class_name PitPit
extends Control
## Professor Pıtpıt — the guide (spec 2). Procedurally drawn placeholder:
## a fluffy orange creature scientist with round glasses and a pencil tail.
## Once his pictures arrive (art/pitpit/<pose>.png, spec 10) he is shown
## from them instead, with <pose>_talk and <pose>_blink frames when given.
## say(key): speech bubble + voice. Tap him to repeat the last line.

const FUR := Color("#FF9A4D")
const FUR_DARK := Color("#E07428")

var bubble: PanelContainer
var label: Label
var _last_key := ""
var _last_args: Array = []
var _t := 0.0
var _talk := 0.0
var _hide_timer: SceneTreeTimer
## Spec 10: 8 basic poses. say() picks one from the line; set_pose() forces one.
const POSES := ["idle", "wave", "point", "think", "happy", "cheer", "wow", "sleepy"]
var pose := "idle"
var _pose_left := 0.0
## Tail, body and tuft are drawn once on pieces behind the face and only
## turned each frame; the face itself redraws only when it changes. Drawing
## the furry outline and the arcs every frame cost ~1.5 ms.
var _tail: _Piece
var _body: _Piece
var _tuft: _Piece
var _last_sig := []
## His drawn pictures for the pose he is in (spec 10), by name; null for none.
var _frames := {}
var _frames_pose := ""


class _Piece extends Node2D:
	var fn: Callable

	func _init(draw_fn: Callable) -> void:
		fn = draw_fn
		show_behind_parent = true
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		fn.call(self)


func _init() -> void:
	custom_minimum_size = Vector2(150, 150)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # SoftShapes dots


func _ready() -> void:
	pivot_offset = size / 2
	_tail = _Piece.new(_draw_tail)
	_body = _Piece.new(_draw_body)
	_tuft = _Piece.new(_draw_tuft)
	for piece in [_tail, _body, _tuft]:
		add_child(piece)
	resized.connect(_on_resized)
	_on_resized()
	bubble = PanelContainer.new()
	bubble.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bubble.add_theme_stylebox_override("panel", UiKit.box(Color.WHITE, 26, 4))
	bubble.visible = false
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label = Label.new()
	label.add_theme_font_size_override("font_size", 28)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(320, 0)
	bubble.add_child(label)
	add_child(bubble)
	gui_input.connect(_on_input)


## Where the bubble goes relative to Pıtpıt: "right", "left" or "up".
var bubble_side := "right"


## args: values for a %s/%d style line (e.g. "Catch the %s balloons!").
## interrupt false: the line waits for what is being said (a word to learn).
func say(key: String, hold: float = 5.0, args: Array = [], interrupt: bool = true) -> void:
	_last_key = key
	_last_args = args
	label.text = tr(key) if args.is_empty() else tr(key) % args
	bubble.visible = true
	bubble.reset_size()
	if not is_inside_tree():
		return
	await get_tree().process_frame
	# the scene may have changed meanwhile (say() right before leaving it)
	if not is_inside_tree():
		return
	var bs := bubble.size
	match bubble_side:
		"left":
			bubble.position = Vector2(-bs.x - 6, -bs.y * 0.35)
			bubble.pivot_offset = Vector2(bs.x, bs.y / 2)
		"up":
			bubble.position = Vector2(size.x - bs.x, -bs.y - 4)
			bubble.pivot_offset = Vector2(bs.x, bs.y)
		_:
			bubble.position = Vector2(size.x + 6, -bs.y * 0.35)
			bubble.pivot_offset = Vector2(0, bs.y / 2)
	# keep the bubble on screen
	var vp := get_viewport_rect().size
	var gp := global_position + bubble.position
	gp = gp.clamp(Vector2(8, 8), vp - bs - Vector2(8, 8))
	bubble.position = gp - global_position
	bubble.scale = Vector2.ONE * 0.6
	create_tween().tween_property(bubble, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)
	if args.is_empty():
		Speech.say_key(key, interrupt)
	else:
		Speech.say(label.text, "en" if Settings.language_mode == "en" else "tr", interrupt)
	_talk = 1.2
	set_pose(pose_for(key, label.text), hold)
	hop()
	var timer := get_tree().create_timer(hold)  # in the tree: checked above
	_hide_timer = timer
	timer.timeout.connect(func():
		if _hide_timer == timer:
			bubble.visible = false)


func set_pose(p: String, seconds: float = 4.0) -> void:
	pose = p if p in POSES else "idle"
	_pose_left = seconds


## Which pose fits a line: celebrations cheer, questions think, night is sleepy…
static func pose_for(key: String, text: String) -> String:
	var k := key.to_upper()
	for w in ["WOW", "GREW", "BABY", "WIN", "STAR", "BRAVO", "YAY", "WELL"]:
		if w in k:
			return "cheer"
	for w in ["BEDTIME", "NIGHT", "SLEEP"]:
		if w in k:
			return "sleepy"
	for w in ["WELCOME", "HELLO", "BIRTH"]:
		if w in k:
			return "wave"
	for w in ["EGG", "NEW", "LOCKED", "NEED"]:
		if w in k:
			return "wow"
	if text.strip_edges().ends_with("?"):
		return "think"
	for w in ["HUNGRY", "TAP", "PICK", "DRAW", "FIND", "CATCH", "WASH", "DECOR", "SHADOW"]:
		if w in k:
			return "point"
	if text.strip_edges().ends_with("!"):
		return "happy"
	return "idle"


func hop() -> void:
	var t := create_tween()
	t.tween_property(self, "scale", Vector2(1.12, 0.9), 0.08)
	t.tween_property(self, "scale", Vector2(0.94, 1.08), 0.1)
	t.tween_property(self, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK)


func _on_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and _last_key != "":
		say(_last_key, 5.0, _last_args)


func _process(delta: float) -> void:
	_t += delta
	_talk = maxf(0.0, _talk - delta)
	if _pose_left > 0.0:
		_pose_left -= delta
		if _pose_left <= 0.0:
			pose = "idle"
	var r := size.x * 0.34
	_tail.rotation = atan2(-r * 0.5 + sin(_t * 3.0) * 6.0, r * 0.9) - atan2(-r * 0.5, r * 0.9)
	_body.rotation = -_t / 6.0  # the fur bumps travel round
	var sig := [pose, _blink(), size, bubble_side]
	if _talk > 0.0:
		sig.append(snappedf(_mouth_open(r), 0.5))
		sig.append(_mouth_phase())
	if pose in ["wave", "cheer", "happy"]:
		sig.append(snappedf(sin(_t * 9.0), 0.04))
	if pose in ["sleepy", "cheer"]:
		sig.append(snappedf(_t, 0.03))
	if sig != _last_sig:
		_last_sig = sig
		queue_redraw()


func _blink() -> float:
	return 1.0 if fmod(_t, 4.0) < 3.85 else 0.15


func _mouth_open(r: float) -> float:
	return absf(sin(_t * 14.0)) * r * 0.12 + 2.0


## While talking, his mouth is open in every other beat (the talk frame).
func _mouth_phase() -> bool:
	return _talk > 0.0 and fmod(_t * 14.0 / PI, 2.0) < 1.0


## His drawn picture for the pose (spec 10), or null: then the code draws him.
## A pose without its own picture shows the idle one, so a half-delivered set
## never mixes the two looks.
func _art() -> Texture2D:
	if _frames_pose != pose:
		_frames.clear()   # (the last pose's pictures are let go)
		_frames_pose = pose
	var t: Texture2D = null
	if _mouth_phase():
		t = _frame(pose + "_talk")
	elif _blink() < 1.0:
		t = _frame(pose + "_blink")
	if t == null:
		t = _frame(pose)
	if t == null:
		t = _frame("idle")
	return t


## A picture of the pose he is in, kept while he is in it: his drawing holds
## only its id, and talking flips between two of them a few times a second.
func _frame(name: String) -> Texture2D:
	if not _frames.has(name):
		_frames[name] = Art.texture("pitpit/" + name)
	return _frames[name]


func _on_resized() -> void:
	var c := size / 2 + Vector2(0, 8)
	var r := size.x * 0.34
	_tail.position = c + Vector2(r * 0.7, r * 0.55)
	_body.position = c
	_tuft.position = c
	for piece in [_tail, _body, _tuft]:
		piece.queue_redraw()
	queue_redraw()


## Pencil tail, from its base; turned a little by _process.
func _draw_tail(ci: CanvasItem) -> void:
	var r := size.x * 0.34
	var tip := Vector2(r * 0.9, -r * 0.5)
	var dir := tip.normalized()
	var nrm := Vector2(-dir.y, dir.x) * r * 0.13
	var wood_start := tip * 0.75
	ci.draw_primitive(PackedVector2Array([nrm, wood_start + nrm, wood_start - nrm, -nrm]), PackedColorArray([Color("#FFD23F")]), PackedVector2Array())
	ci.draw_primitive(PackedVector2Array([wood_start + nrm, tip, wood_start - nrm]), PackedColorArray([Color("#F5D6A8")]), PackedVector2Array())
	SoftShapes.disc(ci, tip - dir * 4.0, 4.0, UiKit.INK)


## Fluffy body around its centre; turned by _process.
func _draw_body(ci: CanvasItem) -> void:
	var r := size.x * 0.34
	var pts := PackedVector2Array()
	for i in 49:
		var a := TAU * i / 48.0
		pts.append(Vector2(cos(a), sin(a)) * r * (1.0 + 0.06 * sin(a * 12.0)))
	ci.draw_colored_polygon(pts, FUR)
	ci.draw_polyline(pts, UiKit.INK, 3.0, true)


func _draw_tuft(ci: CanvasItem) -> void:
	var r := size.x * 0.34
	ci.draw_arc(Vector2(0, -r * 0.94), r * 0.18, PI * 1.1, PI * 1.9, 10, UiKit.INK, 3.0, true)


func _draw() -> void:
	var art := _art()
	for piece in [_tail, _body, _tuft]:
		piece.visible = art == null
	if art:
		# the whole picture in his square, standing on its bottom edge
		var k := minf(size.x / art.get_width(), size.y / art.get_height())
		var sz := Vector2(art.get_size()) * k
		draw_texture_rect(art, Rect2(Vector2((size.x - sz.x) / 2.0, size.y - sz.y), sz), false)
		return
	var c := size / 2 + Vector2(0, 8)
	var r := size.x * 0.34
	var ink := UiKit.INK
	# belly
	SoftShapes.disc(self, c + Vector2(0, r * 0.45), r * 0.42, Color("#FFD9B0"))
	_draw_arms(c, r, ink)
	# glasses + eyes
	var blink := _blink()
	var look := Vector2.ZERO
	match pose:
		"think":
			look = Vector2(r * 0.06, -r * 0.08)
		"point":
			look = Vector2(r * 0.08, 0)
	for sx in [-1.0, 1.0]:
		var ec := c + Vector2(sx * r * 0.36, -r * 0.15)
		# frame + lens as two discs (an arc costs ~80 µs)
		SoftShapes.disc(self, ec, r * 0.27 + 2.0, ink)
		SoftShapes.disc(self, ec, r * 0.27 - 2.0, FUR.lerp(Color.WHITE, 0.9))
		match pose:
			"happy", "cheer":  # ^ ^ smiling eyes
				draw_arc(ec + Vector2(0, r * 0.06), r * 0.11, PI * 1.15, PI * 1.85, 10, ink, 4.0, true)
			"sleepy":
				draw_arc(ec - Vector2(0, r * 0.04), r * 0.11, PI * 0.15, PI * 0.85, 10, ink, 4.0, true)
			"wow":
				SoftShapes.disc(self, ec, r * 0.13, ink)
				SoftShapes.disc(self, ec + Vector2(-r * 0.04, -r * 0.04), r * 0.04, Color.WHITE)
			_:
				draw_set_transform(ec + look, 0, Vector2(1, blink))
				SoftShapes.disc(self, Vector2(0, 2), r * 0.1, ink)
				draw_set_transform(Vector2.ZERO)
	if pose == "wow" or pose == "think":  # eyebrows up / one raised
		draw_line(c + Vector2(-r * 0.5, -r * 0.52), c + Vector2(-r * 0.22, -r * (0.58 if pose == "wow" else 0.5)), ink, 3.5, true)
		draw_line(c + Vector2(r * 0.22, -r * 0.58), c + Vector2(r * 0.5, -r * (0.52 if pose == "wow" else 0.66)), ink, 3.5, true)
	draw_line(c + Vector2(-r * 0.09, -r * 0.18), c + Vector2(r * 0.09, -r * 0.18), ink, 4.0)
	# mouth (opens while talking)
	var mc := c + Vector2(0, r * 0.22)
	if pose == "wow" and _talk <= 0.0:
		SoftShapes.disc(self, mc + Vector2(0, r * 0.02), r * 0.09, Color("#7A1F2B"))
	elif pose in ["happy", "cheer"] and _talk <= 0.0:
		draw_arc(mc - Vector2(0, r * 0.1), r * 0.2, PI * 0.1, PI * 0.9, 14, ink, 4.0, true)
	elif pose == "sleepy" and _talk <= 0.0:
		SoftShapes.disc(self, mc, r * 0.05, ink)
	elif _talk > 0.0:
		var open := _mouth_open(r)
		draw_set_transform(mc, 0, Vector2(1, open / (r * 0.1)))
		SoftShapes.disc(self, Vector2.ZERO, r * 0.1, Color("#7A1F2B"))
		draw_set_transform(Vector2.ZERO)
	else:
		draw_arc(mc - Vector2(0, r * 0.08), r * 0.16, PI * 0.2, PI * 0.8, 12, ink, 3.5, true)
	_draw_extras(c, r, ink)


func _arm(from: Vector2, to: Vector2, r: float, ink: Color) -> void:
	draw_line(from, to, ink, r * 0.26 + 3.0, true)
	draw_line(from, to, FUR, r * 0.26, true)
	SoftShapes.disc(self, to, r * 0.15 + 1.25, ink)
	SoftShapes.disc(self, to, r * 0.15 - 1.25, FUR)


## Little stubby arms; where they go is most of the pose.
func _draw_arms(c: Vector2, r: float, ink: Color) -> void:
	var ls := c + Vector2(-r * 0.78, r * 0.2)
	var rs := c + Vector2(r * 0.78, r * 0.2)
	var wave := sin(_t * 9.0)
	match pose:
		"wave":
			_arm(ls, ls + Vector2(-r * 0.3, r * 0.35), r, ink)
			_arm(rs, rs + Vector2(r * 0.35 + wave * r * 0.12, -r * 0.55), r, ink)
		"point":  # towards the speech bubble
			if bubble_side == "left":
				_arm(ls, ls + Vector2(-r * 0.62, -r * 0.12), r, ink)
				_arm(rs, rs + Vector2(r * 0.3, r * 0.35), r, ink)
			else:
				_arm(ls, ls + Vector2(-r * 0.3, r * 0.35), r, ink)
				_arm(rs, rs + Vector2(r * 0.62, -r * 0.12), r, ink)
		"think":
			_arm(ls, ls + Vector2(-r * 0.3, r * 0.35), r, ink)
			_arm(rs, c + Vector2(r * 0.22, r * 0.5), r, ink)
		"cheer":
			var bob := absf(wave) * r * 0.1
			_arm(ls, ls + Vector2(-r * 0.28, -r * 0.7 - bob), r, ink)
			_arm(rs, rs + Vector2(r * 0.28, -r * 0.7 - bob), r, ink)
		"wow":
			_arm(ls, ls + Vector2(-r * 0.5, -r * 0.3), r, ink)
			_arm(rs, rs + Vector2(r * 0.5, -r * 0.3), r, ink)
		"happy":
			_arm(ls, ls + Vector2(-r * 0.42, -r * 0.1 + wave * r * 0.05), r, ink)
			_arm(rs, rs + Vector2(r * 0.42, -r * 0.1 - wave * r * 0.05), r, ink)
		_:  # idle / sleepy: arms resting on the belly
			_arm(ls, c + Vector2(-r * 0.3, r * 0.62), r, ink)
			_arm(rs, c + Vector2(r * 0.3, r * 0.62), r, ink)


func _draw_extras(c: Vector2, r: float, ink: Color) -> void:
	var font := get_theme_default_font()
	match pose:
		"think":
			draw_string(font, c + Vector2(r * 0.55, -r * 0.95), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, int(r * 0.7), ink)
		"wow":
			draw_string(font, c + Vector2(r * 0.62, -r * 0.85), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, int(r * 0.7), Color("#E63946"))
		"sleepy":
			var z := fmod(_t * 0.8, 1.0)
			draw_string(font, c + Vector2(r * 0.6 + z * r * 0.3, -r * 0.8 - z * r * 0.5), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, int(r * 0.5), Color(ink, 1.0 - z))
		"cheer":
			for i in 3:
				var a := _t * 2.0 + i * TAU / 3.0
				var p := c + Vector2(cos(a) * r * 1.25, -r * 0.6 + sin(a) * r * 0.35)
				draw_string(font, p, "✦", HORIZONTAL_ALIGNMENT_CENTER, -1, int(r * 0.4), Color("#FFD23F"))
