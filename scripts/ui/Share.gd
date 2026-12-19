class_name Share
extends RefCounted
## The parent zone's exports leave the app (spec 8.2): on Android the
## YaratikoShare plugin copies the file into the shared gallery (Pictures/
## Yaratiko, a PDF into Downloads/Yaratiko) and opens the share menu. Elsewhere
## (iOS has no plugin yet, a computer opens the folder) available() is false.

const SINGLETON := "YaratikoShare"


static func available() -> bool:
	return Engine.has_singleton(SINGLETON)


static func mime(path: String) -> String:
	match path.get_extension().to_lower():
		"pdf":
			return "application/pdf"
		"jpg", "jpeg":
			return "image/jpeg"
	return "image/png"


## Copies the file to the gallery and opens the share menu for it. False when
## there is no plugin or the copy failed (the file stays in the app's folder).
static func send(abs_path: String, title: String) -> bool:
	if not available():
		return false
	var plugin := Engine.get_singleton(SINGLETON)
	var kind := mime(abs_path)
	var uri: String = plugin.saveToGallery(abs_path, kind)
	if uri == "":
		return false
	plugin.share(uri, kind, title)
	return true
