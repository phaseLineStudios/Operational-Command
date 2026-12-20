class_name MapDrawing
extends Node
## Drawing on the map: hold a pen and press the left button to draw in its colour, hold the
## eraser to rub out. The tool is pressed onto the map while the button is down; a pen draws
## where its tip touches and the eraser rubs out under its whole face. Strokes last for the
## mission. The scenario's own strokes are drawn too and cannot be erased.

## The player's strokes changed; [param count] strokes are on the map now.
signal strokes_changed(count: int)

## Pen props and their ink (grease pencil wax, not pure colours).
const INKS: Dictionary[StringName, Color] = {
	&"PenBlack": Color(0.06, 0.06, 0.07),
	&"PenBlue": Color(0.04, 0.3, 0.95),
	&"PenRed": Color(0.95, 0.06, 0.04),
}
## The eraser prop.
const ERASER := &"Eraser"
## Lift of the strokes above the map plane: on the acetate over the paper.
const LIFT := TableMap.ACETATE_LIFT_M + 0.0002

## A pen draws and the eraser rubs out once this close to the map's surface, in metres.
const TOUCH_M := 0.0015
## The stroke's mesh is this much wider than the line, room for its edge to wander.
const MESH_WIDTH := 1.6
## Across the shadow under a held pen's tip, in metres: as it touches, and per metre above.
const AIM_M := Vector2(0.003, 0.25)

## Pen line width in metres on the table.
@export var line_width := 0.001
## A new point is added once the pen moved this far, in metres.
@export var point_spacing := 0.001

## Player strokes: points on the map plane (local x, z) and their ink.
var _strokes: Array[PackedVector2Array] = []
var _inks: Array[Color] = []
var _scenario: Array[PackedVector2Array] = []
var _scenario_inks: Array[Color] = []
var _current := PackedVector2Array()
var _drawing := false
var _mesh := MeshInstance3D.new()
## The stroke being drawn, rebuilt each frame; [member _mesh] only changes on release or erase.
var _live := MeshInstance3D.new()
## The tip's shadow on the map, straight below it, where a press takes it: as the shadows of
## carried props show where they land.
var _aim := MeshInstance3D.new()

@onready var _hand: PropHand = %ObjectController
@onready var _map: TableMap = %MapController


func _ready() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/GreasePencil.gdshader")
	mat.set_shader_parameter("width_m", line_width)
	mat.set_shader_parameter("white_balance", _map.map_white_balance)  # as the paper under it
	for m: MeshInstance3D in [_mesh, _live]:
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_map.mesh.add_child(m)
	_aim.mesh = _aim_mesh()
	_aim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aim.visible = false
	_map.mesh.add_child(_aim)


## Draw the visible strokes among [param drawings] (stamps are on the map itself).
func show_scenario(drawings: Array[ScenarioDrawing]) -> void:
	_scenario.clear()
	_scenario_inks.clear()
	for d in drawings:
		var stroke := d as DrawingStroke
		if stroke == null or not stroke.visible or stroke.points_m.size() < 2:
			continue
		var points := PackedVector2Array()
		for p in stroke.points_m:
			var local := _map.mesh.to_local(_map.terrain_to_world(p))
			points.append(Vector2(local.x, local.z))
		_scenario.append(points)
		_scenario_inks.append(stroke.color)
	_rebuild()


## Strokes the player drew and has not erased.
func stroke_count() -> int:
	return _strokes.size()


func _tool() -> StringName:
	var prop := _hand.held()
	return &"" if prop == null or prop.is_inspecting() else StringName(prop.name)


func _input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	var tool := _tool()
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed and (tool in INKS or tool == ERASER):
		_drawing = true
		_current.clear()
		_hand.press_plane = _map_plane()
		_hand.pressing = true
	elif not mb.pressed and _drawing:
		_drawing = false
		_hand.pressing = false
		if tool in INKS and _current.size() >= 2:
			_strokes.append(_current.duplicate())
			_inks.append(INKS[tool])
			strokes_changed.emit(_strokes.size())
		_current.clear()
		_live.mesh = null
		_rebuild()


func _process(_delta: float) -> void:
	var tool := _tool()
	_aim_at(tool)
	if not _drawing or tool == &"":
		return
	var prop := _hand.held()
	var tip := prop.to_global(prop.anchor_offset)
	var local := _map.mesh.to_local(tip)
	var p := Vector2(local.x, local.z)
	if (
		absf(_hand.press_plane.distance_to(tip)) > TOUCH_M  # still coming down
		or (not _current.is_empty() and _current[-1].distance_to(p) <= point_spacing)
	):
		return
	_current.append(p)
	if tool == ERASER:
		var face := prop.get_node("Collision") as CollisionShape3D
		var half := (face.shape as BoxShape3D).size * 0.5
		var to_face := (prop.global_transform * face.transform).affine_inverse()
		if _erase(to_face * _map.mesh.global_transform, Vector2(half.x, half.z)):
			_rebuild()
	else:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_live.mesh = st.commit() if _add_line(st, _current, INKS[tool]) else null


## Rub out player strokes under the eraser's face: [param to_face] takes the map's local space
## to the face's, where it spans [param half] (x, z) either side of its centre. A cut stroke
## splits. True if anything was rubbed out.
func _erase(to_face: Transform3D, half: Vector2) -> bool:
	var kept: Array[PackedVector2Array] = []
	var kept_inks: Array[Color] = []
	for i in _strokes.size():
		var piece := PackedVector2Array()
		for p in _strokes[i]:
			var f := to_face * Vector3(p.x, LIFT, p.y)
			if absf(f.x) > half.x or absf(f.z) > half.y:
				piece.append(p)
				continue
			if piece.size() >= 2:
				kept.append(piece)
				kept_inks.append(_inks[i])
			piece = PackedVector2Array()
		if piece.size() >= 2:
			kept.append(piece)
			kept_inks.append(_inks[i])
	if kept == _strokes:
		return false
	_strokes = kept
	_inks = kept_inks
	strokes_changed.emit(_strokes.size())
	return true


## The acetate's surface over the map, where strokes lie.
func _map_plane() -> Plane:
	var up := _map.mesh.global_basis.y.normalized()
	return Plane(up, _map.mesh.to_global(Vector3(0.0, LIFT, 0.0)))


# The tip's shadow (not while it draws: the tip is on it), only over the map sheet; smaller
# and darker as the tip comes down.
func _aim_at(tool: StringName) -> void:
	_aim.visible = false
	if _drawing or tool not in INKS:
		return
	var prop := _hand.held()
	var local := _map.mesh.to_local(prop.to_global(prop.anchor_offset))
	var sheet := _map.mesh.get_aabb()
	if not sheet.has_point(Vector3(local.x, sheet.get_center().y, local.z)):
		return
	var height := maxf(local.y - LIFT, 0.0)
	_aim.position = Vector3(local.x, LIFT + 0.0001, local.z)
	_aim.scale = Vector3.ONE * (AIM_M.x + AIM_M.y * height)
	var mat := _aim.mesh.surface_get_material(0) as StandardMaterial3D
	mat.albedo_color.a = clampf(0.75 - height * 12.0, 0.2, 0.75)
	_aim.visible = true


static func _aim_mesh() -> PlaneMesh:
	var soft := Gradient.new()  # dark in the middle, fading out
	soft.colors = PackedColorArray([Color.BLACK, Color(0, 0, 0, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = soft
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = Color.BLACK
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE  # scaled to the tip's height
	mesh.material = mat
	return mesh


func _rebuild() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for i in _scenario.size():
		any = _add_line(st, _scenario[i], _scenario_inks[i]) or any
	for i in _strokes.size():
		any = _add_line(st, _strokes[i], _inks[i]) or any
	_mesh.mesh = st.commit() if any else null


# One stroke as quads along its segments, each run on by half the line's width so the joins
# close and the ends have room to round off (GreasePencil.gdshader draws the line in them).
func _add_line(st: SurfaceTool, points: PackedVector2Array, ink: Color) -> bool:
	if points.size() < 2:
		return false
	var half := line_width * 0.5
	var mesh_w := line_width * MESH_WIDTH
	var total := line_width
	for i in points.size() - 1:
		total += points[i].distance_to(points[i + 1])
	var grain := fposmod(points[0].x * 977.0 + points[0].y * 131.0, 1.0)  # no two alike
	st.set_color(Color(ink, grain))
	st.set_normal(Vector3.UP)  # lit as the paper under it, not edge-on
	var along := half
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var length := a.distance_to(b)
		if length <= 0.0:
			continue
		var dir := (b - a) / length
		var side := dir.orthogonal() * mesh_w * 0.5
		var s0 := along - half
		var s1 := along + length + half
		var a0 := a - dir * half
		var b1 := b + dir * half
		var quad := [
			[a0 - side, Vector2(s0, 0.0)],
			[a0 + side, Vector2(s0, 1.0)],
			[b1 + side, Vector2(s1, 1.0)],
			[a0 - side, Vector2(s0, 0.0)],
			[b1 + side, Vector2(s1, 1.0)],
			[b1 - side, Vector2(s1, 0.0)],
		]
		for corner: Array in quad:
			var v: Vector2 = corner[0]
			var uv: Vector2 = corner[1]
			st.set_uv(uv)
			st.set_uv2(Vector2(total, mesh_w))
			st.add_vertex(Vector3(v.x, LIFT, v.y))
		along += length
	return true
