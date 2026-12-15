class_name TableCamera
extends Node
## The player's view over the table: WASD moves the camera inside [member bounds] (a plane at
## eye height), and it tilts further down the closer it is to the table. The player's camera
## speed and smoothing (settings) scale and switch the movement.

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

var _half := Vector2.ZERO
var _target := Vector3.ZERO
var _speed := 1.0
var _smooth := true

@onready var bounds: MeshInstance3D = $CameraBounds
@onready var camera: Camera3D = $CameraBounds/Camera


func _ready() -> void:
	add_to_group(SettingsFile.GROUP)
	apply_settings(SettingsFile.open())
	bounds.transparency = 1.0
	_half = (bounds.mesh as PlaneMesh).size * 0.5
	camera.global_position.y = bounds.position.y
	camera.global_position = _clamped(camera.global_position)
	_target = camera.global_position
	camera.rotation.x = _tilt()


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	if get_viewport().gui_get_focus_owner() is LineEdit:
		input = Vector2.ZERO  # the keys are typing
	var step := Vector3(input.x * move_speed.x, 0.0, input.y * move_speed.y) * _speed * delta
	_target += step
	_target.y = bounds.position.y
	_target = _clamped(_target)
	camera.global_position = _clamped(
		camera.global_position.lerp(_target, _damp(move_smooth if _smooth else 0.0, delta))
	)
	var tilt_k := tilt_smooth if _smooth else 0.0
	camera.rotation.x = lerpf(camera.rotation.x, _tilt(), _damp(tilt_k, delta))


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
	var near := inverse_lerp(
		bounds.position.z - _half.y, bounds.position.z + _half.y, camera.global_position.z
	)
	return deg_to_rad(lerpf(z_tilt_min_deg, z_tilt_max_deg, clampf(near, 0.0, 1.0)))


## Exponential smoothing factor for one frame.
static func _damp(k: float, dt: float) -> float:
	return 1.0 if k <= 0.0 else 1.0 - exp(-k * dt)
