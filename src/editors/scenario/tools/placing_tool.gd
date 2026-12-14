class_name PlacingTool
extends ScenarioTool
## Places something with a click: [member place] gets the terrain position. With [member once]
## the tool is done after one.

## [code]func(pos_m: Vector2) -> void[/code]
var place: Callable
var once := false
## Shown under the mouse.
var ghost: Texture2D
var ghost_px := 32.0


func _init(
	p_editor: ScenarioEditor, p_place: Callable, p_ghost: Texture2D, p_once := false
) -> void:
	super(p_editor)
	place = p_place
	ghost = p_ghost
	once = p_once
	hints = PackedStringArray(["LMB - Place", "RMB / Esc - Cancel"])


func mouse(event: InputEvent, pos_m: Vector2) -> bool:
	if super(event, pos_m):
		return true
	editor.view.redraw_overlay()
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		if editor.model.contains(pos_m):
			place.call(pos_m)
			if once:
				finished.emit()
		return true
	return event is InputEventMouseMotion


func draw(canvas: Control, mpp: float) -> void:
	if ghost and mouse_m.is_finite():
		var size := Vector2.ONE * ghost_px * mpp
		canvas.draw_texture_rect(
			ghost, Rect2(mouse_m - size * 0.5, size), false, Color(1, 1, 1, 0.6)
		)
