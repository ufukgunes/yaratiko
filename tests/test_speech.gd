extends SceneTree
## Which speech voice is picked: the language's preferred accent, a voice on
## the device before one that needs the internet, nothing when none fits.
## Words are not cut off by Pıtpıt, nor mixed into its sentences in the
## bilingual mode. Also the creatures' voices and the music, synthesized or
## recorded.
## Run: godot --headless --path . -s res://tests/test_speech.gd -- --test

const ScriptErrors := preload("res://tests/ScriptErrors.gd")

var failures := 0
var script_errors := ScriptErrors.new()


func check(cond: bool, msg: String) -> void:
	print("  %s %s" % ["ok  " if cond else "FAIL", msg])
	if not cond:
		failures += 1


## A hungry creature's tummy rumble (spec 3.2): heard (not silent, not
## clipped), about a second, and low: a growl, not one more chirp.
func _check_rumble() -> void:
	var voice: Node = load("res://scripts/creature/CreatureVoice.gd").new()
	voice.pitch = 1.0
	var rumble := _samples(voice._make("rumble"))
	var hello := _samples(voice._make("hello"))   # (the same every time: no random syllables)
	var peak := 0.0
	for s in rumble:
		peak = maxf(peak, absf(s))
	var secs := rumble.size() / 22050.0
	check(secs > 0.8 and secs < 1.4, "a rumble lasts about a second (%.2f s)" % secs)
	check(peak > 0.2 and peak < 0.99, "a rumble is heard and not clipped (peak %.2f)" % peak)
	var hr := _pitch_hz(rumble)
	var hh := _pitch_hz(hello)
	check(hr < 200.0 and hr < hh * 0.7, "a rumble is low, lower than its hello (%d Hz vs %d Hz)" % [hr, hh])
	voice.pitch = 0.75   # fully grown, a low voice: a lower rumble
	check(_pitch_hz(_samples(voice._make("rumble"))) < hr, "a grown-up's rumble is lower")
	voice.free()


## Recorded creature sounds (spec 6.5): with syllables recorded, a babble is
## strung from them at the creature's own pitch and a hello rises; a sound
## recorded whole is played as it is; the rest stays synthesized.
func _check_recorded_voice() -> void:
	var cv: GDScript = load("res://scripts/creature/CreatureVoice.gd")
	var voice: Node = cv.new()
	voice.pitch = 0.8
	root.add_child(voice)
	await process_frame   # (its player is made when it is ready, the settings are read)
	var settings := root.get_node("Settings")
	var sound_was: bool = settings.sound
	settings.sound = true
	voice.play("babble")
	check(voice._player.stream != null and voice._player.stream == voice._cache.get("babble") and voice._queue.is_empty(),
		"nothing recorded: the babble is synthesized")
	var dir := "user://test_data/creature_voice/"
	DirAccess.make_dir_recursive_absolute(dir + "syllables")
	_tone(330.0, 0.2).save_to_wav(dir + "syllables/ba.wav")
	_tone(440.0, 0.2).save_to_wav(dir + "syllables/zi.wav")
	_tone(520.0, 0.4).save_to_wav(dir + "giggle.wav")
	cv.clip_root = dir
	cv.forget_clips()
	voice.play("babble")
	var syl: Array = cv.syllables()
	check(syl.size() == 2 and voice._player.stream in syl and voice._queue.size() >= 1 and voice._queue.size() <= 3,
		"babble: recorded syllables, 2 to 4 of them (%d more to come)" % voice._queue.size())
	check(voice._player.pitch_scale > 0.8 * 0.9 and voice._player.pitch_scale < 0.8 * 1.1,
		"at the creature's own pitch (%.2f for a 0.80 voice)" % voice._player.pitch_scale)
	voice.play("hello")
	var first: float = voice._player.pitch_scale
	voice._next_syllable()   # (as when the first one has been said)
	check(voice._queue.is_empty() and voice._player.pitch_scale > first * 1.1, "hello: two syllables, the second higher (%.2f -> %.2f)" % [
		first, voice._player.pitch_scale])
	voice.play("giggle")
	check(voice._player.stream == cv.clip("giggle") and voice._queue.is_empty(), "a giggle recorded whole: that recording")
	voice.play("yuck")
	check(voice._player.stream == voice._cache.get("yuck"), "a sound not recorded: still synthesized")
	voice._player.stop()
	voice.free()
	await create_timer(0.3).timeout   # the audio server lets go of what was playing
	settings.sound = sound_was
	cv.clip_root = "res://audio/creature/"
	cv.forget_clips()
	for f in ["syllables/ba.wav", "syllables/zi.wav", "giggle.wav"]:
		DirAccess.remove_absolute(dir + f)


## Recorded creature sounds already there have names the game knows (a
## phone tells Ba.ogg from ba.ogg, Windows does not).
func _check_creature_clip_names() -> void:
	var cv: GDScript = load("res://scripts/creature/CreatureVoice.gd")
	var bad: Array = []
	var n := 0
	for sub in ["", "syllables/"]:
		var d := DirAccess.open("res://audio/creature/" + sub)
		if d == null:
			continue
		for f in d.get_files():
			if f.ends_with(".import"):
				continue
			n += 1
			var name := f.get_basename()
			var ok: bool = f.get_extension() in ["ogg", "wav"] and (name in cv.SYLLABLES if sub != "" else name in cv.KINDS)
			if not ok:
				bad.append(sub + f)
	check(bad.is_empty(), "recorded creature sounds have known names (%d here%s)" % [n, "" if bad.is_empty() else ", unknown: %s" % [bad]])


## Recorded music (spec 10): a habitat's recorded loop plays and loops, the
## recorded jingle plays once, a habitat with nothing recorded is still
## synthesized. The jingle ending never loses a change of loop, nor brings
## back music that was stopped.
func _check_recorded_music() -> void:
	var music := root.get_node("Music")
	var ms: GDScript = music.get_script()
	var settings := root.get_node("Settings")
	var was := [settings.sound, settings.music]
	settings.sound = true
	settings.music = true
	var dir := "user://test_data/music/"
	DirAccess.make_dir_recursive_absolute(dir)
	_tone(262.0, 0.5).save_to_wav(dir + "space.wav")
	_tone(523.0, 0.3).save_to_wav(dir + "jingle.wav")
	ms.clip_root = dir
	music.play_habitat("space")
	var loop: AudioStream = music._player.stream
	check(loop is AudioStreamWAV and loop.loop_mode == AudioStreamWAV.LOOP_FORWARD and loop.loop_end == 11025 and music._player.playing,
		"a recorded loop plays at once, from end to end and round again")
	await create_timer(ms.FADE + 0.1).timeout   # (faded in)
	for prop in ["music", "sound"]:   # a grown-up taps 🎵 (or 🔊) twice, quickly
		settings.set(prop, false)
		settings.changed.emit()
		await process_frame
		settings.set(prop, true)
		settings.changed.emit()
		await create_timer(ms.FADE + 0.2).timeout   # longer than any fade
		check(music._player.playing and music._player.stream == loop and music._player.volume_db > ms.VOLUME_DB - 1.0,
			"%s turned off and straight back on: the loop plays on (%.0f dB)" % [prop, music._player.volume_db])
	music.play_jingle()
	var jingle: AudioStream = music._jingle.stream
	check(jingle is AudioStreamWAV and jingle.loop_mode == AudioStreamWAV.LOOP_DISABLED and absf(jingle.get_length() - 0.3) < 0.01,
		"the recorded jingle, once")
	music.play_habitat("meadow")   # nothing recorded: synthesized off the main thread
	var t := 0.0
	while music._thread != null and t < 30.0:
		await process_frame
		t += root.get_process_delta_time()
	# the old loop is fading out now, and the jingle ends: the fade is cut short
	music._jingle.stop()
	music._jingle.finished.emit()
	var synth: AudioStream = music._player.stream
	check(synth != loop and synth == music._cache.get("meadow") and synth is AudioStreamWAV and synth.get_length() > 5.0,
		"a habitat with nothing recorded: its synthesized loop (%.1f s), even as the jingle ends" % (synth.get_length() if synth else 0.0))
	music.play_jingle()
	music.stop()
	music._jingle.stop()
	music._jingle.finished.emit()   # the jingle ends while the music fades out
	await create_timer(1.2).timeout
	check(not music._player.playing, "stopped music stays stopped when the jingle ends meanwhile")
	await create_timer(0.3).timeout   # the audio server lets go of what was playing
	music._cache.erase("space")
	music._cache.erase("_jingle")
	ms.clip_root = "res://audio/music/"
	settings.sound = was[0]
	settings.music = was[1]
	for f in ["space.wav", "jingle.wav"]:
		DirAccess.remove_absolute(dir + f)


## Recorded music already there has names the game knows.
func _check_music_names() -> void:
	var known: Array = load("res://scripts/audio/MusicSynth.gd").STYLES.keys() + ["jingle"]
	var bad: Array = []
	var n := 0
	var d := DirAccess.open("res://audio/music/")
	if d:
		for f in d.get_files():
			if f.ends_with(".import"):
				continue
			n += 1
			if not (f.get_extension() in ["ogg", "wav"] and f.get_basename() in known):
				bad.append(f)
	check(bad.is_empty(), "recorded music has known names (%d here%s)" % [n, "" if bad.is_empty() else ", unknown: %s" % [bad]])


## The little sounds (Sfx.gd): each is heard, short and not loud; played
## only while the sound is on; a round button taps when pressed; a
## recording takes its sound's place; recordings there have known names.
func _check_sfx() -> void:
	var sfx := root.get_node("Sfx")
	var settings := root.get_node("Settings")
	var was: bool = settings.sound
	for n in sfx.NAMES:
		var w: AudioStreamWAV = sfx.make(n)
		var s := _samples(w) if w else PackedFloat32Array()
		var peak := 0.0
		for v in s:
			peak = maxf(peak, absf(v))
		var secs := s.size() / 22050.0
		check(secs > 0.03 and secs < 0.8 and peak > 0.3 and peak < 0.75, "%s: heard, short, not loud (%.2f s, peak %.2f)" % [n, secs, peak])
	settings.sound = false
	check(sfx.play("tap") == null, "sound off: not a tap")
	settings.sound = true
	var p: AudioStreamPlayer = sfx.play("pop")
	check(p != null and p.playing and p.stream == sfx.stream("pop"), "sound on: the pop plays")
	var b := UiKit.round_button("🏠")
	root.add_child(b)
	b.button_down.emit()
	check(sfx._players.any(func(q): return q.playing and q.stream == sfx.stream("tap")), "a round button taps when pressed")
	b.free()
	var dir := "user://test_data/sfx/"
	DirAccess.make_dir_recursive_absolute(dir)
	_tone(700.0, 0.1).save_to_wav(dir + "star.wav")
	var script: GDScript = sfx.get_script()
	script.clip_root = dir
	sfx.forget()
	var star: AudioStream = sfx.stream("star")
	check(star is AudioStreamWAV and absf(star.get_length() - 0.1) < 0.01, "a recorded star takes the synth's place")
	check(sfx.stream("nope") == null and sfx.play("nope") == null, "an unknown sound: nothing")
	for q in sfx._players:
		q.stop()
	await create_timer(0.3).timeout   # the audio server lets go of what was playing
	script.clip_root = "res://audio/sfx/"
	sfx.forget()
	settings.sound = was
	DirAccess.remove_absolute(dir + "star.wav")
	var bad: Array = []
	var d := DirAccess.open("res://audio/sfx/")
	if d:
		for f in d.get_files():
			if not f.ends_with(".import") and not (f.get_extension() in ["ogg", "wav"] and f.get_basename() in sfx.NAMES):
				bad.append(f)
	check(bad.is_empty(), "recorded little sounds have known names%s" % ("" if bad.is_empty() else ", unknown: %s" % [bad]))


## A plain tone as a recorded clip would come.
func _tone(hz: float, secs: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(int(secs * 22050) * 2)
	for i in data.size() / 2:
		data.encode_s16(i * 2, int(sin(TAU * hz * i / 22050.0) * 12000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.data = data
	return wav


func _samples(wav: AudioStreamWAV) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in range(0, wav.data.size(), 2):
		out.append(wav.data.decode_s16(i) / 32768.0)
	return out


## The fundamental of the loudest stretch, by autocorrelation (60 to 600 Hz).
func _pitch_hz(s: PackedFloat32Array) -> float:
	var n := 1024
	var at := 0
	var most := -1.0
	for a in range(0, s.size() - n - 368, 256):
		var e := 0.0
		for i in range(a, a + n, 4):
			e += s[i] * s[i]
		if e > most:
			most = e
			at = a
	var lag := 36
	var best := -INF
	for l in range(36, 368):
		var r := 0.0
		for i in range(at, at + n):
			r += s[i] * s[i + l]
		if r > best:
			best = r
			lag = l
	return 22050.0 / lag


## A word and one of Pıtpıt's lines started in the same frame: Pıtpıt speaks
## a frame later (PitPit.say) and would cut the word off, so there Pıtpıt
## waits for it (interrupt = false), as the nest's food lines do. And a word
## put into Pıtpıt's sentence is in the sentence's language: the bilingual
## "Orange! Turuncu!" stands on its own, not inside a Turkish sentence.
func _check_words_with_pitpit() -> void:
	var cut: Array = []
	var mixed: Array = []
	var one_arg := RegEx.create_from_string("GameData\\.word\\([^(),]*\\)")
	var waits := RegEx.create_from_string(",\\s*false\\)\\s*(#.*)?$")
	var func_re := RegEx.create_from_string("^func (\\w+)\\(")
	for path in _scripts("res://scripts"):
		var lines := FileAccess.get_file_as_string(path).split("\n")
		# a word is said by Speech.say_key, or by a function of this script
		# that calls it (the nest's _show_word)
		var sayers: Array = ["Speech.say_key("]
		var current := ""
		for l in lines:
			var m := func_re.search(l)
			if m != null:
				current = m.get_string(1)
			elif current != "" and "Speech.say_key(" in l and not ("%s(" % current) in sayers:
				sayers.append("%s(" % current)
		for i in lines.size():
			if "_pit.say(" in lines[i] and one_arg.search(lines[i]) != null:
				mixed.append("%s:%d" % [path.get_file(), i + 1])
			if lines[i].begins_with("func ") or not sayers.any(func(s: String) -> bool: return s in lines[i]):
				continue
			for j in range(maxi(0, i - 3), mini(lines.size(), i + 4)):
				if j == i or not "_pit.say(" in lines[j] or waits.search(lines[j].strip_edges()) != null:
					continue
				var between := Array(lines.slice(mini(i, j), maxi(i, j) + 1))
				if not between.any(func(l: String) -> bool: return "await" in l):
					cut.append("%s:%d" % [path.get_file(), j + 1])
	check(cut.is_empty(), "a word said as Pıtpıt starts a line is heard whole: Pıtpıt waits for it%s"
		% ("" if cut.is_empty() else " (not at %s)" % ", ".join(cut)))
	check(mixed.is_empty(), "a word in Pıtpıt's sentence is in the sentence's language%s"
		% ("" if mixed.is_empty() else " (not at %s)" % ", ".join(mixed)))


## A word called out on screen ends with one "!" in every language mode
## (bilingual: "Under! Altında!", not "Under! Altında!!").
func _check_word_call() -> void:
	await process_frame   # (GameData reads its words then)
	var gd := root.get_node("GameData")
	var settings := root.get_node("Settings")
	var w: Dictionary = gd.words["under"]
	var was: String = settings.language_mode
	var got := {}
	for mode in ["tr", "en", "bi"]:
		settings.language_mode = mode
		got[mode] = gd.word_call("under") if gd.has_method("word_call") else ""
	settings.language_mode = was
	check(got == {"tr": w["tr"] + "!", "en": w["en"] + "!", "bi": "%s! %s!" % [w["en"], w["tr"]]},
		"a word called out: one \"!\" in each language mode (%s)" % [got])


func _scripts(dir: String) -> Array:
	var out: Array = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out


func _initialize() -> void:  # (after the autoloads, which Speech.gd uses)
	OS.add_logger(script_errors)
	var speech: GDScript = load("res://scripts/autoload/Speech.gd")
	# shaped like DisplayServer.tts_get_voices() on Android and Windows
	var voices := [
		{"id": "en-in-x-ene-local", "name": "en-in-x-ene-local", "language": "en_IN"},
		{"id": "en-us-x-iol-network", "name": "en-us-x-iol-network", "language": "en_US"},
		{"id": "en-us-x-sfg-local", "name": "en-us-x-sfg-local", "language": "en_US"},
		{"id": "tr-tr-x-cfs-network", "name": "tr-tr-x-cfs-network", "language": "tr_TR"},
		{"id": "tr-tr-x-efu-local", "name": "tr-tr-x-efu-local", "language": "tr_TR"},
		{"id": "HKEY_LOCAL_MACHINE\\SOFTWARE\\Microsoft\\Speech\\Voices\\Tokens\\TTS_MS_DE-DE", "name": "Microsoft Hedda", "language": "de_DE"},
	]
	check(speech.pick_voice(voices, "en") == "en-us-x-sfg-local", "English: a US voice on the device")
	check(speech.pick_voice(voices, "tr") == "tr-tr-x-efu-local", "Turkish: the voice on the device, not the network one")
	check(speech.pick_voice([voices[3]], "tr") == "tr-tr-x-cfs-network", "a network voice when it is the only one")
	check(speech.pick_voice([voices[0]], "en") == "en-in-x-ene-local", "any accent when there is no preferred one")
	check(speech.pick_voice(voices, "fr") == "", "no voice for the language")
	check(speech.pick_voice([], "tr") == "", "no voices at all (engine still starting)")
	check(speech.pick_voice([{"id": "x"}, "junk", {"language": "tr_TR", "id": "t"}], "tr") == "t", "odd entries are skipped")
	# a creature's word pitch (spec 6.5): its own voice, only a little
	check(is_equal_approx(speech.word_pitch(1.0), 1.0), "an average voice says words as recorded")
	var lo: float = speech.word_pitch(0.85 * 0.8)   # lowest voice, fully grown
	var hi: float = speech.word_pitch(1.35)         # highest baby voice
	check(lo >= 0.94 and lo < 1.0 and hi <= 1.1 and hi > 1.0, "lowest and highest voices bend a word only a little (%.3f, %.3f)" % [lo, hi])
	check(speech.word_pitch(0.9) < speech.word_pitch(1.0) and speech.word_pitch(1.2) > speech.word_pitch(1.0), "lower voice, lower word")
	check(speech.word_pitch(-5.0) >= 0.94 and speech.word_pitch(50.0) <= 1.1, "odd pitches stay in range")
	_check_words_with_pitpit()
	await _check_word_call()
	_check_rumble()
	await _check_recorded_voice()
	_check_creature_clip_names()
	await _check_recorded_music()
	_check_music_names()
	await _check_sfx()
	failures += script_errors.report()
	print("SPEECH RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)
