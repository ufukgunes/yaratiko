extends SceneTree
## The game's icons are emoji, drawn from its own font (fonts/emoji.ttf, a
## part of Noto Color Emoji; tools/make_emoji_font.py). Every emoji in the
## code and the data must be in it: one that is not falls back to the
## device's font, and Android 7-9 draws a newer one as an empty box.
## Run: godot --headless --path . -s res://tests/test_emoji.gd -- --test

const ScriptErrors := preload("res://tests/ScriptErrors.gd")
const SOURCES := ["res://scripts", "res://addons", "res://scenes", "res://data"]
const EXTENSIONS := ["gd", "tscn", "json", "csv"]
## Emoji in the Basic Multilingual Plane that look like emoji without U+FE0F
## (Emoji_Presentation in Unicode's emoji-data.txt). Every character from
## U+1F000 on counts too, and any other one written with U+FE0F after it.
const BMP_EMOJI := "⌚⌛⏩⏪⏫⏬⏰⏳◽◾☔☕♈♉♊♋♌♍♎♏♐♑♒♓♿⚓⚡⚪⚫⚽⚾⛄⛅⛎⛔⛪⛲⛳⛵⛺⛽✅✊✋✨❌❎❓❔❕❗➕➖➗➰➿⬛⬜⭐⭕"
## Signs the game writes as text: they stay out of the emoji font.
const TEXT_SIGNS := "◀▶✓✕★♪↻⌫"
const ZWJ := 0x200D
const VS16 := 0xFE0F
const KEYCAP := 0x20E3

var failures := 0
var script_errors := ScriptErrors.new()


func check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1


func _initialize() -> void:
	OS.add_logger(script_errors)
	await process_frame  # the autoloads are in
	var base: Font = ThemeDB.fallback_font
	var emoji: FontFile = null
	for f in base.fallbacks:
		if f.resource_path == "res://fonts/emoji.ttf":
			emoji = f
	check(emoji != null, "the emoji font is the default font's fallback")
	if emoji == null:
		_finish()
		return
	# one cache for every size and screen scale (without it ~20x the memory on a tablet)
	check(emoji.fixed_size == load("res://scripts/autoload/Settings.gd").EMOJI_STRIKE_PX and emoji.fixed_size_scale_mode == TextServer.FIXED_SIZE_SCALE_ENABLED,
		"the emoji font has a fixed size, scaled to the size asked for (%d)" % emoji.fixed_size)

	var found := {}  # character -> first file it is in
	var sequences := {}  # joined emoji (🧑‍🚀) -> file
	for dir in SOURCES:
		_scan(dir, found, sequences)
	var missing: Array[String] = []
	for ch: String in found:
		if not emoji.has_char(ch.unicode_at(0)):
			missing.append("%s U+%X (%s)" % [ch, ch.unicode_at(0), found[ch]])
	print("    %d emoji in the code and data, %d joined" % [found.size(), sequences.size()])
	check(found.size() > 150, "the scan finds the emoji (%d)" % found.size())
	check(missing.is_empty(), "every one is in fonts/emoji.ttf (run tools/make_emoji_font.py)" +
		("" if missing.is_empty() else ": " + ", ".join(missing)))

	# a joined emoji is one picture, not its parts side by side
	for seq: String in sequences:
		var line := TextLine.new()
		line.add_string(seq, base, 64)
		var glyphs := TextServerManager.get_primary_interface().shaped_text_get_glyph_count(line.get_rid())
		check(glyphs == 1, "%s is one picture (%d glyphs; %s)" % [seq, glyphs, sequences[seq]])

	# its pictures are one 109 px strike: drawn at the size asked for
	for size in [24, 64, 120]:
		var w := base.get_string_size("🍎", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		check(w > size * 0.8 and w < size * 1.6, "🍎 at size %d is %d px wide" % [size, w])
	var a := base.get_string_size("Elma", HORIZONTAL_ALIGNMENT_LEFT, -1, 64).y
	var b := base.get_string_size("Elma 🍎", HORIZONTAL_ALIGNMENT_LEFT, -1, 64).y
	check(b < a * 1.35, "an emoji does not make the line much taller (%d -> %d px)" % [a, b])

	var taken: Array[String] = []
	for ch in TEXT_SIGNS:
		if emoji.has_char(ch.unicode_at(0)):
			taken.append(ch)
	check(taken.is_empty(), "text signs (%s) stay text" % TEXT_SIGNS)
	var kb := FileAccess.get_file_as_bytes("res://fonts/emoji.ttf").size() / 1024
	check(kb > 0 and kb < 1024, "the font stays small (%d KB)" % kb)
	_finish()


func _finish() -> void:
	failures += script_errors.report()
	print("EMOJI RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func _scan(path: String, found: Dictionary, sequences: Dictionary) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_scan(path.path_join(sub), found, sequences)
	for file in dir.get_files():
		if not file.get_extension() in EXTENSIONS:
			continue
		var text := FileAccess.get_file_as_string(path.path_join(file))
		var run := ""
		for i in text.length():
			var cp := text.unicode_at(i)
			var nxt := text.unicode_at(i + 1) if i + 1 < text.length() else 0
			var is_emoji := (cp >= 0x1F000 and not (cp >= 0x1F3FB and cp <= 0x1F3FF)) \
				or BMP_EMOJI.contains(text[i]) or (cp > 0x7F and nxt == VS16 and cp != ZWJ and cp != KEYCAP)
			if is_emoji and not found.has(text[i]):
				found[text[i]] = file
			# runs of emoji held together by a zero-width joiner
			if is_emoji or cp == ZWJ or cp == VS16:
				run += text[i]
			else:
				if run.contains(char(ZWJ)) and run.unicode_at(0) != ZWJ:
					sequences[run] = file
				run = ""
