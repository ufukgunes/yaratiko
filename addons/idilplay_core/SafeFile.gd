class_name SafeFile
## idilplay_core · SafeFile — small save files that a crash, a killed app or a
## flat battery cannot leave half-written: the text goes to "<file>.tmp" first
## and then replaces the old file in one rename. A write cut short leaves the
## old file whole (and a stray .tmp, read only when the file itself is gone,
## and overwritten by the next save). A full disk cannot either: the .tmp
## must hold every byte before it replaces anything.

## Tests only: every write stops after this many bytes, as on a full disk
## (-1: off).
static var full_disk_after := -1


static func write_text(path: String, text: String) -> bool:
	return write_bytes(path, text.to_utf8_buffer())


static func write_json(path: String, data: Variant, indent: String = "") -> bool:
	return write_text(path, JSON.stringify(data, indent))


## A picture, the same way.
static func write_png(path: String, img: Image) -> bool:
	var bytes := img.save_png_to_buffer()
	if bytes.is_empty():
		push_error("SafeFile: cannot make a PNG for %s" % path)
		return false
	return write_bytes(path, bytes)


static func write_bytes(path: String, bytes: PackedByteArray) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("SafeFile: cannot write %s (%s)" % [tmp, error_string(FileAccess.get_open_error())])
		return false
	f.store_buffer(bytes if full_disk_after < 0 else bytes.slice(0, full_disk_after))
	f.close()
	# A full disk can fail without a word while the file closes (the last
	# buffered part is lost): count what actually landed.
	var landed := _length(tmp)
	if landed != bytes.size():
		push_error("SafeFile: %s holds %d of %d bytes (disk full?): the old file stays" % [tmp, landed, bytes.size()])
		DirAccess.remove_absolute(tmp)
		return false
	return _put_in_place(tmp, path)


static func _length(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_length() if f else -1


static func _put_in_place(tmp: String, path: String) -> bool:
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK:
		push_error("SafeFile: cannot replace %s (%s)" % [path, error_string(err)])
		return false
	return true


## Deletes a save file, and the .tmp of a write that was cut short (which
## read_json would otherwise take for the file).
static func remove(path: String) -> void:
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path + ".tmp")


## The JSON in a file, or null when it is missing or broken. Quietly: the
## caller falls back to its defaults.
static func read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		# Windows puts the new file in place in two steps (delete the old one,
		# then move): a cut between them leaves only the finished .tmp
		return _parse(path + ".tmp")
	return _parse(path)


static func _parse(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return null
	return json.data
