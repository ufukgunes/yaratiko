@tool
extends EditorPlugin
## Puts YaratikoShare.aar into Android exports. Its source and build script are
## in android_plugins/YaratikoShare/.

var _export: ShareExportPlugin


func _enter_tree() -> void:
	_export = ShareExportPlugin.new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null


class ShareExportPlugin extends EditorExportPlugin:
	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(["YaratikoShare/bin/YaratikoShare.aar"])

	func _get_name() -> String:
		return "YaratikoShare"
