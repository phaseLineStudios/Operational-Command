class_name TableProp
extends RigidBody3D
## Something on the table the player can pick up, carry, drop and (documents) hold up to read.
## [PropHand] moves it; a prop only knows how to be held, dropped and inspected.

## The paper surface on the clipboard model, used to map clicks onto a document.
const PAPER_SURFACE := 3
## Collision layer every prop is on; [PropHand] picks from it.
const LAYER := 2
## How far past the paper's top edge a click still lands on the pages turned over the clip.
const OVER_CLIP_M := 0.07
## Render layer of a prop held up to read: its reading light lights only this layer.
const READ_LAYER := 1 << 19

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
## While it draws or rubs out, its anchor is pressed onto the map instead of carried above
## the table (pens and eraser).
@export var press_on_map := false
## Cast its shadow while held (off for pens: the shadow under their tip is the one that counts).
@export var held_shadow := true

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
## Energy of a small warm light on it while it is held up to read, as if under the bulb; it
## lights nothing else (0: none).
@export var inspect_light := 0.0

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
## Smallest speed lost in a hit, in m/s, that makes a sound (full volume at 1 m/s); speed, not
## impulse, so a light prop landing on another sounds as one landing on the table.
@export var collision_sound_min_speed := 0.1
## Seconds between two impact sounds.
@export var collision_sound_cooldown := 0.1

## Off while the table is set up, so props settling on load stay quiet.
var sounds_enabled := false
## Its outline seen from above over its collision box (alpha: solid), for the shadow a
## [DropMarker] casts while it is carried; null for a plain soft box.
var footprint: Texture2D

var _origin: Transform3D
var _sound: AudioStreamPlayer3D
var _last_sound_s := 0.0
var _impact := 0.0  # speed lost against something since the last physics frame
var _last_velocity := Vector3.ZERO
var _inspect_camera: Camera3D
var _pre_inspect: Transform3D
var _light: OmniLight3D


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
	if inspect_light > 0.0:
		_make_reading_light()


## Where to hold it, in local space, when it was clicked at [param hit_position].
func grab_offset(hit_position: Vector3) -> Vector3:
	return anchor_offset if use_fixed_anchor else to_local(hit_position)


## Picked up: stop simulating it and turn it to its held rotation.
func pick_up() -> void:
	freeze = true
	global_rotation_degrees = held_rotation
	if not held_shadow:
		_cast_shadow(false)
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
	if not held_shadow:
		_cast_shadow(true)
	if hide_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _cast_shadow(on: bool) -> void:
	for g: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		g.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if on
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)


#region Inspect


## Hold it up in front of [param camera].
func start_inspect(camera: Camera3D) -> void:
	if is_inspecting():
		return
	_inspect_camera = camera
	_pre_inspect = global_transform
	freeze = true
	if _light:
		_light.visible = true


## Put it back where it was before it was inspected.
func end_inspect() -> void:
	if not is_inspecting():
		return
	_inspect_camera = null
	global_transform = _pre_inspect
	global_rotation_degrees = held_rotation
	if _light:
		_light.visible = false


## Its reading light: shown while it is held up, lighting only [constant READ_LAYER], which
## its meshes are on from the start (meshes added later take their parent's layers). Nothing
## changes but the light's visibility at runtime: freeing a light just after its geometry
## changed layers crashes Godot 4.7's renderer.
func _make_reading_light() -> void:
	for node in find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).layers |= READ_LAYER
	_light = OmniLight3D.new()
	_light.light_energy = inspect_light
	_light.light_color = Color(1.0, 0.86, 0.7)
	_light.light_specular = 0.2
	_light.light_cull_mask = READ_LAYER
	_light.light_volumetric_fog_energy = 0.0
	_light.omni_range = 0.45  # the page held up, not the ones on the table
	_light.position = Vector3(0.0, 0.3, 0.05)  # in front of the page, a little above
	_light.visible = false
	add_child(_light)


## Whether it is held up in front of the camera.
func is_inspecting() -> bool:
	return _inspect_camera != null


## Handle [param event] while inspected: Esc or a click off it ends the inspection, a left- or
## right-click on the paper goes to [member document_viewport] (to turn its pages), and a click
## on the pages turned over the clip, past the paper's top, turns back. True if the event was
## used.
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
	var right := mb.button_index == MOUSE_BUTTON_RIGHT
	if not right and (mb.button_index != MOUSE_BUTTON_LEFT or document_viewport == null):
		return false
	var on_prop: bool = _ray(mb.position).get("collider") == self
	var at := _on_paper_plane(mb.position) if document_viewport else Vector3.INF
	var uv := _paper_uv({"position": at}) if at.is_finite() else Vector2.INF
	if uv.is_finite():
		_click_page(mb.button_index, uv)
	elif at.is_finite() and _over_clip(at):
		_click_page(MOUSE_BUTTON_RIGHT, Vector2(0.5, 0.5))  # back
	elif not on_prop:
		end_inspect()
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


## A whole click (press and release) of [param button] at [param uv] on the page.
func _click_page(button: MouseButton, uv: Vector2) -> void:
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = button
		click.pressed = down
		click.position = uv * Vector2(document_viewport.size)
		click.global_position = click.position
		document_viewport.push_input(click)


## The paper's mesh (the first one under "Mesh").
func _paper() -> MeshInstance3D:
	for child in get_node("Mesh").get_children():
		if child is MeshInstance3D:
			return child
	return null


## Where the ray through [param screen] meets the paper's plane; INF if it does not.
func _on_paper_plane(screen: Vector2) -> Vector3:
	var mi := _paper()
	if mi == null:
		return Vector3.INF
	var y: float = (mi.mesh as ArrayMesh).surface_get_arrays(PAPER_SURFACE)[Mesh.ARRAY_VERTEX][0].y
	var plane := Plane(mi.global_basis.y.normalized(), mi.to_global(Vector3(0.0, y, 0.0)))
	var hit: Variant = plane.intersects_ray(
		_inspect_camera.project_ray_origin(screen), _inspect_camera.project_ray_normal(screen)
	)
	return hit as Vector3 if hit != null else Vector3.INF


## [param at] (on the paper's plane) is past the paper's top edge, over the clip where turned
## pages lie, within [constant OVER_CLIP_M].
func _over_clip(at: Vector3) -> bool:
	var mi := _paper()
	var verts: PackedVector3Array = (mi.mesh as ArrayMesh).surface_get_arrays(PAPER_SURFACE)[
		Mesh.ARRAY_VERTEX
	]
	var page := AABB(verts[0], Vector3.ZERO)
	for v in verts:
		page = page.expand(v)
	var local := mi.to_local(at)
	return (
		local.x > page.position.x
		and local.x < page.end.x
		and local.z < page.position.z
		and local.z > page.position.z - OVER_CLIP_M
	)


## Where on the paper [param hit] landed, as UV; INF if not on the paper. The paper is one flat
## sheet, so the hit is placed against its first triangle (a box collider names no face).
func _paper_uv(hit: Dictionary) -> Vector2:
	var mi := _paper()
	var mesh := mi.mesh as ArrayMesh if mi else null
	if mesh == null or mesh.get_surface_count() <= PAPER_SURFACE:
		return Vector2.INF
	var arrays := mesh.surface_get_arrays(PAPER_SURFACE)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var i := indices if not indices.is_empty() else PackedInt32Array([0, 1, 2])
	var local := mi.to_local(hit["position"] as Vector3)
	var w := Geometry3D.get_triangle_barycentric_coords(
		local, verts[i[0]], verts[i[1]], verts[i[2]]
	)
	var uv := uvs[i[0]] * w.x + uvs[i[1]] * w.y + uvs[i[2]] * w.z
	var bounds := Rect2(uvs[0], Vector2.ZERO)
	for u in uvs:
		bounds = bounds.expand(u)
	return uv if bounds.grow(0.001).has_point(uv) else Vector2.INF


#endregion
#region Sounds


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if state.get_contact_count() > 0:
		_impact = maxf(_impact, (_last_velocity - state.linear_velocity).length())
	_last_velocity = state.linear_velocity


func _physics_process(_delta: float) -> void:
	if _impact <= collision_sound_min_speed or _sound == null or not sounds_enabled:
		_impact = 0.0
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_sound_s >= collision_sound_cooldown:
		_play(clampf(remap(_impact, collision_sound_min_speed, 1.0, -10.0, 0.0), -10.0, 0.0))
		_last_sound_s = now
	_impact = 0.0


func _play(volume_db: float) -> void:
	if _sound == null:
		return
	_sound.stream = collision_sounds.pick_random()
	_sound.volume_db = volume_db
	_sound.play()

#endregion
