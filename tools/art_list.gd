extends SceneTree
## Writes docs/sanat_listesi.csv: every picture the game can use (ArtList.gd),
## with its file name, size and what it shows today, and whether it has come.
## Run: godot --headless --path . -s res://tools/art_list.gd
## The CSV is UTF-8 with a BOM so that Excel opens the Turkish letters right.

const OUT := "res://docs/sanat_listesi.csv"


func _initialize() -> void:
	await process_frame  # the autoloads are ready
	# loaded now, not named: a script run with -s is compiled before the
	# autoloads exist, and the list reads GameData
	var rows: Array[Dictionary] = load("res://scripts/ui/ArtList.gd").all()
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_buffer(PackedByteArray([0xEF, 0xBB, 0xBF]))
	f.store_csv_line(PackedStringArray(["No", "Grup", "Dosya", "Ölçü (px)", "Ne", "Şimdi", "İsteğe bağlı", "Geldi"]))
	var groups := {}
	var have := 0
	for i in rows.size():
		var r: Dictionary = rows[i]
		var came := FileAccess.file_exists(Art.root + r.file)
		have += int(came)
		var g: String = str(r.group).get_slice(":", 0)
		groups[g] = int(groups.get(g, 0)) + 1
		f.store_csv_line(PackedStringArray([str(i + 1), r.group, "art/" + r.file, r.size, r.what, r.now,
			"evet" if r.optional else "", "var" if came else ""]))
	f.close()
	print("pictures: %d %s, here: %d" % [rows.size(), groups, have])
	print("wrote ", OUT)
	quit()
