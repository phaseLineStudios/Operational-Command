class_name TableMap
extends Node
## The paper map on the table: a [TerrainMap] drawn into [member viewport], shown on the
## [member mesh] plane through the map-paper shader, under a sheet of acetate taped down at its
## corners (grease pencil goes on the acetate). Shows the grid reference under the mouse;
## double-click the map to read it full screen.
##
## The viewport renders only when asked ([method refresh]); after a change settles the picture
## is copied into a texture with mipmaps, which keeps the map sharp at a slant.

## Height of the acetate over the map plane: above the paper's creases and lifted corners.
const ACETATE_LIFT_M := 0.0025
## How far the acetate reaches past the map's edges.
const ACETATE_MARGIN_M := 0.01
const PAPER_FIBRE := preload("res://assets/textures/paper/paper_nor.png")
## Masking tape across each corner of the acetate.
const TAPE_SIZE_M := Vector3(0.05, 0.0003, 0.019)

## Pixels from the mouse to the grid reference label.
@export var grid_label_offset := Vector2(16, 16)
## Viewport pixels per map pixel (1 = 1 px per metre), lowered to fit [member max_size_px].
@export var oversample := 6
## Largest viewport size in pixels.
@export var max_size_px := Vector2i(8192, 8192)
## Copy the picture into a mipmapped texture after changes (sharper at a slant; costs a copy).
@export var bake_mipmaps := true
## Seconds to wait for changes to settle before copying.
@export var mipmap_delay_s := 0.25

@export_group("Readability")
## Multiplies the map's colour (lower is darker).
@export_range(0.6, 1.0, 0.01) var map_brightness := 0.88
## Contrast around mid-grey (1 = unchanged).
@export_range(0.8, 1.3, 0.01) var map_contrast := 1.06
## Light the map itself so it stays readable in the dark.
@export var map_unshaded := false
## Multiplies the map's colour against the tent bulb's warm light (above 1 lifts a channel), so
## white paper looks white and the inks match the printed sheet.
@export var map_white_balance := Color(0.88, 0.97, 1.12)

## The sheet's scale on the table: ground metres per metre of sheet (set by [method show_terrain]).
var print_scale := 0.0

var _plane: PlaneMesh
var _max_plane := Vector2.ZERO
# Where the largest sheet lies; smaller ones keep its near edge, at the table's edge.
var _home := Vector3.ZERO
var _material := ShaderMaterial.new()
var _baked := ImageTexture.new()
var _scale := 1.0
var _bake_gen := 0
var _overlay: ReadOverlay
var _acetate := MeshInstance3D.new()
# What props on the map rest on: a slab up to the acetate, over the paper's creases.
var _sheet := CollisionShape3D.new()
var _tapes: Array[MeshInstance3D] = []

@onready var viewport: SubViewport = %TerrainViewport
@onready var map: TerrainMap = %TerrainRender
@onready var mesh: MeshInstance3D = %Map
@onready var _grid_label: PanelContainer = $GridUI
@onready var _grid_text: Label = $GridUI/Label
@onready var _post: PostProcess = %PostProcess


func _ready() -> void:
	_plane = mesh.mesh as PlaneMesh
	_max_plane = _plane.size * Vector2(absf(mesh.scale.x), absf(mesh.scale.z))
	_home = mesh.position
	_material.shader = preload("res://assets/shaders/MapPaper.gdshader")
	_material.set_shader_parameter("brightness", map_brightness)
	_material.set_shader_parameter("contrast", map_contrast)
	_material.set_shader_parameter("white_balance", map_white_balance)
	_material.set_shader_parameter(
		"wear_tex", preload("res://assets/textures/map_paper/map_wear.png")
	)
	_material.set_shader_parameter("fibre_tex", PAPER_FIBRE)
	_plane.subdivide_width = 64  # the paper's curl and creases move its vertices
	_plane.subdivide_depth = 48
	_material.set_shader_parameter("unshaded", 1.0 if map_unshaded else 0.0)
	mesh.material_override = _material
	_make_acetate()
	var body := StaticBody3D.new()  # on layer 1: props land on it, the hand does not pick it
	body.add_child(_sheet)
	mesh.add_child(body)
	viewport.msaa_2d = Viewport.MSAA_4X
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.snap_2d_transforms_to_pixel = true
	viewport.snap_2d_vertices_to_pixel = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


## Show [param model] on the table.
func show_terrain(model: TerrainModel) -> void:
	map.show_terrain(model)
	var logical := Vector2i(map.size.ceil())
	var fit := minf(float(max_size_px.x) / logical.x, float(max_size_px.y) / logical.y)
	_scale = float(mini(maxi(oversample, 1), floori(fit))) if fit >= 1.0 else fit
	viewport.size = Vector2i((Vector2(logical) * _scale).round())
	viewport.canvas_transform = Transform2D.IDENTITY.scaled(Vector2.ONE * _scale)
	var aspect := float(viewport.size.x) / viewport.size.y
	var fit_size := Vector2(_max_plane.x, _max_plane.x / aspect)
	if fit_size.y > _max_plane.y:
		fit_size = Vector2(_max_plane.y * aspect, _max_plane.y)
	_plane.size = fit_size / Vector2(absf(mesh.scale.x), absf(mesh.scale.z))
	mesh.position = _home + Vector3(0.0, 0.0, (_max_plane.y - fit_size.y) * 0.5)
	_material.set_shader_parameter("sheet_m", fit_size)
	print_scale = map.size.x / fit_size.x  # map px are terrain metres
	map.set_print_scale(print_scale)
	_lay_acetate(fit_size / Vector2(absf(mesh.scale.x), absf(mesh.scale.z)))
	refresh()


## Render the map again (the terrain, drawings or overlays changed).
func refresh() -> void:
	_material.set_shader_parameter("map_tex", viewport.get_texture())
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	if bake_mipmaps:
		_bake_gen += 1
		_bake(_bake_gen)


func _bake(gen: int) -> void:
	await get_tree().create_timer(mipmap_delay_s).timeout
	if gen != _bake_gen:
		return  # a newer change is waiting
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img := viewport.get_texture().get_image()
	if gen != _bake_gen or img == null or img.is_empty():
		return
	img.generate_mipmaps()
	if _baked.get_size() == Vector2(img.get_size()):
		_baked.update(img)
	else:
		_baked.set_image(img)
	_material.set_shader_parameter("map_tex", _baked)


## The acetate sheet and its tape: clear, glossy where unhandled, scratched and smudged.
func _make_acetate() -> void:
	var clear := StandardMaterial3D.new()
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.albedo_color = Color(0.95, 0.97, 0.96, 0.035)
	clear.roughness_texture = preload("res://assets/textures/map_paper/acetate.png")
	clear.roughness = 1.0
	clear.metallic_specular = 0.5
	_acetate.mesh = PlaneMesh.new()
	_acetate.material_override = clear
	_acetate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_acetate.position.y = ACETATE_LIFT_M
	mesh.add_child(_acetate)
	var tape := StandardMaterial3D.new()
	tape.albedo_color = Color(0.82, 0.76, 0.6)
	tape.roughness = 0.85
	tape.normal_enabled = true
	tape.normal_texture = PAPER_FIBRE
	tape.normal_scale = 0.5
	for i in 4:
		var strip := MeshInstance3D.new()
		strip.mesh = BoxMesh.new()
		(strip.mesh as BoxMesh).size = TAPE_SIZE_M
		strip.material_override = tape
		mesh.add_child(strip)
		_tapes.append(strip)


## Size the acetate to a map plane of [param plane] and tape its corners down.
func _lay_acetate(plane: Vector2) -> void:
	var sheet := plane + Vector2.ONE * ACETATE_MARGIN_M * 2.0
	(_acetate.mesh as PlaneMesh).size = sheet
	var slab := BoxShape3D.new()
	slab.size = Vector3(sheet.x, ACETATE_LIFT_M, sheet.y)
	_sheet.shape = slab
	_sheet.position.y = ACETATE_LIFT_M * 0.5
	for i in 4:
		var corner := Vector2(
			sheet.x * (0.5 if i % 2 else -0.5), sheet.y * (0.5 if i < 2 else -0.5)
		)
		var inward := -corner.sign()  # across the corner, a little in from it
		_tapes[i].position = Vector3(
			corner.x + inward.x * 0.008, ACETATE_LIFT_M + 0.0002, corner.y + inward.y * 0.008
		)
		_tapes[i].rotation.y = PI / 4.0 if corner.x * corner.y > 0.0 else -PI / 4.0


#region Positions


## The terrain position under [param screen]; INF if the mouse is off the map sheet.
func screen_to_terrain(screen: Vector2) -> Vector2:
	var camera := get_viewport().get_camera_3d()
	var up := mesh.global_basis.y.normalized()
	# the acetate's height, where the pencil draws (the paper lies just under it)
	var plane := Plane(up, mesh.global_position + up * ACETATE_LIFT_M)
	var hit: Variant = plane.intersects_ray(
		camera.project_ray_origin(screen), camera.project_ray_normal(screen)
	)
	if hit == null:
		return Vector2.INF
	var local := mesh.to_local(hit as Vector3)
	var uv := Vector2(local.x, local.z) / _plane.size + Vector2(0.5, 0.5)
	if uv.x < 0.0 or uv.y < 0.0 or uv.x > 1.0 or uv.y > 1.0:
		return Vector2.INF
	return map.map_to_terrain(uv * map.size)


## The point on the map's acetate at terrain position [param pos_m].
func terrain_to_world(pos_m: Vector2) -> Vector3:
	var uv := map.terrain_to_map(pos_m) / map.size - Vector2(0.5, 0.5)
	return mesh.to_global(Vector3(uv.x * _plane.size.x, ACETATE_LIFT_M, uv.y * _plane.size.y))


## Where terrain position [param pos_m] is on screen; INF if behind the camera or off screen.
func terrain_to_screen(pos_m: Vector2) -> Vector2:
	var camera := get_viewport().get_camera_3d()
	var world := terrain_to_world(pos_m)
	if camera.is_position_behind(world):
		return Vector2.INF
	var screen := camera.unproject_position(world)
	return screen if get_viewport().get_visible_rect().has_point(screen) else Vector2.INF


#endregion
#region Mouse


func _process(_delta: float) -> void:
	var mouse := get_viewport().get_mouse_position()
	var pos := screen_to_terrain(mouse)
	_grid_label.visible = (
		Input.mouse_mode != Input.MOUSE_MODE_HIDDEN
		and pos.is_finite()
		and map.model != null
		and map.model.contains(pos)
	)
	if _grid_label.visible:
		_grid_text.text = MapGrid.to_reference(pos, map.model.data)
		_grid_label.global_position = mouse + grid_label_offset


func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.double_click or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if not screen_to_terrain(mb.position).is_finite() or _prop_at(mb.position) or _overlay:
		return
	_overlay = preload("res://ui/table/read_overlay.tscn").instantiate()
	_overlay.tree_exited.connect(_on_overlay_closed)
	get_tree().root.add_child(_overlay)
	var texture: Texture2D = viewport.get_texture()
	if bake_mipmaps and _baked.get_width() > 0:
		texture = _baked
	_overlay.open_texture(texture, "Map")
	_post.set_reading(true, false)  # the map texture is already full size
	get_viewport().set_input_as_handled()


func _on_overlay_closed() -> void:
	_overlay = null
	_post.set_reading(false)


## Whether a prop lies on the map under [param screen] (a double-click there is for the prop).
func _prop_at(screen: Vector2) -> bool:
	var camera := get_viewport().get_camera_3d()
	var from := camera.project_ray_origin(screen)
	var params := PhysicsRayQueryParameters3D.create(
		from, from + camera.project_ray_normal(screen) * 100.0
	)
	params.collision_mask = TableProp.LAYER
	return not camera.get_world_3d().direct_space_state.intersect_ray(params).is_empty()

#endregion
