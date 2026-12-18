class_name TerrainSelectProperties
extends RefCounted
## The options of the [TerrainSelectTool] for one picked feature: its brush, and a line's width, a
## point's label, rotation and scale, or a label's text, size and rotation. Each change is
## recorded through [method TerrainSelectTool.change_picked].


## Fill [param box] with the fields of [param f] for [param tool].
static func build(tool: TerrainSelectTool, box: Container, f: Resource) -> void:
	var grid := VBoxContainer.new()  # each field under its name: the side panel is narrow
	box.add_child(grid)
	if f is TerrainLabel:
		var l := f as TerrainLabel
		_text(grid, "Text", l.text, _change.bind(tool, "Change text", "text"))
		var resize := func(v: float) -> void: _change(roundi(v), tool, "Change size", "size")
		_number(grid, "Size", l.size, 4, 400, 1, resize)
		_number(grid, "Rotation (°)", l.rot, -180, 180, 1, _change.bind(tool, "Turn", "rot"))
		return
	var type := TerrainBrush.FeatureType.AREA
	if f is TerrainPoint:
		type = TerrainBrush.FeatureType.POINT
	elif f is TerrainLine:
		type = TerrainBrush.FeatureType.LINEAR
	var brush_id: String = f.get("brush_id")
	_brush(grid, tool, type, brush_id)
	if f is TerrainLine:
		var width: float = f.get("width_px")
		_number(
			grid, "Width (px)", width, 0, 20, 0.5, _change.bind(tool, "Change width", "width_px")
		)
	elif f is TerrainPoint:
		var p := f as TerrainPoint
		_text(grid, "Label", p.label, _change.bind(tool, "Change label", "label"))
		_number(grid, "Rotation (°)", p.rot, -180, 180, 1, _change.bind(tool, "Turn", "rot"))
		if p.size_m == Vector2.ZERO:
			_number(grid, "Scale", p.scale, 0.1, 4, 0.1, _change.bind(tool, "Scale", "scale"))


static func _change(
	value: Variant, tool: TerrainSelectTool, what: String, property: String
) -> void:
	var after := TerrainSelectTool.copy_of(tool.picked[0])
	after.set(property, value)
	tool.change_picked(what, after)


static func _brush(
	grid: Container, tool: TerrainSelectTool, type: TerrainBrush.FeatureType, current: String
) -> void:
	var pick := OptionButton.new()
	var brushes := tool.editor.brushes
	var ids := brushes.keys().filter(
		func(id: String) -> bool: return brushes[id].feature_type == type
	)
	ids.sort_custom(
		func(a: String, b: String) -> bool: return brushes[a].legend_title < brushes[b].legend_title
	)
	for id: String in ids:
		pick.add_icon_item(TerrainTool.swatch(brushes[id]), brushes[id].legend_title)
		pick.set_item_metadata(pick.item_count - 1, id)
		if id == current:
			pick.selected = pick.item_count - 1
	pick.item_selected.connect(
		func(i: int) -> void: _change(pick.get_item_metadata(i), tool, "Change brush", "brush_id")
	)
	_row(grid, "Brush", pick)


static func _text(grid: Container, title: String, value: String, changed: Callable) -> void:
	var edit := LineEdit.new()
	edit.text = value
	edit.text_changed.connect(changed)
	_row(grid, title, edit)


static func _number(
	grid: Container,
	title: String,
	value: float,
	lo: float,
	hi: float,
	step: float,
	changed: Callable
) -> void:
	var spin := SpinBox.new()
	spin.min_value = lo
	spin.max_value = hi
	spin.step = step
	spin.value = value
	spin.value_changed.connect(changed)
	_row(grid, title, spin)


static func _row(grid: Container, title: String, field: Control) -> void:
	var label := Label.new()
	label.text = title
	label.theme_type_variation = &"DimLabel"
	grid.add_child(label)
	field.custom_minimum_size.x = 0
	grid.add_child(field)
