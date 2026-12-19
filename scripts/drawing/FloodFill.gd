class_name FloodFill
extends RefCounted
## Child-friendly paint bucket.
##
## Tapping an empty area: fills the enclosed region, closing small gaps in the
## outline (children rarely close shapes perfectly). Works in two passes:
##   1. On a coarse grid (cell px) ink cells are dilated (2, then 1, then 0
##      cells) and the region is flooded there. If it runs along much of the
##      canvas border the shape is open -> nothing is filled (returns false, UI
##      gives a hint). A short stretch of border is fine: the child's line ran
##      off the edge of the canvas there, so the edge closes the shape.
##   2. A pixel-exact scanline flood fills transparent pixels, restricted to the
##      coarse region grown back past the outline, so paint hugs the real line.
## Tapping ink: recolours that connected same-colour area.
##
## Speed (it runs in GDScript on phones): no loop walks the canvas pixel by
## pixel. The floods take a whole run of a row at a time: the engine's own
## find / rfind on the pixel bytes tell where a run ends (canvas pixels are
## always alpha 0 or 255, so a painted pixel always holds a 255 byte and an
## empty one is all zeros). Visited runs and grown grids are drawn into small
## L8 images with one fill_rect per run; painting is one fill_rect per span.

## Share of the canvas perimeter a region may touch and still count as
## closed (by the canvas edge).
const EDGE_CLOSE := 0.15
## A set cell in the coarse grids (they are L8 image data: 0 or 255).
const ON := 255


static func fill(img: Image, seed: Vector2i, color: Color, cell: int = 4) -> bool:
	var w := img.get_width()
	var h := img.get_height()
	if seed.x < 0 or seed.y < 0 or seed.x >= w or seed.y >= h:
		return false
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var data := img.get_data()
	var si := (seed.y * w + seed.x) * 4
	var paint := Color(color, 1.0)
	var spans := PackedInt32Array()
	if data[si + 3] > 0:
		var target := data.slice(si, si + 4)
		if target == PackedByteArray([paint.r8, paint.g8, paint.b8, 255]):
			return false
		spans = _flood_color(data, w, h, seed, target)
	else:
		spans = _fill_empty(img, data, w, h, seed, cell)
	if spans.is_empty():
		return false
	var i := 0
	while i < spans.size():
		img.fill_rect(Rect2i(spans[i], spans[i + 2], spans[i + 1] - spans[i] + 1, 1), paint)
		i += 3
	return true


static func _fill_empty(img: Image, data: PackedByteArray, w: int, h: int, seed: Vector2i, cell: int) -> PackedInt32Array:
	# coarse grid with power-of-two cells so it can be built natively
	var shift := clampi(roundi(log(float(cell)) / log(2.0)), 1, 4)
	cell = 1 << shift
	var gw := (w + cell - 1) >> shift
	var gh := (h + cell - 1) >> shift
	var ink := _ink_grid(img, data, w, h, shift, gw, gh)
	var sc := (seed.y >> shift) * gw + (seed.x >> shift)
	var region := PackedByteArray()
	var tried_any := false
	var used_r := 0
	for r in [2, 1, 0]:
		var blocked := ink if r == 0 else _dilate(ink, gw, gh, r)
		if blocked[sc] != 0:
			continue
		tried_any = true
		used_r = r
		region = _grid_flood(blocked, gw, gh, sc, int(EDGE_CLOSE * 2 * (gw + gh)))
		break
	if tried_any and region.is_empty():
		return PackedInt32Array()  # open shape: refuse rather than paint the world
	if region.is_empty():
		# seed wedged in a gap thinner than a cell: exact flood, refuse if it escapes
		var res := _flood_empty(data, w, h, seed, PackedByteArray(), 0, 0)
		return PackedInt32Array() if res[res.size() - 1] == 1 else res.slice(0, res.size() - 1)
	# region stops used_r cells short of the ink: grow it back past the outline
	var allowed := _dilate(region, gw, gh, used_r + 2)
	var out := _flood_empty(data, w, h, seed, allowed, gw, shift)
	return out.slice(0, out.size() - 1)


## ON where a cell contains any ink.
static func _ink_grid(img: Image, data: PackedByteArray, w: int, h: int, shift: int, gw: int, gh: int) -> PackedByteArray:
	if w % (1 << shift) == 0 and h % (1 << shift) == 0:
		var small := img.duplicate() as Image
		for i in shift:
			small.shrink_x2()  # averages: any opaque pixel keeps the cell's alpha > 0
		# white where the cell's alpha is not 0, then one byte per cell
		var white := Image.create_empty(gw, gh, false, Image.FORMAT_RGBA8)
		white.fill(Color.WHITE)
		var marks := Image.create_empty(gw, gh, false, Image.FORMAT_RGBA8)
		marks.blit_rect_mask(white, small, Rect2i(0, 0, gw, gh), Vector2i.ZERO)
		marks.convert(Image.FORMAT_L8)
		return marks.get_data()
	var ink := PackedByteArray()
	ink.resize(gw * gh)
	var idx := 3
	for y in h:
		var grow := (y >> shift) * gw
		for x in w:
			if data[idx] > 0:
				ink[grow + (x >> shift)] = ON
			idx += 4
	return ink


## The runs of set cells, row by row: [x0, x1, y, ...].
static func _runs(grid: PackedByteArray, gw: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var i := grid.find(ON)
	while i != -1:
		var row := (i / gw) * gw
		var j := grid.find(0, i)
		if j == -1 or j > row + gw:
			j = row + gw
		out.append(i - row)
		out.append(j - 1 - row)
		out.append(i / gw)
		i = grid.find(ON, j)
	return out


## Cells within r cells (a square around each) of a set cell: every run
## grows into one rectangle.
static func _dilate(src: PackedByteArray, gw: int, gh: int, r: int) -> PackedByteArray:
	var out := Image.create_empty(gw, gh, false, Image.FORMAT_L8)
	var runs := _runs(src, gw)
	var i := 0
	while i < runs.size():
		var x0 := maxi(0, runs[i] - r)
		var y0 := maxi(0, runs[i + 2] - r)
		var x1 := mini(gw - 1, runs[i + 1] + r)
		var y1 := mini(gh - 1, runs[i + 2] + r)
		out.fill_rect(Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1), Color.WHITE)
		i += 3
	return out.get_data()


## Scanline flood over the free cells of a grid. Returns the region (ON
## cells), or an empty array if it touches more than max_border border cells
## (open shape).
static func _grid_flood(blocked: PackedByteArray, gw: int, gh: int, start: int, max_border: int = 0) -> PackedByteArray:
	var region := Image.create_empty(gw, gh, false, Image.FORMAT_L8)
	var stack := PackedInt32Array([start % gw, start / gw])
	var touched := 0
	while not stack.is_empty():
		var n := stack.size()
		var x := stack[n - 2]
		var y := stack[n - 1]
		stack.resize(n - 2)
		if region.get_pixel(x, y).r > 0.5:
			continue
		var row := y * gw
		var b := blocked.rfind(ON, row + x)
		var lx := 0 if b < row else b - row + 1
		b = blocked.find(ON, row + x)
		var rx := gw - 1 if b == -1 or b >= row + gw else b - row - 1
		region.fill_rect(Rect2i(lx, y, rx - lx + 1, 1), Color.WHITE)
		if y == 0 or y == gh - 1:
			touched += rx - lx + 1
		else:
			touched += int(lx == 0) + int(rx == gw - 1)
		if touched > max_border:
			return PackedByteArray()
		for ny in [y - 1, y + 1]:
			if ny < 0 or ny >= gh:
				continue
			var nrow: int = ny * gw
			var p := lx
			while p <= rx:
				var f := blocked.find(0, nrow + p)  # the next free cell
				if f == -1 or f > nrow + rx:
					break
				p = f - nrow
				if region.get_pixel(p, ny).r < 0.5:
					stack.append(p)
					stack.append(ny)
				f = blocked.find(ON, nrow + p)  # past its run
				if f == -1 or f > nrow + rx:
					break
				p = f - nrow
	return region.get_data()


## Scanline flood over transparent pixels (optionally limited to the ON cells
## of `allowed`). Returns spans as [lx, rx, y, ...] followed by one extra
## value: 1 if it touched the border.
static func _flood_empty(data: PackedByteArray, w: int, h: int, seed: Vector2i,
		allowed: PackedByteArray, gw: int, shift: int) -> PackedInt32Array:
	var use_allowed := not allowed.is_empty()
	var px := data.to_int32_array()  # an empty pixel is 0
	var seen := Image.create_empty(w, h, false, Image.FORMAT_L8)
	var spans := PackedInt32Array()
	var stack := PackedInt32Array([seed.x, seed.y])
	var border := 0
	while not stack.is_empty():
		var n := stack.size()
		var x := stack[n - 2]
		var y := stack[n - 1]
		stack.resize(n - 2)
		var row := y * w
		var crow := (y >> shift) * gw
		if px[row + x] != 0 or seen.get_pixel(x, y).r > 0.5:
			continue
		if use_allowed and allowed[crow + (x >> shift)] == 0:
			continue
		# the run reaches to the nearest painted pixel (a 255 byte) or closed cell
		var b := data.rfind(255, (row + x) * 4)
		var lx := 0 if b < row * 4 else (b >> 2) - row + 1
		b = data.find(255, (row + x) * 4)
		var rx := w - 1 if b == -1 or b >= (row + w) * 4 else (b >> 2) - row - 1
		if use_allowed:
			var c := allowed.rfind(0, crow + (x >> shift))
			if c >= crow:
				lx = maxi(lx, (c - crow + 1) << shift)
			c = allowed.find(0, crow + (x >> shift))
			if c != -1 and c < crow + gw:
				rx = mini(rx, ((c - crow) << shift) - 1)
		seen.fill_rect(Rect2i(lx, y, rx - lx + 1, 1), Color.WHITE)
		spans.append(lx)
		spans.append(rx)
		spans.append(y)
		if lx == 0 or rx == w - 1 or y == 0 or y == h - 1:
			border = 1
		for ny in [y - 1, y + 1]:
			if ny < 0 or ny >= h:
				continue
			var nrow: int = ny * w
			var ncrow: int = (ny >> shift) * gw
			var p := lx
			while p <= rx:
				var e := px.find(0, nrow + p)  # the next empty pixel
				if e == -1 or e > nrow + rx:
					break
				p = e - nrow
				if use_allowed and allowed[ncrow + (p >> shift)] == 0:
					var c := allowed.find(ON, ncrow + (p >> shift))  # the next open cell
					if c == -1 or c >= ncrow + gw:
						break
					p = (c - ncrow) << shift
					continue
				if seen.get_pixel(p, ny).r < 0.5:
					stack.append(p)
					stack.append(ny)
				# past this run: the next painted pixel or closed cell
				var q := data.find(255, (nrow + p) * 4)
				var end := w if q == -1 or q >= (nrow + w) * 4 else (q >> 2) - nrow
				if use_allowed:
					var c := allowed.find(0, ncrow + (p >> shift))
					if c != -1 and c < ncrow + gw:
						end = mini(end, (c - ncrow) << shift)
				p = end
	spans.append(border)
	return spans


## Scanline flood over pixels exactly equal to `target` (RGBA). Returns spans.
## A seed carries how far its row is already known to be that colour, so a
## run is walked only past what the row next to it showed.
static func _flood_color(data: PackedByteArray, w: int, h: int, seed: Vector2i, target: PackedByteArray) -> PackedInt32Array:
	var px := data.to_int32_array()
	var t := target.decode_s32(0)  # the same number px holds for that colour
	var seen := Image.create_empty(w, h, false, Image.FORMAT_L8)
	var spans := PackedInt32Array()
	var stack := PackedInt32Array([seed.x, seed.y, seed.x])  # x, y, colour known up to x
	while not stack.is_empty():
		var n := stack.size()
		var x := stack[n - 3]
		var y := stack[n - 2]
		var rx := stack[n - 1]
		stack.resize(n - 3)
		var row := y * w
		if px[row + x] != t or seen.get_pixel(x, y).r > 0.5:
			continue
		var lx := x
		while lx > 0 and px[row + lx - 1] == t:
			lx -= 1
		while rx < w - 1 and px[row + rx + 1] == t:
			rx += 1
		seen.fill_rect(Rect2i(lx, y, rx - lx + 1, 1), Color.WHITE)
		spans.append(lx)
		spans.append(rx)
		spans.append(y)
		for ny in [y - 1, y + 1]:
			if ny < 0 or ny >= h:
				continue
			var nrow: int = ny * w
			if px.slice(nrow + lx, nrow + rx + 1).count(t) == rx - lx + 1:
				# the whole stretch is that colour: one run (inside a big area)
				if seen.get_pixel(lx, ny).r < 0.5:
					stack.append_array([lx, ny, rx])
				continue
			var p := lx
			while p <= rx:
				var f := px.find(t, nrow + p)
				if f == -1 or f > nrow + rx:
					break
				var start := f - nrow
				p = start
				while p <= rx and px[nrow + p] == t:
					p += 1
				if seen.get_pixel(start, ny).r < 0.5:
					stack.append_array([start, ny, p - 1])
	return spans
