class_name PartRenderer
extends RefCounted
## Vector ops -> clean, cropped, padded part image ready for a creature.
##
## Steps: render at WORK_SIZE -> if the drawing is tiny, re-render it zoomed
## from the vectors (stays crisp) -> crop to used rect -> scale down to the
## size it will be shown at -> pad (room for the outline shader).
##
## The result is premultiplied: the canvas leaves clear pixels black, so the
## resize mixes in no colour there, only less alpha (a soft edge pixel holds
## ink colour * alpha). creature_part.gdshader divides by alpha. That keeps
## edges free of dark fringes through the resize, bilinear filtering and the
## mipmaps, with no edge colouring pass over the image.

const WORK_SIZE := 512
const PAD := 14
## Drawings whose largest side is under this fraction of the canvas get zoomed.
const ZOOM_BELOW := 0.55
const MAX_ZOOM := 10.0
## Below this many ink pixels (at WORK_SIZE) the part counts as "not drawn".
const MIN_INK_PX := 40


## Returns {"empty": bool, "image": Image, "zoomed": float}
static func process(ops: Array, target_px: int) -> Dictionary:
	if ops.is_empty():
		return {"empty": true}
	var img := DrawOps.render(ops, WORK_SIZE)
	var used := img.get_used_rect()
	if used.size.x * used.size.y < MIN_INK_PX:
		return {"empty": true}
	var zoom := 1.0
	var maxdim := maxi(used.size.x, used.size.y)
	if maxdim < WORK_SIZE * ZOOM_BELOW:
		zoom = minf(MAX_ZOOM, WORK_SIZE * 0.85 / maxdim)
		var c := Vector2(used.get_center()) / WORK_SIZE
		var xf := Transform2D(0.0, Vector2(zoom, zoom), 0.0, Vector2(0.5, 0.5) - c * zoom)
		img = DrawOps.render(ops, WORK_SIZE, xf)
		used = img.get_used_rect()
		if used.size.x == 0:
			return {"empty": true}
	var cropped := img.get_region(used)
	var s := minf(1.0, float(target_px) / maxi(used.size.x, used.size.y))
	if s < 1.0:
		cropped.resize(maxi(1, roundi(used.size.x * s)), maxi(1, roundi(used.size.y * s)), Image.INTERPOLATE_LANCZOS)
	var out := Image.create_empty(cropped.get_width() + PAD * 2, cropped.get_height() + PAD * 2, false, Image.FORMAT_RGBA8)
	out.blit_rect(cropped, Rect2i(Vector2i.ZERO, cropped.get_size()), Vector2i(PAD, PAD))
	return {"empty": false, "image": out, "zoomed": zoom}


## Rough ink coverage stats on the work canvas, used by the UI ("draw bigger?").
static func ink_extent(img: Image) -> float:
	var used := img.get_used_rect()
	return float(maxi(used.size.x, used.size.y)) / img.get_width()


## A cute fallback for a part the child skipped, drawn with the same pipeline.
static func default_ops(kind: String, color: Color) -> Array:
	var c := "#" + color.to_html(false)
	var dark := "#" + color.darkened(0.35).to_html(false)
	match kind:
		"body":
			return [_circle_op(Vector2(0.5, 0.5), Vector2(0.38, 0.34), dark, 0.05), _fill(c)]
		"head":
			return [_circle_op(Vector2(0.5, 0.5), Vector2(0.32, 0.3), dark, 0.05), _fill(c)]
		"leg":
			return [
				{"brush": "round", "color": dark, "width": 0.26, "points": [[0.5, 0.2], [0.5, 0.78]]},
				{"brush": "round", "color": c, "width": 0.18, "points": [[0.5, 0.2], [0.5, 0.78]]},
			]
		"arm":
			return [
				{"brush": "round", "color": dark, "width": 0.2, "points": [[0.2, 0.5], [0.78, 0.5]]},
				{"brush": "round", "color": c, "width": 0.13, "points": [[0.2, 0.5], [0.78, 0.5]]},
			]
		"tail":
			var pts: Array = []
			for i in 13:
				var t := i / 12.0
				pts.append([0.85 - t * 0.7, 0.55 - sin(t * PI * 1.4) * 0.18])
			return [
				{"brush": "round", "color": dark, "width": 0.14, "points": pts},
				{"brush": "round", "color": c, "width": 0.08, "points": pts},
			]
		"wing":
			var wing: Array = []
			for i in 25:
				var a := TAU * i / 24.0
				wing.append([0.5 + cos(a) * 0.35, 0.5 + sin(a) * 0.2 - cos(a) * 0.12])
			return [{"brush": "round", "color": dark, "width": 0.05, "points": wing}, _fill(c)]
		"fin":
			var fin: Array = [[0.22, 0.8], [0.4, 0.45], [0.62, 0.2], [0.66, 0.45], [0.8, 0.8]]
			var ring := fin.duplicate()
			ring.append(fin[0])
			return [{"brush": "poly", "color": c, "points": fin}, {"brush": "round", "color": dark, "width": 0.05, "points": ring}]
	return []


static func _circle_op(center: Vector2, radii: Vector2, color: String, width: float) -> Dictionary:
	var pts: Array = []
	for i in 33:
		var a := TAU * i / 32.0
		pts.append([center.x + cos(a) * radii.x, center.y + sin(a) * radii.y])
	return {"brush": "round", "color": color, "width": width, "points": pts}


static func _fill(color: String) -> Dictionary:
	return {"brush": "fill", "color": color, "seed": [0.5, 0.5]}


## The dominant (first drawn) colour of a part, used to tint default parts.
static func main_color(ops: Array, fallback: Color) -> Color:
	for op in ops:
		if op.get("brush", "") == "fill":
			return Color.html(op["color"])
	for op in ops:
		if op.has("color"):
			return Color.html(op["color"])
	return fallback
