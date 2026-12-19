class_name DrawOps
extends RefCounted
## Rasterizes a part's vector op list into an Image.
##
## An op is a Dictionary (JSON friendly), coordinates and widths normalized to 0..1
## of the canvas size so the same drawing renders at any resolution:
##   {"brush": "round",  "color": "#FF7A3D", "width": 0.035, "points": [[x, y], ...]}
##   {"brush": "eraser", "width": 0.06, "points": [[x, y], ...]}
##   {"brush": "fill",   "color": "#FFD23F", "seed": [x, y]}
##   {"brush": "clear"}  (wipes the canvas; kept as an op so it can be undone)
##   {"brush": "poly",   "color": "#FFD23F", "points": [[x, y], ...]}  (filled polygon)
##   {"brush": "group",  "ops": [...]}  (a sticker: several ops, one undo step)
##   {"brush": "glitter" | "fur" | "stars" | ... (any of SPECIAL), ...same as round}  (special
##   brushes; their decoration is derived from the position, so replays match)
## Ops are applied in order, so replaying the list always gives the same image
## (fills included). Pixels are hard-edged on purpose: the flood fill needs exact
## boundaries. Smoothing comes later from down-scaling + the outline shader.

const BASE_FILL_CELL := 4
const SPECIAL := ["glitter", "fur", "neon", "scales", "stars", "bubbles", "stripes",
	"craters", "waves", "spikes", "aurora", "sprinkles", "magma"]
const SPRINKLES := [Color("#FF6FAE"), Color("#FFD23F"), Color("#5BC0EB"), Color("#7BD389"), Color.WHITE]
const MAGMA_GLOW := Color("#FFB020")
const MAGMA_CORE := Color("#FFF0A0")


static func new_canvas(size: int) -> Image:
	return Image.create_empty(size, size, false, Image.FORMAT_RGBA8)


static func render(ops: Array, size: int, xform: Transform2D = Transform2D.IDENTITY) -> Image:
	var img := new_canvas(size)
	for op in ops:
		apply_op(img, op, xform)
	return img


## Applies a single op. Returns false when it changed nothing (e.g. a leaking fill).
static func apply_op(img: Image, op: Dictionary, xform: Transform2D = Transform2D.IDENTITY) -> bool:
	var size := float(img.get_width())
	var zoom := xform.get_scale().x
	var brush: String = op.get("brush", "round")
	if brush == "clear":
		img.fill(Color(0, 0, 0, 0))
		return true
	if brush == "group":
		var any := false
		for sub in op.get("ops", []):
			any = apply_op(img, sub, xform) or any
		return any
	if brush == "poly":
		var poly := PackedVector2Array()
		for q in op["points"]:
			poly.append(xform * _pt(q) * size)
		fill_polygon(img, poly, Color.html(op["color"]))
		return true
	if brush == "fill":
		var s: Array = op["seed"]
		var p: Vector2 = xform * Vector2(float(s[0]), float(s[1])) * size
		var cell := maxi(2, roundi(BASE_FILL_CELL * zoom * size / 512.0))
		return FloodFill.fill(img, Vector2i(p.floor()), Color.html(op["color"]), cell)
	var color := Color(0, 0, 0, 0)
	if brush != "eraser":
		color = Color.html(op["color"])
	var r := maxf(1.0, float(op["width"]) * zoom * size * 0.5)
	var pts: Array = op["points"]
	if pts.is_empty():
		return false
	var px: Array[Vector2] = []
	for q in pts:
		px.append(xform * _pt(q) * size)
	stroke_start(img, px[0], r, color, brush)
	for i in range(1, px.size()):
		stroke_main(img, px[i - 1], px[i], r, brush, color)
	# decorations go on top of the whole stroke, so joints never cover them
	if SPECIAL.has(brush):
		stroke_deco(img, px, r, color, brush)
	return true


## First dab of a stroke (shared by live drawing and replay).
static func stroke_start(img: Image, p: Vector2, r: float, color: Color, brush: String) -> void:
	stamp_disk(img, p, _main_r(r, brush), _main_color(color, brush))


## Live drawing: one segment, body then decoration (the finished stroke is
## re-rendered from its op on release, so the result matches replay exactly).
static func stroke_step(img: Image, a: Vector2, b: Vector2, r: float, color: Color, brush: String) -> void:
	stroke_main(img, a, b, r, brush, color)
	if SPECIAL.has(brush):
		stroke_deco(img, [a, b], r, color, brush)


static func stroke_main(img: Image, a: Vector2, b: Vector2, r: float, brush: String, color: Color) -> void:
	stamp_segment(img, a, b, _main_r(r, brush), _main_color(color, brush))


static func _main_r(r: float, brush: String) -> float:
	return r * 0.72 if brush == "fur" else r


static func _main_color(color: Color, brush: String) -> Color:
	match brush:
		"neon":
			return color.lightened(0.55)
		"magma":  # cooled crust; the glowing cracks go on top
			return color.darkened(0.45)
	return color


## Decoration pass over a whole polyline (pixel coords).
static func stroke_deco(img: Image, px: Array, r: float, color: Color, brush: String) -> void:
	match brush:
		"glitter":
			var light := color.lightened(0.6)
			_along_path(px, maxf(2.0, r * 0.5), func(q: Vector2, _dir: Vector2):
				var h := _hash(q)
				if h % 5 < 3:
					var off := Vector2(float(h % 97) / 97.0 - 0.5, float(h / 97 % 89) / 89.0 - 0.5) * r * 1.2
					stamp_disk(img, q + off, maxf(1.0, r * (0.18 + 0.12 * float(h % 3))), Color.WHITE if h % 2 == 0 else light))
		"fur":
			var dark := color.darkened(0.2)
			_along_path(px, maxf(1.5, r * 0.28), func(q: Vector2, dir: Vector2):
				var h := _hash(q)
				var nrm := Vector2(-dir.y, dir.x) * (1.0 if h % 2 == 0 else -1.0)
				var tilt := (float(h % 41) / 41.0 - 0.5) * 1.2
				var base := q + nrm * r * 0.4
				var tip := q + (nrm + dir * tilt).normalized() * r * (0.95 + 0.3 * float(h % 5) / 4.0)
				var c := dark if h % 4 == 0 else color
				stamp_disk(img, base, maxf(1.0, r * 0.13), c)
				stamp_segment(img, base, tip, maxf(1.0, r * 0.13), c))
		"neon":
			var mid := maxf(1.0, r * 0.62)
			var core := maxf(1.0, r * 0.24)
			for pass_i in 2:
				var rr := mid if pass_i == 0 else core
				var cc := color if pass_i == 0 else color.lightened(0.85)
				stamp_disk(img, px[0], rr, cc)
				for i in range(1, px.size()):
					stamp_segment(img, px[i - 1], px[i], rr, cc)
		"scales":
			var dark := color.darkened(0.32)
			var row := [0]
			_along_path(px, maxf(3.0, r * 0.75), func(q: Vector2, dir: Vector2):
				row[0] += 1
				var nrm := Vector2(-dir.y, dir.x)
				# two staggered rows of little "U" arcs
				for lane in [-0.38, 0.38]:
					var c: Vector2 = q + nrm * r * lane + dir * (r * 0.37 if (row[0] % 2 == 0) == (lane > 0) else 0.0)
					for k in 11:
						var ang := PI * (0.1 + 0.8 * k / 10.0)
						var p2 := c + (dir * cos(ang) * 0.32 + nrm * (sin(ang) * 0.32 - 0.16)) * r
						stamp_disk(img, p2, maxf(1.0, r * 0.085), dark))
		"stars":  # little four-point twinkles inside the stroke
			var pale := color.lightened(0.75)
			_along_path(px, maxf(3.0, r * 0.9), func(q: Vector2, _dir: Vector2):
				var h := _hash(q)
				var off := Vector2(float(h % 89) / 89.0 - 0.5, float(h / 89 % 83) / 83.0 - 0.5) * r * 0.7
				var c := q + off
				var arm := r * (0.32 + 0.12 * float(h % 3))
				var w := maxf(1.0, r * 0.08)
				var tint := Color.WHITE if h % 3 != 0 else pale
				stamp_segment(img, c - Vector2(arm, 0), c + Vector2(arm, 0), w, tint)
				stamp_segment(img, c - Vector2(0, arm), c + Vector2(0, arm), w, tint)
				stamp_disk(img, c, w * 1.8, tint))
		"bubbles":  # small rings with a shine
			var rim := color.lightened(0.6)
			_along_path(px, maxf(3.0, r * 0.8), func(q: Vector2, dir: Vector2):
				var h := _hash(q)
				var nrm := Vector2(-dir.y, dir.x)
				var br := r * (0.2 + 0.1 * float(h % 3))
				var c := q + nrm * (float(h % 61) / 61.0 - 0.5) * (r - br) * 1.4
				var w := maxf(1.0, r * 0.06)
				for k in 16:
					stamp_segment(img, c + Vector2.from_angle(TAU * k / 16.0) * br, c + Vector2.from_angle(TAU * (k + 1) / 16.0) * br, w, rim)
				stamp_disk(img, c + Vector2(-0.35, -0.35) * br, w * 1.4, Color.WHITE))
		"stripes":  # candy cane: slanted white bands across the stroke
			var band := color.lightened(0.85)
			_along_path(px, maxf(3.0, r * 0.9), func(q: Vector2, dir: Vector2):
				var nrm := Vector2(-dir.y, dir.x)
				var a := q + nrm * r * 0.82 - dir * r * 0.3
				var b := q - nrm * r * 0.82 + dir * r * 0.3
				stamp_segment(img, a, b, maxf(1.0, r * 0.2), band))
		"craters":  # moon craters: a dark hollow with a lit lower rim
			var dark := color.darkened(0.35)
			var lit := color.lightened(0.45)
			_along_path(px, maxf(3.0, r * 1.05), func(q: Vector2, dir: Vector2):
				var h := _hash(q)
				var nrm := Vector2(-dir.y, dir.x)
				var cr := r * (0.16 + 0.07 * float(h % 4))
				var c := q + nrm * (float(h % 53) / 53.0 - 0.5) * (r - cr) * 1.5 + dir * (float(h / 53 % 7) / 7.0 - 0.5) * r * 0.4
				stamp_disk(img, c + Vector2(0.2, 0.2) * cr, cr, lit)
				stamp_disk(img, c, cr * 0.86, dark))
		"waves":  # a light wave rolling along the stroke; its phase comes
			# from the position itself, so live drawing and replay agree
			var foam := color.lightened(0.7)
			var w := maxf(1.0, r * 0.15)
			var last := [null]
			_along_path(px, maxf(1.0, r * 0.2), func(q: Vector2, dir: Vector2):
				var nrm := Vector2(-dir.y, dir.x)
				var p := q + nrm * (sin(q.x / r * 2.6) + sin(q.y / r * 2.6)) * r * 0.24
				if last[0] == null:
					stamp_disk(img, p, w, foam)
				else:
					stamp_segment(img, last[0], p, w, foam)
				last[0] = p)
		"spikes":  # a row of back plates on the left of the drawing direction
			# (up for a stroke drawn left to right)
			var dark := color.darkened(0.25)
			_along_path(px, maxf(3.0, r * 1.0), func(q: Vector2, dir: Vector2):
				var nrm := Vector2(dir.y, -dir.x)
				var tip := q + nrm * r * 1.65
				var tri := PackedVector2Array([q + nrm * r * 0.7 - dir * r * 0.46, tip, q + nrm * r * 0.7 + dir * r * 0.46])
				for probe in [tip, tri[0].lerp(tip, 0.55), tri[2].lerp(tip, 0.55)]:
					var pi := Vector2i(probe.floor())
					if Rect2i(Vector2i.ZERO, img.get_size()).has_point(pi) and _same(img.get_pixelv(pi), color):
						return  # it would land inside a tight bend: no half-hidden plate
				fill_polygon(img, tri, color)
				var w := maxf(1.0, r * 0.08)
				stamp_segment(img, tri[0].lerp(tip, 0.25), tip, w, dark)
				stamp_segment(img, tip, tri[2].lerp(tip, 0.25), w, dark))
		"aurora":  # three bands running along the stroke, the hue drifting
			var lanes := []
			for k in 3:
				lanes.append(Color.from_hsv(fposmod(color.h + 0.13 * (k + 1), 1.0), maxf(color.s, 0.5), maxf(color.v, 0.85)))
			_along_path(px, maxf(1.0, r * 0.18), func(q: Vector2, dir: Vector2):
				var nrm := Vector2(-dir.y, dir.x)
				for k in 3:
					stamp_disk(img, q + nrm * r * (0.56 * (k - 1)), maxf(1.0, r * 0.2), lanes[k]))
		"sprinkles":  # colourful little dashes scattered at every angle
			_along_path(px, maxf(3.0, r * 0.5), func(q: Vector2, dir: Vector2):
				var h := _hash(q)
				var nrm := Vector2(-dir.y, dir.x)
				var c := q + nrm * (float(h % 59) / 59.0 - 0.5) * r * 1.3
				var d := Vector2.from_angle(float(h % 360) * PI / 180.0) * r * 0.2
				var col: Color = SPRINKLES[h / 7 % SPRINKLES.size()]
				if col.is_equal_approx(color):
					col = SPRINKLES[(h / 7 + 1) % SPRINKLES.size()]
				stamp_disk(img, c - d, maxf(1.0, r * 0.09), col)
				stamp_segment(img, c - d, c + d, maxf(1.0, r * 0.09), col))
		"magma":  # glowing cracks zigzagging through the dark crust
			var last := [null]
			_along_path(px, maxf(3.0, r * 0.55), func(q: Vector2, dir: Vector2):
				var h := _hash(q)
				var nrm := Vector2(-dir.y, dir.x)
				var p := q + nrm * (float(h % 47) / 47.0 - 0.5) * r * 1.1
				if last[0] != null:
					stamp_segment(img, last[0], p, maxf(1.0, r * 0.14), MAGMA_GLOW)
					stamp_segment(img, last[0], p, maxf(1.0, r * 0.05), MAGMA_CORE)
				else:
					stamp_disk(img, p, maxf(1.0, r * 0.14), MAGMA_GLOW)
				last[0] = p)


## Calls f(point, direction) every `step` px along the polyline, carrying the
## leftover distance across vertices so short segments still get decorated.
static func _along_path(px: Array, step: float, f: Callable) -> void:
	var carry := step * 0.5
	for i in range(1, px.size()):
		var a: Vector2 = px[i - 1]
		var b: Vector2 = px[i]
		var seg := a.distance_to(b)
		if seg <= 0.0:
			continue
		var dir := (b - a) / seg
		var t := step - carry
		while t <= seg:
			f.call(a + dir * t, dir)
			t += step
		carry = seg - (t - step)


static func _same(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) + absf(a.a - b.a) < 0.03


static func _hash(q: Vector2) -> int:
	var x := int(floor(q.x / 3.0))
	var y := int(floor(q.y / 3.0))
	var h := (x * 73856093) ^ (y * 19349663)
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))


static func _pt(a: Variant) -> Vector2:
	if a is Vector2:
		return a
	var arr: Array = a
	return Vector2(float(arr[0]), float(arr[1]))


## Even-odd scanline fill, one fill_rect per span.
static func fill_polygon(img: Image, poly: PackedVector2Array, color: Color) -> void:
	var n := poly.size()
	if n < 3:
		return
	var w := img.get_width()
	var h := img.get_height()
	var y_min := INF
	var y_max := -INF
	for q in poly:
		y_min = minf(y_min, q.y)
		y_max = maxf(y_max, q.y)
	var y0 := maxi(0, int(floor(y_min)))
	var y1 := mini(h - 1, int(ceil(y_max)))
	var xs: Array[float] = []
	for y in range(y0, y1 + 1):
		var sy := y + 0.5
		xs.clear()
		for i in n:
			var a := poly[i]
			var b := poly[(i + 1) % n]
			if (a.y <= sy and b.y > sy) or (b.y <= sy and a.y > sy):
				xs.append(a.x + (sy - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		for k in range(0, xs.size() - 1, 2):
			var x0 := maxi(0, roundi(xs[k]))
			var x1 := mini(w, roundi(xs[k + 1]))
			if x1 > x0:
				img.fill_rect(Rect2i(x0, y, x1 - x0, 1), color)


## Stamps disks from a to b (a itself is assumed already stamped).
static func stamp_segment(img: Image, a: Vector2, b: Vector2, r: float, color: Color) -> void:
	var dist := a.distance_to(b)
	var step := maxf(1.0, r * 0.35)
	var n := int(ceil(dist / step))
	for i in range(1, n + 1):
		stamp_disk(img, a.lerp(b, float(i) / n), r, color)


static func stamp_disk(img: Image, c: Vector2, r: float, color: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var y0 := maxi(0, int(floor(c.y - r)))
	var y1 := mini(h - 1, int(ceil(c.y + r)))
	for y in range(y0, y1 + 1):
		var dy := (y + 0.5) - c.y
		var span2 := r * r - dy * dy
		if span2 < 0.0:
			continue
		var dx := sqrt(span2)
		var x0 := maxi(0, roundi(c.x - dx))
		var x1 := mini(w, roundi(c.x + dx))
		if x1 > x0:
			img.fill_rect(Rect2i(x0, y, x1 - x0, 1), color)


## A wavy sample stroke of a brush (picker buttons, store, locked-brush preview).
## progress < 1 draws only the first part, for the "drawing itself" animation.
static func brush_swatch(id: String, color: Color, progress: float = 1.0) -> ImageTexture:
	var pts: Array = []
	var n := maxi(2, int(round(13 * clampf(progress, 0.0, 1.0))))
	for i in n:
		var x := 0.12 + i * 0.065
		pts.append([x, 0.5 + sin(x * 9.0) * 0.18])
	# Clear pixels carry the brush colour, so the resize softens the edges
	# toward it, not toward black (a dark rim around light colours).
	var img := new_canvas(360)
	img.fill(Color(color, 0.0))
	apply_op(img, {"brush": id, "color": "#" + color.to_html(false), "width": 0.16, "points": pts})
	img = img.get_region(Rect2i(0, 90, 360, 180))
	img.resize(180, 90, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)
