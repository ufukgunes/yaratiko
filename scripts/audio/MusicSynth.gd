class_name MusicSynth
extends RefCounted
## Procedural music (spec 10): one gentle loop per habitat + the "come alive"
## jingle. Everything is synthesized into AudioStreamWAVs, so there are no
## audio files to license yet; real recordings can replace render() later.
##
## A loop is 8 bars: a 4-bar phrase and its variation that ends on the tonic.
## Notes that ring past the end wrap around to the start, so the loop is seamless.

const RATE := 22050
## Bars in a loop (of 4 beats each).
const BARS := 8
## A 16-bit mono WAV file as save_to_wav writes it: this header, then the samples.
const WAV_HEADER := 44

const MAJOR := [0, 2, 4, 5, 7, 9, 11]
const DORIAN := [0, 2, 3, 5, 7, 9, 10]
const LYDIAN := [0, 2, 4, 6, 7, 9, 11]

## bpm, root note (MIDI), scale, chord roots (scale degrees), melody voice,
## bass voice, echo amount, percussion ("", "shaker", "boom", "tick"), seed
const STYLES := {
	"meadow": {"bpm": 96, "root": 60, "scale": MAJOR, "prog": [0, 4, 5, 3], "lead": "soft", "echo": 0.0, "perc": "shaker", "seed": 1},
	"space": {"bpm": 72, "root": 62, "scale": LYDIAN, "prog": [0, 1, 0, 4], "lead": "pad", "echo": 0.4, "perc": "", "seed": 2},
	"ocean": {"bpm": 80, "root": 57, "scale": MAJOR, "prog": [0, 3, 5, 4], "lead": "pluck", "echo": 0.3, "perc": "", "seed": 3},
	"dino": {"bpm": 100, "root": 55, "scale": MAJOR, "prog": [0, 3, 0, 4], "lead": "soft", "echo": 0.0, "perc": "boom", "seed": 4},
	"ice": {"bpm": 88, "root": 64, "scale": MAJOR, "prog": [0, 5, 3, 4], "lead": "bell", "echo": 0.25, "perc": "tick", "seed": 5},
	"candy": {"bpm": 120, "root": 65, "scale": MAJOR, "prog": [0, 3, 4, 0], "lead": "pluck", "echo": 0.0, "perc": "shaker", "seed": 6},
	# night mode / bedtime (spec 3.2 "ninni"): a slow music box
	"lullaby": {"bpm": 60, "root": 67, "scale": MAJOR, "prog": [0, 3, 0, 4], "lead": "bell", "echo": 0.3, "perc": "", "seed": 8},
	"lava": {"bpm": 104, "root": 57, "scale": DORIAN, "prog": [0, 6, 5, 6], "lead": "pluck", "echo": 0.15, "perc": "boom", "seed": 7},
}


## Bump when STYLES or the synth change, so cached loops are re-rendered.
const VERSION := 1


## Rendered loops are cached on disk: synthesis takes a second or more on phones.
## A file of the wrong length (cut short as it was written: the app closed, a
## full device) is made again: read, it would play as a shorter loop that
## jumps back to the start, on that device from then on.
static func load_or_render(id: String, dir: String) -> AudioStreamWAV:
	var path := dir.path_join("music_%s_v%d.wav" % [id, VERSION])
	if _file_length(path) == WAV_HEADER + loop_bytes(id):
		var cached := AudioStreamWAV.load_from_file(path)
		if cached and cached.data.size() == loop_bytes(id):
			cached.loop_mode = AudioStreamWAV.LOOP_FORWARD
			cached.loop_begin = 0
			cached.loop_end = cached.data.size() / 2
			return cached
	var wav := render(id)
	DirAccess.make_dir_recursive_absolute(dir)
	# whole or not at all, as the saves are (SafeFile): written beside it,
	# then put in its place ("_tmp.wav": save_to_wav adds .wav to any other name)
	var tmp := path.get_basename() + "_tmp.wav"
	if wav.save_to_wav(tmp) == OK and _file_length(tmp) == WAV_HEADER + wav.data.size():
		DirAccess.rename_absolute(tmp, path)
	else:
		DirAccess.remove_absolute(tmp)
	return wav


## A loop's samples in bytes (16-bit mono), as render() makes them.
static func loop_bytes(id: String) -> int:
	return int(60.0 / float(style(id)["bpm"]) * 4 * BARS * RATE) * 2


static func _file_length(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_length() if f else -1


static func style(id: String) -> Dictionary:
	return STYLES.get(id, STYLES["meadow"])


static func midi_hz(m: float) -> float:
	return 440.0 * pow(2.0, (m - 69.0) / 12.0)


## Scale degree (may be negative or above 7) -> MIDI note.
static func degree_midi(st: Dictionary, deg: int) -> int:
	var sc: Array = st["scale"]
	var octave := floori(deg / 7.0)
	return int(st["root"]) + octave * 12 + int(sc[posmod(deg, 7)])


static func render(id: String) -> AudioStreamWAV:
	var st := style(id)
	var beat := 60.0 / float(st["bpm"])
	var n := int(beat * 4 * BARS * RATE)
	var lead := PackedFloat32Array()
	lead.resize(n)
	var bed := PackedFloat32Array()
	bed.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(st["seed"]) * 7919
	var prog: Array = st["prog"]

	# melody: one phrase of 4 bars in eighth notes, played twice
	var phrase: Array = []  # [slot, degree, length in slots]
	var prev := 7
	for bar in 4:
		var chord: int = prog[bar]
		var slot := 0
		while slot < 8:
			var length := 2 if rng.randf() < 0.55 else 1
			if slot == 6 and bar % 2 == 1:
				length = 2
			if rng.randf() < 0.18 and slot != 0:
				slot += length  # a rest keeps it airy
				continue
			var deg: int
			if slot % 4 == 0:
				# strong beat: a chord tone near the previous note
				var options := [chord + 7, chord + 9, chord + 11, chord + 14]
				deg = options[0]
				for o: int in options:
					if absi(o - prev) < absi(deg - prev):
						deg = o
			else:
				deg = prev + [-2, -1, -1, 1, 1, 2][rng.randi() % 6]
			deg = clampi(deg, 5, 15)
			phrase.append([bar * 8 + slot, deg, length])
			prev = deg
			slot += length
	var eighth := beat * 0.5
	for rep in 2:
		for i in phrase.size():
			var p: Array = phrase[i]
			var deg: int = p[1]
			# the second time round, the last note comes home to the tonic
			if rep == 1 and i == phrase.size() - 1:
				deg = 7
			var start := int(((rep * 32 + int(p[0])) * eighth) * RATE)
			_note(lead, start, midi_hz(degree_midi(st, deg)), eighth * int(p[2]) * 1.6, 0.28, st["lead"])

	# bass on beats 1 and 3, a soft fifth on 2 and 4
	for bar in BARS:
		var chord: int = prog[bar % 4]
		for b in 4:
			var start := int(((bar * 4 + b) * beat) * RATE)
			var deg := chord if b % 2 == 0 else chord + 4
			_note(bed, start, midi_hz(degree_midi(st, deg) - 12), beat * 0.9, 0.22 if b % 2 == 0 else 0.12, "bass")
			match st["perc"]:
				"shaker":
					_noise(bed, start + int(beat * 0.5 * RATE), 0.05, 0.05)
				"boom":
					if b % 2 == 0:
						_kick(bed, start, 0.3)
				"tick":
					_note(bed, start + int(beat * 0.5 * RATE), midi_hz(96), 0.08, 0.035, "bell")

	var echo: float = st["echo"]
	if echo > 0.0:
		var d := int(beat * 0.75 * RATE)
		var wet := lead.duplicate()
		for i in n:
			lead[i] += wet[posmod(i - d, n)] * echo
	for i in n:
		bed[i] += lead[i]
	return to_wav(bed, true)


## Rising sparkle arpeggio for the moment a drawing comes alive.
static func jingle() -> AudioStreamWAV:
	var st := style("meadow")
	var n := int(1.8 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var degs := [7, 9, 11, 14]
	for i in degs.size():
		_note(buf, int(i * 0.11 * RATE), midi_hz(degree_midi(st, degs[i])), 0.6, 0.32, "bell")
	for deg: int in [14, 16, 18]:
		_note(buf, int(0.46 * RATE), midi_hz(degree_midi(st, deg)), 1.3, 0.16, "pad")
	for i in 6:
		_note(buf, int((0.5 + i * 0.12) * RATE), midi_hz(degree_midi(st, 21 + (i % 3) * 2)), 0.25, 0.08, "bell")
	return to_wav(buf, false)


static func _note(buf: PackedFloat32Array, start: int, hz: float, dur: float, amp: float, voice: String) -> void:
	var n := buf.size()
	var len_s := int(dur * RATE)
	var w := TAU * hz / RATE
	for i in len_s:
		var t := float(i) / RATE
		var x := float(i) / len_s
		var env: float
		var s: float
		match voice:
			"bell":
				env = minf(1.0, t * 300.0) * exp(-t * 6.0)
				s = sin(w * i) + 0.35 * sin(w * i * 2.76) * exp(-t * 10.0)
			"pluck":
				env = minf(1.0, t * 200.0) * exp(-t * 7.0)
				s = sin(w * i) + 0.3 * sin(w * i * 2.0) + 0.12 * sin(w * i * 3.0)
			"pad":
				env = minf(1.0, x * 4.0) * (1.0 - x)
				s = sin(w * i) + 0.2 * sin(w * i * 2.003)
			"bass":
				env = minf(1.0, t * 150.0) * exp(-t * 3.0)
				s = sin(w * i) + 0.15 * sin(w * i * 2.0)
			_:  # soft
				env = minf(1.0, t * 80.0) * exp(-t * 3.5)
				s = sin(w * i) + 0.25 * sin(w * i * 2.0)
		env *= minf(1.0, (1.0 - x) * 20.0)  # no click at the end
		var k := (start + i) % n
		buf[k] += s * env * amp


static func _noise(buf: PackedFloat32Array, start: int, dur: float, amp: float) -> void:
	var n := buf.size()
	var len_s := int(dur * RATE)
	for i in len_s:
		var x := float(i) / len_s
		buf[(start + i) % n] += randf_range(-1.0, 1.0) * amp * (1.0 - x) * minf(1.0, x * 30.0)


static func _kick(buf: PackedFloat32Array, start: int, amp: float) -> void:
	var n := buf.size()
	var len_s := int(0.18 * RATE)
	var phase := 0.0
	for i in len_s:
		var x := float(i) / len_s
		phase += TAU * lerpf(110.0, 45.0, x) / RATE
		buf[(start + i) % n] += sin(phase) * amp * pow(1.0 - x, 2.0)


## 16-bit mono at RATE, its loudest sample at `top` (every loop and the
## jingle at the same loudness; Sfx gives each sound its own).
static func to_wav(buf: PackedFloat32Array, loop: bool, top: float = 0.9) -> AudioStreamWAV:
	var peak := 0.001
	for v in buf:
		peak = maxf(peak, absf(v))
	var gain := top / peak
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i] * gain, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = buf.size()
	return wav
