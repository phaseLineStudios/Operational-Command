class_name PropHand
extends Node
## The player's hand: click a [TableProp] to pick it up, it follows the mouse over the table
## ([member bounds] is the plane it moves on), release (or right-click a toggle prop) to drop it,
## double-click to hold a document up and read it. A [DropMarker] shows where a carried prop
## will land (props that go back to their place when dropped have none).

## How quickly a held prop follows the mouse (0 jumps).
@export var follow_smooth := 18.0

## A held [member TableProp.press_on_map] prop is pressed onto [member press_plane] (set by
## [MapDrawing] while it draws) instead of carried on [member bounds].
var pressing := false
## Where a pressed prop's anchor goes: the map's surface.
var press_plane := Plane()

var _held: TableProp
var _grab_local := Vector3.ZERO
var _point := Vector3.INF
var _resume_drag := false
var _marker := DropMarker.new()

@onready var cameras: TableCamera = %CameraController
@onready var camera: Camera3D = %CameraController.get_node("CameraBounds/Camera")
@onready var bounds: MeshInstance3D = $InteractionBounds


func _ready() -> void:
	bounds.visible = false  # an editor helper: only its place and size are read
	add_child(_marker)


## The prop in hand, or null.
func held() -> TableProp:
	return _held


## Put down whatever is held (a menu opened, the mission ended).
func let_go() -> void:
	if _held and _held.is_inspecting():
		_held.end_inspect()
	_drop()


func _unhandled_input(event: InputEvent) -> void:
	if _held and _held.is_inspecting():
		_inspect_input(event)
		return
	var mb := event as InputEventMouseButton
	if mb == null:
		return
	if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.double_click and _held and _held.inspect_enabled:
			_held.start_inspect(camera)
		elif _held == null:
			_pick(mb.position)
			if _held == null:
				return
			if mb.double_click and _held.inspect_enabled:
				_held.start_inspect(camera)
		else:
			return
	elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and _held and _held.pick_toggle:
		_drop()
	elif not mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _held:
		if _held.pick_toggle:
			return
		if _resume_drag:
			_resume_drag = false
		else:
			_drop()
	else:
		return
	get_viewport().set_input_as_handled()


func _inspect_input(event: InputEvent) -> void:
	if not _held.handle_inspect_input(event):
		return
	get_viewport().set_input_as_handled()
	if _held.is_inspecting():
		return
	var mb := event as InputEventMouseButton
	var key := event as InputEventKey
	_resume_drag = mb != null and mb.button_index == MOUSE_BUTTON_LEFT
	if key and key.keycode == KEY_ESCAPE:
		_drop()


func _process(delta: float) -> void:
	# a page held up hangs in front of the camera: zoomed in, it would sink into the table
	cameras.zoom_paused = _held != null and _held.is_inspecting()
	var landing := _held != null and not _held.is_inspecting()
	_marker.track(_held if landing and not _held.snap_to_origin_position else null)
	if not landing:
		return
	var screen := get_viewport().get_mouse_position()
	var p := _on_table(screen)
	if p.is_finite() and pressing and _held.press_on_map:
		var hit: Variant = press_plane.intersects_ray(
			camera.project_ray_origin(screen), camera.project_ray_normal(screen)
		)
		p = hit as Vector3 if hit != null else p
	if p.is_finite():
		_point = p
	if not _point.is_finite():
		return
	var target := _point - _held.global_basis * _grab_local
	var a := 1.0 if follow_smooth <= 0.0 else clampf(follow_smooth * delta, 0.0, 1.0)
	_held.global_position = _held.global_position.lerp(target, a)


func _pick(screen: Vector2) -> void:
	var from := camera.project_ray_origin(screen)
	var params := PhysicsRayQueryParameters3D.create(
		from, from + camera.project_ray_normal(screen) * 100.0
	)
	params.collision_mask = TableProp.LAYER
	params.collide_with_areas = true
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(params)
	var prop := hit.get("collider") as TableProp
	if prop == null:
		return
	_held = prop
	_held.pick_up()
	_grab_local = _held.grab_offset(hit["position"] as Vector3)
	_point = _on_table(screen)
	if _point.is_finite():
		_held.global_position = _point - _held.global_basis * _grab_local


func _drop() -> void:
	if _held:
		_held.drop()
	_held = null
	_point = Vector3.INF
	_resume_drag = false
	pressing = false


## Where the mouse at [param screen] meets the table plane; INF if off it.
func _on_table(screen: Vector2) -> Vector3:
	var t := bounds.global_transform
	var hit: Variant = Plane(t.basis.y.normalized(), t.origin).intersects_ray(
		camera.project_ray_origin(screen), camera.project_ray_normal(screen)
	)
	if hit == null:
		return Vector3.INF
	var local := t.affine_inverse() * (hit as Vector3)
	var half := (bounds.mesh as PlaneMesh).size * 0.5
	if absf(local.x) > half.x or absf(local.z) > half.y:
		return Vector3.INF
	return hit as Vector3
