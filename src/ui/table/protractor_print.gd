class_name ProtractorPrint
extends Node
## Makes the table's protractor for the map sheet ([method print_for], once per map): its face
## ([ProtractorFace]) printed at the sheet's scale, the plastic plate with rounded corners and
## the roamers and round holes cut through it, the print over the whole plate, and the shadow
## [DropMarker] shows under it while it is carried. The plastic and its ink are drawn with
## ClearPrint.gdshader, so the protractor always shows over the map sheet.

## The protractor's look over the sheet.
const SHADER := preload("res://assets/shaders/ClearPrint.gdshader")
## Side of the drop shadow's picture in px.
const FOOTPRINT_PX := 128

## Side of the printed face in px.
@export var resolution_px := 2048
## How far above itself the protractor counts as lying, in metres: enough to stay over the
## acetate it rests on, too little to show through a counter laid on it.
@export var lift_m := 0.0005

## The printed face, once [method print_for] has run.
var texture := ImageTexture.new()

var _mesh: MeshInstance3D
var _plastic: ShaderMaterial
var _print: ShaderMaterial
# The plate's top, and the print's axes on it: its centre and where u and v run (plate wide).
var _top := 0.0
var _centre := Vector3.ZERO
var _u := Vector3.RIGHT * ProtractorFace.PLATE_M
var _v := Vector3.BACK * ProtractorFace.PLATE_M


func _ready() -> void:
	var found := get_parent().get_node("Mesh").find_children("*", "MeshInstance3D", true, false)
	if found.is_empty():
		return
	_mesh = found[0] as MeshInstance3D
	var mesh := _mesh.mesh
	_plastic = _material(1, Color(0.9, 0.93, 0.92, 0.07), 0.05)
	_print = _material(2, Color.WHITE, 0.4)
	_print.set_shader_parameter("use_print", true)
	for i in mesh.get_surface_count():
		var src := mesh.surface_get_material(i) as BaseMaterial3D
		if src and src.albedo_texture:
			_print.set_shader_parameter("print_tex", src.albedo_texture)
			_axes(mesh.surface_get_arrays(i))
		elif src:
			_plastic.set_shader_parameter("tint", src.albedo_color)
			_top = mesh.get_aabb().end.y
		_mesh.set_surface_override_material(i, _print if src and src.albedo_texture else _plastic)


## Make the protractor for a map sheet at [param scale] (ground metres per metre of sheet), so
## its coordinate scales measure off that sheet.
func print_for(scale: float) -> void:
	if _mesh == null or scale <= 0.0:
		return
	var cuts := ProtractorFace.holes(scale, 1.0) + ProtractorFace.corners(1.0)
	await _build_plate(cuts)
	_footprint(cuts)
	var vp := SubViewport.new()
	vp.size = Vector2i.ONE * resolution_px
	vp.transparent_bg = true
	vp.msaa_2d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var face := ProtractorFace.new()
	face.sheet_scale = scale
	face.size = Vector2(vp.size)
	vp.add_child(face)
	add_child(vp)
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return  # nothing renders (headless)
	img.generate_mipmaps()
	texture.set_image(img)
	_print.set_shader_parameter("print_tex", texture)


## Where face point [param uv] (0 to 1 across the face) lies on the plate, in the mesh's space.
func uv_to_local(uv: Vector2) -> Vector3:
	return _centre + _u * (uv.x - 0.5) + _v * (uv.y - 0.5)


# The plate cut by [param cuts] (in face uv) and the print over all of it, as the mesh.
func _build_plate(cuts: Array[PackedVector2Array]) -> void:
	var aabb := _mesh.mesh.get_aabb()
	var root := CSGCombiner3D.new()
	var box := CSGBox3D.new()
	box.size = Vector3(ProtractorFace.PLATE_M, aabb.size.y, ProtractorFace.PLATE_M)
	box.position = Vector3(_centre.x, aabb.get_center().y, _centre.z)
	root.add_child(box)
	for cut in cuts:
		var poly := PackedVector2Array()
		for p in cut:
			var l := uv_to_local(p)
			poly.append(Vector2(l.x, -l.z))  # the polygon's plane, laid flat (see below)
		if Geometry2D.is_polygon_clockwise(poly):  # CSG cuts inside out the other way round
			poly.reverse()
		var hole := CSGPolygon3D.new()
		hole.operation = CSGShape3D.OPERATION_SUBTRACTION
		hole.polygon = poly
		hole.depth = 0.02
		# polygon x, y on the plate's x, -z; extruded down through it from above
		hole.transform = Transform3D(
			Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3.UP * (_centre.y + 0.01)
		)
		root.add_child(hole)
	add_child(root)
	await get_tree().process_frame  # CSG builds its shape on the next frame
	var plate := root.bake_static_mesh()
	root.queue_free()
	if plate == null or plate.get_surface_count() == 0:
		return
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, plate.surface_get_arrays(0))
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _print_on(out.get_faces()))
	_mesh.mesh = out
	_mesh.set_surface_override_material(0, _plastic)
	_mesh.set_surface_override_material(1, _print)


# The print on the plate's top faces (holes and corners already cut out of them), just above.
func _print_on(faces: PackedVector3Array) -> Array:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var lift := Vector3.UP * 0.00005
	var side2 := ProtractorFace.PLATE_M * ProtractorFace.PLATE_M
	for i in range(0, faces.size(), 3):
		var tri := faces.slice(i, i + 3)
		if absf(tri[0].y - _top) > 0.0002 or absf(tri[1].y - _top) > 0.0002:
			continue
		if absf(tri[2].y - _top) > 0.0002:
			continue
		for p in tri:
			verts.append(p + lift)
			uvs.append(
				Vector2((p - _centre).dot(_u), (p - _centre).dot(_v)) / side2 + Vector2.ONE * 0.5
			)
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	return arrays


# The print's axes from the model's print quad (inset from the plate's edge): its centre and
# the directions u and v run, stretched to the whole plate.
func _axes(arrays: Array) -> void:
	var p: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var t: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	if p.size() < 3:
		return
	var d1 := t[1] - t[0]
	var d2 := t[2] - t[0]
	var det := d1.x * d2.y - d2.x * d1.y
	if absf(det) < 1e-9:
		return
	var du := ((p[1] - p[0]) * d2.y - (p[2] - p[0]) * d1.y) / det
	var dv := ((p[2] - p[0]) * d1.x - (p[1] - p[0]) * d2.x) / det
	_centre = p[0] + du * (0.5 - t[0].x) + dv * (0.5 - t[0].y)
	_u = du.normalized() * ProtractorFace.PLATE_M
	_v = dv.normalized() * ProtractorFace.PLATE_M


# The protractor's shadow while carried: its outline less the cuts, over its collision box.
func _footprint(cuts: Array[PackedVector2Array]) -> void:
	var prop := get_parent() as TableProp
	var shape := prop.get_node_or_null("Collision") as CollisionShape3D
	if shape == null or not shape.shape is BoxShape3D:
		return
	var half := (shape.shape as BoxShape3D).size * 0.5 + Vector3.ONE * DropMarker.MARGIN_M
	var to_uv := _mesh.global_transform.affine_inverse() * prop.global_transform
	var img := Image.create(FOOTPRINT_PX, FOOTPRINT_PX, false, Image.FORMAT_RGBA8)
	for y in FOOTPRINT_PX:
		for x in FOOTPRINT_PX:
			var covered := 0
			for k in 4:  # 2 x 2 samples per pixel for soft edges
				var f := (
					(Vector2(x, y) + Vector2(0.25 + 0.5 * (k & 1), 0.25 + 0.25 * (k & 2)))
					/ FOOTPRINT_PX
				)
				var local := (
					to_uv * Vector3(lerpf(-half.x, half.x, f.x), 0.0, lerpf(-half.z, half.z, f.y))
				)
				var uv := Vector2((local - _centre).dot(_u), (local - _centre).dot(_v))
				uv = uv / (ProtractorFace.PLATE_M * ProtractorFace.PLATE_M) + Vector2(0.5, 0.5)
				if Rect2(0, 0, 1, 1).has_point(uv) and not _in_any(uv, cuts):
					covered += 1
			img.set_pixel(x, y, Color(1, 1, 1, covered / 4.0))
	prop.footprint = ImageTexture.create_from_image(img)


static func _in_any(p: Vector2, polygons: Array[PackedVector2Array]) -> bool:
	for poly in polygons:
		if Geometry2D.is_point_in_polygon(p, poly):
			return true
	return false


func _material(priority: int, tint: Color, roughness: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.render_priority = priority  # over the acetate on the map; the ink over its own plastic
	m.set_shader_parameter("lift_m", lift_m)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("roughness", roughness)
	return m
