class_name TableCamera
extends Node
## The player's view over the table: WASD moves the camera inside [member bounds] (a plane at
## eye height), and it tilts further down the closer it is to the table. The mouse wheel zooms
## in towards what is under the mouse (the camera moves along that ray, its tilt unchanged, so
## the point stays under the mouse) and back out. The player's camera speed and smoothing
## (settings) scale and switch the movement.

## Physics layers the zoomed camera keeps clear of: the table and what is fixed on it (props
## that are picked up, on [constant TableProp.LAYER], are not in the way).
const SOLID_MASK := 1

## Movement speed in metres per second along x (sideways) and z (towards the table).
@export var move_speed := Vector2(12.0, 12.0)
## How quickly the camera catches up with where it is heading (higher is snappier).
@export var move_smooth := 10.0
## Tilt in degrees at the far edge of the bounds.
@export var z_tilt_min_deg := 15.0
## Tilt in degrees at the near edge of the bounds.
@export var z_tilt_max_deg := 55.0
## How quickly the tilt catches up.
@export var tilt_smooth := 10.0
## Share of the way to the point under the mouse one wheel step zooms in (and back out).
@export_range(0.05, 0.5, 0.01) var zoom_step := 0.2
## Closest the camera comes to what is under the mouse, in metres.
@export var zoom_min_distance_m := 0.12
## Farthest the camera moves in from its place over the table, in metres.
@export var zoom_max_m := 0.6
## Least room the zoomed camera keeps from the table and anything standing on it, in metres
## (more than the camera's near plane reaches, so nothing is cut open).
@export var zoom_clearance_m := 0.08

## While true (a prop is held up to read in front of the camera) the camera stays on its plane
## and the wheel does not zoom; the zoom comes back after.
var zoom_paused := false
## Metres the player moved the view, and zoom steps in or out, since the table opened.
var moved_m := 0.0
var zooms := 0

var _half := Vector2.ZERO
# The camera's place on the bounds plane, smoothed; the zoom moves it off the plane.
var _base := Vector3.ZERO
# Zoom offset from the plane: where it is heading and where it is.
var _zoom := Vector3.ZERO
var _zoom_now := Vector3.ZERO
var _target := Vector3.ZERO
var _speed := 1.0
var _smooth := true

@onready var bounds: MeshInstance3D = $CameraBounds
@onready var camera: Camera3D = $CameraBounds/Camera


func _ready() -> void:
	add_to_group(SettingsFile.GROUP)
	apply_settings(SettingsFile.open())
	bounds.visible = false  # an editor helper (the camera under it still renders)
	_half = (bounds.mesh as PlaneMesh).size * 0.5
	camera.global_position.y = bounds.position.y
	camera.global_position = _clamped(camera.global_position)
	_target = camera.global_position
	_base = _target
	camera.rotation.x = _tilt()


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	if get_viewport().gui_get_focus_owner() is LineEdit:
		input = Vector2.ZERO  # the keys are typing
	var step := Vector3(input.x * move_speed.x, 0.0, input.y * move_speed.y) * _speed * delta
	_target += step
	moved_m += step.length()
	_target.y = bounds.position.y
	_target = _clamped(_target)
	var k := _damp(move_smooth if _smooth else 0.0, delta)
	_base = _clamped(_base.lerp(_target, k))
	_zoom_now = _zoom_now.lerp(Vector3.ZERO if zoom_paused else _zoom, k)
	camera.global_position = _clear(_base + _zoom_now)
	var tilt_k := tilt_smooth if _smooth else 0.0
	camera.rotation.x = lerpf(camera.rotation.x, _tilt(), _damp(tilt_k, delta))


func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or zoom_paused:
		return
	if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
		zoom_in(mb.position)
	elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		zoom_out()
	else:
		return
	get_viewport().set_input_as_handled()


## Move a [member zoom_step] of the way towards what is under [param screen], stopping
## [member zoom_min_distance_m] short of it and [member zoom_max_m] from the plane.
func zoom_in(screen: Vector2) -> void:
	zooms += 1
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	var params := PhysicsRayQueryParameters3D.create(from, from + dir * 10.0)
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(params)
	if hit.is_empty():
		return
	var at: Vector3 = hit["position"]
	# measured from where the camera is heading, so quick steps do not run past the stop
	var room := (at - _clamped(_target) - _zoom).dot(dir) - zoom_min_distance_m
	if room > 0.0:
		_zoom = (_zoom + dir * room * zoom_step).limit_length(zoom_max_m)


## Move a [member zoom_step] of the way back to the plane.
func zoom_out() -> void:
	zooms += 1
	_zoom *= 1.0 - zoom_step
	if _zoom.length() < 0.005:
		_zoom = Vector3.ZERO


# [param pos] kept [member zoom_clearance_m] short of anything solid (the table, the radio ...)
# between the camera's place on the plane and it, and that far above whatever is under it.
func _clear(pos: Vector3) -> Vector3:
	var off := pos - _base
	if off.length() < 0.001:
		return pos
	var space := camera.get_world_3d().direct_space_state
	var dir := off.normalized()
	var reach := pos + dir * zoom_clearance_m
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(_base, reach, SOLID_MASK))
	if not hit.is_empty():
		var at: Vector3 = hit["position"]
		pos = at - dir * zoom_clearance_m
	var below := pos + Vector3.DOWN * zoom_clearance_m
	hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(pos, below, SOLID_MASK))
	if not hit.is_empty():
		var floor_at: Vector3 = hit["position"]
		pos.y = floor_at.y + zoom_clearance_m
	return pos


## Take camera speed and smoothing from [param cfg].
func apply_settings(cfg: ConfigFile) -> void:
	var pct: float = SettingsFile.value(cfg, "camera/pan_speed")
	var smooth: bool = SettingsFile.value(cfg, "camera/smoothing")
	_speed = pct / 100.0
	_smooth = smooth


func _clamped(p: Vector3) -> Vector3:
	var c := bounds.position
	p.x = clampf(p.x, c.x - _half.x, c.x + _half.x)
	p.z = clampf(p.z, c.z - _half.y, c.z + _half.y)
	return p


## The tilt for the camera's place between the far and near edge.
func _tilt() -> float:
	if _half.y <= 0.0:
		return deg_to_rad(z_tilt_min_deg)
	var near := inverse_lerp(bounds.position.z - _half.y, bounds.position.z + _half.y, _base.z)
	return deg_to_rad(lerpf(z_tilt_min_deg, z_tilt_max_deg, clampf(near, 0.0, 1.0)))


## Exponential smoothing factor for one frame.
static func _damp(k: float, dt: float) -> float:
	return 1.0 if k <= 0.0 else 1.0 - exp(-k * dt)
