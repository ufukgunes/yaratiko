class_name SoftShapes
extends RefCounted
## Cheap anti-aliased circles for things redrawn every frame.
##
## In Godot 4.7 draw_circle / draw_arc / antialiased polylines build their
## geometry on the CPU: ~35-65 us per call. A textured quad is under 1 us.
## Backgrounds, Pıtpıt, faces, the map and mini-games redraw each frame, so
## they draw circles from soft-edged disc textures. Three sizes are kept and
## the one nearest the drawn size is used, so edges stay ~1 px soft without
## depending on the node's texture filter.

const SIZES := [16, 64, 256]
## Ring texture line width as a fraction of the radius.
const RING_WIDTH := 0.22

static var _discs: Array = []
static var _rings: Array = []


static func _tier(radius: float) -> int:
	var d := radius * 2.0
	for i in SIZES.size() - 1:
		if d <= SIZES[i] * 1.5:
			return i
	return SIZES.size() - 1


static func disc_texture(tier: int = 2) -> ImageTexture:
	if _discs.is_empty():
		for n in SIZES:
			_discs.append(_make(n, false))
	return _discs[tier]


static func ring_texture(tier: int = 2) -> ImageTexture:
	if _rings.is_empty():
		for n in SIZES:
			_rings.append(_make(n, true))
	return _rings[tier]


static func _make(n: int, ring: bool) -> ImageTexture:
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	var c := n * 0.5
	# edge softness ~1 texel, measured at pixel centres
	var inner := c * (1.0 - RING_WIDTH)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - c, y + 0.5 - c).length()
			var a := clampf(c - 0.5 - d, 0.0, 1.0)
			if ring:
				a *= clampf(d - inner + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Filled circle (same arguments as CanvasItem.draw_circle).
static func disc(ci: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	if radius <= 0.0:
		return
	ci.draw_texture_rect(disc_texture(_tier(radius)), Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, color)


## Circle outline about RING_WIDTH * radius thick.
static func ring(ci: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	if radius <= 0.0:
		return
	ci.draw_texture_rect(ring_texture(_tier(radius)), Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, color)
