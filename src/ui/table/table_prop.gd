class_name TableProp
extends RigidBody3D
## Something on the table the player can pick up, carry, drop and (documents) hold up to read.
## [PropHand] moves it; a prop only knows how to be held, dropped and inspected.

## The paper surface on the clipboard model, used to map clicks onto a document.
const PAPER_SURFACE := 3
## Collision layer every prop is on; [PropHand] picks from it.
const LAYER := 2

## Rotation (degrees) while held.
@export var held_rotation := Vector3.ZERO
## Click once to pick up and right-click to drop (pens), instead of holding the button.
@export var pick_toggle := false
## Hide the mouse while held (pens and eraser are the pointer then).
@export var hide_mouse := false
## Hold at [member anchor_offset] instead of where it was clicked.
@export var use_fixed_anchor := false
## The point held, in local space (a pen's tip).
@export var anchor_offset := Vector3.ZERO

@export_group("Drop logic")
## Go back to where it started when dropped.
@export var snap_to_origin_position := false
## Go back to its starting rotation when dropped.
@export var snap_to_origin_rotation := false

@export_group("Inspect")
## Double-click holds it up in front of the camera.
@export_custom(PROPERTY_HINT_GROUP_ENABLE, "") var inspect_enabled := false
## Offset from the camera while inspected (forward is -z).
@export var inspect_offset := Vector3(-0.2, 0, -0.2)
## Rotation relative to the camera while inspected, in degrees.
@export var inspect_rotation := Vector3.ZERO
## How quickly it moves into the inspect pose (0 jumps).
@export var inspect_smooth := 14.0

@export_group("Document Input")
## A document's page: clicks on the paper while inspected go to this viewport.
@export var document_viewport: SubViewport

@export_group("Collision Sounds")
## Played at random when it hits something.
@export var collision_sounds: Array[AudioStream] = [
	preload("res://audio/sfx/sfx_drop_generic_01.wav"),
	preload("res://audio/sfx/sfx_drop_generic_02.wav"),
	preload("res://audio/sfx/sfx_drop_generic_03.wav"),
	preload("res://audio/sfx/sfx_drop_generic_04.wav"),
]
## Smallest impact impulse that makes a sound.
@export var collision_sound_min_impulse := 0.1
## Seconds between two impact sounds.
@export var collision_sound_cooldown := 0.1

## Off while the table is set up, so props settling on load stay quiet.
var sounds_enabled := false

var _origin: Transform3D
var _sound: AudioStreamPlayer3D
var _last_sound_s := 0.0
var _impulse := 0.0
var _inspect_camera: Camera3D
var _pre_inspect: Transform3D


func _enter_tree() -> void:
	if not collision_sounds.is_empty():
		max_contacts_reported = 4
		contact_monitor = true


func _ready() -> void:
	collision_layer = LAYER
	_origin = global_transform
	if not collision_sounds.is_empty():
		_sound = AudioStreamPlayer3D.new()
		_sound.bus = &"SFX"
		add_child(_sound)


## Where to hold it, in local space, when it was clicked at [param hit_position].
func grab_offset(hit_position: Vector3) -> Vector3:
	return anchor_offset if use_fixed_anchor else to_local(hit_position)


## Picked up: stop simulating it and turn it to its held rotation.
func pick_up() -> void:
	freeze = true
	global_rotation_degrees = held_rotation
	if hide_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


## Dropped: fall onto the table, or go back to where it started.
func drop() -> void:
	if snap_to_origin_position:
		global_position = _origin.origin
		if snap_to_origin_rotation:
			global_basis = _origin.basis
		freeze = true
		_play(0.0)
	else:
		if snap_to_origin_rotation:
			global_basis = _origin.basis
		freeze = false
	if hide_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


#region Inspect


## Hold it up in front of [param camera].
func start_inspect(camera: Camera3D) -> void:
	if is_inspecting():
		return
	_inspect_camera = camera
	_pre_inspect = global_transform
	freeze = true


## Put it back where it was before it was inspected.
func end_inspect() -> void:
	if not is_inspecting():
		return
	_inspect_camera = null
	global_transform = _pre_inspect
	global_rotation_degrees = held_rotation


## Whether it is held up in front of the camera.
func is_inspecting() -> bool:
	return _inspect_camera != null


## Handle [param event] while inspected: Esc or a right-click off it ends the inspection, a
## left-click on the paper goes to [member document_viewport], a left-click off it ends it.
## True if the event was used.
func handle_inspect_input(event: InputEvent) -> bool:
	if not is_inspecting():
		return false
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		end_inspect()
		return true
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed:
		return false
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		if _ray(mb.position).get("collider") != self:
			end_inspect()
		return true
	if mb.button_index != MOUSE_BUTTON_LEFT or document_viewport == null:
		return false
	var hit := _ray(mb.position)
	if hit.get("collider") != self:
		end_inspect()
		return true
	var uv := _paper_uv(hit)
	if uv.is_finite():
		var forward := InputEventMouseButton.new()
		forward.button_index = mb.button_index
		forward.pressed = true
		forward.position = uv * Vector2(document_viewport.size)
		forward.global_position = forward.position
		document_viewport.push_input(forward)
	return true


func _process(delta: float) -> void:
	if not is_inspecting():
		return
	var cam := _inspect_camera.global_transform
	var target := cam * Transform3D(Basis(), inspect_offset)
	target.basis = cam.basis * Basis.from_euler(inspect_rotation * deg_to_rad(1.0))
	if inspect_smooth <= 0.0:
		global_transform = target
		return
	var a := clampf(inspect_smooth * delta, 0.0, 1.0)
	var q := global_basis.get_rotation_quaternion().slerp(target.basis.get_rotation_quaternion(), a)
	global_transform = Transform3D(Basis(q), global_position.lerp(target.origin, a))


func _ray(screen: Vector2) -> Dictionary:
	var from := _inspect_camera.project_ray_origin(screen)
	var params := PhysicsRayQueryParameters3D.create(
		from, from + _inspect_camera.project_ray_normal(screen) * 100.0
	)
	params.collision_mask = LAYER
	return get_world_3d().direct_space_state.intersect_ray(params)


## Where on the paper [param hit] landed, as UV; INF if not on the paper.
func _paper_uv(hit: Dictionary) -> Vector2:
	var mi: MeshInstance3D = null
	for child in get_node("Mesh").get_children():
		if child is MeshInstance3D:
			mi = child
			break
	var mesh := mi.mesh as ArrayMesh if mi else null
	if mesh == null or mesh.get_surface_count() <= PAPER_SURFACE:
		return Vector2.INF
	var arrays := mesh.surface_get_arrays(PAPER_SURFACE)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var face: int = hit.get("face_index", -1)
	var i := PackedInt32Array([face * 3, face * 3 + 1, face * 3 + 2])
	if not indices.is_empty():
		if face < 0 or face * 3 + 2 >= indices.size():
			return Vector2.INF
		i = PackedInt32Array([indices[face * 3], indices[face * 3 + 1], indices[face * 3 + 2]])
	if face < 0 or i[2] >= verts.size() or i[1] >= verts.size() or i[0] >= verts.size():
		return Vector2.INF
	var w := Geometry3D.get_triangle_barycentric_coords(
		hit["position"] as Vector3,
		mi.to_global(verts[i[0]]),
		mi.to_global(verts[i[1]]),
		mi.to_global(verts[i[2]])
	)
	return uvs[i[0]] * w.x + uvs[i[1]] * w.y + uvs[i[2]] * w.z


#endregion
#region Sounds


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	for c in state.get_contact_count():
		_impulse = maxf(_impulse, state.get_contact_impulse(c).length())


func _physics_process(_delta: float) -> void:
	if _impulse <= collision_sound_min_impulse or _sound == null or not sounds_enabled:
		_impulse = 0.0
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_sound_s >= collision_sound_cooldown:
		_play(clampf(remap(_impulse, collision_sound_min_impulse, 1.0, -10.0, 0.0), -10.0, 0.0))
		_last_sound_s = now
	_impulse = 0.0


func _play(volume_db: float) -> void:
	if _sound == null:
		return
	_sound.stream = collision_sounds.pick_random()
	_sound.volume_db = volume_db
	_sound.play()

#endregion
