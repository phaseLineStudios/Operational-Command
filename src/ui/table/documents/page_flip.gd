class_name PageFlip
extends MeshInstance3D
## A sheet that turns over a page's hinge (page_flip.gdshader): it curls up off the page, then
## wraps over a cylinder behind the hinge and lies on past it. Shown over the page, it carries
## one page's picture over (or back down) while the page under it already shows another; at rest
## it is the pile of pages turned over a clipboard's clip, lying past the clip on the table or
## hanging down the back when the clipboard is held up.
##
## Built from the page's own quad (flat, in the x-z plane): the hinge is its far edge (smallest
## z: a clipboard's clip) or its left edge (smallest x: a book's spine), an inset in from that
## edge, and it turns toward -z or -x.

## Which edge of the page the sheet turns on.
enum Hinge { FAR, LEFT }

## Sheet strips from hinge to free edge; the bend needs a few.
const STRIPS := 32
const SHADER := preload("res://ui/table/documents/page_flip.gdshader")

## Seconds a turn takes.
@export var duration := 0.55

## A turn is playing.
var busy := false
## At rest the pile lies where gravity takes it: past the clip when flat, down the back when
## held up.
var follow_gravity := false

var _material: ShaderMaterial
var _rest := PI


## Lay the sheet over surface [param surface] of [param paper] (a flat quad), hinged on
## [param hinge] [param inset] in from that edge, looking like [param look] (a paper.gdshader
## material: its paper, page rect and flip).
func setup(
	paper: MeshInstance3D, surface: int, look: ShaderMaterial, hinge := Hinge.FAR, inset := 0.0
) -> void:
	var arrays := (paper.mesh as ArrayMesh).surface_get_arrays(surface)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var lo := verts[0]
	var hi := verts[0]
	for v in verts:
		lo = lo.min(v)
		hi = hi.max(v)
	# The sheet's own frame: x along the hinge, z from the hinge to the free edge, y up.
	if hinge == Hinge.FAR:
		transform = Transform3D(Basis.IDENTITY, Vector3(0.0, lo.y, lo.z + inset))
	else:
		var spine := Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
		transform = Transform3D(spine, Vector3(lo.x + inset, lo.y, 0.0))
	var along := Vector2(lo.x, hi.x) if hinge == Hinge.FAR else Vector2(-hi.z, -lo.z)
	var length := ((hi.z - lo.z) if hinge == Hinge.FAR else (hi.x - lo.x)) - inset
	var corners := _corner_uvs(lo, hi, verts, uvs)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in STRIPS + 1:
		var s := length * k / STRIPS
		for x: float in [along.x, along.y]:
			st.set_uv(_uv_at(transform * Vector3(x, 0.0, s), lo, hi, corners))
			st.set_uv2(_uv_at(transform * Vector3(x, 0.0, length - s), lo, hi, corners))
			st.add_vertex(Vector3(x, 0.0, s))
	for k in STRIPS:  # clockwise seen from above: the printed side faces up
		var i := k * 2
		st.add_index(i)
		st.add_index(i + 1)
		st.add_index(i + 2)
		st.add_index(i + 1)
		st.add_index(i + 3)
		st.add_index(i + 2)
	mesh = st.commit()
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	for p: StringName in [&"paper_albedo", &"paper_normal", &"page_rect", &"paper_flip"]:
		_material.set_shader_parameter(p, look.get_shader_parameter(p))
	_material.set_shader_parameter(&"sheet_length", length)
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	paper.add_child(self)


## Wrap over a cylinder of [param radius] behind the hinge and, at rest, lie
## [param rest_angle] round it; with a finite [param floor_y] (in the sheet's frame) lie down
## where the sheet reaches it.
func shape(radius: float, rest_angle := PI, floor_y := INF) -> void:
	_rest = rest_angle
	_material.set_shader_parameter(&"wrap_radius", radius)
	_material.set_shader_parameter(&"rest_angle", rest_angle)
	_material.set_shader_parameter(&"use_floor", floor_y != INF)
	if floor_y != INF:
		_material.set_shader_parameter(&"floor_y", floor_y)


## Turn [param page] over the hinge ([param forward]) or back down onto the page, its back
## printed with [param back] (a book's leaf; null shows the front through). It stays where the
## turn ends until [method done].
func turn(page: Texture2D, forward: bool, back: Texture2D = null) -> void:
	busy = true
	_print(page, back, 0.1)
	_material.set_shader_parameter(&"turn", 0.0 if forward else 1.0)
	visible = true
	_aim(1.0)
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_material, "shader_parameter/turn", 1.0 if forward else 0.0, duration)
	await tween.finished


## Lie at rest, turned over, its back blank paper (a pile of turned pages).
func rest() -> void:
	_print(null, null, 0.0)
	_material.set_shader_parameter(&"turn", 1.0)
	if not visible:
		visible = true
		_aim(1.0)


## Take the sheet away.
func done() -> void:
	visible = false
	busy = false


## The smallest cylinder radius behind the hinge that clears [param points] (in the paper's
## space, e.g. a clip's vertices), times [param margin].
func clearing_radius(points: PackedVector3Array, margin := 1.1) -> float:
	var r := 0.0
	for p in points:
		var q := transform.affine_inverse() * p
		if q.z < -0.0005 and q.y > 0.0:  # behind the hinge, above the page
			r = maxf(r, (q.z * q.z + q.y * q.y) / (-2.0 * q.z))
	return r * margin


func _process(delta: float) -> void:
	if visible:
		_aim(clampf(8.0 * delta, 0.0, 1.0))


## With [member follow_gravity], move the rest pose [param weight] of the way to where gravity
## takes the sheet (1: there at once).
func _aim(weight: float) -> void:
	if not follow_gravity:
		return
	var g := (global_basis.inverse() * Vector3.DOWN).normalized()
	var want := clampf(fposmod(atan2(-g.z, g.y), TAU), PI * 0.5, PI * 1.5)
	_rest = lerpf(_rest, want, weight)
	_material.set_shader_parameter(&"rest_angle", _rest)
	_material.set_shader_parameter(&"use_floor", g.y < -0.7)


func _print(page: Texture2D, back: Texture2D, show_through: float) -> void:
	_material.set_shader_parameter(&"page", page)
	_material.set_shader_parameter(&"back_page", back)
	_material.set_shader_parameter(&"back_printed", back != null)
	_material.set_shader_parameter(&"show_through", show_through)


## The UVs at the quad's corners (bounds [param lo]..[param hi]): [lo.x lo.z, hi.x lo.z,
## lo.x hi.z, hi.x hi.z].
static func _corner_uvs(
	lo: Vector3, hi: Vector3, verts: PackedVector3Array, uvs: PackedVector2Array
) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for c: Vector3 in [lo, Vector3(hi.x, 0, lo.z), Vector3(lo.x, 0, hi.z), hi]:
		var best := 0
		for i in verts.size():
			if _flat(verts[i], c) < _flat(verts[best], c):
				best = i
		out.append(uvs[best])
	return out


## Distance from [param a] to [param b] seen from above.
static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## The UV at [param p] on the quad: its [param corners]' UVs blended by where it lies.
static func _uv_at(p: Vector3, lo: Vector3, hi: Vector3, corners: Array[Vector2]) -> Vector2:
	var fx := inverse_lerp(lo.x, hi.x, p.x)
	var fz := inverse_lerp(lo.z, hi.z, p.z)
	return corners[0].lerp(corners[1], fx).lerp(corners[2].lerp(corners[3], fx), fz)
