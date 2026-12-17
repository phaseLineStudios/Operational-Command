class_name PageFlip
extends MeshInstance3D
## A sheet that turns over a page's hinge: shown over the page, it carries one page's picture up
## and over (or back down) while the page under it already shows the other. Built from the page's
## own quad, its hinge at the quad's far edge (smallest z: under a clipboard's clip).

## Sheet strips from hinge to free edge; the bend needs a few.
const STRIPS := 24
const SHADER := preload("res://ui/table/documents/page_flip.gdshader")

## Seconds a turn takes.
@export var duration := 0.45
## How far over the hinge it turns, in radians (short of flat on the other side).
@export var over := PI * 0.94

## A turn is playing.
var busy := false

var _material: ShaderMaterial


## Lay the sheet over surface [param surface] of [param paper] (a flat quad), looking like
## [param look] (a paper.gdshader material: its paper, page rect and flip).
func setup(paper: MeshInstance3D, surface: int, look: ShaderMaterial) -> void:
	var arrays := (paper.mesh as ArrayMesh).surface_get_arrays(surface)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var lo := verts[0]
	var hi := verts[0]
	var uv_lo := uvs[0]
	var uv_hi := uvs[0]
	for i in verts.size():
		lo = lo.min(verts[i])
		hi = hi.max(verts[i])
		uv_lo = uv_lo.min(uvs[i])
		uv_hi = uv_hi.max(uvs[i])
	var length := hi.z - lo.z
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in STRIPS + 1:
		var t := float(k) / STRIPS  # v grows with z, as on the page
		for x: float in [lo.x, hi.x]:
			st.set_uv(Vector2(remap(x, lo.x, hi.x, uv_lo.x, uv_hi.x), lerpf(uv_lo.y, uv_hi.y, t)))
			st.add_vertex(Vector3(x, 0.0, t * length))
	for k in STRIPS:  # clockwise seen from above: the printed side faces up
		var i := k * 2
		st.add_index(i)
		st.add_index(i + 1)
		st.add_index(i + 2)
		st.add_index(i + 1)
		st.add_index(i + 3)
		st.add_index(i + 2)
	mesh = st.commit()
	position = Vector3(0.0, lo.y, lo.z)
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	for p: StringName in [&"paper_albedo", &"paper_normal", &"page_rect", &"paper_flip"]:
		_material.set_shader_parameter(p, look.get_shader_parameter(p))
	_material.set_shader_parameter(&"sheet_length", length)
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	paper.add_child(self)


## Turn [param page] over the hinge ([param forward]) or back down onto the page. A forward
## sheet is gone at the end; a backward one stays until [method done] (when the page under it
## shows the same).
func turn(page: Texture2D, forward: bool) -> void:
	busy = true
	_material.set_shader_parameter(&"page", page)
	_material.set_shader_parameter(&"angle", 0.0 if forward else over)
	visible = true
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_material, "shader_parameter/angle", over if forward else 0.0, duration)
	await tween.finished
	if forward:
		done()


## Take the sheet away.
func done() -> void:
	visible = false
	busy = false
