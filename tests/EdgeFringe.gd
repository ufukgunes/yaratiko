extends Node2D
## Creature part edges as the real shader draws them: a light ink must blend
## straight into the white sticker ring, with no dark line in between (part
## pictures are premultiplied and creature_part.gdshader divides by alpha).
## Control: the same pictures without the divide must show the dark line,
## so the check is known to see one. Needs a window (the GPU runs the shader).
## The brush swatches (picker buttons, no shader) get the same check: drawn
## on clear pixels of their own colour, they shrink with no dark rim either.
## Run: godot --path . res://tests/EdgeFringe.tscn -- --test

const SCALES := [0.45, 0.8, 1.0, 1.3]
## The light palette colours: on darker inks the white ring brightens a
## fringe pixel more than the fringe darkens it, so no line can show there.
const INKS := ["#FFFFFF", "#FFD23F", "#7BD389"]
## How much darker than the ink a pixel between ink and ring may be.
const SLACK := 0.04
const DIVIDE := "c.rgb /= max(c.a, 0.0001);"
const SWATCH_INKS := ["#FFFFFF", "#FFD23F"]

var rows: Array = []  # [ink, control?, scale, centre, ink half size on screen]
var swatches: Array = []  # [ink, control?, rect on screen]
var frame := 0


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#FFF4DE")
	bg.size = Vector2(1280, 720)
	add_child(bg)
	var no_divide := Shader.new()
	no_divide.code = PartMesh.SHADER.code.replace(DIVIDE, "").replace("n.rgb / n.a", "n.rgb")
	for i in INKS.size():
		var ops := [{"brush": "round", "color": INKS[i], "width": 0.3, "points": [[0.25, 0.5], [0.75, 0.5]]}]
		var img: Image = PartRenderer.process(ops, 200)["image"]
		var half := Vector2(img.get_size()) * 0.5 - Vector2.ONE * PartRenderer.PAD
		for control in [false, true]:
			var x := 40.0
			var y := 60.0 + i * 240 + (120 if control else 0)
			for s in SCALES:
				var p := PartMesh.new()
				p.setup("body", img, Vector2(img.get_size()) * 0.5, 0.0)
				if control:
					p.material.shader = no_divide
				p.scale = Vector2.ONE * s
				p.set_outline(3.5, s)
				var w: float = img.get_width() * s
				p.position = Vector2(x + w * 0.5, y)
				add_child(p)
				rows.append([INKS[i], control, s, p.position, half * s])
				x += w + 30
	_add_swatches()


func _add_swatches() -> void:
	for i in SWATCH_INKS.size():
		var ink := Color(SWATCH_INKS[i])
		for control in [false, true]:
			var pos := Vector2(1050, 40 + (i * 2 + int(control)) * 120)
			var back := ColorRect.new()
			back.color = Color.WHITE
			back.position = pos - Vector2(10, 10)
			back.size = Vector2(200, 110)
			add_child(back)
			var pic := TextureRect.new()
			pic.texture = _old_swatch(ink) if control else DrawOps.brush_swatch("round", ink)
			pic.position = pos
			add_child(pic)
			swatches.append([SWATCH_INKS[i], control, Rect2i(Vector2i(pos), Vector2i(180, 90))])


## A swatch made the old way, for the control: drawn on clear black, shrunk.
func _old_swatch(ink: Color) -> ImageTexture:
	var pts: Array = []
	for i in 13:
		var x := 0.12 + i * 0.065
		pts.append([x, 0.5 + sin(x * 9.0) * 0.18])
	var img := DrawOps.render([{"brush": "round", "color": "#" + ink.to_html(false), "width": 0.16, "points": pts}], 360)
	img = img.get_region(Rect2i(0, 90, 360, 180))
	img.resize(180, 90, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)


func _process(_d: float) -> void:
	frame += 1
	if frame < 8:
		return
	var shot := get_viewport().get_texture().get_image()
	shot.save_png("res://tests/out/edge_fringe.png")
	var failures := 0
	var control_seen := {}
	if PartMesh.SHADER.code.find(DIVIDE) < 0:
		failures += 1
		print("  FAIL the shader no longer has the line this test takes out for its control: update DIVIDE")
	for r in rows:
		var ink := Color(r[0]).get_luminance()
		var lo := minf(_darkest(shot, r[3], Vector2.RIGHT, r[4].x), _darkest(shot, r[3], Vector2.UP, r[4].y))
		var fringe := lo < ink - SLACK
		if r[1]:
			control_seen[r[0]] = control_seen.get(r[0], false) or fringe
			continue
		print("  %s ink %s scale %.2f: darkest from ink into the ring %.3f (ink %.3f)" % ["FAIL" if fringe else "ok  ", r[0], r[2], lo, ink])
		if fringe:
			failures += 1
	for sw in swatches:
		var ink := Color(sw[0]).get_luminance()
		var lo := 9.0
		var r: Rect2i = sw[2]
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				lo = minf(lo, shot.get_pixel(x, y).get_luminance())
		var rim := lo < ink - SLACK
		if sw[1]:
			control_seen["swatch " + sw[0]] = rim
			continue
		print("  %s brush swatch %s on white: darkest pixel %.3f (ink %.3f)" % ["FAIL" if rim else "ok  ", sw[0], lo, ink])
		if rim:
			failures += 1
	for ink in INKS + SWATCH_INKS.map(func(k): return "swatch " + k):
		if not control_seen.get(ink, false):
			failures += 1
			print("  FAIL the control (no divide / old swatch) shows no dark line for ", ink, ": the check cannot see one")
	print("RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAIL", failures])
	get_tree().quit(1 if failures > 0 else 0)


## Lowest brightness from the middle of a capsule out to 2 px past the ink's
## edge: the inner, pure white part of the sticker ring (its dark outer line
## starts further out).
func _darkest(shot: Image, c: Vector2, dir: Vector2, half: float) -> float:
	var lo := 9.0
	for k in int(half) + 3:
		var q := Vector2i(c + dir * k)
		lo = minf(lo, shot.get_pixelv(q).get_luminance())
	return lo
