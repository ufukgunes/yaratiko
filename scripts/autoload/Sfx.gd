extends Node
## Little sounds for what a child does (spec 10's sound): a tap on a button,
## a balloon caught, a star won, an egg cracking, the bucket pouring paint,
## a sticker stuck on. Synthesized off the main thread when the game starts
## (a star takes a phone a good part of a frame); a recording
## res://audio/sfx/<name>.ogg takes its place once it comes.
## Heard only while the sound is on (Settings.sound), under the voices.
## Play one with UiKit.sound(name): it finds this node at run time, so the
## scripts that run with -s (compiled before the autoloads exist) can too.

const NAMES := ["tap", "pop", "star", "crack", "blup", "stick"]
const VOLUME_DB := -8.0
## Players taking turns, so quick taps and pops overlap instead of cutting
## each other off.
const VOICES := 4

## Where recorded sounds are looked for (a test points it elsewhere).
static var clip_root := "res://audio/sfx/"

var _streams := {}   # name -> what is played: the recording or the synth
var _synth := {}     # name -> synthesized sound, from _thread
var _thread: Thread
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.volume_db = VOLUME_DB
		add_child(p)
		_players.append(p)
	_thread = Thread.new()
	_thread.start(_make_all)


func _exit_tree() -> void:
	if _thread != null:
		_thread.wait_to_finish()


static func _make_all() -> Dictionary:
	var out := {}
	for n in NAMES:
		out[n] = make(n)
	return out


## Plays a sound, a little higher or lower each time so a run of them does
## not drone. Returns the player, or null when nothing was played.
func play(sound: String, pitch: float = 1.0) -> AudioStreamPlayer:
	if not Settings.sound:
		return null
	var s := stream(sound)
	if s == null:
		return null
	var p := _players[_next % VOICES]
	_next += 1
	p.stream = s
	p.pitch_scale = clampf(pitch * randf_range(0.94, 1.06), 0.5, 2.0)
	p.play()
	return p


## The sound's recording, or its synthesized stand-in (null for an unknown name).
func stream(sound: String) -> AudioStream:
	if not _streams.has(sound):
		var rec := recorded(sound)
		_streams[sound] = rec if rec else _synthesized(sound)
	return _streams[sound]


func _synthesized(sound: String) -> AudioStreamWAV:
	if not sound in NAMES:
		return null
	if _thread != null and not _thread.is_alive():
		_synth.merge(_thread.wait_to_finish())
		_thread = null
	if not _synth.has(sound):   # (asked for before the thread is done)
		_synth[sound] = make(sound)
	return _synth[sound]


## Forget what was looked up, so recordings put in meanwhile are heard (tests).
func forget() -> void:
	_streams.clear()


static func recorded(sound: String) -> AudioStream:
	for ext in [".ogg", ".wav"]:
		var path: String = clip_root + sound + ext
		if ResourceLoader.exists(path):
			return load(path)
		if FileAccess.file_exists(path):
			# not imported yet, or a test's sound: read the file itself
			return AudioStreamOggVorbis.load_from_file(path) if ext == ".ogg" else AudioStreamWAV.load_from_file(path)
	return null


## The synthesized sound: short, soft-edged, no clicks.
static func make(sound: String) -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	var peak := 0.6
	match sound:
		"tap":   # a soft wooden "bop"
			_tone(buf, 0.0, 0.08, 560.0, 760.0, 1.0, 55.0)
			peak = 0.45
		"pop":   # a balloon caught: a puff over a little thump
			_noise(buf, 0.0, 0.05, 0.8, 80.0)
			_tone(buf, 0.0, 0.14, 240.0, 120.0, 1.0, 28.0)
			peak = 0.7
		"star":  # a sparkly chime going up
			for i in 3:
				var f: float = [1046.5, 1318.5, 1568.0][i]
				_tone(buf, i * 0.07, 0.6, f, f, 0.8, 6.0)
				_tone(buf, i * 0.07, 0.25, f * 2.76, f * 2.76, 0.25, 16.0)   # the bell's ring
			peak = 0.6
		"crack":  # an eggshell giving way: two dry ticks
			_noise(buf, 0.0, 0.03, 1.0, 140.0)
			_noise(buf, 0.06, 0.04, 0.8, 110.0)
			_tone(buf, 0.06, 0.05, 1800.0, 1400.0, 0.3, 90.0)
			peak = 0.6
		"blup":  # paint poured in: a falling, wobbling blob
			_tone(buf, 0.0, 0.22, 520.0, 240.0, 1.0, 12.0, 26.0)
			peak = 0.55
		"stick":  # a sticker pressed on: a short, soft pop
			_tone(buf, 0.0, 0.07, 900.0, 600.0, 0.8, 50.0)
			_noise(buf, 0.0, 0.02, 0.3, 200.0)
			peak = 0.45
	if buf.is_empty():
		return null
	return MusicSynth.to_wav(buf, false, peak)


## Adds a sine gliding from f0 to f1 Hz over `dur` seconds from `start`,
## with a quick fade in, an exponential fade out (`decay` per second) and an
## optional `wobble` (Hz) of the pitch.
static func _tone(buf: PackedFloat32Array, start: float, dur: float, f0: float, f1: float, amp: float, decay: float, wobble: float = 0.0) -> void:
	var rate := MusicSynth.RATE
	var at := int(start * rate)
	var n := int(dur * rate)
	if buf.size() < at + n:
		buf.resize(at + n)
	var phase := 0.0
	for i in n:
		var t := float(i) / rate
		var x := float(i) / n
		var f := f0 * pow(f1 / f0, x) * (1.0 + (0.06 * sin(TAU * wobble * t) if wobble > 0.0 else 0.0))
		phase += TAU * f / rate
		var env := minf(1.0, t * 400.0) * exp(-t * decay) * minf(1.0, (1.0 - x) * 20.0)
		buf[at + i] += sin(phase) * amp * env


## Adds a puff of softened noise.
static func _noise(buf: PackedFloat32Array, start: float, dur: float, amp: float, decay: float) -> void:
	var rate := MusicSynth.RATE
	var at := int(start * rate)
	var n := int(dur * rate)
	if buf.size() < at + n:
		buf.resize(at + n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var low := 0.0
	for i in n:
		var t := float(i) / rate
		low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.45)   # (a little softer than white)
		var env := minf(1.0, t * 800.0) * exp(-t * decay) * minf(1.0, (1.0 - float(i) / n) * 20.0)
		buf[at + i] += low * amp * env
