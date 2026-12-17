class_name PolylineTool
extends TerrainTool
## Draws areas (woods, water, towns) or lines (roads, creeks) point by point. Click to add a
## point to the feature being edited (the first click starts a new one with the chosen brush),
## drag a point to move it; clicking a point of another feature edits that one.

## Areas when true, lines when false.
var areas := true
## The brush new features get (and the edited one changes to).
var brush_id := ""
## Width of new lines, in map pixels.
var line_width_px := 1.0
## Id of the feature being edited; -1 for none.
var edit_id := -1
var _drag := -1
var _hover := -1
var _drag_before: Resource


func _init(p_editor: TerrainEditor, p_areas: bool) -> void:
	super(p_editor)
	areas = p_areas
	title = "Area" if areas else "Line"
	icon = (
		preload("res://assets/textures/ui/editors_polygon_tool.png")
		if areas
		else preload("res://assets/textures/ui/editors_line_tool.png")
	)
	hints = PackedStringArray(
		[
			"LMB - Add point / drag point",
			"Backspace - Remove last point",
			"Enter / Esc - Finish",
			"Delete - Delete feature"
		]
	)


func build_options(box: Container) -> void:
	var type := TerrainBrush.FeatureType.AREA if areas else TerrainBrush.FeatureType.LINEAR
	brush_list(box, editor.brushes, type, brush_id, _pick_brush)
	if not areas:
		var s := slider(
			box,
			"Line width (px)",
			0.5,
			12,
			0.5,
			line_width_px,
			func(v: float) -> void: line_width_px = v
		)
		s.drag_ended.connect(func(_changed: bool) -> void: _restyle_edited())


func info() -> String:
	return brush_info(editor.brushes.get(brush_id) as TerrainBrush)


## The features this tool edits ([member TerrainData.surfaces] or [member TerrainData.lines]).
func features() -> Array:
	return editor.data.surfaces if areas else editor.data.lines


## The feature being edited, or null.
func edited() -> Resource:
	return editor.find_feature(features(), edit_id)


func mouse(event: InputEvent, pos_m: Vector2) -> bool:
	mouse_m = pos_m
	var mb := event as InputEventMouseButton
	if event is InputEventMouseMotion:
		_hover = _pick(edited(), pos_m)
		if _drag >= 0:
			var points := points_of(edited())
			points[_drag] = editor.terrain_clamp(pos_m)
			edited().set("points", points)
			editor.refresh_soon(&"Surfaces" if areas else &"Lines")
		editor.view.redraw_overlay()
		return _drag >= 0
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return false
	if not mb.pressed:
		_end_drag()
		return true
	var f := edited()
	var at := _pick(f, pos_m)
	if at < 0:
		var other := _feature_at(pos_m)
		if other:
			edit_id = other.get("id")
			f = other
			at = _pick(f, pos_m)
	if at >= 0:
		_drag = at
		_drag_before = copy(f)
	elif f:
		var after := copy(f)
		var points := points_of(after)
		points.append(editor.terrain_clamp(pos_m))
		after.set("points", points)
		editor.change_feature("Add point", features(), f, after)
	else:
		_start(pos_m)
	editor.view.redraw_overlay()
	return true


func key(event: InputEventKey) -> bool:
	var f := edited()
	if f == null:
		return false
	match event.keycode:
		KEY_BACKSPACE:
			var after := copy(f)
			var points := points_of(after)
			if points.size() > 1:
				points.remove_at(points.size() - 1)
				after.set("points", points)
				editor.change_feature("Remove point", features(), f, after)
		KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE:
			_finish()
		KEY_DELETE:
			editor.change_feature("Delete " + title.to_lower(), features(), f, null)
			edit_id = -1
		_:
			return false
	editor.view.redraw_overlay()
	return true


func draw(canvas: Control) -> void:
	var f := edited()
	if f == null:
		return
	var points: PackedVector2Array = f.get("points")
	var width := 2.0 * editor.view.metres_per_pixel()
	if points.size() >= 2:
		var outline := points.duplicate()
		if areas:
			outline.append(points[0])
		canvas.draw_polyline(outline, HANDLE_COLOR, width)
	for i in points.size():
		canvas.draw_circle(points[i], handle_m(), HOVER_COLOR if i == _hover else HANDLE_COLOR)


func deactivate() -> void:
	_finish()
	mouse_m = Vector2.INF


func _pick_brush(id: String) -> void:
	brush_id = id
	editor.show_info()
	var f := edited()
	if f and f.get("brush_id") != id:
		var after := copy(f)
		after.set("brush_id", id)
		editor.change_feature("Change brush", features(), f, after)


func _restyle_edited() -> void:
	var f := edited()
	if f and not areas and f.get("width_px") != line_width_px:
		var after := copy(f)
		after.set("width_px", line_width_px)
		editor.change_feature("Change line width", features(), f, after)


func _start(pos_m: Vector2) -> void:
	if brush_id == "":
		editor.shell.notify("Pick a brush first")
		return
	var f: Resource = TerrainSurface.new() if areas else TerrainLine.new()
	f.set("id", editor.next_feature_id(features()))
	f.set("brush_id", brush_id)
	f.set("points", PackedVector2Array([editor.terrain_clamp(pos_m)]))
	if not areas:
		f.set("width_px", line_width_px)
	editor.change_feature("New " + title.to_lower(), features(), null, f)
	edit_id = f.get("id")


## Stop editing; a feature too short to draw is deleted.
func _finish() -> void:
	var f := edited()
	edit_id = -1
	_end_drag()
	if f and points_of(f).size() < (3 if areas else 2):
		editor.change_feature("Delete " + title.to_lower(), features(), f, null)
	editor.view.redraw_overlay()


func _end_drag() -> void:
	if _drag >= 0 and edited():
		var now := edited()
		if now.get("points") != _drag_before.get("points"):
			editor.change_feature("Move point", features(), _drag_before, copy(now), true)
	_drag = -1
	_drag_before = null


## A copy of [param f] with its own points ([method Resource.duplicate] shares packed arrays).
static func copy(f: Resource) -> Resource:
	var out := f.duplicate()
	out.set("points", points_of(f))
	return out


## A copy of the points of [param f].
static func points_of(f: Resource) -> PackedVector2Array:
	var points: PackedVector2Array = f.get("points")
	return points.duplicate()


## Index of the point of [param f] near [param pos_m], or -1.
func _pick(f: Resource, pos_m: Vector2) -> int:
	if f == null:
		return -1
	var points: PackedVector2Array = f.get("points")
	for i in range(points.size() - 1, -1, -1):
		if points[i].distance_to(pos_m) <= pick_m():
			return i
	return -1


func _feature_at(pos_m: Vector2) -> Resource:
	for f: Resource in features():
		if _pick(f, pos_m) >= 0:
			return f
	return null
