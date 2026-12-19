extends SceneTree
## Every translation key the app uses has a Turkish and an English line in
## data/translations.csv. A missing one shows its raw key to a child, and the
## speech voice reads it out. Checks keys written in the code, keys built from
## the data (parts, worlds, games, brushes) and keys named in the data files.
## Run: godot --headless --path . -s res://tests/test_keys.gd -- --test

const ScriptErrors := preload("res://tests/ScriptErrors.gd")

var keys := {}      # key -> true when both languages have text
var tr_text := {}   # key -> its Turkish line
var used := {}      # key -> where it was seen
var script_errors := ScriptErrors.new()


func _initialize() -> void:
	OS.add_logger(script_errors)
	await process_frame  # GameData has loaded the data files
	var gd: Node = root.get_node("GameData")
	_load_csv()
	_scan("res://scripts")
	_scan("res://addons")
	# built from data
	for sid in gd.skeletons:
		var s: Dictionary = gd.skeletons[sid]
		_use(str(s.get("name_key", "")), "skeletons.json " + sid)
		for kind in s.get("parts", []):
			_use("PART_" + kind, "parts of " + sid)
			_use("PIT_DRAW_" + kind, "parts of " + sid)
	_use("PIT_DRAW_body_blob", "DrawStudio")
	for hid in gd.habitats:
		var h: Dictionary = gd.habitats[hid]
		var at: String = "habitats.json " + hid
		_use(str(h.get("name_key", "")), at)
		if h.has("feature_key"):
			_use(str(h["feature_key"]), at)
		if h.has("learn_key"):
			_use(str(h["learn_key"]), at)
		for w in h.get("foods", []) + h.get("words", []):
			_use(str(w), at)
		if h.has("trial_food"):
			_use(str(h["trial_food"]), at)
		_use("STORY_AT_" + hid, "StoryBook")
		if hid != "meadow":
			_use("PIT_WELCOME_" + hid.to_upper(), "Home")
	for b in gd.all_special_brushes():
		_use("BRUSH_" + b, "ParentStore")
	for a in gd.other_apps.values():
		_use(str(a.get("desc_key", "")), "other_apps.json")
	for w in gd.WORD_ICONS.keys() + gd.COLOR_WORDS.keys() + gd.NUMBER_WORDS:
		_use(str(w), "GameData word lists")
	_use("GAME_none", "ParentZone")
	# the parent gate asks its sum with the numbers' names
	var gate: Dictionary = load("res://addons/idilplay_core/ParentGate.gd").get_script_constant_map()
	for n in range(int(gate["LOW"]), int(gate["HIGH"]) + 1):
		_use("NUM_%d" % n, "ParentGate")
	for k in used.keys():
		if k.begins_with("COUNT_") and not k.ends_with("_ONE"):
			_use(k + "_ONE", "UiKit.count (1 of %s)" % k)

	var missing: Array = []
	for k in used:
		if not keys.has(k):
			missing.append("%s  (%s)" % [k, used[k]])
		elif not keys[k]:
			missing.append("%s  (one language is empty; %s)" % [k, used[k]])
	# a count reads right in both languages: "1 word", "3 words", "1 kelime"
	TranslationServer.set_locale("en")
	var en: Array = [UiKit.count("COUNT_WORDS", 1), UiKit.count("COUNT_WORDS", 3), UiKit.count("COUNT_NEW_CREATURES", 0)]
	TranslationServer.set_locale("tr")
	var tr_: Array = [UiKit.count("COUNT_WORDS", 1), UiKit.count("COUNT_WORDS", 3)]
	if en != ["1 word", "3 words", "0 new creatures"] or tr_ != ["1 kelime", "3 kelime"]:
		missing.append("UiKit.count gives %s / %s" % [en, tr_])
	# a pack's page tells the parent what it teaches (spec 5.3)
	for hid in gd.habitats:
		if str(gd.habitats[hid].get("product", "")) != "" and not gd.habitats[hid].has("learn_key"):
			missing.append("learn_key  (habitats.json %s: a paid world without its learning goals)" % hid)
	# healthy / sweet foods (spec 3.2): real foods of some world, never both
	var all_foods := {}
	for hid in gd.habitats:
		for f in gd.habitats[hid].get("foods", []):
			all_foods[f] = true
	for f in gd.HEALTHY_FOODS + gd.SWEET_FOODS:
		if not all_foods.has(f):
			missing.append("%s  (a healthy/sweet food that no world has)" % f)
	for f in gd.HEALTHY_FOODS:
		if f in gd.SWEET_FOODS:
			missing.append("%s  (both healthy and sweet)" % f)
	# the free balloon game asks for the meadow's colours, each with its dot
	# on the count: a pack's colour words are its own (Candy Town's cake game)
	var balloons: GDScript = load("res://scripts/minigames/Balloons.gd")
	var meadow_colors: Array = gd.habitats["meadow"].get("words", []).filter(func(w): return gd.COLOR_WORDS.has(w))
	var asked: Array = balloons.get_script_constant_map().get("DOTS", {}).keys()
	asked.sort()
	meadow_colors.sort()
	if asked != meadow_colors:
		missing.append("Balloons.DOTS  (the balloon game asks for %s; the meadow's colours are %s)" % [asked, meadow_colors])
	missing.append_array(_check_clips())
	missing.append_array(_check_voice_list())
	missing.sort()
	for m in missing:
		print("  MISSING ", m)
	print("KEYS: %d used, %d in translations.csv" % [used.size(), keys.size()])
	var errs := script_errors.report()
	print("KEYS RESULT: %s (%d missing)" % ["OK" if missing.is_empty() and errs == 0 else "FAILED", missing.size()])
	quit(1 if not missing.is_empty() or errs > 0 else 0)


## Recorded voice clips (Speech.gd plays res://audio/voice/<tr|en>/<key>.ogg):
## a misnamed file ("apple.wav", "Apple.ogg", "pit_hello.ogg", a "turkce"
## folder) is never played and the speech voice reads the line instead,
## silently. The recording list: tools/voice_list.py.
func _check_clips() -> Array:
	var bad: Array = []
	var root_dir := DirAccess.open("res://audio/voice")
	if root_dir == null:
		return bad
	for f in root_dir.get_files():
		bad.append("audio/voice/%s  (a clip goes in tr/ or en/)" % f)
	for lang in root_dir.get_directories():
		if lang not in ["tr", "en"]:
			bad.append("audio/voice/%s/  (only tr/ and en/ are played)" % lang)
			continue
		var n := 0
		for f in DirAccess.get_files_at("res://audio/voice/" + lang):
			if f.ends_with(".import"):
				continue
			var at := "audio/voice/%s/%s" % [lang, f]
			if f.get_extension() != "ogg":
				bad.append("%s  (only .ogg clips are played)" % at)
			elif not keys.has(f.get_basename()):
				bad.append("%s  (no such key in translations.csv; names are case-sensitive)" % at)
			else:
				n += 1
		print("VOICE CLIPS %s: %d" % [lang, n])
	return bad


## The voice actor's list (docs/ses_kayit_listesi.csv, from tools/voice_list.py)
## has every Pıtpıt line that can be recorded (one without a %s / %d in it), and
## no line that is gone: a line added later is otherwise never recorded.
func _check_voice_list() -> Array:
	var bad: Array = []
	var f := FileAccess.open("res://docs/ses_kayit_listesi.csv", FileAccess.READ)
	if f == null:
		return ["docs/ses_kayit_listesi.csv  (run: python tools/voice_list.py)"]
	var listed := {}
	f.get_csv_line()
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() > 2 and row[2] != "":
			listed[row[2]] = true
	for k in tr_text:
		if str(k).begins_with("PIT_") and not "%" in str(tr_text[k]) and not listed.has(k):
			bad.append("%s  (not in the recording list: python tools/voice_list.py)" % k)
	for k in listed:
		if not keys.has(k) and not root.get_node("GameData").words.has(k):
			bad.append("%s  (in the recording list, gone from the game: python tools/voice_list.py)" % k)
	print("VOICE LIST: %d lines" % listed.size())
	return bad


func _use(key: String, where: String) -> void:
	if key != "" and not used.has(key):
		used[key] = where


func _load_csv() -> void:
	var f := FileAccess.open("res://data/translations.csv", FileAccess.READ)
	var header := f.get_csv_line()
	var i_tr := header.find("tr")
	var i_en := header.find("en")
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() > maxi(i_tr, i_en) and row[0] != "":
			keys[row[0]] = row[i_tr].strip_edges() != "" and row[i_en].strip_edges() != ""
			tr_text[row[0]] = row[i_tr]


## Keys in the code: "UPPER_CASE" literals (a literal ending in "_" is a prefix,
## checked from the data above), lower-case word keys given to tr() and
## say_key(), and the games named in Journal.log_game().
func _scan(dir_path: String) -> void:
	var upper := RegEx.create_from_string("\"([A-Z][A-Z0-9]*_[A-Za-z0-9_]*[A-Za-z0-9])\"")
	var word := RegEx.create_from_string("\\b(?:tr|say_key)\\(\"([a-z][a-z0-9_]*)\"")
	var game := RegEx.create_from_string("log_game\\(([^)]*)\\)")
	var quoted := RegEx.create_from_string("\"([a-z_]+)\"")
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_scan(dir_path.path_join(sub))
	for file in dir.get_files():
		if not file.ends_with(".gd"):
			continue
		var path := dir_path.path_join(file)
		var lines := FileAccess.get_file_as_string(path).split("\n")
		for n in lines.size():
			var line := lines[n]
			var at := "%s:%d" % [path.get_file(), n + 1]
			for m in upper.search_all(line):
				_use(m.get_string(1), at)
			for m in word.search_all(line):
				_use(m.get_string(1), at)
			for m in game.search_all(line):
				for q in quoted.search_all(m.get_string(1)):
					_use("GAME_" + q.get_string(1), at)
