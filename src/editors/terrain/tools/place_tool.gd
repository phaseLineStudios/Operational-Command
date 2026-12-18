class_name PlaceTool
extends TerrainTool
## Places things at a spot (point symbols, labels): click empty ground to place one, drag one to
## move it, Backspace or Delete removes the one under the mouse.

## The map layer its features are drawn on (redrawn alone while one is dragged).
var map_layer := &"Points"

var _hover: Resource
var _drag: Resource
var _drag_before: Resource


## The features this tool places.
func features() -> Array:
	return []


## A new feature at [param _pos_m], or null when the options are not set.
func make(_pos_m: Vector2) -> Resource:
	return null


## How far from its spot a feature is picked, in terrain metres.
func reach_m(_f: Resource) -> float:
	return pick_m()


func mouse(event: InputEvent, pos_m: Vector2) -> bool:
	mouse_m = pos_m
	var mb := event as InputEventMouseButton
	if event is InputEventMouseMotion:
		if _drag:
			_drag.set("pos", editor.terrain_clamp(pos_m))
			editor.refresh_soon(map_layer)
		else:
			_hover = _at(pos_m)
		editor.view.redraw_overlay()
		return _drag != null
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return false
	if mb.pressed:
		_hover = _at(pos_m)
		if _hover:
			_drag = _hover
			_drag_before = _hover.duplicate()
		else:
			var f := make(editor.terrain_clamp(pos_m))
			if f:
				f.set("id", editor.next_feature_id(features()))
				editor.change_feature("Place " + title.to_lower(), features(), null, f)
	elif _drag:
		if _drag.get("pos") != _drag_before.get("pos"):
			editor.change_feature(
				"Move " + title.to_lower(), features(), _drag_before, _drag.duplicate(), true
			)
		_drag = null
	return true


func key(event: InputEventKey) -> bool:
	if event.keycode in [KEY_BACKSPACE, KEY_DELETE] and _hover and not _drag:
		editor.change_feature("Delete " + title.to_lower(), features(), _hover, null)
		_hover = null
		return true
	if event.keycode == KEY_ESCAPE and _drag:
		editor.change_feature("Move " + title.to_lower(), features(), _drag, _drag_before)
		_drag = null
		return true
	return false


func draw(canvas: Control) -> void:
	var width := 2.0 * editor.view.metres_per_pixel()
	# only those in view: an imported terrain has tens of thousands of buildings
	var seen := Rect2(editor.view.to_terrain(Vector2.ZERO), Vector2.ZERO).expand(
		editor.view.to_terrain(editor.view.size)
	)
	for f: Resource in features():
		var spot: Vector2 = f.get("pos")
		if not seen.grow(reach_m(f)).has_point(spot):
			continue
		var color := HOVER_COLOR if f == _hover else HANDLE_COLOR
		canvas.draw_arc(spot, reach_m(f), 0, TAU, 24, color, width)


func deactivate() -> void:
	_hover = null
	_drag = null
	mouse_m = Vector2.INF


func _at(pos_m: Vector2) -> Resource:
	var list := features()
	for i in range(list.size() - 1, -1, -1):
		var f: Resource = list[i]
		var spot: Vector2 = f.get("pos")
		if spot.distance_to(pos_m) <= reach_m(f):
			return f
	return null
