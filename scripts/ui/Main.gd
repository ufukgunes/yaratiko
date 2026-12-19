extends Node
## Entry point: first launch shows the hatching intro, then drawing (spec 7),
## otherwise to the nest. An app closed mid-drawing opens back on the drawing.

func _ready() -> void:
	# more than one child: "who's playing?" first (it goes on to start_scene)
	var target := "res://scenes/Profiles.tscn" if SaveManager.profiles.size() > 1 else start_scene()
	get_tree().change_scene_to_file.call_deferred(target)


## Where the current child starts: the drawing the app closed on, the
## hatching egg on their very first visit (every child gets their own:
## Settings.load_child), otherwise their nest.
static func start_scene() -> String:
	if GameData.draft_open():
		return "res://scenes/DrawStudio.tscn"
	if not Settings.onboarding_done and SaveManager.list_creatures().is_empty():
		return "res://scenes/Intro.tscn"  # an egg hatches, then drawing
	return "res://scenes/Home.tscn"
