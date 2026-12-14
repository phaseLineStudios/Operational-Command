class_name TableClock
extends Node
## The mission timer on the table: three buttons (pause, 1x, 2x speed) that stay pressed and an
## LCD with the mission time. Click a button to pause or run the mission at that speed.

## Pause, normal and double speed.
enum Speed { PAUSED, NORMAL, DOUBLE }

## Collision layer of the buttons.
const BUTTON_LAYER := 4
## Clicks further than this (metres) from every button miss.
const BUTTON_REACH_M := 0.05

## The timer model.
@export var timer: Node3D
## Bones that move the pause, play and fast-forward buttons.
@export var button_bones: Array[String] = ["Button.Pause", "Button.Play", "Button.Speed"]
## How far a pressed button sinks.
@export var press_depth := 0.01
## Seconds a button takes to sink or rise.
@export var press_duration := 0.1
## Size of the clickable box over the buttons.
@export var collision_box_size := Vector3(0.08, 0.015, 0.15)
## Position of the clickable box.
@export var collision_box_position := Vector3(0, 0.6, 0)

@export_group("Button Sounds")
## Played when a button goes down.
@export
var button_press_sounds: Array[AudioStream] = [preload("res://audio/sfx/sfx_timer_button.wav")]
## Played when a button comes up.
@export var button_release_sounds: Array[AudioStream] = []
## Random pitch change (0.1 = up to 10 % either way).
@export var button_sound_pitch_variation := 0.1

@export_group("LCD Display")
## Surface of the timer mesh that shows the LCD.
@export var lcd_surface_index := 1
## LCD resolution in pixels.
@export var lcd_resolution := Vector2i(256, 91)
## LCD background.
@export var lcd_bg_color := Color(0.054, 0.0, 0.004, 1.0)
## LCD digits.
@export var lcd_text_color := Color(1.0, 0.645, 0.613, 1.0)
## LCD font.
@export var lcd_font: FontFile
## LCD font size.
@export var lcd_font_size := 24
## Extra space between digits.
@export var lcd_letter_spacing := 0
## Icon while paused.
@export var pause_icon: Texture2D
## Icon at normal speed.
@export var play_icon: Texture2D
## Icon at double speed.
@export var fastforward_icon: Texture2D
## Icon size on the LCD.
@export var icon_size := Vector2(32, 32)

## The mission it controls; set by the table.
var world: SimWorld:
	set(value):
		world = value
		apply()

var speed := Speed.PAUSED

var _skeleton: Skeleton3D
var _bones: Array[int] = []
var _rest_y: Array[float] = []
var _sound: AudioStreamPlayer3D
var _lcd: SubViewport
var _lcd_text: Label
var _lcd_icon: TextureRect
var _shown := ""


func _ready() -> void:
	_sound = AudioStreamPlayer3D.new()
	_sound.bus = &"SFX"
	timer.add_child(_sound)
	var body := StaticBody3D.new()
	body.collision_layer = BUTTON_LAYER
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = collision_box_size
	shape.position = collision_box_position
	body.add_child(shape)
	timer.add_child(body)
	_make_lcd()
	_skeleton = timer.find_children("*", "Skeleton3D")[0] as Skeleton3D
	for bone in button_bones:
		var i := _skeleton.find_bone(bone)
		_bones.append(i)
		_rest_y.append(_skeleton.get_bone_pose_position(i).y if i >= 0 else 0.0)
	_press(Speed.PAUSED, false)


## Pause or run the mission at [param s], as if its button was clicked.
func set_speed(s: Speed) -> void:
	if s == speed:
		return
	_release(speed)
	_press(s, true)
	speed = s
	apply()


## Put the mission in the clock's state again (something else paused or ran it).
func apply() -> void:
	if world == null:
		return
	if speed == Speed.PAUSED:
		world.pause()
	else:
		world.time_scale = 2.0 if speed == Speed.DOUBLE else 1.0
		world.resume()


func _process(_delta: float) -> void:
	var s := int(world.time_s) if world else 0
	var text := "%02d:%02d" % [floori(s / 60.0), s % 60]
	if text + str(speed) == _shown:
		return
	_shown = text + str(speed)
	_lcd_text.text = text
	var icons: Array[Texture2D] = [pause_icon, play_icon, fastforward_icon]
	_lcd_icon.texture = icons[speed]
	_lcd.render_target_update_mode = SubViewport.UPDATE_ONCE


func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var camera := get_viewport().get_camera_3d()
	var from := camera.project_ray_origin(mb.position)
	var params := PhysicsRayQueryParameters3D.create(
		from, from + camera.project_ray_normal(mb.position) * 100.0
	)
	params.collision_mask = BUTTON_LAYER
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(params)
	if hit.is_empty() or not timer.is_ancestor_of(hit["collider"] as Node):
		return
	var nearest := -1
	var best := BUTTON_REACH_M
	for s in _bones.size():
		if _bones[s] < 0:
			continue
		var at := _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones[s]).origin
		var d := (hit["position"] as Vector3).distance_to(at)
		if d < best:
			best = d
			nearest = s
	if nearest >= 0:
		set_speed(nearest as Speed)
		get_viewport().set_input_as_handled()


func _press(s: Speed, sound: bool) -> void:
	_move(s, _rest_y[s] - press_depth)
	if sound:
		_play(button_press_sounds)


func _release(s: Speed) -> void:
	_move(s, _rest_y[s])
	_play(button_release_sounds)


func _move(s: Speed, y: float) -> void:
	var bone := _bones[s]
	if bone < 0:
		return
	var tween := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_method(
		_set_bone_y.bind(bone), _skeleton.get_bone_pose_position(bone).y, y, press_duration
	)


func _set_bone_y(y: float, bone: int) -> void:
	var p := _skeleton.get_bone_pose_position(bone)
	_skeleton.set_bone_pose_position(bone, Vector3(p.x, y, p.z))


func _play(sounds: Array[AudioStream]) -> void:
	if sounds.is_empty():
		return
	_sound.stream = sounds.pick_random()
	_sound.pitch_scale = 1.0 + randf_range(-1.0, 1.0) * button_sound_pitch_variation
	_sound.play()


func _make_lcd() -> void:
	_lcd = SubViewport.new()
	_lcd.size = lcd_resolution
	_lcd.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_lcd)
	var bg := ColorRect.new()
	bg.color = lcd_bg_color
	bg.size = Vector2(lcd_resolution)
	_lcd.add_child(bg)
	var settings := LabelSettings.new()
	settings.font_size = lcd_font_size
	settings.font_color = lcd_text_color
	settings.font = lcd_font
	if lcd_font and lcd_letter_spacing != 0:
		var spaced := FontVariation.new()
		spaced.base_font = lcd_font
		spaced.spacing_glyph = lcd_letter_spacing
		settings.font = spaced
	_lcd_text = Label.new()
	_lcd_text.label_settings = settings
	_lcd_text.position = Vector2(35, 5)
	_lcd_text.size = Vector2(lcd_resolution) - Vector2(60, 10)
	_lcd.add_child(_lcd_text)
	_lcd_icon = TextureRect.new()
	_lcd_icon.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	_lcd_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_lcd_icon.modulate = lcd_text_color
	_lcd_icon.size = icon_size
	_lcd_icon.position = Vector2(lcd_resolution.x - icon_size.x - 15, 0)
	_lcd.add_child(_lcd_icon)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _lcd.get_texture()
	mat.emission_enabled = true
	mat.emission_texture = _lcd.get_texture()
	mat.emission_energy_multiplier = 2.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh := timer.find_children("*", "MeshInstance3D")[0] as MeshInstance3D
	mesh.set_surface_override_material(lcd_surface_index, mat)
