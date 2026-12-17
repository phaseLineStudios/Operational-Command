class_name MapDrawing
extends Node
## Drawing on the map: hold a pen and press the left button to draw in its colour, hold the
## eraser to rub out. Strokes last for the mission. The scenario's own strokes are drawn too
## and cannot be erased.

## The player's strokes changed; [param count] strokes are on the map now.
signal strokes_changed(count: int)

## Pen props and their ink.
const INKS: Dictionary[StringName, Color] = {
	&"PenBlack": Color.BLACK, &"PenBlue": Color.BLUE, &"PenRed": Color.RED
}
## The eraser prop.
const ERASER := &"Eraser"
## Lift of the strokes above the map plane: on the acetate over the paper.
const LIFT := TableMap.ACETATE_LIFT_M + 0.0002

## Pen line width in metres on the table.
@export var line_width := 0.001
## Eraser width in metres on the table.
@export var eraser_width := 0.015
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

@onready var _hand: PropHand = %ObjectController
@onready var _map: TableMap = %MapController


func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for m: MeshInstance3D in [_mesh, _live]:
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_map.mesh.add_child(m)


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
	elif not mb.pressed and _drawing:
		_drawing = false
		if tool in INKS and _current.size() >= 2:
			_strokes.append(_current.duplicate())
			_inks.append(INKS[tool])
			strokes_changed.emit(_strokes.size())
		_current.clear()
		_live.mesh = null
		_rebuild()


func _process(_delta: float) -> void:
	var tool := _tool()
	if not _drawing or tool == &"":
		return
	var p := _on_map(get_viewport().get_mouse_position())
	if (
		not p.is_finite()
		or (not _current.is_empty() and _current[-1].distance_to(p) <= point_spacing)
	):
		return
	_current.append(p)
	if tool == ERASER:
		if _erase(p):
			_rebuild()
	else:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_live.mesh = st.commit() if _add_line(st, _current, INKS[tool]) else null


## Rub out player strokes within [member eraser_width] of [param at]; a cut stroke splits.
## True if anything was rubbed out.
func _erase(at: Vector2) -> bool:
	var kept: Array[PackedVector2Array] = []
	var kept_inks: Array[Color] = []
	for i in _strokes.size():
		var piece := PackedVector2Array()
		for p in _strokes[i]:
			if p.distance_to(at) >= eraser_width:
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


func _rebuild() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for i in _scenario.size():
		any = _add_line(st, _scenario[i], _scenario_inks[i]) or any
	for i in _strokes.size():
		any = _add_line(st, _strokes[i], _inks[i]) or any
	_mesh.mesh = st.commit() if any else null


func _add_line(st: SurfaceTool, points: PackedVector2Array, ink: Color) -> bool:
	if points.size() < 2:
		return false
	st.set_color(ink)
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var side := (b - a).normalized().orthogonal() * line_width * 0.5
		for v: Vector2 in [a - side, a + side, b + side, a - side, b + side, b - side]:
			st.add_vertex(Vector3(v.x, LIFT, v.y))
	return true


## Where [param screen] meets the map plane, in its local x, z; INF if it does not.
func _on_map(screen: Vector2) -> Vector2:
	var camera := get_viewport().get_camera_3d()
	var m := _map.mesh
	var hit: Variant = Plane(m.global_basis.y.normalized(), m.global_position).intersects_ray(
		camera.project_ray_origin(screen), camera.project_ray_normal(screen)
	)
	if hit == null:
		return Vector2.INF
	var local := m.to_local(hit as Vector3)
	return Vector2(local.x, local.z)
