extends SceneTree
## Headless pipeline test: synthetic "child drawings" -> PartRenderer.
## Run: godot --headless --path . -s res://tests/test_pipeline.gd
## Writes PNGs to tests/out/ for eyeballing.

const ScriptErrors := preload("res://tests/ScriptErrors.gd")

var failures := 0
var script_errors := ScriptErrors.new()


func _init() -> void:
	OS.add_logger(script_errors)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/out"))
	_test_closed_fill()
	_test_gap_fill()
	_test_open_shape_refused()
	_test_recolor()
	_test_tiny_drawing_zoomed()
	_test_scribble()
	_test_empty()
	_test_rdp()
	_test_defaults()
	_test_premultiplied_edges()
	_test_stickers()
	_test_special_brushes()
	_test_music()
	_test_broken_rate()
	_bench_big_fill()
	failures += script_errors.report()
	print("RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok   ", msg)
	else:
		failures += 1
		print("  FAIL ", msg)


func circle(c: Vector2, r: float, gap_deg: float = 0.0, n: int = 48) -> Array:
	var pts: Array = []
	var start := deg_to_rad(gap_deg * 0.5)
	var end := TAU - deg_to_rad(gap_deg * 0.5)
	for i in n + 1:
		var a := lerpf(start, end, float(i) / n)
		pts.append([c.x + cos(a) * r, c.y + sin(a) * r])
	return pts


func stroke(pts: Array, w: float = 0.02, col: String = "#2E2335") -> Dictionary:
	return {"brush": "round", "color": col, "width": w, "points": pts}


func alpha_at(img: Image, p: Vector2) -> float:
	return img.get_pixelv(Vector2i(p * img.get_width())).a


func _test_closed_fill() -> void:
	print("closed fill")
	var ops := [stroke(circle(Vector2(0.5, 0.5), 0.3)), {"brush": "fill", "color": "#FFD23F", "seed": [0.5, 0.5]}]
	var t := Time.get_ticks_msec()
	var img := DrawOps.render(ops, 512)
	print("    render+fill ms: ", Time.get_ticks_msec() - t)
	check(img.get_pixel(256, 256).is_equal_approx(Color.html("#FFD23F")), "center filled")
	check(img.get_pixel(5, 5).a == 0.0, "outside untouched")
	# fill should reach right up to the outline (no white ring)
	var near := Vector2i(256 + int(0.3 * 512) - 8, 256)
	check(img.get_pixelv(near).a > 0.0, "fill hugs outline")
	img.save_png("res://tests/out/closed_fill.png")


func _test_gap_fill() -> void:
	print("gap fill (child left a small gap)")
	var ops := [stroke(circle(Vector2(0.5, 0.5), 0.3, 2.0)), {"brush": "fill", "color": "#7BD389", "seed": [0.5, 0.5]}]
	var img := DrawOps.render(ops, 512)
	check(img.get_pixel(256, 256).a > 0.0, "gapped circle still filled")
	check(img.get_pixel(5, 5).a == 0.0, "no leak to outside")
	img.save_png("res://tests/out/gap_fill.png")
	var ops2 := [stroke(circle(Vector2(0.5, 0.5), 0.3, 5.0)), {"brush": "fill", "color": "#7BD389", "seed": [0.5, 0.5]}]
	var img2 := DrawOps.render(ops2, 512)
	check(img2.get_pixel(256, 256).a > 0.0, "~13px gap still filled")
	check(img2.get_pixel(5, 5).a == 0.0, "no leak (13px gap)")
	# narrow area (a thin band between two lines) must still be fillable
	var band := [stroke([[0.1, 0.45], [0.9, 0.45], [0.9, 0.5], [0.1, 0.5], [0.1, 0.45]], 0.008), {"brush": "fill", "color": "#7BD389", "seed": [0.5, 0.475]}]
	var img3 := DrawOps.render(band, 512)
	check(img3.get_pixel(256, int(0.475 * 512)).a > 0.0, "narrow band fillable")


func _test_open_shape_refused() -> void:
	print("open shape")
	var img := DrawOps.new_canvas(512)
	DrawOps.apply_op(img, stroke(circle(Vector2(0.5, 0.5), 0.3, 90.0)))
	var ok := DrawOps.apply_op(img, {"brush": "fill", "color": "#7BD389", "seed": [0.5, 0.5]})
	check(not ok, "fill refused for open shape")
	check(img.get_pixel(5, 5).a == 0.0, "nothing painted outside")
	# a blob that runs off the right edge: the edge closes it
	var clipped := DrawOps.new_canvas(512)
	DrawOps.apply_op(clipped, stroke(circle(Vector2(0.8, 0.5), 0.3), 0.02))
	check(DrawOps.apply_op(clipped, {"brush": "fill", "color": "#7BD389", "seed": [0.8, 0.5]}), "shape cut by the canvas edge fills")
	check(clipped.get_pixel(5, 5).a == 0.0 and clipped.get_pixel(511, 20).a == 0.0, "edge-closed fill stays inside")
	# one line across the canvas: the big half touches most of the border -> refused
	var halves := DrawOps.new_canvas(512)
	DrawOps.apply_op(halves, stroke([[0.0, 0.5], [1.0, 0.5]], 0.02))
	check(not DrawOps.apply_op(halves, {"brush": "fill", "color": "#7BD389", "seed": [0.5, 0.3]}), "half canvas is not a shape")
	# C-shape opening towards a nearby edge still counts as open
	var cshape := DrawOps.new_canvas(512)
	DrawOps.apply_op(cshape, stroke(circle(Vector2(0.8, 0.5), 0.15, 120.0), 0.02))
	check(not DrawOps.apply_op(cshape, {"brush": "fill", "color": "#7BD389", "seed": [0.8, 0.5]}), "C open towards the edge refused")


func _test_recolor() -> void:
	print("recolor ink")
	var img := DrawOps.new_canvas(512)
	DrawOps.apply_op(img, stroke(circle(Vector2(0.5, 0.5), 0.3), 0.04))
	var p: Array = circle(Vector2(0.5, 0.5), 0.3)[0]
	var ok := DrawOps.apply_op(img, {"brush": "fill", "color": "#FF0000", "seed": p})
	check(ok, "recolor applied")
	check(img.get_pixelv(Vector2i(Vector2(p[0], p[1]) * 512)).is_equal_approx(Color.RED), "stroke is red")


func _test_tiny_drawing_zoomed() -> void:
	print("tiny drawing")
	var ops := [stroke(circle(Vector2(0.3, 0.3), 0.04), 0.01), {"brush": "fill", "color": "#FF7A3D", "seed": [0.3, 0.3]}]
	var res := PartRenderer.process(ops, 400)
	check(not res["empty"], "not empty")
	check(float(res["zoomed"]) > 2.0, "was zoomed (x%.1f)" % res["zoomed"])
	var img: Image = res["image"]
	check(img.get_width() > 150, "re-rendered large (%d px)" % img.get_width())
	var c := img.get_pixel(img.get_width() / 2, img.get_height() / 2)
	check(c.a > 0.9, "tiny shape fill survived zoom")
	img.save_png("res://tests/out/tiny_zoomed.png")


func _test_scribble() -> void:
	print("scribble")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pts: Array = []
	var p := Vector2(0.5, 0.5)
	for i in 200:
		p += Vector2(rng.randf_range(-0.04, 0.04), rng.randf_range(-0.04, 0.04))
		p = p.clamp(Vector2(0.1, 0.1), Vector2(0.9, 0.9))
		pts.append([p.x, p.y])
	var t := Time.get_ticks_msec()
	var res := PartRenderer.process([stroke(pts, 0.03, "#4D9DE0")], 300)
	print("    process ms: ", Time.get_ticks_msec() - t)
	check(not res["empty"], "scribble renders")
	var img: Image = res["image"]
	check(maxi(img.get_width(), img.get_height()) <= 300 + PartRenderer.PAD * 2, "downscaled to target")
	img.save_png("res://tests/out/scribble.png")


func _test_empty() -> void:
	print("empty / dot")
	check(PartRenderer.process([], 200)["empty"], "no ops -> empty")
	var eraser_only := [stroke([[0.5, 0.5], [0.6, 0.6]]), {"brush": "eraser", "width": 0.2, "points": [[0.5, 0.5], [0.6, 0.6]]}]
	check(PartRenderer.process(eraser_only, 200)["empty"], "erased -> empty")
	var dot := [stroke([[0.5, 0.5]], 0.02)]
	var res := PartRenderer.process(dot, 200)
	check(not res["empty"], "single dot still a part (gets zoomed)")


func _test_rdp() -> void:
	print("rdp")
	var rec := StrokeRecorder.new()
	rec.begin(Vector2(0, 0))
	for i in 100:
		rec.add(Vector2(i / 100.0, 0.0001 * sin(i)), 0.0)
	var op := rec.finish("round", Color.BLACK, 0.02)
	check(op["points"].size() <= 4, "straight line simplified to %d pts" % op["points"].size())


func _test_defaults() -> void:
	print("default parts")
	for kind in ["body", "head", "leg", "arm", "tail", "wing", "fin"]:
		var res := PartRenderer.process(PartRenderer.default_ops(kind, Color("#FF7A3D")), 200)
		check(not res["empty"], "default %s" % kind)
		if not res["empty"]:
			res["image"].save_png("res://tests/out/default_%s.png" % kind)


## Part pictures are premultiplied: clear pixels stay black, and a soft edge
## pixel divided by its alpha is the ink colour. creature_part.gdshader
## divides, so the resize, bilinear filtering and the mipmaps leave no dark
## fringe (and the PNG part cache has to keep the pixels as they are).
func _test_premultiplied_edges() -> void:
	print("premultiplied edges")
	var ink := Color("#4D9DE0")
	var ops := [{"brush": "round", "color": "#4D9DE0", "width": 0.2, "points": [[0.2, 0.3], [0.8, 0.6]]}]
	var img: Image = PartRenderer.process(ops, 200)["image"]
	var black := true
	var edges := 0
	var worst := 0.0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a == 0.0:
				black = black and c.r == 0.0 and c.g == 0.0 and c.b == 0.0
			elif c.a > 0.2 and c.a < 0.95:
				edges += 1
				worst = maxf(worst, maxf(absf(c.r / c.a - ink.r), maxf(absf(c.g / c.a - ink.g), absf(c.b / c.a - ink.b))))
	check(black, "clear pixels are black, so filtering mixes in no stray colour")
	check(edges > 50 and worst < 0.03, "a soft edge pixel / its alpha is the ink colour (%d edge pixels, off by %.3f at most)" % [edges, worst])
	var path := ProjectSettings.globalize_path("res://tests/out/edge.png")
	img.save_png(path)
	var back := Image.load_from_file(path)
	check(back != null and back.get_data() == img.get_data(), "and comes back unchanged through the PNG cache")


func _test_stickers() -> void:
	print("stickers (poly + group ops)")
	for id in Stickers.IDS + Stickers.PACK_IDS:
		var op := Stickers.make(id, Vector2(0.5, 0.5), 0.5, Color("#7BD389"))
		var img := DrawOps.render([op], 256)
		var ur := img.get_used_rect().size
		check(maxi(ur.x, ur.y) > 100 and mini(ur.x, ur.y) > 30, "%s renders" % id)
	var star := DrawOps.render([Stickers.make("star", Vector2(0.5, 0.5), 0.6, Color("#FF0000"))], 256)
	var c := star.get_pixel(128, 134)
	check(c.r > 0.9 and c.g < 0.1, "star filled with sticker colour")
	var heart := DrawOps.render([Stickers.make("heart", Vector2(0.5, 0.5), 0.6, Color("#FF0000"))], 256)
	check(heart.get_pixel(128, 10).a == 0.0, "outside of heart stays empty")
	# one sticker = one op (single undo step) and it survives the zoomed re-render
	var res := PartRenderer.process([Stickers.make("horn", Vector2(0.5, 0.5), 0.05, Color("#7B61FF"))], 160)
	check(not res["empty"] and res["zoomed"], "tiny sticker is re-rendered from vectors")
	var json_round: Variant = JSON.parse_string(JSON.stringify(Stickers.make("bow", Vector2(0.3, 0.3), 0.3, Color.RED)))
	check(DrawOps.render([json_round], 128).get_used_rect().size.x > 20, "sticker op survives JSON save/load")
	# a black alien: its eyes go light, its antenna stalks (out on the canvas) stay ink
	var inks := {}
	for sub in Stickers.make("alien", Vector2(0.5, 0.5), 0.5, Color("#2E2335"))["ops"]:
		if sub["brush"] == "round" and sub["width"] > Stickers.OUTLINE:
			inks[sub["color"]] = inks.get(sub["color"], 0) + 1
	check(inks.get(Stickers.INK_ON_DARK, 0) >= 4 and inks.get(Stickers.INK, 0) == 2,
		"on a dark sticker the lines on it go light, the ones off it stay ink (%s)" % inks)
	var green_lines := 0
	for sub in Stickers.make("alien", Vector2(0.5, 0.5), 0.5, Color("#7BD389"))["ops"]:
		if sub["brush"] == "round" and sub["color"] == Stickers.INK_ON_DARK:
			green_lines += 1
	check(green_lines == 0, "on a light sticker every line is ink")


func _test_music() -> void:
	print("-- music")
	for id in MusicSynth.STYLES:
		var t0 := Time.get_ticks_msec()
		var wav := MusicSynth.render(id)
		var ms := Time.get_ticks_msec() - t0
		var bytes := wav.data  # read once: the getter copies the whole buffer each time
		var secs := bytes.size() / 2.0 / wav.mix_rate
		var peak := 0
		var sum := 0.0
		for i in range(0, bytes.size(), 2):
			var v := absi(bytes.decode_s16(i))
			peak = maxi(peak, v)
			sum += v
		var mean := sum / (bytes.size() / 2.0) / 32767.0
		print("    %s: %.1f s loop, render %d ms, mean %.3f" % [id, secs, ms, mean])
		check(secs > 10.0 and secs < 40.0, id + " loop length")
		check(peak > 20000 and peak <= 32767, id + " normalized")
		check(mean > 0.02, id + " not silent")
		check(wav.loop_mode == AudioStreamWAV.LOOP_FORWARD, id + " loops")
	var j := MusicSynth.jingle()
	check(j.data.size() > 0 and j.loop_mode == AudioStreamWAV.LOOP_DISABLED, "jingle one-shot")
	# the cache on disk: a whole loop is read back; one cut short as it was
	# written (the app closed, a full device) is made again, whole
	var dir := "user://test_data/music_cache"
	_empty(dir)   # (a run cut short may have left some)
	var want := MusicSynth.loop_bytes("candy")
	var first := MusicSynth.load_or_render("candy", dir)
	var path := dir.path_join("music_candy_v%d.wav" % MusicSynth.VERSION)
	var raw := FileAccess.get_file_as_bytes(path)
	check(first.data.size() == want and raw.size() == MusicSynth.WAV_HEADER + want and DirAccess.get_files_at(dir).size() == 1,
		"a loop is cached whole, nothing else left in the folder (%s)" % [DirAccess.get_files_at(dir)])
	raw.encode_s16(MusicSynth.WAV_HEADER, 1234)   # a mark: is the file read back?
	_write_bytes(path, raw)
	var back := MusicSynth.load_or_render("candy", dir)
	check(back.data.decode_s16(0) == 1234 and back.loop_mode == AudioStreamWAV.LOOP_FORWARD and back.loop_end * 2 == want,
		"the next time it is read back from the cache, looping")
	_write_bytes(path, raw.slice(0, raw.size() / 2))
	var again := MusicSynth.load_or_render("candy", dir)
	check(again.data.size() == want and again.data.decode_s16(0) != 1234 and FileAccess.get_file_as_bytes(path).size() == raw.size(),
		"one cut short is made again, whole, and written whole")
	_empty(dir)
	DirAccess.remove_absolute(dir)


func _empty(dir: String) -> void:
	if DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(f))


func _write_bytes(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _test_special_brushes() -> void:
	print("special brushes")
	for b in DrawOps.SPECIAL:
		var ring := stroke(circle(Vector2(0.5, 0.5), 0.3), 0.04, "#7B61FF")
		ring["brush"] = b
		var img1 := DrawOps.render([ring], 512)
		var img2 := DrawOps.render([ring.duplicate(true)], 512)
		check(img1.get_data() == img2.get_data(), "%s replays identically" % b)
		var filled := DrawOps.render([ring, {"brush": "fill", "color": "#FFD23F", "seed": [0.5, 0.5]}], 512)
		var c := filled.get_pixel(256, 256)
		check(c.r > 0.9 and c.g > 0.7 and c.b < 0.4, "%s outline still holds a fill" % b)
		check(filled.get_pixel(5, 5).a == 0.0, "%s fill does not leak" % b)
	# sample sheet for eyeballing: one wave per brush
	var sheet := Image.create_empty(1024, 1024, false, Image.FORMAT_RGBA8)
	sheet.fill(Color.WHITE)
	var cols := ["#7B61FF", "#4D9DE0", "#E63946", "#2A9D8F", "#2E2335", "#4D9DE0", "#F28DB2"]
	var gap := 0.9 / DrawOps.SPECIAL.size()
	for k in DrawOps.SPECIAL.size():
		var pts: Array = []
		for i in 30:
			var x := 0.08 + i * 0.029
			pts.append([x, 0.08 + k * gap + sin(x * 12.0) * 0.04])
		DrawOps.apply_op(sheet, {"brush": DrawOps.SPECIAL[k], "color": cols[k % cols.size()], "width": 0.07, "points": pts})
	sheet.save_png("res://tests/out/brushes.png")


## Spec 12: "broken-looking result rate < 5% on a test drawing set".
## A seeded corpus of child-like filled bodies (wobble, small gaps, overshoot,
## few points, thick/thin lines, tiny and huge, off-centre taps) goes through
## the real PartRenderer. Broken = empty, fill missing, or fill leaked.
func _test_broken_rate() -> void:
	print("broken-result rate (spec 12)")
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var total := 0
	var broken := 0
	var by_kind := {}
	var kinds := ["blob", "gap", "overshoot", "fast", "thick", "tiny", "huge", "offtap", "twostroke"]
	var t0 := Time.get_ticks_msec()
	for i in 180:
		var kind: String = kinds[i % kinds.size()]
		var r := Vector2(rng.randf_range(0.18, 0.34), rng.randf_range(0.16, 0.32))
		var wob := rng.randf_range(0.04, 0.2)
		var gap := 0.0
		var n := 60
		var w := rng.randf_range(0.015, 0.035)
		match kind:
			"gap": gap = rng.randf_range(1.0, 4.5)
			"fast": n = rng.randi_range(9, 14)
			"thick": w = rng.randf_range(0.05, 0.08)
			"tiny":
				r = Vector2(rng.randf_range(0.03, 0.08), rng.randf_range(0.03, 0.08))
				w = rng.randf_range(0.01, 0.02)
				gap = rng.randf_range(0.0, 4.5)
			"huge": r = Vector2(rng.randf_range(0.4, 0.46), rng.randf_range(0.38, 0.46))
		var c := Vector2(rng.randf_range(r.x + 0.04, 1.0 - r.x - 0.04), rng.randf_range(r.y + 0.04, 1.0 - r.y - 0.04))
		var ops: Array = []
		if kind == "twostroke":
			# two arcs that roughly meet (child lifts the pen halfway)
			var a1 := _blob_pts(rng, c, r, wob, 0.0, PI + 0.05, 30)
			var a2 := _blob_pts(rng, c, r, wob, PI + rng.randf_range(-0.02, 0.02), TAU + 0.04, 30)
			ops = [stroke(a1, w), stroke(a2, w)]
		else:
			var g := deg_to_rad(gap * 0.5)
			var over := 0.0 if gap > 0.0 else (rng.randf_range(0.2, 0.6) if kind == "overshoot" else rng.randf_range(0.0, 0.15))
			ops = [stroke(_blob_pts(rng, c, r, wob, g, TAU - g + over, n), w)]
		var seed := c
		if kind == "offtap":
			seed += Vector2(rng.randf_range(-0.5, 0.5) * r.x, rng.randf_range(-0.5, 0.5) * r.y)
		ops.append({"brush": "fill", "color": "#FFD23F", "seed": [seed.x, seed.y]})
		var verdict := _judge(PartRenderer.process(ops, 400))
		total += 1
		if verdict != "":
			broken += 1
			var k: Array = by_kind.get(kind, [])
			k.append(verdict)
			by_kind[kind] = k
			if broken <= 6:
				var dbg := DrawOps.render(ops, 512)
				dbg.save_png("res://tests/out/broken_%02d_%s_%s.png" % [broken, kind, verdict])
	var rate := 100.0 * broken / total
	print("    %d drawings in %d ms, broken %d (%.1f%%) %s" % [total, Time.get_ticks_msec() - t0, broken, rate, by_kind])
	check(rate < 5.0, "broken rate %.1f%% < 5%%" % rate)


func _blob_pts(rng: RandomNumberGenerator, c: Vector2, r: Vector2, wob: float, a0: float, a1: float, n: int) -> Array:
	var ph1 := rng.randf() * TAU
	var ph2 := rng.randf() * TAU
	var pts: Array = []
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		var k := 1.0 + wob * (0.6 * sin(a * 3.0 + ph1) + 0.4 * sin(a * 5.0 + ph2))
		pts.append([c.x + cos(a) * r.x * k, c.y + sin(a) * r.y * k])
	return pts


## "" if the part looks right, else why it looks broken.
func _judge(res: Dictionary) -> String:
	if res["empty"]:
		return "empty"
	var img: Image = res["image"]
	var used := img.get_used_rect()
	var data := img.get_data()
	var wdt := img.get_width()
	var solid := 0
	var count := 0
	for y in range(used.position.y, used.end.y, 3):
		for x in range(used.position.x, used.end.x, 3):
			count += 1
			if data[(y * wdt + x) * 4 + 3] > 128:
				solid += 1
	var cover := float(solid) / maxi(1, count)
	if cover < 0.5:
		return "nofill"
	if cover > 0.97:
		return "leak"
	return ""


func _bench_big_fill() -> void:
	print("bench: worst-case fill")
	var img := DrawOps.new_canvas(512)
	DrawOps.apply_op(img, stroke([[0.04, 0.04], [0.96, 0.04], [0.96, 0.96], [0.04, 0.96], [0.04, 0.04]], 0.02))
	var t := Time.get_ticks_usec()
	var ok := DrawOps.apply_op(img, {"brush": "fill", "color": "#FFD23F", "seed": [0.5, 0.5]})
	var ms := (Time.get_ticks_usec() - t) / 1000.0
	print("    big empty fill ms: %.1f" % ms)
	check(ok and img.get_pixel(256, 256).a > 0.0, "big area filled")
	t = Time.get_ticks_usec()
	ok = DrawOps.apply_op(img, {"brush": "fill", "color": "#4D9DE0", "seed": [0.5, 0.5]})
	ms = (Time.get_ticks_usec() - t) / 1000.0
	print("    big recolor ms: %.1f" % ms)
	check(ok and img.get_pixel(256, 256).is_equal_approx(Color("#4D9DE0")), "big area recoloured")
