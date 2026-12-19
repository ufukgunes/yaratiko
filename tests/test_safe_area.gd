extends SceneTree
## SafeArea (idilplay_core): a phone's camera hole stays off the game.
## Android 15 and later draw a game under the display cutout; SafeArea
## leaves the cutout's inset free on both sides and the game lays itself out
## in the rest. A screen already showing is never narrowed under its own
## buttons: a change waits for the next screen, which gets it before its
## _ready lays it out.
## Run: godot --headless --path . -s res://tests/test_safe_area.gd -- --test --safe-margin=60

const ScriptErrors := preload("res://tests/ScriptErrors.gd")
const BASE := Vector2i(1280, 720)

var failures := 0
var script_errors := ScriptErrors.new()


func check(cond: bool, msg: String) -> void:
	print("  %s %s" % ["ok  " if cond else "FAIL", msg])
	if not cond:
		failures += 1


func _initialize() -> void:
	OS.add_logger(script_errors)
	await process_frame
	_test_math(load("res://addons/idilplay_core/SafeArea.gd"))
	await _test_live(root.get_node("SafeArea"))
	failures += script_errors.report()
	print("SAFE AREA RESULT: %s (%d failures)" % ["OK" if failures == 0 else "FAILED", failures])
	quit(0 if failures == 0 else 1)


func _test_math(sa: GDScript) -> void:
	print("the strips and the size left")
	var phone := Vector2i(2400, 1080)
	check(sa.side_margin(phone, Rect2i(0, 0, 2400, 1080)) == 0, "a phone without a cutout keeps the whole screen")
	check(sa.side_margin(phone, Rect2i(118, 0, 2282, 1080)) == 118, "a cutout on the left: its inset")
	check(sa.side_margin(phone, Rect2i(0, 0, 2282, 1080)) == 118, "the phone turned around (cutout on the right): the same, so nothing moves")
	check(sa.side_margin(phone, Rect2i(0, 0, 2400, 1020)) == 0, "the bottom (a home bar) is not a side")
	check(sa.side_margin(phone, Rect2i()) == 0, "a safe area not known yet leaves the screen whole")
	check(sa.side_margin(phone, Rect2i(1200, 0, 1200, 1080)) == 300, "never more than an eighth of the width")
	var cs: Vector2i = sa.content_size(phone, 118, BASE)
	check(cs == Vector2i(1443, 720), "a 20:9 phone with 118 px strips lays out at 1443x720, wider than 16:9 still (%s)" % cs)
	check(sa.content_size(phone, 0, BASE) == Vector2i(1600, 720), "no strips: the phone's own 1600x720, as stretch 'expand' gives")
	cs = sa.content_size(Vector2i(2000, 1200), 50, BASE)
	check(cs == Vector2i(1280, 808), "narrower than 16:9 between the strips: 1280 wide, taller (%s)" % cs)


func _test_live(sa: Node) -> void:
	print("the game in its window")
	root.size = Vector2i(1600, 720)  # (a 20:9 phone; the headless window is 64x64)
	await process_frame
	var win := root.size
	check(win == Vector2i(1600, 720), "a phone-sized window (%s)" % win)
	check(sa.margin == 60, "--safe-margin=60 with --test plays a cutout on the desktop (%d)" % sa.margin)
	check(root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_KEEP, "with strips the game keeps its shape in what is left")
	var want: Vector2i = sa.content_size(win, 60, BASE)
	check(Vector2i(root.get_visible_rect().size) == want, "and lays itself out in it: %s (%s)" % [want, root.get_visible_rect().size])
	var left := root.get_final_transform().origin.x
	check(absf(left - 60.0) <= 1.0, "the game starts 60 px in from the left edge (%.1f)" % left)
	var tapped := []
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			tapped.append(e.position))
	root.add_child(c)
	await process_frame
	_tap(root.get_final_transform() * Vector2(100, 100))
	await process_frame
	check(tapped.size() == 1 and tapped[0].distance_to(Vector2(100, 100)) < 1.5, "a finger on the screen lands where the game drew (%s)" % [tapped])
	c.queue_free()
	var desk: Node = load("res://addons/idilplay_core/SafeArea.gd").new()
	check(desk._wanted() == 0, "the desktop itself has no cutout")
	desk.free()

	print("a change waits for the next screen")
	_go_to("First")
	await process_frame
	await process_frame
	check(current_scene != null and current_scene.name == "First", "a screen is showing")
	var shown := root.get_visible_rect().size
	sa.forced = 120
	sa.update()
	check(sa.margin == 60 and root.get_visible_rect().size == shown, "a cutout told while a screen shows does not narrow it under its buttons")
	_go_to("Second")
	await process_frame
	await process_frame
	want = sa.content_size(win, 120, BASE)
	check(sa.margin == 120, "the next screen brings the new strips (%d)" % sa.margin)
	check(get_meta("laid_out_in", Vector2.ZERO) == Vector2(want), "and lays itself out in the new size from its _ready: %s (%s)" % [want, get_meta("laid_out_in", "none")])
	check(not node_added.is_connected(sa._on_node_added), "then stops watching for screens")
	sa.forced = 0
	sa.update()
	_go_to("Third")
	await process_frame
	await process_frame
	check(sa.margin == 0 and root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_EXPAND and root.content_scale_size == BASE,
		"no cutout any more: the project's own stretch is back")
	check(get_meta("laid_out_in", Vector2.ZERO) == root.get_visible_rect().size and root.get_final_transform().origin.x == 0.0,
		"and the whole window is the game's again (%s)" % [root.get_visible_rect().size])


## A screen of its own: its _ready keeps the size it lays itself out in.
func _go_to(scene_name: String) -> void:
	var s := GDScript.new()
	s.source_code = "extends Node\nfunc _ready():\n\tget_tree().set_meta('laid_out_in', get_viewport().get_visible_rect().size)\n"
	s.reload()
	var n := Node.new()
	n.name = scene_name
	n.set_script(s)
	var packed := PackedScene.new()
	packed.pack(n)
	n.free()
	change_scene_to_packed(packed)


func _tap(at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
	var u := e.duplicate()
	u.pressed = false
	Input.parse_input_event(u)
