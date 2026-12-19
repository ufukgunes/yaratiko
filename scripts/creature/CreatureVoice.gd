class_name CreatureVoice
extends Node
## Procedural "gibberish" voice (spec 6.5): every creature gets its own pitch.
## Sounds are synthesized once per creature into AudioStreamWAVs.
##
## Recorded sounds take over once they arrive (spec 6.5 "kısa hece
## örneklerinden ... pitch_scale ile"): its babble and hello are strung from
## recorded syllables (audio/creature/syllables/ba.ogg ...), and a whole sound
## recorded for a kind (audio/creature/giggle.ogg ...) replaces its synth.
## Played at the creature's own pitch. Not tied to a language.
## Recording guide: docs/ses_kayitlari.md.

const RATE := 22050
## The syllables a babble is strung from, when recorded.
const SYLLABLES := ["ba", "bo", "bi", "mu", "zi", "zu", "ka", "pi", "lo", "nu", "ti", "po"]
## Sounds a recording can replace (the rest of _make's kinds).
const KINDS := ["giggle", "hello", "happy", "yuck", "yawn", "sing", "jump", "munch", "babble", "rumble", "whee"]

## Where recorded sounds are looked for. Tests point it elsewhere.
static var clip_root := "res://audio/creature/"
static var _clips := {}

var pitch := 1.0
var muted := false   # a creature that only shows, like the one in the store's preview
var _player: AudioStreamPlayer
var _cache := {}
var _queue: Array[AudioStream] = []   # syllables still to say
var _hello := false                   # a hello: two syllables, the second higher


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.bus = "Master"
	add_child(_player)
	_player.finished.connect(_next_syllable)


func play(kind: String) -> void:
	if not Settings.sound or muted:
		return
	_queue.clear()
	var rec := clip(kind)
	if rec:
		_say(rec, randf_range(0.95, 1.05))
		return
	if kind == "babble" or kind == "hello":
		var syl := syllables()
		if syl.size() >= 2:
			_hello = kind == "hello"
			for i in (2 if _hello else randi_range(2, 4)):
				_queue.append(syl[randi() % syl.size()])
			_next_syllable()
			return
	if not _cache.has(kind):
		_cache[kind] = _make(kind)
	_player.stream = _cache[kind]
	_player.pitch_scale = randf_range(0.95, 1.05)
	_player.play()


## A recorded sound at this creature's pitch (times a little `wobble`).
func _say(stream: AudioStream, wobble: float) -> void:
	_player.stream = stream
	_player.pitch_scale = clampf(pitch * wobble, 0.5, 2.0)
	_player.play()


func _next_syllable() -> void:
	if _queue.is_empty():
		return
	var s: AudioStream = _queue.pop_front()
	if _hello:
		_say(s, 1.0 if not _queue.is_empty() else 1.15)
	else:
		_say(s, randf_range(0.93, 1.08))   # a babble wanders up and down


## A recorded sound (rel: "giggle", "syllables/ba"), or null while there is none.
static func clip(rel: String) -> AudioStream:
	if _clips.has(rel):
		return _clips[rel]
	var found: AudioStream = null
	for ext in [".ogg", ".wav"]:
		var path: String = clip_root + rel + ext
		if ResourceLoader.exists(path):
			found = load(path)
		elif FileAccess.file_exists(path):
			# not imported yet, or a test's sound: read the file itself
			found = AudioStreamOggVorbis.load_from_file(path) if ext == ".ogg" else AudioStreamWAV.load_from_file(path)
		if found:
			break
	_clips[rel] = found
	return found


static func syllables() -> Array[AudioStream]:
	var out: Array[AudioStream] = []
	for n in SYLLABLES:
		var s := clip("syllables/" + n)
		if s:
			out.append(s)
	return out


## Forget what was looked up, so sounds put in meanwhile are heard (tests).
static func forget_clips() -> void:
	_clips.clear()


func _make(kind: String) -> AudioStreamWAV:
	var base := 330.0 * pitch
	var buf := PackedFloat32Array()
	match kind:
		"giggle":
			for i in 4:
				buf.append_array(_chirp(base * (1.1 + i * 0.12), base * (1.5 + i * 0.12), 0.07, 0.9))
				buf.append_array(_silence(0.035))
		"hello":
			buf.append_array(_chirp(base * 0.9, base * 1.4, 0.16, 0.8))
			buf.append_array(_silence(0.04))
			buf.append_array(_chirp(base * 1.2, base * 1.0, 0.2, 0.7))
		"yawn":
			buf.append_array(_chirp(base * 1.1, base * 0.55, 0.9, 0.6, 5.0))
		"happy":
			buf.append_array(_chirp(base, base * 1.8, 0.22, 0.85))
		"yuck":
			buf.append_array(_chirp(base * 1.2, base * 0.7, 0.35, 0.7, 22.0))
			buf.append_array(_noise_burst(0.08, 0.3))
		"sing":
			# a little pentatonic tune in the creature's own pitch
			for r in [1.0, 1.125, 1.25, 1.5, 1.25, 1.5, 1.6875, 1.5]:
				buf.append_array(_chirp(base * r, base * r * 1.02, 0.17, 0.8, 6.0))
				buf.append_array(_silence(0.03))
		"jump":
			buf.append_array(_chirp(base * 0.8, base * 1.6, 0.12, 0.6))
		"whee":
			# up and away (the last stage's flight): a rising swoop, then a happy hold
			buf.append_array(_chirp(base * 0.9, base * 1.9, 0.3, 0.8))
			buf.append_array(_chirp(base * 1.9, base * 1.7, 0.45, 0.65, 7.0))
		"munch":
			for i in 3:
				buf.append_array(_noise_burst(0.06, 0.5))
				buf.append_array(_silence(0.07))
		"babble":
			for i in randi_range(2, 4):
				var f := base * randf_range(0.85, 1.3)
				buf.append_array(_chirp(f, f * randf_range(0.8, 1.25), randf_range(0.08, 0.16), 0.75))
				buf.append_array(_silence(0.03))
		"rumble":
			# a hungry tummy (spec 3.2): two low gurgles, no words
			buf.append_array(_rumble(0.55, 0.8))
			buf.append_array(_silence(0.08))
			buf.append_array(_rumble(0.4, 0.6))
		_:
			buf.append_array(_chirp(base, base * 1.2, 0.15, 0.7))
	return _to_wav(buf)


## A voiced syllable: pitch glide, soft attack/decay, a bit of vibrato and
## a second harmonic so it sounds more like a little voice than a beep.
func _chirp(f0: float, f1: float, dur: float, amp: float, vib_hz: float = 9.0) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		var f := lerpf(f0, f1, t) * (1.0 + 0.03 * sin(TAU * vib_hz * i / RATE))
		phase += TAU * f / RATE
		var env := minf(1.0, t * 12.0) * pow(1.0 - t, 1.5)
		var s := sin(phase) * 0.7 + sin(phase * 2.0) * 0.22 + sin(phase * 3.0) * 0.08
		out[i] = s * env * amp
	return out


## A tummy rumble: a low hum that slides down, bubbling a few times a second,
## with some soft noise in it. The 2nd and 3rd harmonics carry it on a tablet's
## small speaker, which plays no real bass. Lower for a bigger creature.
func _rumble(dur: float, amp: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var f0 := 150.0 * sqrt(pitch)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / n
		var f := f0 * lerpf(1.1, 0.8, t) * (1.0 + 0.12 * sin(TAU * 3.0 * i / RATE))
		phase += TAU * f / RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.08)
		var bubble := 0.55 + 0.45 * sin(TAU * 7.0 * i / RATE)
		var env := minf(1.0, t * 10.0) * pow(1.0 - t, 1.3)
		var s := sin(phase) * 0.5 + sin(phase * 2.0) * 0.3 + sin(phase * 3.0) * 0.12 + lp * 0.35
		out[i] = s * bubble * env * amp
	return out


func _noise_burst(dur: float, amp: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / n
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.25)
		out[i] = lp * amp * (1.0 - t)
	return out


func _silence(dur: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(dur * RATE))
	return out


func _to_wav(buf: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		data.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
