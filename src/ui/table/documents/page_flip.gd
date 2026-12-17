class_name PageFlip
extends MeshInstance3D
## A sheet that turns over a page's hinge: shown over the page, it carries one page's picture up
## and over (or back down) while the page under it already shows another. Built from the page's
## own quad (flat, in the x-z plane): the hinge is its far edge (smallest z: under a clipboard's
## clip) or its left edge (smallest x: a book's spine), and it turns toward -z or -x.

## Which edge of the page the sheet turns on.
enum Hinge { FAR, LEFT }

## Sheet strips from hinge to free edge; the bend needs a few.
const STRIPS := 24
const SHADER := preload("res://ui/table/documents/page_flip.gdshader")

## Seconds a turn takes.
@export var duration := 0.45
## How far over the hinge it turns, in radians (short of flat on the other side).
@export var over := PI * 0.94

## A turn is playing, or its sheet is still up.
var busy := false

var _material: ShaderMaterial


## Lay the sheet over surface [param surface] of [param paper] (a flat quad), hinged on
## [param hinge], looking like [param look] (a paper.gdshader material: its paper, page rect and
## flip).
func setup(paper: MeshInstance3D, surface: int, look: ShaderMaterial, hinge := Hinge.FAR) -> void:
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
		transform = Transform3D(Basis.IDENTITY, Vector3(0.0, lo.y, lo.z))
	else:
		var spine := Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
		transform = Transform3D(spine, Vector3(lo.x, lo.y, 0.0))
	var along := Vector2(lo.x, hi.x) if hinge == Hinge.FAR else Vector2(-hi.z, -lo.z)
	var length := (hi.z - lo.z) if hinge == Hinge.FAR else (hi.x - lo.x)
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


## Turn [param page] over the hinge ([param forward]) or back down onto the page, its back
## printed with [param back] (a book's leaf; null shows the front through). The sheet stays up
## at the end until [method done], when the pages under it show the same.
func turn(page: Texture2D, forward: bool, back: Texture2D = null) -> void:
	busy = true
	_material.set_shader_parameter(&"page", page)
	_material.set_shader_parameter(&"back_page", back)
	_material.set_shader_parameter(&"back_printed", back != null)
	_material.set_shader_parameter(&"angle", 0.0 if forward else over)
	visible = true
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_material, "shader_parameter/angle", over if forward else 0.0, duration)
	await tween.finished


## Take the sheet away.
func done() -> void:
	visible = false
	busy = false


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
