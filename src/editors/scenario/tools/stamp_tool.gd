class_name StampTool
extends ScenarioTool
## Stamps a picture (with an optional label) on the map.

var texture_path := ""
var color := Color.WHITE
var scale := 1.0
var rotation_deg := 0.0
var opacity := 1.0
var label := ""


func _init(p_editor: ScenarioEditor) -> void:
	super(p_editor)
	hints = PackedStringArray(["LMB - Stamp", "RMB / Esc - Done"])


func mouse(event: InputEvent, pos_m: Vector2) -> bool:
	if super(event, pos_m):
		return true
	editor.view.redraw_overlay()
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		if texture_path == "":
			editor.shell.notify("Pick a stamp first")
			return true
		var s := DrawingStamp.new()
		s.texture_path = texture_path
		s.modulate = color
		s.position_m = pos_m
		s.scale = scale
		s.rotation_deg = rotation_deg
		s.opacity = opacity
		s.label = label
		editor.add_drawing("Stamp", s)
		return true
	return event is InputEventMouseMotion


func draw(canvas: Control, _mpp: float) -> void:
	if texture_path == "" or not mouse_m.is_finite() or not ResourceLoader.exists(texture_path):
		return
	var tex: Texture2D = load(texture_path)
	var size := tex.get_size() * scale
	canvas.draw_set_transform(mouse_m, deg_to_rad(rotation_deg))
	var c := color
	c.a *= opacity * 0.6
	canvas.draw_texture_rect(tex, Rect2(-size * 0.5, size), false, c)
	canvas.draw_set_transform(Vector2.ZERO)
