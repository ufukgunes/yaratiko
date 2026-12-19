extends Node
## Keeps the game clear of a phone's camera hole (display cutout).
##
## A game that targets Android 15 (SDK 35) or later is drawn under the cutout
## there, and Godot's immersive mode leaves it so: on a phone held sideways
## the hole sits over the left or the right edge of the game. This leaves a
## strip as wide as the cutout's safe inset free on both sides, black (the
## hole moves to the other side when the phone is turned around, and nothing
## has to move then), and the game lays itself out in the rest, as it does on
## a somewhat narrower phone. Tablets, phones without a cutout, the desktop
## and older Android, which keeps a window clear of the cutout itself, keep
## the whole screen. Only the left and right are kept clear: held sideways,
## a phone has its cutout on one of its short edges.
##
## Tests: `-- --test --safe-margin=<pixels>` plays a cutout on the desktop.

## Window pixels left free on the left and on the right (0: none).
var margin := 0
## Tests: a margin to use in place of the device's (-1: the device's).
var forced := -1

var _root: Window
var _base := Vector2i(1280, 720)
var _aspect := Window.CONTENT_SCALE_ASPECT_EXPAND
var _applying := false


func _ready() -> void:
	_root = get_tree().root
	_base = _root.content_scale_size
	_aspect = _root.content_scale_aspect
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--safe-margin=") and "--test" in args:
			forced = maxi(0, a.get_slice("=", 1).to_int())
	_root.size_changed.connect(update)
	update()
	# A window's insets can come a moment after its first layout: look again
	# while the first screens open.
	for i in 6:
		await get_tree().create_timer(0.5).timeout
		update()


## The strip to leave free on the left and on the right of a window of
## `size` (pixels) whose safe area is `safe`: the wider side's, so nothing
## moves when the phone is turned around. None while the safe area is not
## known yet (empty); never more than an eighth of the width.
static func side_margin(size: Vector2i, safe: Rect2i) -> int:
	if safe.size.x <= 0 or safe.size.y <= 0:
		return 0
	return clampi(maxi(safe.position.x, size.x - safe.end.x), 0, size.x / 8)


## The size the game lays itself out in (canvas units) with `m` left free on
## each side of a window of `size`: `base`, grown along one side to fill the
## rest, as stretch aspect "expand" does with the whole window.
static func content_size(size: Vector2i, m: int, base: Vector2i) -> Vector2i:
	var avail := Vector2(size.x - 2 * m, size.y)
	var s := minf(avail.x / base.x, avail.y / base.y)
	return Vector2i((avail / s).round())


## Brings the strips in line with the device. A screen already showing laid
## itself out for the window as it was, so a change waits for the next one
## (narrowing a screen under its own buttons would cut them off).
func update() -> void:
	if _applying:
		return  # (the window telling of our own change)
	var want := _wanted()
	if want == margin and _root.content_scale_size == _size_for(want) and _root.content_scale_aspect == _aspect_for(want):
		return
	if get_tree().current_scene != null:
		if not get_tree().node_added.is_connected(_on_node_added):
			get_tree().node_added.connect(_on_node_added)
		return
	_apply(want)


func _on_node_added(node: Node) -> void:
	# (the scene coming in is current before it enters, and lays itself out
	# in its _ready, after this)
	if node == get_tree().current_scene:
		get_tree().node_added.disconnect(_on_node_added)
		_apply(_wanted())


func _apply(m: int) -> void:
	margin = m
	_applying = true
	_root.content_scale_aspect = _aspect_for(m)
	_root.content_scale_size = _size_for(m)
	_applying = false


func _size_for(m: int) -> Vector2i:
	return content_size(_root.size, m, _base) if m > 0 else _base


func _aspect_for(m: int) -> Window.ContentScaleAspect:
	return Window.CONTENT_SCALE_ASPECT_KEEP if m > 0 else _aspect


func _wanted() -> int:
	if forced >= 0:
		return mini(forced, _root.size.x / 8)
	if not (OS.has_feature("android") or OS.has_feature("ios")):
		return 0
	return side_margin(_root.size, DisplayServer.get_display_safe_area())
