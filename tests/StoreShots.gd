extends Node
## Store screenshots (spec 13): the tour's screens, framed, with a short caption
## in the store language, the scribble -> living creature pair first and the
## "No ads · No internet · Safe" badge. 1920x1080 (Google Play, 16:9), or
## with --set=iphone69 / --set=ipad13 the App Store's 2868x1320 / 2752x2064.
## Uses the game's own font and emoji, so run it from the project:
##   godot --path . --resolution 1920x1080 res://tests/Tour.tscn -- --test
##   godot --path . --resolution 1920x1080 res://tests/Tour.tscn -- --test --lang=en
##   godot --path . res://tests/StoreShots.tscn
## Writes build/magaza/<tr|en>/NN_name.png, and Google Play's feature graphic
## (1024x500, required for a listing): one_cikan_1024x500.png /
## feature_1024x500.png. build/ is not
## in git: these are placeholders until the real art is in, then shot again
## the same way.
## A language whose tour shots are missing is skipped and said so.
## App Store sets: run both tours at the set's size first (the screens are
## laid out as on that device; for ipad13 at 1720x1290, the same 4:3, because
## Windows will not open a window 2064 tall, and the shots are scaled up), then
##   godot --path . res://tests/StoreShots.tscn -- --set=iphone69
## which writes build/magaza/iphone69_<tr|en>/ (no feature graphic), and with
## the iPhone set, the English store panel for Apple's product review
## (build/magaza/review_store_en.png).

## App Store sets: name -> size
const APPLE_SETS := {"iphone69": Vector2i(2868, 1320), "ipad13": Vector2i(2752, 2064)}
const SRC := "res://tests/out/tour_%s%s.png"
## Where the tour saw the canvas and the creature (TourDriver.note_rect)
const RECTS := "res://tests/out/tour_rects.json"
const OUT := "res://build/magaza"
const BEZEL := Color("#2E2335")
const CAPTION_TOP := 36.0
const CAPTION_H := 150.0
const MARGIN := 40.0

## id / id_en: the file name in each language. shot: the tour shot's name;
## hero: [drawing, alive]. tr/en: the caption.
const SLIDES := [
	{"id": "01_ciz_canlansin", "id_en": "01_draw_alive", "hero": ["02s_store_draw", "05s_store_alive"], "badge": true,
		"tr": "Çiz, canlandır, büyüt!", "en": "Draw it, watch it live!",
		"steps_tr": ["1  Çiz", "2  Canlansın!"], "steps_en": ["1  Draw", "2  It comes alive!"]},
	{"id": "02_yuva", "id_en": "02_nest", "shot": "23h_social",
		"tr": "Bütün yaratıkların Yuva'da birlikte yaşar", "en": "All your creatures live together"},
	{"id": "03_bakim", "id_en": "03_care", "shot": "08_feed_word",
		"tr": "Besle, yıka, uyut: her gün yeni kelimeler", "en": "Feed, wash, tuck in, learn new words"},
	{"id": "04_oyunlar", "id_en": "04_games", "shot": "18d_dance",
		"tr": "Mini oyunlar: kaybetmek yok, ceza yok", "en": "Mini games with no losing, ever"},
	{"id": "05_aile", "id_en": "05_family", "shot": "27_family_egg",
		"tr": "İki yaratıktan yepyeni bir bebek", "en": "Two creatures, one brand-new baby"},
	{"id": "06_hikaye", "id_en": "06_story", "shot": "28_story_2",
		"tr": "Başrolde kendi yaratığının olduğu hikâyeler", "en": "Stories starring your own creature"},
	{"id": "07_dunyalar", "id_en": "07_worlds", "shot": "23k_worlds_all",
		"tr": "7 dünyayı keşfet", "en": "Explore 7 worlds"},
	{"id": "08_ebeveyn", "id_en": "08_parents", "shot": "14_parent_zone", "badge": true,
		"tr": "Ebeveyn kilidi, haftalık rapor, süre hatırlatıcı", "en": "Parent lock, weekly report, time reminder"},
]

const BADGE := {"tr": "🚫 Reklamsız  ·  📵 İnternetsiz  ·  🛡 Güvenli", "en": "🚫 No ads  ·  📵 No internet  ·  🛡 Safe"}

## Google Play's feature graphic: the name and a line on the left, the
## scribble -> creature pair on the right (the first slide's two pictures).
const FEATURE := Vector2i(1024, 500)
const FEATURE_LINE := {"tr": "Çiz, canlansın!", "en": "Draw it, watch it live!"}

var _bold: FontVariation
var _rects := {}
## The layout's size (canvas units, always 1080 high) and the picture's size.
var _w := 1920.0
var _h := 1080.0
var _out_size := Vector2i(1920, 1080)
var _set := ""   # "": Google Play


func _ready() -> void:
	_bold = FontVariation.new()
	_bold.base_font = ThemeDB.fallback_font
	_bold.variation_embolden = 0.9
	var r: Variant = JSON.parse_string(FileAccess.get_file_as_string(RECTS)) if FileAccess.file_exists(RECTS) else null
	_rects = r if r is Dictionary else {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--set="):
			_set = a.get_slice("=", 1)
	if _set != "":
		if not APPLE_SETS.has(_set):
			push_error("unknown set %s (%s)" % [_set, ", ".join(APPLE_SETS.keys())])
			get_tree().quit(1)
			return
		_out_size = APPLE_SETS[_set]
		_w = roundf(_h * _out_size.x / _out_size.y)
	var made := 0
	for lang in ["tr", "en"]:
		var missing := _missing(lang)
		if not missing.is_empty():
			print("STORE SHOTS %s: skipped, tour shots missing: %s" % [lang, ", ".join(missing)])
			continue
		var sub: String = lang if _set == "" else "%s_%s" % [_set, lang]
		var shot_size := _shot(_slide_shot(SLIDES[1]), lang).get_size()
		if _set != "" and absf(float(shot_size.x) / shot_size.y - float(_out_size.x) / _out_size.y) > 0.02:
			print("STORE SHOTS %s: skipped, the tour shots are %s, not shaped as %s (run the tour at that size)" % [lang, shot_size, _set])
			continue
		var dir := ProjectSettings.globalize_path(OUT.path_join(sub))
		DirAccess.make_dir_recursive_absolute(dir)
		# last time's pictures go: a renamed or dropped slide is never uploaded by mistake
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".png"):
				DirAccess.remove_absolute(dir.path_join(f))
		# not game resources: keep the editor from importing them into an export
		FileAccess.open(OUT.path_join(".gdignore"), FileAccess.WRITE).close()
		for slide in SLIDES:
			var img := await _capture(_out_size, func(root): _slide(root, slide, lang), Vector2(_w, _h))
			img.convert(Image.FORMAT_RGB8)   # (Apple refuses pictures with transparency)
			_save(img, OUT.path_join(sub).path_join(str(slide["id" if lang == "tr" else "id_en"]) + ".png"))
			made += 1
		if _set == "iphone69" and lang == "en":
			var review := _shot("21_parent_store", lang)
			review.convert(Image.FORMAT_RGB8)
			_save(review, OUT.path_join("review_store_en.png"))
		if _set != "":
			continue
		var fg := await _capture(FEATURE, func(root): _feature(root, SLIDES[0], lang))
		_save(fg, OUT.path_join(lang).path_join("one_cikan_1024x500.png" if lang == "tr" else "feature_1024x500.png"))
		made += 1
	print("STORE SHOTS DONE: %d" % made)
	get_tree().quit(0 if made > 0 else 1)


func _slide_shot(slide: Dictionary) -> String:
	return slide.get("shot", slide.get("hero", [""])[0])


func _missing(lang: String) -> Array:
	var out := []
	for slide in SLIDES:
		for s in slide.get("hero", [slide.get("shot", "")]):
			if not FileAccess.file_exists(_src(s, lang)):
				out.append(s)
	return out


func _src(shot: String, lang: String) -> String:
	return SRC % ["" if lang == "tr" else lang + "_", shot]


func _save(img: Image, path: String) -> void:
	img.save_png(path)
	print("STORE SHOT %s %dx%d" % [ProjectSettings.globalize_path(path), img.get_width(), img.get_height()])


## A picture of `size` that fill(root) lays out, in `layout` units when given
## (stretched to `size`: an App Store set is laid out 1080 high, as Play's).
func _capture(size: Vector2i, fill: Callable, layout := Vector2.ZERO) -> Image:
	var sv := SubViewport.new()
	sv.size = size
	if layout != Vector2.ZERO and Vector2i(layout) != size:
		sv.size_2d_override = Vector2i(layout)
		sv.size_2d_override_stretch = true
	sv.transparent_bg = false
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var root := Control.new()
	root.size = Vector2(size) if layout == Vector2.ZERO else layout
	root.theme = UiKit.theme()
	sv.add_child(root)
	fill.call(root)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := sv.get_texture().get_image()
	sv.queue_free()
	return img


func _slide(root: Control, slide: Dictionary, lang: String) -> void:
	_background(root)
	_caption(root, str(slide[lang]))
	if slide.has("hero"):
		_hero(root, slide, lang)
	else:
		var top := CAPTION_TOP + CAPTION_H + 10.0
		var bottom := _h - MARGIN - (90.0 if slide.get("badge", false) else 0.0)
		_framed(root, _shot(slide["shot"], lang), Rect2(MARGIN, top, _w - MARGIN * 2, bottom - top), 22.0)
	if slide.get("badge", false):
		_badge(root, BADGE[lang])


## 1024x500: "Yaratiko" and a short line, then the scribble ✨➜ the creature,
## nothing close to the edges.
func _feature(root: Control, hero: Dictionary, lang: String) -> void:
	_background(root)
	var left := Rect2(36, 0, 390, FEATURE.y)
	_text(root, "Yaratiko", 96, UiKit.ACCENT, 16, Rect2(left.position.x, 150, left.size.x, 120))
	_text(root, FEATURE_LINE[lang], 42, UiKit.INK, 12, Rect2(left.position.x, 268, left.size.x, 70))
	var side := 250.0
	var top := (FEATURE.y - side) / 2.0
	var x1 := 444.0
	var x2 := 742.0
	_framed(root, _zoomed(hero["hero"][0], lang, 1.0, 0.03), Rect2(x1, top, side, side), 10.0)
	_framed(root, _zoomed(hero["hero"][1], lang, 1.0, 0.12), Rect2(x2, top, side, side), 10.0)
	var arrow := Label.new()
	arrow.text = "✨\n➜"
	arrow.add_theme_font_size_override("font_size", 40)
	arrow.add_theme_color_override("font_color", UiKit.ACCENT)
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	arrow.position = Vector2(x1 + side, top)
	arrow.size = Vector2(x2 - x1 - side, side)
	root.add_child(arrow)


## Bold centred text in `box`, made smaller until it fits on one line.
func _text(root: Control, text: String, size: int, color: Color, outline: int, box: Rect2) -> Label:
	while size > 16 and _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + outline > box.size.x:
		size -= 2
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _bold)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.WHITE)
	l.add_theme_constant_override("outline_size", outline)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = box.position
	l.size = box.size
	root.add_child(l)
	return l


func _background(root: Control) -> void:
	var g := Gradient.new()
	g.set_color(0, UiKit.SKY)
	g.set_color(1, UiKit.CREAM)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 8
	gt.height = 256
	var bg := TextureRect.new()
	bg.texture = gt
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.size = root.size
	root.add_child(bg)


## (smaller on a narrow picture, so it stays on one line)
func _caption(root: Control, text: String) -> void:
	_text(root, text, 76, UiKit.INK, 18, Rect2(MARGIN, CAPTION_TOP, _w - MARGIN * 2, CAPTION_H))


func _shot(name: String, lang: String) -> Image:
	return Image.load_from_file(ProjectSettings.globalize_path(_src(name, lang)))


## The part of a shot around what the tour noted there (fractions of the
## screen), padded, in the frame's shape; the whole shot when nothing was noted.
func _zoomed(name: String, lang: String, aspect: float, pad: float) -> Image:
	var img := _shot(name, lang)
	var frac: Variant = _rects.get(_src(name, lang).get_file().get_basename())
	if not (frac is Array and frac.size() == 4):
		return img
	var sz := Vector2(img.get_size())
	var r := Rect2(frac[0] * sz.x, frac[1] * sz.y, frac[2] * sz.x, frac[3] * sz.y)
	r = r.grow(maxf(r.size.x, r.size.y) * pad)
	var s := r.size
	if s.x / s.y < aspect:
		s.x = s.y * aspect
	else:
		s.y = s.x / aspect
	s *= minf(1.0, minf(sz.x / s.x, sz.y / s.y))   # no bigger than the shot
	var pos := (r.get_center() - s / 2).clamp(Vector2.ZERO, sz - s)
	return img.get_region(Rect2i(Rect2(pos, s)))


## A screenshot in a tablet-like dark bezel, as big as fits `box`, centred.
## Returns the frame's rect.
func _framed(root: Control, img: Image, box: Rect2, bezel: float) -> Rect2:
	var tex := ImageTexture.create_from_image(img)
	var src := Vector2(img.get_size())
	var inner := box.size - Vector2.ONE * bezel * 2
	var k := minf(inner.x / src.x, inner.y / src.y)
	var shown := src * k
	var frame := Rect2(box.position + (box.size - shown - Vector2.ONE * bezel * 2) / 2, shown + Vector2.ONE * bezel * 2)
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", UiKit.box(BEZEL, int(bezel * 1.6)))
	p.position = frame.position
	p.size = frame.size
	root.add_child(p)
	var pic := TextureRect.new()
	pic.texture = tex
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.position = frame.position + Vector2.ONE * bezel
	pic.size = shown
	root.add_child(pic)
	return frame


## The scribble and the living creature side by side, an arrow between: each
## zoomed in on the canvas / the creature, as the tour noted them.
func _hero(root: Control, slide: Dictionary, lang: String) -> void:
	var gap := 150.0
	var bezel := 16.0
	var fw := (_w - MARGIN * 2 - gap) / 2.0
	var fh := 640.0
	var top := CAPTION_TOP + CAPTION_H + 24.0
	var steps: Array = slide["steps_" + lang]
	for i in 2:
		var x := MARGIN + i * (fw + gap)
		# square: the canvas is square with empty space on both sides, so the
		# crop's edges never cut a tool button in half
		var img := _zoomed(slide["hero"][i], lang, 1.0, 0.03 if i == 0 else 0.12)
		var f := _framed(root, img, Rect2(x, top, fw, fh), bezel)
		var l := Label.new()
		l.text = steps[i]
		l.add_theme_font_override("font", _bold)
		l.add_theme_font_size_override("font_size", 54)
		l.add_theme_color_override("font_color", UiKit.ACCENT if i == 1 else UiKit.INK)
		l.add_theme_color_override("font_outline_color", Color.WHITE)
		l.add_theme_constant_override("outline_size", 14)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = Vector2(f.position.x, f.end.y + 18)
		l.size = Vector2(f.size.x, 70)
		root.add_child(l)
	var arrow := Label.new()
	arrow.text = "✨\n➜"
	arrow.add_theme_font_size_override("font_size", 84)
	arrow.add_theme_color_override("font_color", UiKit.ACCENT)
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	arrow.position = Vector2(MARGIN + fw, top)
	arrow.size = Vector2(gap, fh)
	root.add_child(arrow)


func _badge(root: Control, text: String) -> void:
	var p := PanelContainer.new()
	var sb := UiKit.box(Color.WHITE, 40, 4, UiKit.GO)
	sb.set_content_margin_all(14)
	sb.content_margin_left = 36
	sb.content_margin_right = 36
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _bold)
	l.add_theme_font_size_override("font_size", 40)
	p.add_child(l)
	root.add_child(p)
	p.reset_size()
	p.position = Vector2((_w - p.size.x) / 2, _h - MARGIN - p.size.y + 10)
