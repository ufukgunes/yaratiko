extends Node2D
## Spec 12 metric: "broken looking" results from the drawing pipeline < 5 %.
## Builds many random, messy child-like drawings for every skeleton and
## checks each assembled creature with simple geometric rules:
##   - every part is visible (not shrunk to a speck)
##   - every part touches the body (nothing floats off)
##   - walkers stand on the ground (feet / blob bottom at y = 0)
##   - the face sits on its head / body
##   - overall size stays sane (not a giant, not a dot)
## Run: godot --path . res://tests/BrokenRate.tscn -- --test [--n=40] [--only=biped]
## Writes tests/out/broken_rate.png (the failures, or a sample if none).
##
## Real drawings: --dir=<folder> checks every creature file under the folder
## instead (e.g. pulled from a test device with tools/pull_drawings.ps1) and
## writes tests/out/broken_real.png.

const ScriptErrors := preload("res://tests/ScriptErrors.gd")
const CELL := 6.0
const PER_SKELETON := 40

var rng := RandomNumberGenerator.new()
var script_errors := ScriptErrors.new()
var f := FakeDrawings.new(77)
var _shown: Array = []
var _frame := 0
var _failed := 0
var _total := 0
var _shot := "broken_rate"


func _ready() -> void:
	OS.add_logger(script_errors)
	rng.seed = 2026
	var n := PER_SKELETON
	var only := ""
	var dir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.substr(4))
		if a.begins_with("--only="):
			only = a.substr(7)
		if a.begins_with("--dir="):
			dir = a.substr(6)
	var bg := ColorRect.new()
	bg.color = Color("#CDEBF7")
	bg.size = Vector2(1280, 720)
	add_child(bg)
	var reasons := {}
	var samples: Array = []
	var t0 := Time.get_ticks_msec()
	if dir != "":
		_shot = "broken_real"
		var files := creature_files(dir)
		for path in files:
			var data := real_creature(path)
			if not data.is_empty():
				judge(data, "%s (%s)" % [path.get_file(), data["skeleton"]], reasons, samples, true, _total % 4 == 0)
		print("%d creatures in %d json files under %s" % [_total, files.size(), dir])
	else:
		for skel in GameData.skeleton_ids():
			var bad := 0
			for i in n:
				if not judge(random_creature(skel), "%s #%d" % [skel, i], reasons, samples, only == "" or only == skel, i % 8 == 0):
					bad += 1
			print("%s: %d / %d broken" % [skel, bad, n])
	var rate := 100.0 * _failed / maxf(1.0, _total)
	print("reasons: %s" % reasons)
	print("BROKEN RATE: %.1f %% (%d / %d) in %d ms  target < 5 %%  %s" % [rate, _failed, _total, Time.get_ticks_msec() - t0, "OK" if rate < 5.0 else "FAIL"])
	var show := _shown if not _shown.is_empty() else samples
	for i in show.size():
		var c: Creature = show[i][0]
		c.auto_wander = false
		c.scale = Vector2.ONE * 0.55
		c.position = Vector2(130 + (i % 5) * 250, 300 + (i / 5) * 330)
		add_child(c)
		var l := Label.new()
		l.text = show[i][1]
		l.add_theme_color_override("font_color", Color.BLACK)
		l.position = Vector2(30 + (i % 5) * 250, 310 + (i / 5) * 330)
		add_child(l)
	for rest in (samples if show == _shown else _shown):
		rest[0].free()


func _process(_d: float) -> void:
	_frame += 1
	if _frame == 20 and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/out"))
		get_viewport().get_texture().get_image().save_png("res://tests/out/%s.png" % _shot)
	if _frame == 20:
		var errs := script_errors.report()
		get_tree().quit(1 if 100.0 * _failed / maxf(1.0, _total) >= 5.0 or errs > 0 else 0)


## Builds and checks one creature; keeps up to ten failures (or samples) for
## the picture. Returns true when it looks fine.
func judge(data: Dictionary, label: String, reasons: Dictionary, samples: Array, show_it: bool, sample_it: bool) -> bool:
	var c := CreatureBuilder.build(data, false)
	var problems := check(c)
	_total += 1
	if not problems.is_empty():
		_failed += 1
		for p in problems:
			reasons[p] = reasons.get(p, 0) + 1
		print("  BROKEN %s: %s" % [label, ", ".join(problems)])
		if _shown.size() < 10 and show_it:
			_shown.append([c, "%s\n%s" % [label, problems[0]]])
			return false
	elif samples.size() < 10 and sample_it:
		samples.append([c, label])
		return true
	c.free()
	return problems.is_empty()


# --- real drawings -----------------------------------------------------------

## Every creature file under a folder (profiles keep theirs in subfolders).
func creature_files(path: String) -> Array:
	var out: Array = []
	var d := DirAccess.open(path)
	if d == null:
		push_error("BrokenRate: cannot open %s" % path)
		return out
	for sub in d.get_directories():
		out.append_array(creature_files(path.path_join(sub)))
	for file in d.get_files():
		if file.ends_with(".json") and file != "draft.json":
			out.append(path.path_join(file))
	return out


## A saved creature, or {} for any other file. A face away from the
## skeleton's spot was dragged there by the child: not a pipeline fault.
func real_creature(path: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not (json.data is Dictionary):
		return {}
	var data: Dictionary = json.data
	if not (data.get("parts") is Dictionary and data.get("face") is Dictionary) or not GameData.skeletons.has(str(data.get("skeleton", ""))):
		return {}
	var pos: Array = data["face"].get("pos", [])
	var home: Array = GameData.skeleton(data["skeleton"]).get("face_pos", [0.5, 0.42])
	if pos.size() == 2 and not (is_equal_approx(pos[0], home[0]) and is_equal_approx(pos[1], home[1])):
		data["face"]["dragged"] = true
	return data


# --- random messy drawings ---------------------------------------------------

const INKS := ["#2E2335", "#7B61FF", "#2A9D8F", "#A0522D", "#E63946", "#264653"]
const FILLS := ["#7BD389", "#FF7A3D", "#F28DB2", "#4D9DE0", "#FFD23F", "#C77DFF", "#FFFFFF"]


func random_creature(skel: String) -> Dictionary:
	var data := GameData.new_creature(skel)
	data["id"] = "broken_test"
	var parts := {}
	for kind in GameData.skeleton(skel).get("parts", ["body"]):
		var ops := random_part(kind)
		if not ops.is_empty():
			parts[kind] = {"strokes": ops}
	data["parts"] = parts
	data["face"]["eyes"] = GameData.EYES[rng.randi() % GameData.EYES.size()]
	data["face"]["mouth"] = GameData.MOUTHS[rng.randi() % GameData.MOUTHS.size()]
	# children sometimes drag the face somewhere odd
	if rng.randf() < 0.3:
		data["face"]["pos"] = [rng.randf_range(0.1, 0.9), rng.randf_range(0.1, 0.9)]
		data["face"]["dragged"] = true
	return data


func random_part(kind: String) -> Array:
	var ink: String = INKS[rng.randi() % INKS.size()]
	var col: String = FILLS[rng.randi() % FILLS.size()]
	var roll := rng.randf()
	var c := Vector2(rng.randf_range(0.2, 0.8), rng.randf_range(0.2, 0.8))
	if kind == "body":
		roll = 0.2 + roll * 0.8   # the body is never skipped (the studio insists)
	if roll < 0.12:
		return []   # skipped part -> default part
	if roll < 0.55:
		# outlined blob, maybe with a gap (the fill then leaks) and off-centre
		var r := Vector2(rng.randf_range(0.06, 0.45), rng.randf_range(0.06, 0.45))
		var gap := rng.randf_range(0.0, 40.0) if rng.randf() < 0.3 else 0.0
		var ops := f.filled_blob(c, r, ink, col, rng.randf_range(0.05, 0.3), gap)
		if rng.randf() < 0.4:
			ops.append_array(f.spots(c, minf(r.x, r.y) * 0.6, ink, rng.randi_range(1, 5)))
		return ops
	if roll < 0.72:
		# a few scribbles
		var ops: Array = []
		for i in rng.randi_range(1, 6):
			var a := c + Vector2(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.35, 0.35))
			var b := c + Vector2(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.35, 0.35))
			ops.append(f.scribble_line(a, b, ink, rng.randf_range(0.02, 0.15)))
		return ops
	if roll < 0.82:
		# one straight stroke in a random direction (a stick leg, a line tail...)
		var a := Vector2(rng.randf_range(0.05, 0.95), rng.randf_range(0.05, 0.95))
		var b := Vector2(rng.randf_range(0.05, 0.95), rng.randf_range(0.05, 0.95))
		return [f.scribble_line(a, b, ink, rng.randf_range(0.01, 0.12))]
	if roll < 0.9:
		# a tiny dot or hair-thin wisp
		var p := c + Vector2(0.01, 0.005)
		return [f.stroke([[c.x, c.y], [p.x, p.y]], ink, rng.randf_range(0.004, 0.03))]
	# huge blob half off the canvas
	var big := f.filled_blob(Vector2(rng.randf_range(0.0, 1.0), rng.randf_range(0.0, 1.0)), Vector2(0.55, 0.5), ink, col, 0.2)
	return big


# --- the checks ----------------------------------------------------------------

## Opaque cells (CELL px grid, rig coordinates) covered by a part.
func cells(p: PartMesh) -> Dictionary:
	var out := {}
	var xf := Transform2D(p.base_rotation, p.base_scale.abs(), 0.0, p.base_position)
	var flip := p.base_scale.x < 0
	var img := p.image
	var step := maxi(1, int(CELL / maxf(0.05, minf(absf(p.base_scale.x), absf(p.base_scale.y))) / 2.0))
	for y in range(0, img.get_height(), step):
		for x in range(0, img.get_width(), step):
			if img.get_pixel(x, y).a < 0.5:
				continue
			var l := Vector2(x, y) - p.pivot
			if flip:
				l.x = -l.x
			var q := xf * l
			out[Vector2i(floori(q.x / CELL), floori(q.y / CELL))] = true
	return out


func near(a: Dictionary, b: Dictionary, reach: int) -> bool:
	for k in a:
		for dy in range(-reach, reach + 1):
			for dx in range(-reach, reach + 1):
				if b.has(k + Vector2i(dx, dy)):
					return true
	return false


func check(c: Creature) -> Array:
	var problems: Array = []
	var body_cells := cells(c.body)
	var all := body_cells.duplicate()
	var by_part := {}
	for p in c.all_parts():
		var pc := body_cells if p == c.body else cells(p)
		by_part[p] = pc
		all.merge(pc)
		if pc.size() < 4:
			problems.append("%s invisible" % p.kind)
		elif p != c.body and not near(pc, body_cells, 2):
			problems.append("%s detached" % p.kind)
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := -lo
	for k in all:
		lo = Vector2i(mini(lo.x, k.x), mini(lo.y, k.y))
		hi = Vector2i(maxi(hi.x, k.x), maxi(hi.y, k.y))
	var size := Vector2(hi - lo + Vector2i.ONE) * CELL
	if maxf(size.x, size.y) < 90.0:
		problems.append("tiny %dx%d" % [size.x, size.y])
	if size.y > 480.0 or size.x > 620.0:
		problems.append("giant %dx%d" % [size.x, size.y])
	# walkers stand on the ground: the lowest leg (or the blob) ends at y ~ 0
	if c.move_kind != "fly" and c.move_kind != "swim" and c.skel_id in ["blob", "biped", "quadruped"]:
		var feet: Array = c.legs if not c.legs.is_empty() else [c.body]
		for leg in feet:
			var bottom: int = -(1 << 30)
			for k in by_part[leg]:
				bottom = maxi(bottom, k.y)
			var y: float = (bottom + 1) * CELL
			if y < -18.0 or y > 18.0:
				problems.append("%s off ground (%d)" % [leg.kind, y])
				break
	# the face sits on its host: on ink, or held inside an open outline
	# (ink on at least three sides, like a U-shaped head)
	var host := c.face_host()
	if not c.data["face"].get("dragged", false) and not CreatureBuilder.enclosed(host.image, c.face.position + host.pivot):
		problems.append("face off %s" % host.kind)
	return problems

