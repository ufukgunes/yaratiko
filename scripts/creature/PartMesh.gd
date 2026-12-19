class_name PartMesh
extends Polygon2D
## One creature part: a grid mesh (so the jelly shader can bend it) whose
## node origin sits on the part's joint (pivot).

const SHADER := preload("res://shaders/creature_part.gdshader")

var kind := ""
var image: Image
var pivot := Vector2.ZERO          # joint in texture px
var tex_size := Vector2.ONE
var base_position := Vector2.ZERO
var base_rotation := 0.0
var base_scale := Vector2.ONE
## Draw order inside the creature (lower = further back). Uses child order, not
## z_index, so creatures never slip behind UI panels.
var layer := 0
var _poke := 0.0
var _mat: ShaderMaterial


func setup(p_kind: String, img: Image, p_pivot: Vector2, wobble: float, grid: int = 8) -> void:
	kind = p_kind
	image = img
	pivot = p_pivot
	tex_size = Vector2(img.get_size())
	# mipmaps let the outline shader skip empty pixels with one coarse lookup
	# (the picture is premultiplied, see PartRenderer: no dark fringes)
	var mip := img.duplicate() as Image
	mip.generate_mipmaps()
	var tex := ImageTexture.create_from_image(mip)
	texture = tex
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for j in grid + 1:
		for i in grid + 1:
			var p := Vector2(i, j) / grid * tex_size
			pts.append(p - pivot)
			uvs.append(p)
	polygon = pts
	uv = uvs
	var polys: Array = []
	for j in grid:
		for i in grid:
			var a := j * (grid + 1) + i
			polys.append(PackedInt32Array([a, a + 1, a + grid + 2, a + grid + 1]))
	polygons = polys
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("size", tex_size)
	_mat.set_shader_parameter("anchor_uv", pivot / tex_size)
	_mat.set_shader_parameter("wobble", wobble)
	_mat.set_shader_parameter("time_offset", randf() * TAU)
	material = _mat


## Call after the final scale is known so the outline is ~equal on screen.
func set_outline(screen_px: float, node_scale: float) -> void:
	_mat.set_shader_parameter("outline_px", clampf(screen_px / maxf(node_scale, 0.01), 2.0, PartRenderer.PAD - 3.0))


func set_wobble(w: float) -> void:
	_mat.set_shader_parameter("wobble", w)


func set_coloring(on: bool) -> void:
	_mat.set_shader_parameter("coloring", on)
	_mat.set_shader_parameter("wobble", 0.0)


func set_brightness(b: float) -> void:
	_mat.set_shader_parameter("brightness", b)


func place(pos: Vector2, s: float, z: int = 0, mirror: bool = false) -> void:
	place_xy(pos, Vector2(s, s), z, mirror)


## Non-uniform scale, used to stretch a too-short leg down to the ground.
func place_xy(pos: Vector2, s: Vector2, z: int = 0, mirror: bool = false) -> void:
	base_position = pos
	base_scale = Vector2(-s.x if mirror else s.x, s.y)
	position = pos
	scale = base_scale
	layer = z


## Poke at a global position: starts a ripple from there.
func poke_at(global_pos: Vector2) -> void:
	var local := to_local(global_pos) + pivot
	_mat.set_shader_parameter("poke_uv", local / tex_size)
	_poke = 1.0


## Opaque-pixel hit test.
func hit(global_pos: Vector2) -> bool:
	var p := to_local(global_pos) + pivot
	if p.x < 0 or p.y < 0 or p.x >= tex_size.x or p.y >= tex_size.y:
		return false
	return image.get_pixelv(Vector2i(p)).a > 0.3


## Texture px -> this node's local coordinates.
func tex_to_local(p: Vector2) -> Vector2:
	return p - pivot


func _process(delta: float) -> void:
	if _poke > 0.0:
		_poke = maxf(0.0, _poke - delta * 1.4)
		_mat.set_shader_parameter("poke", _poke)
