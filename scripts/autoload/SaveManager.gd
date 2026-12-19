extends Node
## Creature persistence: one JSON file per creature (spec 9.3) + PNG texture cache.
## Everything stays on the device (user://).

## Child profiles (spec 11 "çoklu çocuk profili"): each child has their own
## creatures, nest, stars and journal. The first profile ("p0") lives at the
## root, exactly where a single-child install keeps its data, so nothing moves.
## Settings and purchases stay shared by the whole device; the firsts (the
## egg, the guided first drawing, the first meal) and the world the nest is
## in are each child's own (Settings.load_child).

signal profile_changed
## A child's profile and everything in it are gone (remove_profile); a new
## child may get the same id later.
signal profile_removed(id: String)

const PROFILE_ICONS := ["🦊", "🐼", "🐸", "🐯", "🐰", "🐻", "🐨", "🦁"]
const MAX_PROFILES := 6
## Raised when the cached part pictures change: older ones are dropped and
## drawn again from their strokes. 2: transparent edges already coloured.
## 3: premultiplied (the shader divides by alpha; a picture from version 2
## would get a light fringe).
const CACHE_VERSION := "3"
## Part pictures read in this session stay in memory up to this size, so a
## return to the nest does not decode every PNG again. A bigger nest keeps
## its first creatures here and reads the rest from disk.
const MEM_CACHE_BYTES := 32 * 1024 * 1024

## `-- --test` on the command line keeps test runs out of the real save data.
var BASE := "user://test_data" if "--test" in OS.get_cmdline_user_args() else "user://"
var ROOT := BASE
var CREATURE_DIR := ROOT.path_join("creatures")
var CACHE_DIR := ROOT.path_join("cache")
var profiles: Array = [{"id": "p0", "icon": PROFILE_ICONS[0]}]
var current_profile := "p0"
var _mem := {}  # cache file path -> Image (shared: callers only read it)
var _mem_bytes := 0
## Needs a creature's file does not hold yet (id -> needs). Leaving the nest
## hands them over instead of writing every creature's file again: a crowd
## of files, each holding its drawing, stalled the game for a second. A
## creature read back gets them; they are written with its next save, and
## all of them when the app goes to the background or closes, or another
## child takes over.
var _needs := {}


func _ready() -> void:
	_load_profiles()
	_apply_root()
	Settings.load_child()   # (Settings is ready before the children are known)
	reload_draft()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		flush_needs()


func _apply_root() -> void:
	ROOT = profile_root(current_profile)
	CREATURE_DIR = ROOT.path_join("creatures")
	CACHE_DIR = ROOT.path_join("cache")
	DirAccess.make_dir_recursive_absolute(CREATURE_DIR)
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	_mem.clear()
	_mem_bytes = 0
	_check_cache_version()


func _check_cache_version() -> void:
	var mark := CACHE_DIR.path_join("version")
	if FileAccess.file_exists(mark) and FileAccess.get_file_as_string(mark).strip_edges() == CACHE_VERSION:
		return
	for f in DirAccess.get_files_at(CACHE_DIR):
		DirAccess.remove_absolute(CACHE_DIR.path_join(f))
	SafeFile.write_text(mark, CACHE_VERSION)


func profile_root(id: String) -> String:
	return BASE if id == "p0" else BASE.path_join("profiles").path_join(id)


func _load_profiles() -> void:
	var d: Variant = SafeFile.read_json(BASE.path_join("profiles.json"))
	var listed: Array = []
	if d is Dictionary and d.get("profiles") is Array:
		for p in d["profiles"]:
			if p is Dictionary and str(p.get("id", "")) != "":
				listed.append(p)
	if listed.is_empty():
		_find_profiles()
		return
	profiles = listed
	current_profile = str(d.get("current", "p0"))
	if profile(current_profile).is_empty():
		current_profile = profiles[0]["id"]


## The list is gone or broken, but the children's folders are still there:
## bring them back (with fresh icons) instead of hiding their creatures, and
## so that a new child never moves into an old child's folder.
func _find_profiles() -> void:
	var dir := BASE.path_join("profiles")
	if not DirAccess.dir_exists_absolute(dir):
		return  # (a first launch: there is nobody to find)
	var ids: Array = []
	for f in DirAccess.get_directories_at(dir):
		if f.begins_with("p") and f.substr(1).is_valid_int() and f != "p0":
			ids.append(f)
	if ids.is_empty():
		return
	ids.sort_custom(func(a, b): return int(a.substr(1)) < int(b.substr(1)))
	for id in ids.slice(0, MAX_PROFILES - profiles.size()):
		profiles.append({"id": id, "icon": PROFILE_ICONS[profiles.size() % PROFILE_ICONS.size()]})
	_save_profiles()


func _save_profiles() -> void:
	# (written safely: a broken list would hide every other child's data)
	SafeFile.write_json(BASE.path_join("profiles.json"), {"profiles": profiles, "current": current_profile}, "\t")


func profile(id: String) -> Dictionary:
	for p in profiles:
		if p.get("id", "") == id:
			return p
	return {}


func profile_icon(id: String = "") -> String:
	return str(profile(current_profile if id == "" else id).get("icon", "🙂"))


## A new child: the next free animal icon. Returns "" when full.
func add_profile() -> String:
	if profiles.size() >= MAX_PROFILES:
		return ""
	var used := profiles.map(func(p): return p.get("icon", ""))
	var icon: String = PROFILE_ICONS[0]
	for ic in PROFILE_ICONS:
		if not used.has(ic):
			icon = ic
			break
	var n := 1
	while not profile("p%d" % n).is_empty():
		n += 1
	var id := "p%d" % n
	# a folder left by a removed child (a file that could not be deleted
	# then): the new child starts clean, never among the old one's things
	_remove_tree(profile_root(id))
	profiles.append({"id": id, "icon": icon})
	_save_profiles()
	return id


## Removes a child's profile and all its data. The first and the current one stay.
func remove_profile(id: String) -> bool:
	if id == "p0" or id == current_profile or profile(id).is_empty():
		return false
	_remove_tree(profile_root(id))
	profiles.erase(profile(id))
	_save_profiles()
	profile_removed.emit(id)
	return true


func switch_profile(id: String) -> void:
	if profile(id).is_empty():
		return
	flush_needs()   # (into the leaving child's files)
	current_profile = id
	_save_profiles()
	_apply_root()
	Journal.reload()
	Nest.reload()
	Settings.load_child()
	reload_draft()  # a half-made drawing belongs to the child who made it
	profile_changed.emit()


func count_creatures(id: String) -> int:
	var dir := DirAccess.open(profile_root(id).path_join("creatures"))
	if dir == null:
		return 0
	return Array(dir.get_files()).filter(func(f): return f.ends_with(".json")).size()


func _remove_tree(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_remove_tree(path.path_join(sub))
	for f in dir.get_files():
		dir.remove(f)
	DirAccess.remove_absolute(path)


func save_creature(c: Dictionary) -> void:
	_needs.erase(str(c["id"]))
	SafeFile.write_json("%s/%s.json" % [CREATURE_DIR, c["id"]], c)


## Keeps a creature's needs in place of writing its file (see _needs).
func carry_needs(id: String, needs: Dictionary) -> void:
	_needs[id] = needs.duplicate()


## Writes the creatures whose needs were only carried.
func flush_needs() -> void:
	for id in _needs.keys():
		var d := load_creature(id)   # (with its needs)
		if d.is_empty():
			_needs.erase(id)
		else:
			save_creature(d)


# --- the half-made drawing ---------------------------------------------------------

## A drawing in progress outlives the app: Android often kills an app in the
## background, and a child must never lose a drawing. DrawStudio keeps it
## here while it works; it is gone once the creature is born. One per child.
func draft_path() -> String:
	return ROOT.path_join("draft.json")


func save_draft(d: Dictionary) -> void:
	SafeFile.write_json(draft_path(), d)


func load_draft() -> Dictionary:
	var d: Variant = SafeFile.read_json(draft_path())
	if not (d is Dictionary and d.get("parts") is Dictionary and d.get("face") is Dictionary
			and GameData.skeletons.has(str(d.get("skeleton", "")))):
		return {}
	return d


func clear_draft() -> void:
	SafeFile.remove(draft_path())


## The current child's drawing, as it was left.
func reload_draft() -> void:
	GameData.draft = load_draft()


func load_creature(id: String) -> Dictionary:
	var d: Variant = SafeFile.read_json("%s/%s.json" % [CREATURE_DIR, id])
	if not d is Dictionary:
		return {}
	if _needs.has(id):
		d["needs"] = _needs[id].duplicate()
	return d


func list_creatures() -> Array:
	var out: Array = []
	var dir := DirAccess.open(CREATURE_DIR)
	if dir == null:
		return out
	for f in dir.get_files():
		if f.ends_with(".json"):
			var c := load_creature(f.get_basename())
			if not c.is_empty():
				out.append(c)
	out.sort_custom(func(a, b): return str(a.get("created", "")) < str(b.get("created", "")))
	return out


## The creature saved last: the one the child played with most recently
## (feeding, bathing, a game or a new word saves it). Empty when there is none.
func latest_creature() -> Dictionary:
	var dir := DirAccess.open(CREATURE_DIR)
	if dir == null:
		return {}
	var best := ""
	var best_t := -1
	for f in dir.get_files():
		if f.ends_with(".json"):
			var t := FileAccess.get_modified_time(CREATURE_DIR.path_join(f))
			if t > best_t:
				best_t = t
				best = f.get_basename()
	return load_creature(best) if best != "" else {}


func delete_creature(id: String) -> void:
	_needs.erase(id)
	SafeFile.remove("%s/%s.json" % [CREATURE_DIR, id])
	clear_cache(id)


## Parent Zone "reset progress": every creature and its texture cache.
func wipe_creatures() -> void:
	for c in list_creatures():
		delete_creature(str(c.get("id", "")))


func cached_part(id: String, kind: String) -> Image:
	var path := _part_path(id, kind)
	if _mem.has(path):
		return _mem[path]
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	if img:
		_remember(path, img)
	return img


func store_part(id: String, kind: String, img: Image) -> void:
	var path := _part_path(id, kind)
	SafeFile.write_png(path, img)
	_forget(path)
	_remember(path, img)


func _part_path(id: String, kind: String) -> String:
	return "%s/%s_%s.png" % [CACHE_DIR, id, kind]


func _remember(path: String, img: Image) -> void:
	var n := img.get_width() * img.get_height() * 4
	if _mem_bytes + n <= MEM_CACHE_BYTES:
		_mem[path] = img
		_mem_bytes += n


func _forget(path: String) -> void:
	var img: Image = _mem.get(path)
	if img:
		_mem_bytes -= img.get_width() * img.get_height() * 4
		_mem.erase(path)


func clear_cache(id: String) -> void:
	for path in _mem.keys():
		if path.get_file().begins_with(id + "_"):
			_forget(path)
	var dir := DirAccess.open(CACHE_DIR)
	if dir == null:
		return
	for f in dir.get_files():
		if f.begins_with(id + "_"):
			dir.remove(f)
