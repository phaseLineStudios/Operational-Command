class_name ProtractorPrint
extends Node
## The print on the table's protractor: [method print_for] draws a [ProtractorFace] for the map
## sheet's scale (once per map) and puts it on the protractor's mesh. The plastic and its ink
## are drawn with ClearPrint.gdshader, so the protractor always shows over the map sheet.

## The protractor's look over the sheet.
const SHADER := preload("res://assets/shaders/ClearPrint.gdshader")

## Side of the printed face in px.
@export var resolution_px := 2048
## How far above itself the protractor counts as lying (more than the sheet's creases and its
## acetate rise), in metres.
@export var lift_m := 0.006

## The printed face, once [method print_for] has run.
var texture := ImageTexture.new()

var _print: ShaderMaterial


func _ready() -> void:
	var mesh := _mesh()
	if mesh == null:
		return
	for i in mesh.mesh.get_surface_count():
		var src := mesh.mesh.surface_get_material(i) as BaseMaterial3D
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.render_priority = 1  # over the acetate on the map; the ink over its own plastic
		m.set_shader_parameter("lift_m", lift_m)
		if src and src.albedo_texture:
			m.render_priority = 2
			m.set_shader_parameter("use_print", true)
			m.set_shader_parameter("print_tex", src.albedo_texture)
			m.set_shader_parameter("roughness", src.roughness)
			_print = m
		elif src:
			m.set_shader_parameter("tint", src.albedo_color)
			m.set_shader_parameter("roughness", src.roughness)
		mesh.set_surface_override_material(i, m)


## Print the face for a map sheet at [param scale] (ground metres per metre of sheet), so its
## coordinate scales measure off that sheet.
func print_for(scale: float) -> void:
	if _print == null or scale <= 0.0:
		return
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


# The protractor's mesh (under the prop's "Mesh").
func _mesh() -> MeshInstance3D:
	var found := get_parent().get_node("Mesh").find_children("*", "MeshInstance3D", true, false)
	return found[0] as MeshInstance3D if not found.is_empty() else null
