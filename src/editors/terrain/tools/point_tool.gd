class_name PointTool
extends PlaceTool
## Places map symbols (buildings, bridges, towers) with the chosen point brush, scale, rotation
## and label. Modes: Single places one per click (and drags or deletes the one under the mouse),
## Scatter sprays them under a round brush while the button is held (right button erases the
## brush's own), Along path places them at a spacing along a path clicked out, turned along it.

enum Mode { SINGLE, SCATTER, PATH }

## Most tries at a spot for each dab of the scatter brush.
const SCATTER_TRIES := 24

var mode := Mode.SINGLE
var brush_id := ""
var symbol_scale := 1.0
var rotation_deg := 0.0
## Text beside new points, in place of the brush's label; empty for the brush's.
var label := ""
## Scatter: brush radius; scatter and path: least distance between points, in metres.
var radius_m := 100.0
var spacing_m := 30.0
## Scatter: each point turned at random, and its scale varied by up to this share.
var random_turn := true
var scale_jitter := 0.2
## Path: points turned along the path (else to [member rotation_deg]).
var along_path := true

# Scatter: the points of this stroke, a grid of the brush's points by cell for the spacing
# check, the last dab's centre; erasing when the right button is held.
var _sprayed: Array[TerrainPoint] = []
var _erased: Array[TerrainPoint] = []
var _cells: Dictionary[Vector2i, PackedVector2Array] = {}
var _last_dab := Vector2.INF
# Path: the corners clicked so far.
var _path := PackedVector2Array()


func _init(p_editor: TerrainEditor) -> void:
	super(p_editor)
	title = "Point"
	icon = preload("res://assets/textures/ui/editors_point_tool.png")
	_set_hints()


func build_options(box: Container) -> void:
	mode_bar(box, ["Single", "Scatter", "Along path"], mode, _pick_mode)
	brush_list(box, editor.brushes, TerrainBrush.FeatureType.POINT, brush_id, _pick_brush)
	var name_row := LineEdit.new()
	name_row.placeholder_text = "Label (empty: the brush's)"
	name_row.text = label
	name_row.text_changed.connect(func(t: String) -> void: label = t)
	box.add_child(name_row)
	slider(box, "Symbol scale", 0.1, 4, 0.1, symbol_scale, func(v: float) -> void: symbol_scale = v)
	if mode != Mode.SCATTER or not random_turn:
		slider(
			box,
			"Rotation (°)",
			-180,
			180,
			1,
			rotation_deg,
			func(v: float) -> void: rotation_deg = v
		)
	if mode == Mode.SCATTER:
		slider(
			box, "Brush radius (m)", 10, 1000, 10, radius_m, func(v: float) -> void: radius_m = v
		)
		_check(box, "Random rotation", random_turn, _set_random_turn)
		slider(
			box,
			"Scale variation",
			0,
			0.8,
			0.05,
			scale_jitter,
			func(v: float) -> void: scale_jitter = v
		)
	if mode != Mode.SINGLE:
		slider(box, "Spacing (m)", 2, 500, 1, spacing_m, func(v: float) -> void: spacing_m = v)
	if mode == Mode.PATH:
		_check(box, "Turn along the path", along_path, func(on: bool) -> void: along_path = on)


func info() -> String:
	return brush_info(editor.brushes.get(brush_id) as TerrainBrush)


func features() -> Array:
	return editor.data.points


func make(pos_m: Vector2) -> Resource:
	if brush_id == "":
		editor.shell.notify("Pick a brush first")
		return null
	var p := TerrainPoint.new()
	p.brush_id = brush_id
	p.pos = pos_m
	p.scale = symbol_scale
	p.rot = rotation_deg
	p.label = label.strip_edges()
	return p


func reach_m(f: Resource) -> float:
	return reach_of(f as TerrainPoint, editor.brushes, pick_m())


## How far from [param p] it is picked: its symbol's half size, at least [param pick].
static func reach_of(
	p: TerrainPoint, brushes: Dictionary[String, TerrainBrush], pick: float
) -> float:
	var b: TerrainBrush = brushes.get(p.brush_id)
	var size := p.footprint(b.symbol_size_m if b else 10.0)
	return maxf(maxf(size.x, size.y) * 0.5, pick)


func mouse(event: InputEvent, pos_m: Vector2) -> bool:
	match mode:
		Mode.SCATTER:
			return _scatter_mouse(event, pos_m)
		Mode.PATH:
			return _path_mouse(event, pos_m)
	return super(event, pos_m)


func key(event: InputEventKey) -> bool:
	if mode != Mode.PATH:
		return super(event)
	match event.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			_place_along_path()
		KEY_BACKSPACE:
			if not _path.is_empty():
				_path.remove_at(_path.size() - 1)
		KEY_ESCAPE:
			_path = PackedVector2Array()
		_:
			return false
	editor.view.redraw_overlay()
	return true


func draw(canvas: Control) -> void:
	var width := 2.0 * editor.view.metres_per_pixel()
	match mode:
		Mode.SCATTER:
			if mouse_m.is_finite():
				canvas.draw_arc(mouse_m, radius_m, 0, TAU, 48, HANDLE_COLOR, width)
		Mode.PATH:
			var corners := _path.duplicate()
			if mouse_m.is_finite() and not corners.is_empty():
				corners.append(mouse_m)
			if corners.size() >= 2:
				canvas.draw_polyline(corners, HANDLE_COLOR, width)
			for spot in along(corners, spacing_m):
				canvas.draw_circle(Vector2(spot.x, spot.y), handle_m(), HOVER_COLOR)
		_:
			super(canvas)


func deactivate() -> void:
	_end_scatter()
	_path = PackedVector2Array()
	super()


## Spots every [param spacing] metres along the path [param corners], from its start: x and y
## are the place, z the path's heading there in degrees.
static func along(corners: PackedVector2Array, spacing: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var to_next := 0.0  # how far along the current side the next spot is
	for i in corners.size() - 1:
		var a := corners[i]
		var side := corners[i + 1] - a
		var length := side.length()
		while to_next <= length and length > 0.0:
			var at := a + side * (to_next / length)
			out.append(Vector3(at.x, at.y, rad_to_deg(side.angle())))
			to_next += spacing
		to_next -= length
	return out


func _set_hints() -> void:
	match mode:
		Mode.SCATTER:
			hints = PackedStringArray(["LMB drag - Scatter", "RMB drag - Erase this brush's"])
		Mode.PATH:
			hints = PackedStringArray(
				["LMB - Add path corner", "Enter - Place", "Backspace - Undo corner", "Esc - Clear"]
			)
		_:
			hints = PackedStringArray(["LMB - Place / drag", "Backspace - Delete hovered"])


func _pick_mode(m: int) -> void:
	deactivate()
	mode = m as Mode
	_set_hints()
	editor.rebuild_options()


func _pick_brush(id: String) -> void:
	brush_id = id
	editor.show_info()


func _set_random_turn(on: bool) -> void:
	random_turn = on
	editor.rebuild_options()  # the rotation slider shows when it is off


static func _check(box: Container, text: String, on: bool, toggled: Callable) -> void:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = on
	c.toggled.connect(toggled)
	box.add_child(c)


func _scatter_mouse(event: InputEvent, pos_m: Vector2) -> bool:
	mouse_m = pos_m
	editor.view.redraw_overlay()
	var mb := event as InputEventMouseButton
	if mb and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if mb.pressed and brush_id == "":
			editor.shell.notify("Pick a brush first")
		elif mb.pressed:
			_start_scatter()
			_dab(pos_m, mb.button_index == MOUSE_BUTTON_RIGHT)
		else:
			_end_scatter()
		return true
	var held := _last_dab.is_finite()
	if event is InputEventMouseMotion and held and pos_m.distance_to(_last_dab) >= spacing_m:
		var mm := event as InputEventMouseMotion
		_dab(pos_m, mm.button_mask & MOUSE_BUTTON_MASK_RIGHT != 0)
	return held


func _start_scatter() -> void:
	_cells.clear()
	for p in editor.data.points:
		if p.brush_id == brush_id:
			_remember(p.pos)


func _dab(at: Vector2, erase: bool) -> void:
	_last_dab = at
	if erase:
		var kept: Array[TerrainPoint] = []
		for p in editor.data.points:
			if p.brush_id == brush_id and p.pos.distance_to(at) <= radius_m:
				if p in _sprayed:
					_sprayed.erase(p)
				else:
					_erased.append(p)
			else:
				kept.append(p)
		editor.data.points.assign(kept)
	else:
		for i in SCATTER_TRIES:
			var spot := at + Vector2.from_angle(randf() * TAU) * radius_m * sqrt(randf())
			if not editor.model.contains(spot) or _crowded(spot):
				continue
			var p := make(spot) as TerrainPoint
			p.id = (
				editor.next_feature_id(editor.data.points)
				if _sprayed.is_empty()
				else _sprayed[-1].id + 1
			)
			if random_turn:
				p.rot = randf_range(-180.0, 180.0)
			p.scale = symbol_scale * (1.0 + randf_range(-scale_jitter, scale_jitter))
			_sprayed.append(p)
			editor.data.points.append(p)
			_remember(spot)
	editor.refresh_soon(&"Points")


# Record what the stroke did as one step (it is on the map already).
func _end_scatter() -> void:
	if not _sprayed.is_empty() or not _erased.is_empty():
		var befores: Array = []
		var afters: Array = []
		for p in _sprayed:
			befores.append(null)
			afters.append(p)
		for p in _erased:
			befores.append(p)
			afters.append(null)
		editor.change_features(
			"Erase points" if _sprayed.is_empty() else "Scatter points", befores, afters, true
		)
	_sprayed.clear()
	_erased.clear()
	_last_dab = Vector2.INF


func _remember(at: Vector2) -> void:
	var cell := Vector2i((at / spacing_m).floor())
	if not _cells.has(cell):
		_cells[cell] = PackedVector2Array()
	_cells[cell].append(at)


func _crowded(at: Vector2) -> bool:
	var cell := Vector2i((at / spacing_m).floor())
	for y in range(-1, 2):
		for x in range(-1, 2):
			var near: PackedVector2Array = _cells.get(cell + Vector2i(x, y), PackedVector2Array())
			for other in near:
				if other.distance_to(at) < spacing_m:
					return true
	return false


func _path_mouse(event: InputEvent, pos_m: Vector2) -> bool:
	mouse_m = pos_m
	editor.view.redraw_overlay()
	var mb := event as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		_path.append(editor.terrain_clamp(pos_m))
		return true
	return false


func _place_along_path() -> void:
	if brush_id == "" or _path.size() < 2:
		editor.shell.notify("Pick a brush and click out a path first")
		return
	var befores: Array = []
	var afters: Array = []
	var id := editor.next_feature_id(editor.data.points)
	for spot in along(_path, spacing_m):
		var p := make(Vector2(spot.x, spot.y)) as TerrainPoint
		p.id = id
		id += 1
		if along_path:
			p.rot = spot.z
		befores.append(null)
		afters.append(p)
	editor.change_features("Place along path", befores, afters)
	_path = PackedVector2Array()
