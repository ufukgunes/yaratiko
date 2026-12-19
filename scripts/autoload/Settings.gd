extends Node
## Parent-controlled settings, persisted to user://settings.json, and what
## is the current child's own (CHILD_FILE in their folder).

signal changed

## The game's own emoji (tools/make_emoji_font.py).
const EMOJI_FONT := "res://fonts/emoji.ttf"
## The emoji font's only picture size (Noto Color Emoji's bitmap strike).
const EMOJI_STRIKE_PX := 109
## Each child's own: their firsts (spec 7 "İlk 3 dakika"), so a brother or
## sister gets the hatching egg, the guided first drawing, the first meal
## and the tent told too, and the world their nest is in, so a new child
## starts in the meadow; one child's reset leaves the others' alone.
const CHILD_FILE := "child.json"

var PATH := "user://test_data/settings.json" if "--test" in OS.get_cmdline_user_args() else "user://settings.json"

## "tr", "en" or "bi" (bilingual: EN first, then TR — spec 3.5)
var language_mode := "tr"
var sound := true
var voice := true
## Background music (spec 10); also silent when `sound` is off.
var music := true
## Time reminder in minutes (0 = off). Creatures go to sleep when reached.
var session_limit_min := 0

# the current child's own (load_child)
## The first creature is born (the egg, then the guided drawing).
var onboarding_done := false
## Onboarding step 5 shown (first meal -> "draw another one?").
var first_meal_done := false
## Pıtpıt has said where the first creature to rest in the tent went (Home.MAX_OUT).
var tent_told := false
## Habitat the nest is currently visiting (spec 4).
var habitat := "meadow"
## The child's own as settings.json kept them before each child had their
## own: they were the first child's.
var _old_child := {}


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(PATH.get_base_dir())
	load_settings()
	apply_locale()
	install_emoji_font()


## Icons are emoji. The game brings its own (Noto Color Emoji, only the ones
## it uses), so Android 7-9 shows no empty boxes and every device draws them
## alike. Whatever that font lacks (◀ ✓ ✕) still comes from the system.
static func install_emoji_font() -> void:
	var base := ThemeDB.fallback_font
	var emoji := load(EMOJI_FONT) as FontFile
	if base == null or emoji == null or base.fallbacks.has(emoji):
		return
	# Its pictures are one 109 px strike, scaled to the size asked for. Without
	# a fixed size Godot keeps a cache per font size and per screen scale, each
	# holding the full-size pictures: 313 emoji at ten sizes on a 2x tablet
	# took ~650 MB, with it ~30 MB (all sizes share one cache; as in Fokurdi).
	if emoji.fixed_size == 0:
		emoji.fixed_size = EMOJI_STRIKE_PX
	emoji.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	var fallbacks := base.fallbacks
	fallbacks.append(emoji)
	base.fallbacks = fallbacks


func apply_locale() -> void:
	TranslationServer.set_locale("en" if language_mode == "en" else "tr")


func load_settings() -> void:
	var d: Variant = SafeFile.read_json(PATH)
	if not d is Dictionary:
		return
	# A value of the wrong type keeps its default and the rest still loads
	# (an old or hand-edited file must not stop the game).
	var mode: Variant = d.get("language_mode", language_mode)
	if mode in ["tr", "en", "bi"]:
		language_mode = mode
	sound = _flag(d, "sound", sound)
	voice = _flag(d, "voice", voice)
	music = _flag(d, "music", music)
	_old_child = {}
	for k in ["onboarding_done", "first_meal_done", "tent_told", "habitat"]:
		if d.has(k):
			_old_child[k] = d[k]   # (load_child checks the types)
	var limit: Variant = d.get("session_limit_min", session_limit_min)
	if limit is float or limit is int:
		session_limit_min = maxi(0, int(limit))


static func _flag(d: Dictionary, key: String, fallback: bool) -> bool:
	var v: Variant = d.get(key, fallback)
	return v if v is bool else fallback


## The current child's own, from their folder (SaveManager calls it once the
## children are known, and when another child takes over).
func load_child() -> void:
	var first_child := SaveManager.profile_root("p0").path_join(CHILD_FILE)
	if not _old_child.is_empty() and not FileAccess.file_exists(first_child):
		SafeFile.write_json(first_child, _old_child, "\t")   # (they leave settings.json with its next save)
	_old_child = {}
	var d: Variant = SafeFile.read_json(SaveManager.ROOT.path_join(CHILD_FILE))
	if not d is Dictionary:
		d = {}
	# what is missing (a new child, or one from before each child had their
	# own): a child with creatures already is past the first ones; a new
	# child starts at the egg, in the meadow
	var has := SaveManager.count_creatures(SaveManager.current_profile) > 0
	onboarding_done = _flag(d, "onboarding_done", has)
	first_meal_done = _flag(d, "first_meal_done", has)
	tent_told = _flag(d, "tent_told", false)
	# (GameData.current_habitat checks it exists and is owned)
	habitat = d["habitat"] if d.get("habitat") is String else "meadow"


func save() -> void:
	SafeFile.write_json(PATH, {
		"language_mode": language_mode, "sound": sound, "voice": voice, "music": music,
		"session_limit_min": session_limit_min,
	}, "\t")
	SafeFile.write_json(SaveManager.ROOT.path_join(CHILD_FILE), {
		"onboarding_done": onboarding_done, "first_meal_done": first_meal_done, "tent_told": tent_told,
		"habitat": habitat,
	}, "\t")
	apply_locale()
	changed.emit()
