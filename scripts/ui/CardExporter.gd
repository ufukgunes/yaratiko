class_name CardExporter
extends RefCounted
## Off-screen renders for the parent zone (spec 3.4, 8.2):
##   - Yaratiko Kimlik Kartı (ID card) PNG
##   - the creature itself on a transparent background (spec 8.2 "yaratık resmi")
##   - printable colouring page PNG (the child's creature as line art)
##   - "draw your own creature" activity sheet for classrooms (spec 13)
## Everything is drawn into a SubViewport and saved under <save root>/exports.
## Sharing to other apps needs a platform share plugin (next step); on desktop
## the folder can be opened.

const CARD_SIZE := Vector2i(1200, 760)
const PAGE_SIZE := Vector2i(1240, 1754)   # A4 portrait at 150 dpi
const PICTURE_SIZE := Vector2i(1024, 1024)
## Card templates: one per world. The portrait shows that world's landscape and
## the title stripe takes its colour.
const CARD_STRIPES := {
	"meadow": Color("#FF7A3D"), "space": Color("#5B4BA6"), "ocean": Color("#2E86C1"), "dino": Color("#6A994E"),
	"ice": Color("#4A90C2"), "candy": Color("#E36BA0"), "lava": Color("#C8431A"),
}


static func export_dir() -> String:
	var dir := SaveManager.ROOT.path_join("exports")
	DirAccess.make_dir_recursive_absolute(dir)
	return dir


static func id_card(host: Node, data: Dictionary, habitat_id: String = "") -> String:
	var img: Image = await id_card_image(host, data, habitat_id)
	if img == null:
		return ""
	return _save(img, export_dir().path_join("%s_kimlik.png" % _slug(data)))


## The creature alone, transparent around it (spec 8.2 "yaratık resmi"): a
## sticker to print, or a picture to send to grandma. Its white outline included.
static func creature_picture(host: Node, data: Dictionary) -> String:
	var root := Control.new()
	root.size = Vector2(PICTURE_SIZE)
	root.add_child(still_creature(data, Vector2(PICTURE_SIZE), 0.86))
	var img: Image = await _render(host, root, PICTURE_SIZE, true)
	if img == null:
		return ""
	return _save(img, export_dir().path_join("%s_resim.png" % _slug(data)))


## A creature standing still (no wandering, no blinking), centred in a box of
## `box`, filling `fill` of it: the card portraits and the parent zone's gallery.
static func still_creature(data: Dictionary, box: Vector2, fill: float, coloring: bool = false) -> Creature:
	var c := _still_creature(data, coloring)
	_fit(c, box, fill)
	return c


## The ID card as an image (CARD_SIZE): saved by id_card(), shown to the child
## when a creature is all grown up (IdCardReveal).
static func id_card_image(host: Node, data: Dictionary, habitat_id: String = "") -> Image:
	if habitat_id == "":
		habitat_id = GameData.current_habitat()
	var hab := GameData.habitat(habitat_id)
	var root := Control.new()
	root.size = Vector2(CARD_SIZE)
	root.theme = UiKit.theme()
	var bg := Panel.new()
	bg.size = Vector2(CARD_SIZE)
	bg.add_theme_stylebox_override("panel", UiKit.box(Color("#FFF6E3"), 40, 10, UiKit.INK, false))
	root.add_child(bg)
	var stripe := ColorRect.new()
	stripe.color = CARD_STRIPES.get(habitat_id, UiKit.ACCENT)
	stripe.position = Vector2(10, 10)
	stripe.size = Vector2(CARD_SIZE.x - 20, 90)
	root.add_child(stripe)
	_label(root, "%s " % hab.get("icon", "★") + TranslationServer.translate("CARD_TITLE") + " ★", 44, Vector2(40, 24), Color.WHITE)
	# portrait
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel", UiKit.box(Color("#CDEBF7"), 0, 0, UiKit.INK, false))
	frame.position = Vector2(40, 130)
	frame.size = Vector2(480, 580)
	frame.clip_contents = true
	root.add_child(frame)
	var land := HabitatBackground.new()
	land.habitat = habitat_id
	land.ground_y = 0.84
	land.ground_props = false
	frame.add_child(land)
	var c := _still_creature(data, false)
	_fit(c, frame.size, 0.82)
	frame.add_child(c)
	var border := Panel.new()  # the landscape is square: frame it on top
	border.add_theme_stylebox_override("panel", UiKit.box(Color(0, 0, 0, 0), 0, 6, UiKit.INK, false))
	border.position = frame.position
	border.size = frame.size
	root.add_child(border)
	# details
	var x := 570.0
	_label(root, str(data.get("name", "?")), 84, Vector2(x, 120), UiKit.INK)
	_label(root, "%s: %s" % [TranslationServer.translate("CARD_BORN"), data.get("created", "")], 30, Vector2(x, 240), UiKit.INK)
	var fav: String = data.get("personality", {}).get("fav_food", "apple")
	_label(root, "%s: %s %s" % [TranslationServer.translate("CARD_FAV"), GameData.word_icon(fav), GameData.word(fav, _lang())], 30, Vector2(x, 290), UiKit.INK)
	var stage := CreatureBrain.stage(data)
	_label(root, "%s: %s" % [TranslationServer.translate("CARD_STAGE"), "⭐".repeat(stage + 1)], 30, Vector2(x, 340), UiKit.INK)
	var y := 400.0
	var parents: Array = data.get("parents", [])
	if parents.size() == 2:
		var names := parents.map(func(pid): return str(SaveManager.load_creature(str(pid)).get("name", "?")))
		_label(root, "%s: %s & %s" % [TranslationServer.translate("CARD_PARENTS"), names[0], names[1]], 30, Vector2(x, 390), UiKit.INK)
		y = 450.0
	var words: Array = data.get("words", [])
	_label(root, "%s (%d):" % [TranslationServer.translate("CARD_WORDS"), words.size()], 30, Vector2(x, y), UiKit.INK)
	var grid := GridContainer.new()
	grid.columns = 8
	grid.position = Vector2(x, y + 50)
	grid.add_theme_constant_override("h_separation", 8)
	root.add_child(grid)
	for i in mini(words.size(), 24):
		var l := Label.new()
		l.text = GameData.word_icon(str(words[i]))
		l.add_theme_font_size_override("font_size", 44)
		Art.word_label(l, str(words[i]))
		grid.add_child(l)
	_label(root, "Yaratiko · Güneş Labs", 22, Vector2(CARD_SIZE.x - 300, CARD_SIZE.y - 50), Color("#7A6E80"))
	return await _render(host, root, CARD_SIZE, true)   # (round corners: nothing behind them)


static func coloring_page(host: Node, data: Dictionary) -> String:
	var root := Control.new()
	root.size = Vector2(PAGE_SIZE)
	root.theme = UiKit.theme()
	var bg := ColorRect.new()
	bg.color = Color.WHITE
	bg.size = Vector2(PAGE_SIZE)
	root.add_child(bg)
	var title := _label(root, TranslationServer.translate("CARD_COLOR_ME") % str(data.get("name", "")), 72, Vector2(0, 90), Color(0.1, 0.1, 0.1))
	title.size = Vector2(PAGE_SIZE.x, 100)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var c := _still_creature(data, true)
	_fit(c, Vector2(PAGE_SIZE.x, PAGE_SIZE.y - 300), 0.8)
	c.position.y += 220
	root.add_child(c)
	var footer := _label(root, "Yaratiko", 28, Vector2(0, PAGE_SIZE.y - 80), Color(0.5, 0.5, 0.5))
	footer.size = Vector2(PAGE_SIZE.x, 40)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var img: Image = await _render(host, root, PAGE_SIZE)
	if img == null:
		return ""
	return _save(img, export_dir().path_join("%s_boyama.png" % _slug(data)), true)


## Spec 13: a printable "draw your own creature" sheet for nurseries and
## classrooms. One big frame for the whole creature (with a ground line),
## three warm-up boxes with ghost shapes (body, head, legs), a name line.
## Same layout as the app's flow, so the drawing can be redone on the tablet.
static func activity_sheet(host: Node) -> String:
	var en := _lang() == "en"
	var ink := Color(0.12, 0.1, 0.14)
	var soft := Color(0.62, 0.6, 0.66)
	var root := Control.new()
	root.size = Vector2(PAGE_SIZE)
	root.theme = UiKit.theme()
	var bg := ColorRect.new()
	bg.color = Color.WHITE
	bg.size = Vector2(PAGE_SIZE)
	root.add_child(bg)
	var title := _label(root, "Draw your own creature!" if en else "Kendi yaratığını çiz!", 76, Vector2(0, 70), ink)
	title.size = Vector2(PAGE_SIZE.x, 100)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := _label(root, "Warm up in the small boxes, then draw the whole creature in the big one." if en
		else "Önce küçük kutularda dene, sonra yaratığının tamamını büyük kutuya çiz.", 30, Vector2(0, 175), soft)
	sub.size = Vector2(PAGE_SIZE.x, 50)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# warm-up boxes with ghost shapes, like the drawing studio's templates
	var steps := [["1", "Body" if en else "Gövde", "body"], ["2", "Head" if en else "Kafa", "head"], ["3", "Legs" if en else "Bacaklar", "legs"]]
	var bw := 340.0
	var gap := (PAGE_SIZE.x - 3 * bw) / 4.0
	for i in steps.size():
		var r := Rect2(gap + i * (bw + gap), 270, bw, 320)
		root.add_child(_Sketch.new(r, _ghost_box.bind(r, steps[i][2], soft)))
		_label(root, "%s. %s" % [steps[i][0], steps[i][1]], 34, r.position + Vector2(20, 12), ink)
	# the big frame: the whole creature standing on the ground
	var big := Rect2(80, 650, PAGE_SIZE.x - 160, 820)
	root.add_child(_Sketch.new(big, _big_frame.bind(big, soft)))
	_label(root, "My creature" if en else "Yaratığım", 38, big.position + Vector2(28, 18), ink)
	# Pıtpıt waves from the top corner
	var pit := PitPit.new()
	pit.size = Vector2(190, 190)
	pit.position = Vector2(big.end.x - 220, big.position.y + 20)
	root.add_child(pit)
	pit.set_pose("wave", 60.0)
	# name line
	var name_y := 1530.0
	_label(root, "Name:" if en else "Adı:", 44, Vector2(100, name_y), ink)
	root.add_child(_Sketch.new(Rect2(), func(ci: CanvasItem):
		ci.draw_line(Vector2(240, name_y + 62), Vector2(PAGE_SIZE.x - 100, name_y + 62), soft, 3.0)))
	var footer := _label(root, "Yaratiko · Güneş Labs", 26, Vector2(0, PAGE_SIZE.y - 70), Color(0.55, 0.55, 0.55))
	footer.size = Vector2(PAGE_SIZE.x, 40)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var img: Image = await _render(host, root, PAGE_SIZE)
	if img == null:
		return ""
	return _save(img, export_dir().path_join("yaratik_ciz_etkinlik_%s.png" % ("en" if en else "tr")), true)


## Writes an export the way the saves are written (SafeFile): a device with
## no room left gets no half picture, and the parent is told. A page to print
## gets the same page as an A4 PDF beside it. "" when it could not be saved.
static func _save(img: Image, path: String, pdf: bool = false) -> String:
	if not SafeFile.write_png(path, img):
		return ""
	if pdf and PdfWriter.image_page(img, path.get_basename() + ".pdf") != OK:
		return ""
	return path


## A full-page Control that draws with a callable (dashed frames, lines).
class _Sketch extends Control:
	var fn: Callable

	func _init(_r: Rect2, f: Callable) -> void:
		fn = f
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(PAGE_SIZE)

	func _draw() -> void:
		fn.call(self)


static func _dashed_rect(ci: CanvasItem, r: Rect2, col: Color, w: float, dash: float) -> void:
	var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	for i in 4:
		ci.draw_dashed_line(pts[i], pts[i + 1], col, w, dash)


static func _ghost_box(ci: CanvasItem, r: Rect2, kind: String, col: Color) -> void:
	ci.draw_rect(r, Color(0.2, 0.18, 0.24), false, 4.0)
	var c := r.get_center() + Vector2(0, 28)
	var ghost := Color(col, 0.55)
	match kind:
		"body":
			_dashed_ellipse(ci, c, Vector2(110, 90), ghost)
		"head":
			_dashed_ellipse(ci, c, Vector2(80, 80), ghost)
		"legs":
			for x in [-50.0, 50.0]:
				ci.draw_dashed_line(c + Vector2(x - 18, -90), c + Vector2(x - 18, 80), ghost, 3.0, 12.0)
				ci.draw_dashed_line(c + Vector2(x + 18, -90), c + Vector2(x + 18, 80), ghost, 3.0, 12.0)
				ci.draw_dashed_line(c + Vector2(x - 18, 80), c + Vector2(x + 30, 80), ghost, 3.0, 12.0)


static func _dashed_ellipse(ci: CanvasItem, c: Vector2, r: Vector2, col: Color) -> void:
	var n := 36
	for i in n:
		if i % 2 == 1:
			continue
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		ci.draw_line(c + Vector2(cos(a0) * r.x, sin(a0) * r.y), c + Vector2(cos(a1) * r.x, sin(a1) * r.y), col, 3.0)


static func _big_frame(ci: CanvasItem, r: Rect2, col: Color) -> void:
	ci.draw_rect(r, Color(0.2, 0.18, 0.24), false, 5.0)
	# ground line with a few grass tufts: the creature stands on it
	var gy := r.end.y - 150.0
	ci.draw_dashed_line(Vector2(r.position.x + 30, gy), Vector2(r.end.x - 30, gy), col, 3.0, 16.0)
	for i in 7:
		var x := r.position.x + 90 + i * (r.size.x - 180) / 6.0
		for k in [-1.0, 0.0, 1.0]:
			ci.draw_line(Vector2(x + k * 8, gy), Vector2(x + k * 16, gy - 22 + absf(k) * 6), col, 3.0)


static func _still_creature(data: Dictionary, coloring: bool) -> Creature:
	var c := CreatureBuilder.build(data, true)
	c.auto_wander = false
	c.freeze(true)
	if coloring:
		for p in c.all_parts():
			p.set_coloring(true)
		if c.face:
			c.face.coloring = true
	return c


## Places the creature centred in a box, scaled to fill `fill` of it.
static func _fit(c: Creature, box: Vector2, fill: float) -> void:
	var g := c.growth_scale()
	var h := maxf(c.height * g, 1.0)
	var s := minf(box.y * fill / h, box.x * fill / (Creature.BODY_PX * 1.6 * g))
	c.scale = Vector2.ONE * s
	c.position = Vector2(box.x / 2, box.y * 0.5 + h * s * 0.5)


static func _label(parent: Control, text: String, size: int, pos: Vector2, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


static func _render(host: Node, root: Control, size: Vector2i, transparent: bool = false) -> Image:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = transparent
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.add_child(root)
	host.add_child(vp)
	for i in 3:
		await RenderingServer.frame_post_draw
	# the host may be gone meanwhile (the ID card closed with back, the scene
	# changed): its viewport went with it, and there is no picture
	if not is_instance_valid(vp):
		return null
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img


static func _slug(data: Dictionary) -> String:
	var n := str(data.get("name", "yaratik")).to_lower().validate_filename().replace(" ", "_")
	return "%s_%s" % [n, str(data.get("id", "")).right(4)]


static func _lang() -> String:
	return "en" if Settings.language_mode == "en" else "tr"
