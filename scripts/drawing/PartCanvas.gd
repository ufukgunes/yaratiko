class_name PartCanvas
extends Control
## Drawing area for one part (spec 3.1 step 2).
## Live strokes are stamped straight into the same Image the final pipeline
## uses, so what the child sees is what comes alive. Ops are kept as vectors.

signal changed
signal fill_failed

const RES := 512
const MAX_SNAPSHOTS := 30
const GHOST := Color(0.18, 0.13, 0.21, 0.28)

var kind := "body"
var tool := "round"         # round | eraser | fill | sticker | glitter | fur | neon | scales
var sticker_id := "horn"
var color := Color("#2E2335")
var width_index := 1
## Faded body colour shown on the side this part attaches to.
var context_color := Color(0, 0, 0, 0)
var ops: Array = []

var _img: Image
var _tex: ImageTexture
var _snapshots: Array[Image] = []
var _rec := StrokeRecorder.new()
var _drawing := false
var _last_px := Vector2.ZERO
var _dirty := false
var _paper := UiKit.box(Color.WHITE, 30, 0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_img = DrawOps.new_canvas(RES)
	_tex = ImageTexture.create_from_image(_img)
	clip_contents = true


func set_ops(new_ops: Array) -> void:
	ops = new_ops.duplicate(true)
	_img = DrawOps.render(ops, RES)
	_tex = ImageTexture.create_from_image(_img)
	_snapshots.clear()
	queue_redraw()


func is_empty() -> bool:
	return _img.get_used_rect().size.x == 0


## A finger is down, mid-stroke.
func is_drawing() -> bool:
	return _drawing


func ink_extent() -> float:
	return PartRenderer.ink_extent(_img)


func undo() -> void:
	if ops.is_empty():
		return
	ops.pop_back()
	if not _snapshots.is_empty():
		_img = _snapshots.pop_back()
	else:
		_img = DrawOps.render(ops, RES)
	_tex = ImageTexture.create_from_image(_img)
	queue_redraw()
	changed.emit()


## Clearing is itself an op, so it can be undone like anything else.
func clear_all() -> void:
	if is_empty():
		return
	_push_snapshot()
	var op := {"brush": "clear"}
	DrawOps.apply_op(_img, op)
	ops.append(op)
	_tex.update(_img)
	queue_redraw()
	changed.emit()


func _push_snapshot() -> void:
	_snapshots.append(_img.duplicate())
	if _snapshots.size() > MAX_SNAPSHOTS:
		_snapshots.pop_front()


func _brush_width() -> float:
	return GameData.ERASER_WIDTH if tool == "eraser" else float(GameData.BRUSH_WIDTHS[width_index])


func _paint() -> Color:
	return Color(0, 0, 0, 0) if tool == "eraser" else color


func _norm(p: Vector2) -> Vector2:
	return (p / size).clamp(Vector2.ZERO, Vector2.ONE)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_press(e.position)
		else:
			_release()
		accept_event()
	elif e is InputEventMouseMotion and _drawing and (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		# (motion without the button held is a stray hover event, never ink)
		_move(e.position)
		accept_event()


func _press(p: Vector2) -> void:
	var n := _norm(p)
	if tool == "fill":
		var op := {"brush": "fill", "color": "#" + color.to_html(false), "seed": [snappedf(n.x, 0.0001), snappedf(n.y, 0.0001)]}
		var before := _img.duplicate()
		var t0 := Time.get_ticks_usec()
		var filled := DrawOps.apply_op(_img, op)
		Perf.mark("fill", Time.get_ticks_usec() - t0)
		if filled:
			UiKit.sound("blup")
			_snapshots.append(before)
			ops.append(op)
			_dirty = true
			changed.emit()
		else:
			fill_failed.emit()
		return
	if tool == "sticker":
		var sop := Stickers.make(sticker_id, n, Stickers.SIZES[width_index], color)
		UiKit.sound("stick")
		_push_snapshot()
		DrawOps.apply_op(_img, sop)
		ops.append(sop)
		_dirty = true
		changed.emit()
		return
	if tool == "eraser" and is_empty():
		return
	_push_snapshot()
	_drawing = true
	_rec.begin(n)
	_last_px = n * RES
	DrawOps.stroke_start(_img, _last_px, _radius_px(), _paint(), tool)
	_dirty = true


func _move(p: Vector2) -> void:
	var n := _norm(p)
	if _rec.add(n):
		var px := n * RES
		DrawOps.stroke_step(_img, _last_px, px, _radius_px(), _paint(), tool)
		_last_px = px
		_dirty = true


func _release() -> void:
	if not _drawing:
		return
	_drawing = false
	var op := _rec.finish(tool, color, _brush_width())
	ops.append(op)
	if not _snapshots.is_empty():
		# redraw the finished stroke from its (simplified) op so the canvas is
		# exactly what is saved and replayed — later fills then behave the same
		_img = _snapshots[-1].duplicate()
		DrawOps.apply_op(_img, op)
		_tex.update(_img)
		queue_redraw()
	changed.emit()


func _radius_px() -> float:
	return maxf(1.0, _brush_width() * RES * 0.5)


func _process(_delta: float) -> void:
	if _dirty:
		_dirty = false
		_tex.update(_img)
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_style_box(_paper, r)
	_draw_context()
	_draw_ghost()
	draw_texture_rect(_tex, r, false)


## Faded body piece where this part will attach, so the child knows the orientation.
func _draw_context() -> void:
	if context_color.a <= 0.0:
		return
	var c := Color(context_color, 0.22)
	var s := size
	match kind:
		"head", "fin":
			draw_circle(Vector2(s.x * 0.5, s.y * 1.25), s.x * 0.42, c)
		"leg":
			draw_circle(Vector2(s.x * 0.5, -s.y * 0.22), s.x * 0.42, c)
		"arm", "wing":
			draw_circle(Vector2(-s.x * 0.22, s.y * 0.5), s.x * 0.4, c)
		"tail":
			draw_circle(Vector2(s.x * 1.22, s.y * 0.5), s.x * 0.4, c)


func _draw_ghost() -> void:
	var s := size
	var pts := PackedVector2Array()
	match kind:
		"body":
			pts = _ellipse(Vector2(0.5, 0.52), Vector2(0.36, 0.32))
		"head":
			pts = _ellipse(Vector2(0.5, 0.5), Vector2(0.3, 0.28))
		"leg":
			pts = _capsule(Vector2(0.5, 0.12), Vector2(0.5, 0.78), 0.1)
		"arm":
			pts = _capsule(Vector2(0.08, 0.5), Vector2(0.72, 0.5), 0.08)
		"tail":
			for i in 21:
				var t := i / 20.0
				pts.append(Vector2(0.92 - t * 0.75, 0.5 - sin(t * PI * 1.6) * 0.15))
		"wing":
			for i in 33:
				var a := TAU * i / 32.0
				pts.append(Vector2(0.45 + cos(a) * 0.36, 0.5 + sin(a) * 0.2 - cos(a) * 0.12))
		"fin":
			pts = PackedVector2Array([Vector2(0.22, 0.8), Vector2(0.4, 0.45), Vector2(0.62, 0.2), Vector2(0.66, 0.45), Vector2(0.8, 0.8), Vector2(0.22, 0.8)])
	for i in pts.size():
		pts[i] *= s
	_dashed(pts, GHOST, 5.0, 18.0)


func _ellipse(c: Vector2, r: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 49:
		var a := TAU * i / 48.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	return pts


func _capsule(a: Vector2, b: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var dir := (b - a).normalized()
	var ang := dir.angle()
	for i in 13:
		var t := ang - PI * 0.5 + PI * i / 12.0
		pts.append(b + Vector2(cos(t), sin(t)) * r)
	for i in 13:
		var t := ang + PI * 0.5 + PI * i / 12.0
		pts.append(a + Vector2(cos(t), sin(t)) * r)
	pts.append(pts[0])
	return pts


func _dashed(pts: PackedVector2Array, col: Color, width: float, dash: float) -> void:
	var on := true
	var left := dash
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var b := pts[i]
		var seg := a.distance_to(b)
		var pos := 0.0
		while pos < seg:
			var step := minf(left, seg - pos)
			var p0 := a.lerp(b, pos / seg)
			var p1 := a.lerp(b, (pos + step) / seg)
			if on:
				draw_line(p0, p1, col, width, true)
			pos += step
			left -= step
			if left <= 0.0:
				on = not on
				left = dash
