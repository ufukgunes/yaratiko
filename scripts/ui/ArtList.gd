extends RefCounted
## Every picture the game can use (spec 10, see Art.gd), for the artist's
## list (tools/art_list.gd -> docs/sanat_listesi.csv) and the Art test.
## Loaded at run time only (it reads GameData), never named by the game.


## Every picture the game can use, in the order worth drawing them: Pıtpıt,
## the buttons, the worlds, the foods, each world's words, and last the
## extras (Pıtpıt's talking and blinking frames, moving backdrops). Each entry:
## file (under art/), group, size (the size to deliver, in pixels), what (in
## words), now (what is shown today) and optional (the game does fine
## without it even once the rest of its group has come).
## tools/art_list.gd writes it to docs/sanat_listesi.csv.
static func all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen := {}
	var add := func(file: String, group: String, size: String, what: String, now: String, optional: bool = false):
		if not seen.has(file):
			seen[file] = true
			out.append({"file": file, "group": group, "size": size, "what": what, "now": now, "optional": optional})
	for pose in PitPit.POSES:
		add.call("pitpit/%s.png" % pose, "Pıtpıt", "512×512", "Pıtpıt: %s" % pose, "kodla çizim")
	for emoji in Art.ICONS:
		add.call("icons/%s.png" % Art.ICONS[emoji], "Simge", "256×256", Art.ICONS[emoji], emoji)
	# the reward star of every game is the space world's word "star"
	add.call("words/star.png", "Simge", "256×256", "ödül yıldızı (Uzay'ın kelimesi de: %s)" % _both("star"), "⭐")
	for hid in GameData.habitat_ids():
		var hname := _both(str(GameData.habitat(hid).get("name_key", hid)))
		add.call("backgrounds/%s.png" % hid, "Dünya arka planı", "1920×1440", hname, "kodla çizim")
	for hid in GameData.habitat_ids():
		var h := GameData.habitat(hid)
		var foods: Array = h.get("foods", []).duplicate()
		if str(h.get("trial_food", "")) != "":
			foods.append(h["trial_food"])
		for key in foods:
			add.call("words/%s.png" % key, "Yemek: " + GameData.word(str(h.get("name_key", hid)), "tr"),
				"256×256", _both(key), GameData.word_icon(key))
	for hid in GameData.habitat_ids():
		var h := GameData.habitat(hid)
		for key in h.get("words", []):
			if GameData.WORD_ICONS.has(key):
				add.call("words/%s.png" % key, "Kelime: " + GameData.word(str(h.get("name_key", hid)), "tr"),
					"256×256", _both(key), GameData.word_icon(key))
	for key in GameData.WORD_ICONS:
		add.call("words/%s.png" % key, "Kelime: diğer", "256×256", _both(key), GameData.word_icon(key))
	# extras, after everything else: Pıtpıt talking and blinking, moving backdrops
	for pose in PitPit.POSES:
		add.call("pitpit/%s_talk.png" % pose, "Pıtpıt", "512×512", "Pıtpıt: %s, ağzı açık (konuşurken)" % pose, "kodla çizim", true)
		add.call("pitpit/%s_blink.png" % pose, "Pıtpıt", "512×512", "Pıtpıt: %s, gözleri kapalı (göz kırparken)" % pose, "kodla çizim", true)
	for hid in GameData.habitat_ids():
		add.call("backgrounds/%s_drift.png" % hid, "Dünya arka planı", "1920×1440",
			"%s: üstünden kayan saydam katman (bulut, yıldız, balık)" % _both(str(GameData.habitat(hid).get("name_key", hid))),
			"kodla çizim", true)
	return out


static func _both(key: String) -> String:
	return "%s / %s" % [GameData.word(key, "tr"), GameData.word(key, "en")]
