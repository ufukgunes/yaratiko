class_name CreatureBuilder
extends RefCounted
## Creature data (spec 9.3) -> part images -> assembled, animated Creature node.

const FALLBACK_COLOR := Color("#FF7A3D")


## Builds a ready-to-add Creature. use_cache: read/write user://cache PNGs
## (off while the child is still editing the drawing).
static func build(data: Dictionary, use_cache: bool = true) -> Creature:
	var t0 := Time.get_ticks_usec()
	var images := part_images(data, use_cache)
	var c := Creature.new()
	c.data = data
	c.assemble(images)
	Perf.mark("creature_build", Time.get_ticks_usec() - t0)
	return c


static func part_images(data: Dictionary, use_cache: bool = true) -> Dictionary:
	var skel := GameData.skeleton(data.get("skeleton", "blob"))
	var parts: Dictionary = data.get("parts", {})
	var body_ops: Array = parts.get("body", {}).get("strokes", [])
	var tint := PartRenderer.main_color(body_ops, FALLBACK_COLOR)
	var out := {}
	for kind in skel.get("parts", ["body"]):
		out[kind] = part_image(data, kind, tint, use_cache)
	return out


static func part_image(data: Dictionary, kind: String, tint: Color, use_cache: bool) -> Image:
	var id: String = data.get("id", "tmp")
	if use_cache:
		var cached := SaveManager.cached_part(id, kind)
		if cached:
			return cached
	var t0 := Time.get_ticks_usec()
	var ops: Array = data.get("parts", {}).get(kind, {}).get("strokes", [])
	var target := int(GameData.PART_TARGET_PX.get(kind, 150)) * 2
	var res := PartRenderer.process(ops, target)
	if res["empty"]:
		res = PartRenderer.process(PartRenderer.default_ops(kind, tint), target)
	var img: Image = res["image"]
	Perf.mark("part_render", Time.get_ticks_usec() - t0)  # drawn from its strokes, no cache
	if use_cache:
		SaveManager.store_part(id, kind, img)
	return img


static func is_part_empty(data: Dictionary, kind: String) -> bool:
	var ops: Array = data.get("parts", {}).get(kind, {}).get("strokes", [])
	return ops.is_empty()


# --- edge finders on a padded part image (alpha > 0.5) ---------------------

## Is texture point p on ink, or held inside an open outline (ink on at
## least three sides, like the middle of a U)? A face there looks attached.
static func enclosed(img: Image, p: Vector2) -> bool:
	var q := Vector2i(p)
	var w := img.get_width()
	var h := img.get_height()
	if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h:
		return false
	if img.get_pixelv(q).a > 0.5:
		return true
	var sides := 0
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var r := q + d
		while r.x >= 0 and r.y >= 0 and r.x < w and r.y < h:
			if img.get_pixelv(r).a > 0.5:
				sides += 1
				break
			r += d
	return sides >= 3


## Default face spot (normalized on the content) moved onto the drawing when
## it would float in empty space (a scribble, a single line, an open curve):
## the ink's centre if that is enclosed, else the ink nearest to the spot.
static func face_spot(img: Image, n: Vector2) -> Vector2:
	var pad := Vector2.ONE * PartRenderer.PAD
	var cs := content_size(img).max(Vector2.ONE)
	var p := pad + n * cs
	if enclosed(img, p):
		return n
	var sum := Vector2.ZERO
	var count := 0
	var best := p
	var best_d := INF
	for y in range(0, img.get_height(), 3):
		for x in range(0, img.get_width(), 3):
			if img.get_pixel(x, y).a > 0.5:
				var q := Vector2(x, y)
				sum += q
				count += 1
				var d := q.distance_squared_to(p)
				if d < best_d:
					best_d = d
					best = q
	if count == 0:
		return n
	var c := sum / count
	var spot := c if enclosed(img, c) else best
	return (spot - pad) / cs

static func content_size(img: Image) -> Vector2:
	return Vector2(img.get_size()) - Vector2.ONE * PartRenderer.PAD * 2


static func col_top(img: Image, xf: float) -> Vector2:
	return _scan_col(img, xf, true)


static func col_bottom(img: Image, xf: float) -> Vector2:
	return _scan_col(img, xf, false)


static func row_left(img: Image, yf: float) -> Vector2:
	return _scan_row(img, yf, true)


static func row_right(img: Image, yf: float) -> Vector2:
	return _scan_row(img, yf, false)


## Joint at the very top of a drawing (legs): centre of the topmost band of ink.
## More robust than a single column for thin/slanted strokes.
static func top_center(img: Image) -> Vector2:
	return _band(img, "top")


static func bottom_center(img: Image) -> Vector2:
	return _band(img, "bottom")


static func left_center(img: Image) -> Vector2:
	return _band(img, "left")


static func right_center(img: Image) -> Vector2:
	return _band(img, "right")


static func _band(img: Image, side: String) -> Vector2:
	var w := img.get_width()
	var h := img.get_height()
	var vertical := side == "top" or side == "bottom"
	var n := h if vertical else w
	var m := w if vertical else h
	var band := maxi(4, int(n * 0.1))
	var start := -1
	var sum := 0.0
	var count := 0
	for k in n:
		var i := k if (side == "top" or side == "left") else n - 1 - k
		var found := false
		for j in m:
			var a := img.get_pixel(j, i).a if vertical else img.get_pixel(i, j).a
			if a > 0.5:
				found = true
				sum += j
				count += 1
		if found and start < 0:
			start = i
		if start >= 0 and absi(i - start) >= band:
			break
	if count == 0:
		return Vector2(w * 0.5, h * 0.5)
	var c := sum / count
	return Vector2(c, start) if vertical else Vector2(start, c)


static func _scan_col(img: Image, xf: float, from_top: bool) -> Vector2:
	var pad := PartRenderer.PAD
	var w := img.get_width()
	var h := img.get_height()
	var x0 := pad + int(xf * (w - 2 * pad - 1))
	for off in range(0, w):
		for x in [x0 + off, x0 - off]:
			if x < 0 or x >= w:
				continue
			if from_top:
				for y in range(0, h):
					if img.get_pixel(x, y).a > 0.5:
						return Vector2(x, y)
			else:
				for y in range(h - 1, -1, -1):
					if img.get_pixel(x, y).a > 0.5:
						return Vector2(x, y)
			if off == 0:
				break
	return Vector2(w * 0.5, 0.0 if from_top else h)


static func _scan_row(img: Image, yf: float, from_left: bool) -> Vector2:
	var pad := PartRenderer.PAD
	var w := img.get_width()
	var h := img.get_height()
	var y0 := pad + int(yf * (h - 2 * pad - 1))
	for off in range(0, h):
		for y in [y0 + off, y0 - off]:
			if y < 0 or y >= h:
				continue
			if from_left:
				for x in range(0, w):
					if img.get_pixel(x, y).a > 0.5:
						return Vector2(x, y)
			else:
				for x in range(w - 1, -1, -1):
					if img.get_pixel(x, y).a > 0.5:
						return Vector2(x, y)
			if off == 0:
				break
	return Vector2(0.0 if from_left else w, h * 0.5)
