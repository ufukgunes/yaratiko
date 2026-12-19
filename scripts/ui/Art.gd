class_name Art
extends RefCounted
## Drawn art, once it arrives (spec 10). Today the game draws everything
## itself: Pıtpıt and the world backdrops in code, icons and word pictures
## as emoji. When a picture is put under res://art/ with the right name, the
## game shows it in place of its own drawing. A missing picture is fine: the
## old look stays, so the art can come one file at a time.
## Names and sizes: docs/sanat_rehberi.md; every expected file: ArtList.gd.
## (No autoload is named here: UiKit uses this, and scripts run with -s are
## compiled before the autoloads exist.)

## Where the pictures are. Tests point it at a folder of their own.
static var root := "res://art/"
## Pictures in use, by name, held weakly: one nobody shows any more is let
## go (a world's backdrop alone is 15 MB, a phone must not keep them all).
static var _cache := {}
## Names that have no picture.
static var _missing := {}

## Emoji on round buttons -> the name of their picture under art/icons/:
## the nest's bar, trays and tent, back / home / again, the studio's tools, the
## mini games and the worlds (on the map, above the nest's doors to locked
## worlds and on the studio's world tabs).
const ICONS := {
	"◀": "back", "▶": "play", "🏠": "home", "🔁": "again", "✕": "close", "✓": "ok", "✏️": "draw",
	"🍎": "food", "🧼": "wash", "🧽": "sponge", "🌙": "night", "☀️": "day", "🧸": "toys", "🥚": "family", "⛺": "tent",
	"🎲": "games", "📖": "words", "🌍": "worlds", "🔒": "lock", "👪": "grown_ups", "🗑": "delete",
	"🪣": "bucket", "↶": "undo", "🖍": "brushes", "✨": "stickers", "🪪": "id_card", "🖼": "picture",
	"🥁": "drum", "👋": "hello", "🧑‍🧒": "show_parent",
	"🎈": "game_balloons", "🙈": "game_hide", "🧩": "game_shadow", "💃": "game_dance", "📚": "game_story",
	"🐚": "game_ocean", "👣": "game_dino", "⛄": "game_snow", "🎂": "game_cake",
	"🌼": "world_meadow", "🚀": "world_space", "🐙": "world_ocean", "🦖": "world_dino", "❄️": "world_ice",
	"🍭": "world_candy", "🌋": "world_lava",
}


## The picture art/<rel>.png, or null while there is none. Whoever shows it
## keeps it (a TextureRect, a button's icon); one drawn with draw_texture_*
## must be kept by its drawer too, the drawing holds only its id.
static func texture(rel: String) -> Texture2D:
	if _missing.has(rel):
		return null
	var held: WeakRef = _cache.get(rel)
	var tex: Texture2D = held.get_ref() if held else null
	if tex:
		return tex
	var path := root + rel + ".png"
	if ResourceLoader.exists(path):
		tex = load(path)
	elif FileAccess.file_exists(path):
		# not imported yet (just dropped in, the editor has not seen it) or a
		# test's picture: read the file itself
		var img := Image.load_from_file(path)
		if img and not img.is_empty():
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
	if tex:
		_cache[rel] = weakref(tex)
	else:
		_missing[rel] = true
	return tex


## The picture of an icon emoji (art/icons/<name>.png), or null.
static func icon(emoji: String) -> Texture2D:
	return texture("icons/" + ICONS[emoji]) if ICONS.has(emoji) else null


## A word's picture (art/words/<key>.png), or null: then its emoji stays.
static func word(key: String) -> Texture2D:
	return texture("words/" + key)


## Shows `tex` over a Label that holds an emoji, in its place: the label
## keeps its size (so nothing around it moves) but its text is hidden. A
## null `tex` takes an earlier picture away and shows the emoji again.
## `keep_box`: the label's own box stays (a creature's hint bubble); only its
## text is made clear, so the label must have no font colour of its own.
static func dress(label: Label, tex: Texture2D, keep_box: bool = false) -> void:
	var old := label.get_node_or_null("ArtPicture")
	if old:
		label.remove_child(old)
		old.queue_free()
	if not keep_box:
		label.self_modulate.a = 0.0 if tex else 1.0
	elif tex:
		label.add_theme_color_override("font_color", Color(1, 1, 1, 0))
	else:
		label.remove_theme_color_override("font_color")
	if tex == null:
		return
	var pic := TextureRect.new()
	pic.name = "ArtPicture"
	pic.texture = tex
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.use_parent_material = true   # Gölge Eşle's silhouette shader too
	# the emoji's own square (as wide as the font is big), kept in the middle
	# of the label as it grows or shrinks
	var s := float(label.get_theme_font_size("font_size"))
	pic.anchor_left = 0.5
	pic.anchor_right = 0.5
	pic.anchor_top = 0.5
	pic.anchor_bottom = 0.5
	pic.offset_left = -s / 2.0
	pic.offset_right = s / 2.0
	pic.offset_top = -s / 2.0
	pic.offset_bottom = s / 2.0
	pic.pivot_offset = Vector2(s, s) / 2.0
	label.add_child(pic)


## Draws `pic` where draw_string would put `emoji` (`pos` is the left end
## of its baseline, as for draw_string), or the emoji while `pic` is null.
## The drawer keeps `pic` itself: a drawing holds only its id. Set its
## texture_filter to LINEAR_WITH_MIPMAPS, a big picture drawn small.
static func draw_emoji(ci: Control, pic: Texture2D, emoji: String, pos: Vector2, font_size: int, modulate: Color = Color.WHITE) -> void:
	var font := ci.get_theme_default_font()
	if pic == null:
		ci.draw_string(font, pos, emoji, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, modulate)
		return
	ci.draw_texture_rect(pic, emoji_rect(font, emoji, pos, font_size), false, modulate)


## The square an emoji drawn at `pos` (its baseline's left end) fills.
static func emoji_rect(font: Font, emoji: String, pos: Vector2, font_size: int) -> Rect2:
	var w := font.get_string_size(emoji, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var mid := pos + Vector2(w / 2.0, -(font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0)
	return Rect2(mid - Vector2(font_size, font_size) / 2.0, Vector2(font_size, font_size))


## Puts a word's picture on a Label that shows its emoji (food on the tray,
## the word book, Gölge Eşle's choices...). Nothing changes without one.
static func word_label(label: Label, key: String) -> void:
	dress(label, word(key))


## The same for a Button that shows a word's emoji (Gölge Eşle's choices).
static func word_button(b: Button, key: String, emoji: String) -> void:
	var tex := word(key)
	b.text = "" if tex else emoji
	b.icon = tex
	b.expand_icon = tex != null
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	if tex:
		b.add_theme_constant_override("icon_max_width", b.get_theme_font_size("font_size"))
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## Forget what was looked up, so pictures put in meanwhile are seen (tests).
static func forget() -> void:
	_cache.clear()
	_missing.clear()
