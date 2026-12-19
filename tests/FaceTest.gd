extends Control
## Face stickers (spec 3.1 step 3, spec 4: 40 for the meadow). Every eye and
## mouth is drawn in every mood -> tests/out/face_eyes.png, face_mouths.png
## (columns in GameData order). Checks:
##   - each sticker draws something, and at rest stays inside the area the
##     picker fits it by (eye_rect / mouth_rect)
##   - no two eyes and no two mouths look alike (at this size the grin and
##     the grin with a missing tooth are the closest pair: ~18 px apart)
##   - every eye blinks and looks around; every mouth chews
##   - on a colouring page nothing is coloured in (ink, white and the dark
##     inside of a mouth only)
## Needs a window. Run: godot --path . --audio-driver Dummy res://tests/FaceTest.tscn -- --test

const ScriptErrors := preload("res://tests/ScriptErrors.gd")
const CELL := 128
const W := 80.0
const EYE_STATES := ["open", "left", "right_down", "half", "closed", "happy", "yuck", "surprised", "yawn", "sleep", "coloring"]
const MOUTH_STATES := ["plain", "chew_a", "chew_b", "happy", "sleep", "yuck", "surprised", "yawn", "coloring"]
## The only colours a colouring page may show, and blends between them.
const PLAIN := [CreatureFace.INK, CreatureFace.WHITE, CreatureFace.MOUTH_DARK]

var failures := 0
var _rects := {}  # "eyes" / "mouth" -> [Rect2 in cell coordinates]


func _ready() -> void:
	var script_errors := ScriptErrors.new()
	OS.add_logger(script_errors)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	print("EYES: %s" % ", ".join(GameData.EYES))
	print("MOUTHS: %s" % ", ".join(GameData.MOUTHS))
	_expect(GameData.EYES.size() + GameData.MOUTHS.size() >= 40, "40 face stickers (got %d)" % (GameData.EYES.size() + GameData.MOUTHS.size()))
	var eyes := await _render(GameData.EYES, "eyes", EYE_STATES)
	var mouths := await _render(GameData.MOUTHS, "mouth", MOUTH_STATES)
	_check("eyes", GameData.EYES, eyes, EYE_STATES)
	_check("mouth", GameData.MOUTHS, mouths, MOUTH_STATES)
	_save(eyes, "res://tests/out/face_eyes.png")
	_save(mouths, "res://tests/out/face_mouths.png")
	failures += script_errors.report()
	print("FACES RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAILED", failures])
	get_tree().quit(0 if failures == 0 else 1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL %s" % what)


## Every sticker (columns) in every state (rows), on a transparent viewport.
func _render(ids: Array, kind: String, states: Array) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(ids.size() * CELL, states.size() * CELL)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	_rects[kind] = []
	for col in ids.size():
		var rest := _face(ids[col], kind)
		var rect := rest.eye_rect() if kind == "eyes" else rest.mouth_rect()
		rest.free()
		var offset := Vector2(CELL, CELL) * 0.5 - rect.get_center()
		_rects[kind].append(Rect2(rect.position + offset, rect.size))
		for row in states.size():
			var f := _face(ids[col], kind)
			_apply(f, states[row])
			f.position = Vector2(col * CELL, row * CELL) + offset
			vp.add_child(f)
	for i in 3:
		await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	vp.queue_free()
	return img


func _face(id: String, kind: String) -> CreatureFace:
	var f := CreatureFace.new()
	f.animate = false
	f.face_width = W
	f.eyes = id if kind == "eyes" else "none"
	f.mouth = id if kind == "mouth" else "none"
	return f


func _apply(f: CreatureFace, state: String) -> void:
	match state:
		"left":
			f.look = Vector2(-1, 0)
		"right_down":
			f.look = Vector2(0.7, 0.7)
		"half":
			f.blink = 0.5
		"closed":
			f.blink = 1.0
		"happy", "yuck", "surprised":
			f.mood = state
		"yawn":
			f.mood = "yawn"
			f.blink = 0.6   # (drowsy: half shut)
		"sleep":
			f.mood = "sleep"
			f.blink = 1.0
		"chew_a":
			f.mood = "eat"
			f.chew = 0.1
		"chew_b":
			f.mood = "eat"
			f.chew = 0.9
		"coloring":
			f.coloring = true
	f._googly = f.look


func _check(kind: String, ids: Array, img: Image, states: Array) -> void:
	var data := img.get_data()
	var stride := img.get_width() * 4
	var masks := {}  # "row:col" -> [drawn mask, dark mask]
	var want := ["open", "left", "right_down", "closed", "plain", "chew_a", "chew_b"]
	for row in states.size():
		if not states[row] in want:
			continue
		for col in ids.size():
			masks["%s:%d" % [states[row], col]] = _masks(data, stride, col, row)
	var rest := "open" if kind == "eyes" else "plain"
	var rest_row := states.find(rest)
	for col in ids.size():
		var id: String = ids[col]
		var m: Array = masks["%s:%d" % [rest, col]]
		_expect(_count(m[0]) >= 30, "%s %s draws something" % [kind, id])
		var outside := _outside(data, stride, col, rest_row, _rects[kind][col].grow(3.0))
		_expect(outside == 0, "%s %s stays inside its picker area (%d px out)" % [kind, id, outside])
		if kind == "eyes":
			var shut: Array = masks["closed:%d" % col]
			_expect(_diff(m, shut) >= 30, "eyes %s blink" % id)
			var a: Array = masks["left:%d" % col]
			var b: Array = masks["right_down:%d" % col]
			_expect(_diff(a, b) >= 15, "eyes %s look around (%d px)" % [id, _diff(a, b)])
		else:
			var a: Array = masks["chew_a:%d" % col]
			var b: Array = masks["chew_b:%d" % col]
			_expect(_diff(a, b) >= 20, "mouth %s chews (%d px)" % [id, _diff(a, b)])
		var colored := _colored(data, stride, col, states.find("coloring"))
		_expect(colored <= 2, "%s %s on a colouring page: %d coloured px" % [kind, id, colored])
	# no two alike
	var closest := 1 << 30
	var pair := ""
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var d := _diff(masks["%s:%d" % [rest, i]], masks["%s:%d" % [rest, j]])
			if d < closest:
				closest = d
				pair = "%s / %s" % [ids[i], ids[j]]
			_expect(d >= 15, "%s %s and %s look different (%d px)" % [kind, ids[i], ids[j], d])
	print("%s: %d stickers, closest pair %s (%d px apart)" % [kind.to_upper(), ids.size(), pair, closest])


## [drawn, dark] masks of one cell: drawn = alpha > 0.25, dark = drawn ink.
func _masks(data: PackedByteArray, stride: int, col: int, row: int) -> Array:
	var drawn := PackedByteArray()
	var dark := PackedByteArray()
	drawn.resize(CELL * CELL)
	dark.resize(CELL * CELL)
	for y in CELL:
		var base := (row * CELL + y) * stride + col * CELL * 4
		for x in CELL:
			var i := base + x * 4
			var a := data[i + 3]
			if a > 64:
				drawn[y * CELL + x] = 1
				# premultiplied over transparent black: compare against alpha
				if data[i] + data[i + 1] + data[i + 2] < a * 3 / 2:
					dark[y * CELL + x] = 1
	return [drawn, dark]


func _count(m: PackedByteArray) -> int:
	return m.count(1)


func _diff(a: Array, b: Array) -> int:
	var n := 0
	for k in 2:
		var p: PackedByteArray = a[k]
		var q: PackedByteArray = b[k]
		for i in p.size():
			if p[i] != q[i]:
				n += 1
	return n


func _outside(data: PackedByteArray, stride: int, col: int, row: int, rect: Rect2) -> int:
	var n := 0
	for y in CELL:
		var base := (row * CELL + y) * stride + col * CELL * 4
		for x in CELL:
			if data[base + x * 4 + 3] > 64 and not rect.has_point(Vector2(x + 0.5, y + 0.5)):
				n += 1
	return n


## Fully covered pixels of a cell that are no blend of ink, white and the
## inside of a mouth.
func _colored(data: PackedByteArray, stride: int, col: int, row: int) -> int:
	var n := 0
	for y in CELL:
		var base := (row * CELL + y) * stride + col * CELL * 4
		for x in CELL:
			var i := base + x * 4
			if data[i + 3] < 250:
				continue
			var c := Vector3(data[i], data[i + 1], data[i + 2]) / 255.0
			var best := 9.0
			for a in PLAIN.size():
				for b in range(a + 1, PLAIN.size()):
					best = minf(best, _to_segment(c, PLAIN[a], PLAIN[b]))
			if best > 0.1:
				n += 1
	return n


static func _to_segment(c: Vector3, from: Color, to: Color) -> float:
	var a := Vector3(from.r, from.g, from.b)
	var b := Vector3(to.r, to.g, to.b)
	var t := clampf((c - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
	return c.distance_to(a.lerp(b, t))


func _save(img: Image, path: String) -> void:
	var sheet := Image.create_empty(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	sheet.fill(UiKit.CREAM)
	sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
	sheet.save_png(path)
