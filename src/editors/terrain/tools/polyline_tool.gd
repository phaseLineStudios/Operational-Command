class_name PolylineTool
extends TerrainTool
## Draws areas (woods, water, towns) or lines (roads, creeks). Modes: Click adds a point at a
## time (the first click starts a feature with the chosen brush; a click on a side inserts a
## point there), Freehand draws while the button is held, Rectangle and Ellipse (areas) are
## dragged out. In every mode a point of the edited feature can be dragged, and clicking a point
## of another feature edits that one.

enum Mode { CLICK, FREEHAND, RECTANGLE, ELLIPSE }

## Points of a drawn ellipse.
const ELLIPSE_POINTS := 36
## Screen pixels between the points a freehand stroke records, and how far a thinned stroke may
## stray from what was drawn.
const FREEHAND_STEP_PX := 6.0
const FREEHAND_TOLERANCE_PX := 1.5

## Areas when true, lines when false.
var areas := true
var mode := Mode.CLICK
## The brush new features get (and the edited one changes to).
var brush_id := ""
## Width of new lines, in map pixels; 0 draws them in the brush's own stroke.
var line_width_px := 0.0
## Id of the feature being edited; -1 for none.
var edit_id := -1
var _drag := -1
var _hover := -1
var _drag_before: Resource
# The freehand stroke or the dragged shape's first corner while the button is held.
var _stroke := PackedVector2Array()
var _anchor := Vector2.INF


func _init(p_editor: TerrainEditor, p_areas: bool) -> void:
	super(p_editor)
	areas = p_areas
	title = "Area" if areas else "Line"
	icon = (
		preload("res://assets/textures/ui/editors_polygon_tool.png")
		if areas
		else preload("res://assets/textures/ui/editors_line_tool.png")
	)
	_set_hints()


func build_options(box: Container) -> void:
	var names: Array[String] = ["Click", "Freehand"]
	if areas:
		names.append_array(["Rectangle", "Ellipse"])
	mode_bar(box, names, mode, _pick_mode)
	var type := TerrainBrush.FeatureType.AREA if areas else TerrainBrush.FeatureType.LINEAR
	brush_list(box, editor.brushes, type, brush_id, _pick_brush)
	if not areas:
		var s := slider(
			box,
			"Line width (px, 0 = brush style)",
			0,
			20,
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
		_motion(pos_m)
		editor.view.redraw_overlay()
		return _drag >= 0 or not _stroke.is_empty() or _anchor.is_finite()
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return false
	if mb.pressed:
		_press(pos_m)
	else:
		_release(pos_m)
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
	var width := 2.0 * editor.view.metres_per_pixel()
	if _stroke.size() >= 2:
		canvas.draw_polyline(_stroke, HOVER_COLOR, width)
	if _anchor.is_finite() and mouse_m.is_finite():
		var shape := _shape(_anchor, mouse_m)
		shape.append(shape[0])
		canvas.draw_polyline(shape, HOVER_COLOR, width)
	var f := edited()
	if f == null:
		return
	var points: PackedVector2Array = f.get("points")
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


## Width a new line of brush [param id] gets: the brush's default.
func width_for(id: String) -> float:
	var b: TerrainBrush = editor.brushes.get(id)
	return b.line_width_px if b else 0.0


func _set_hints() -> void:
	var first := "LMB - Add point / click a side to insert / drag point"
	match mode:
		Mode.FREEHAND:
			first = "LMB drag - Draw / drag point"
		Mode.RECTANGLE, Mode.ELLIPSE:
			first = "LMB drag - Draw shape / drag point"
	hints = PackedStringArray(
		[first, "Backspace - Remove last point", "Enter / Esc - Finish", "Delete - Delete feature"]
	)


func _pick_mode(m: int) -> void:
	_finish()
	mode = m as Mode
	_set_hints()
	editor.rebuild_options()


func _motion(pos_m: Vector2) -> void:
	_hover = _pick(edited(), pos_m)
	if _drag >= 0:
		var points := points_of(edited())
		points[_drag] = editor.terrain_clamp(pos_m)
		edited().set("points", points)
		editor.refresh_soon(&"Surfaces" if areas else &"Lines")
	elif not _stroke.is_empty():
		var step := FREEHAND_STEP_PX * editor.view.metres_per_pixel()
		if _stroke[-1].distance_to(pos_m) >= step:
			_stroke.append(editor.terrain_clamp(pos_m))


func _press(pos_m: Vector2) -> void:
	var f := edited()
	var at := _pick(f, pos_m)
	if at < 0:
		var other := _feature_at(pos_m)
		if other:
			edit_id = other.get("id")
			f = other
			at = _pick(f, pos_m)
	if at < 0 and f and mode == Mode.CLICK:
		var side := _side_at(f, pos_m)
		if side >= 0:  # a click on a side puts a point there, ready to drag
			var after := copy(f)
			var points := points_of(after)
			points.insert(side + 1, editor.terrain_clamp(pos_m))
			after.set("points", points)
			editor.change_feature("Insert point", features(), f, after)
			f = edited()
			at = side + 1
	if at >= 0:
		_drag = at
		_drag_before = copy(f)
		return
	match mode:
		Mode.CLICK:
			if f:
				var after := copy(f)
				var points := points_of(after)
				points.append(editor.terrain_clamp(pos_m))
				after.set("points", points)
				editor.change_feature("Add point", features(), f, after)
			else:
				_start(PackedVector2Array([editor.terrain_clamp(pos_m)]))
		Mode.FREEHAND:
			_finish()
			_stroke = PackedVector2Array([editor.terrain_clamp(pos_m)])
		_:
			_finish()
			_anchor = editor.terrain_clamp(pos_m)


func _release(pos_m: Vector2) -> void:
	_end_drag()
	if not _stroke.is_empty():
		_stroke.append(editor.terrain_clamp(pos_m))
		var tolerance := FREEHAND_TOLERANCE_PX * editor.view.metres_per_pixel()
		var points := OsmFeatures.simplify(_stroke, tolerance)
		_stroke = PackedVector2Array()
		if points.size() >= (3 if areas else 2):
			_start(points)
	elif _anchor.is_finite():
		var corner := editor.terrain_clamp(pos_m)
		var span := (corner - _anchor).abs()
		if minf(span.x, span.y) >= pick_m():  # not a stray click
			_start(_shape(_anchor, corner))
		_anchor = Vector2.INF


# The rectangle or ellipse (by [member mode]) spanning corners [param a] and [param b].
func _shape(a: Vector2, b: Vector2) -> PackedVector2Array:
	var box := Rect2(a, Vector2.ZERO).expand(b)
	if mode == Mode.RECTANGLE:
		return PackedVector2Array(
			[
				box.position,
				Vector2(box.end.x, box.position.y),
				box.end,
				Vector2(box.position.x, box.end.y)
			]
		)
	var out := PackedVector2Array()
	for i in ELLIPSE_POINTS:
		var angle := TAU * i / ELLIPSE_POINTS
		out.append(box.get_center() + Vector2(cos(angle), sin(angle)) * box.size * 0.5)
	return out


func _pick_brush(id: String) -> void:
	brush_id = id
	if not areas:
		line_width_px = width_for(id)
		editor.rebuild_options()  # the width slider shows the brush's default
	editor.show_info()
	var f := edited()
	if f and f.get("brush_id") != id:
		var after := copy(f)
		after.set("brush_id", id)
		if not areas:
			after.set("width_px", line_width_px)
		editor.change_feature("Change brush", features(), f, after)


func _restyle_edited() -> void:
	var f := edited()
	if f and not areas and f.get("width_px") != line_width_px:
		var after := copy(f)
		after.set("width_px", line_width_px)
		editor.change_feature("Change line width", features(), f, after)


# A new feature of the chosen brush along [param points], edited from now on.
func _start(points: PackedVector2Array) -> void:
	if brush_id == "":
		editor.shell.notify("Pick a brush first")
		return
	var f: Resource = TerrainSurface.new() if areas else TerrainLine.new()
	f.set("id", editor.next_feature_id(features()))
	f.set("brush_id", brush_id)
	f.set("points", points)
	if not areas:
		f.set("width_px", line_width_px)
	editor.change_feature("New " + title.to_lower(), features(), null, f)
	edit_id = f.get("id")


## Stop editing; a feature too short to draw is deleted.
func _finish() -> void:
	var f := edited()
	edit_id = -1
	_end_drag()
	_stroke = PackedVector2Array()
	_anchor = Vector2.INF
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


# Index of the first point of the side of [param f] near [param pos_m], or -1.
func _side_at(f: Resource, pos_m: Vector2) -> int:
	var points: PackedVector2Array = f.get("points")
	var sides := points.size() if areas and points.size() >= 3 else points.size() - 1
	for i in sides:
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		if Geometry2D.get_closest_point_to_segment(pos_m, a, b).distance_to(pos_m) <= pick_m():
			return i
	return -1


func _feature_at(pos_m: Vector2) -> Resource:
	for f: Resource in features():
		if _pick(f, pos_m) >= 0:
			return f
	return null
