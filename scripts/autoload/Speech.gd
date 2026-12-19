extends Node
## Voice lines: a recorded clip res://audio/voice/<lang>/<key>.ogg is used when it
## exists; otherwise the OS text-to-speech stands in (prototype placeholder).
## Keeps the "no reading required" principle working before recordings exist.

const VOICE_DIR := "res://audio/voice"
## Accents a child learns from first; any other voice of the language will do.
const PREFERRED := {"tr": ["tr_TR", "tr-TR"], "en": ["en_US", "en-US", "en_GB", "en-GB"]}
const RETRY_MS := 3000
## A creature saying a word sounds a little like itself (spec 6.5), never so
## far that the word is hard to make out.
const WORD_PITCH_MIN := 0.94
const WORD_PITCH_MAX := 1.1
## The OS voice's own pitch (0..2) when no creature is speaking.
const TTS_PITCH := 1.1

var _voices := {}   # lang -> voice id
var _looked := {}   # lang -> when we last found none (msec)
var _player: AudioStreamPlayer
var _queue: Array = []


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	add_child(_player)
	_player.finished.connect(_play_next)


## The voice for a language, looked up when first needed: on Android the
## speech engine starts in the background and may list no voices yet at
## launch, so a miss is tried again a little later instead of for good.
func voice_for(lang: String) -> String:
	if _voices.has(lang):
		return _voices[lang]
	if _looked.has(lang) and Time.get_ticks_msec() - int(_looked[lang]) < RETRY_MS:
		return ""
	var id := pick_voice(DisplayServer.tts_get_voices(), lang)
	if id == "":
		_looked[lang] = Time.get_ticks_msec()
	else:
		_voices[lang] = id
	return id


## From DisplayServer.tts_get_voices(): a voice of the language, a preferred
## accent first, and one that needs the internet (this app never asks for it)
## only if there is nothing else.
static func pick_voice(voices: Array, lang: String) -> String:
	var best := ""
	var best_score := -1
	for v in voices:
		if not (v is Dictionary) or not str(v.get("language", "")).begins_with(lang):
			continue
		var score := 1
		if str(v.get("language", "")) in PREFERRED.get(lang, []):
			score += 2
		if "network" in str(v.get("id", "")).to_lower() or "network" in str(v.get("name", "")).to_lower():
			score -= 1
		if score > best_score:
			best_score = score
			best = str(v.get("id", ""))
	return best


## Languages the current mode speaks but this device has no voice for (the
## parent zone says how to add one). Empty when the voice is off.
func missing_voices() -> Array:
	if not Settings.voice:
		return []
	var langs: Array = ["en", "tr"] if Settings.language_mode == "bi" else [("en" if Settings.language_mode == "en" else "tr")]
	return langs.filter(func(l): return voice_for(l) == "")


## How much a creature's voice pitch (personality 0.85..1.35, lower as it
## grows) bends a spoken word: a third of the way, and only a little.
static func word_pitch(creature_pitch: float) -> float:
	return clampf(1.0 + (creature_pitch - 1.0) * 0.3, WORD_PITCH_MIN, WORD_PITCH_MAX)


## Says a translation key. Bilingual mode says EN then TR. pitch 1.0 is the
## narrator; a creature passes word_pitch() of its own voice.
func say_key(key: String, interrupt: bool = true, pitch: float = 1.0) -> void:
	if _play_recorded(key, interrupt, pitch):
		return
	if not GameData.words.has(key):
		say(key, "tr", interrupt, pitch)
		return
	var w: Dictionary = GameData.words[key]
	match Settings.language_mode:
		"en":
			say(w["en"], "en", interrupt, pitch)
		"bi":
			say(w["en"], "en", interrupt, pitch)
			say(w["tr"], "tr", false, pitch)
		_:
			say(w["tr"], "tr", interrupt, pitch)


func say(text: String, lang: String = "tr", interrupt: bool = true, pitch: float = 1.0) -> void:
	if not Settings.voice:
		return
	var voice := voice_for(lang)
	if voice != "":
		DisplayServer.tts_speak(text, voice, 60, clampf(TTS_PITCH * pitch, 0.0, 2.0), 1.1, 0, interrupt)


## Plays recorded clips if present. Bilingual mode queues EN then TR.
func _play_recorded(key: String, interrupt: bool, pitch: float = 1.0) -> bool:
	if not Settings.voice:
		return true
	var langs: Array = ["en", "tr"] if Settings.language_mode == "bi" else [("en" if Settings.language_mode == "en" else "tr")]
	var clips: Array = []
	for l in langs:
		var path := "%s/%s/%s.ogg" % [VOICE_DIR, l, key]
		if not ResourceLoader.exists(path):
			return false
		clips.append([path, pitch])
	if interrupt:
		_queue.clear()
		_player.stop()
	_queue.append_array(clips)
	if not _player.playing:
		_play_next()
	return true


func _play_next() -> void:
	if _queue.is_empty():
		return
	var clip: Array = _queue.pop_front()
	_player.stream = load(clip[0])
	_player.pitch_scale = clip[1]
	_player.play()


func stop() -> void:
	_queue.clear()
	_player.stop()
	if not _voices.is_empty():
		DisplayServer.tts_stop()
