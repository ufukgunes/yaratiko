extends Node
## Background music player (spec 10): one loop per habitat, cross-faded, plus the
## come-alive jingle (which ducks the loop). Loops are synthesized off the main
## thread the first time a habitat is visited, then cached for the session.
## Recorded music takes their place once it is there: res://audio/music/<id>.ogg
## for a loop (one per MusicSynth.STYLES: the habitats and the lullaby) and
## jingle.ogg; whatever is missing stays synthesized.
## Plays only when both Settings.sound and Settings.music are on.

const VOLUME_DB := -16.0
const DUCK_DB := -30.0
const FADE := 0.8

var current := ""
var _cache := {}
var _player: AudioStreamPlayer
var _jingle: AudioStreamPlayer
var _thread: Thread
var _pending := ""
var _vol_tween: Tween
## The loop to change to once the old one has faded out.
var _swap: AudioStream
## True while the loop fades out to stop: it still plays, but not for long.
var _stopping := false

## Where recorded music is looked for (a test points it elsewhere).
static var clip_root := "res://audio/music/"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	_player.volume_db = -80.0
	add_child(_player)
	_jingle = AudioStreamPlayer.new()
	_jingle.volume_db = -6.0
	_jingle.finished.connect(func():
		if current != "":   # (not when the music was stopped meanwhile)
			_fade_to(VOLUME_DB, 0.6))
	add_child(_jingle)
	Settings.changed.connect(_on_settings)


func enabled() -> bool:
	return Settings.sound and Settings.music


## Start (or keep playing) the loop of a habitat. Same habitat = no restart.
func play_habitat(id: String) -> void:
	if id == current and (_player.playing or _pending == id):
		return
	current = id
	if not enabled():
		return
	if _cache.has(id):
		_start(_cache[id])
		return
	var rec := recorded(id)
	if rec:
		_cache[id] = rec
		_start(rec)
		return
	if _thread != null:
		return  # _process picks `current` up when the running render finishes
	_pending = id
	_thread = Thread.new()
	_thread.start(MusicSynth.load_or_render.bind(id, SaveManager.BASE.path_join("cache")))


func stop() -> void:
	current = ""
	_fade_to(-80.0, FADE, true)


func play_jingle() -> void:
	if not enabled():
		return
	if not _cache.has("_jingle"):
		var rec := recorded("jingle")
		_cache["_jingle"] = rec if rec else MusicSynth.jingle()
	_jingle.stream = _cache["_jingle"]
	_jingle.play()
	if _player.playing and current != "":
		_fade_to(DUCK_DB, 0.15)


func is_playing() -> bool:
	return _player.playing


## The recorded piece for a loop or the jingle, or null. A loop is made to
## loop whatever its import says; the jingle plays once.
static func recorded(id: String) -> AudioStream:
	for ext in [".ogg", ".wav"]:
		var path: String = clip_root + id + ext
		var s: AudioStream = null
		if ResourceLoader.exists(path):
			s = load(path)
		elif FileAccess.file_exists(path):
			# not imported yet, or a test's piece: read the file itself
			s = AudioStreamOggVorbis.load_from_file(path) if ext == ".ogg" else AudioStreamWAV.load_from_file(path)
		if s == null:
			continue
		if id != "jingle":
			if s is AudioStreamOggVorbis:
				s.loop = true
			elif s is AudioStreamWAV and s.loop_mode == AudioStreamWAV.LOOP_DISABLED:
				s.loop_mode = AudioStreamWAV.LOOP_FORWARD
				s.loop_begin = 0
				s.loop_end = roundi(s.get_length() * s.mix_rate)
		return s
	return null


func _process(_delta: float) -> void:
	if _thread == null or _thread.is_alive():
		return
	var wav: AudioStreamWAV = _thread.wait_to_finish()
	_thread = null
	_cache[_pending] = wav
	var done := _pending
	_pending = ""
	if current == done:
		if enabled():
			_start(wav)
	elif current != "":
		var want := current
		current = ""
		play_habitat(want)


func _start(loop: AudioStream) -> void:
	var to := DUCK_DB if _jingle.playing else VOLUME_DB
	_swap = null
	if _player.playing and _player.stream == loop:
		_fade_to(to, FADE)
		return
	if _player.playing:
		# quick fade out, swap, fade in
		_kill_tween()
		_stopping = false
		_swap = loop
		_vol_tween = create_tween()
		_vol_tween.tween_property(_player, "volume_db", -60.0, 0.35)
		_vol_tween.tween_callback(_swap_now)
		_vol_tween.tween_property(_player, "volume_db", to, FADE)
		return
	_player.stream = loop
	_player.volume_db = -60.0
	_player.play()
	_fade_to(to, FADE)


## Change to the loop that waits for the old one to fade out. Done at once
## when another fade cuts that one short (the jingle starting or ending), so
## a change of loop is never lost.
func _swap_now() -> void:
	if _swap:
		_player.stream = _swap
		_player.play()
		_swap = null


func _fade_to(db: float, sec: float, stop_after: bool = false) -> void:
	if not _player.playing:
		return
	_kill_tween()
	_stopping = stop_after
	if stop_after:
		_swap = null
	else:
		_swap_now()
	_vol_tween = create_tween()
	_vol_tween.tween_property(_player, "volume_db", db, sec)
	if stop_after:
		_vol_tween.tween_callback(_player.stop)


func _kill_tween() -> void:
	if _vol_tween and _vol_tween.is_valid():
		_vol_tween.kill()


func _on_settings() -> void:
	if not enabled():
		if _player.playing:
			_fade_to(-80.0, 0.3, true)
		_jingle.stop()
	elif current != "" and (_stopping or not _player.playing):
		# (also while it still fades out: a grown-up tapping 🎵 twice quickly)
		var want := current
		current = ""
		play_habitat(want)


func _exit_tree() -> void:
	if _thread != null:
		_thread.wait_to_finish()
