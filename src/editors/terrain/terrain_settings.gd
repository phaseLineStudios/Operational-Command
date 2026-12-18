class_name TerrainSettings
extends RefCounted
## The terrain editor's settings form (size, relief, grid, sheet details), also the New Terrain
## form, which asks only for the name and size and offers the real-world importer.

## The form, as sections [title, rows], each row [property, label, help, [min, max(, step)]
## for numbers]. A new terrain asks only for the first section; "Sheet details" starts folded.
const SECTIONS: Array[Array] = [
	[
		"Map",
		[
			["name", "Name", "Shown in lists and on the map sheet.", []],
			[
				"width_m",
				"Width (m)",
				"From 1 to 20 km; at most twice the height.",
				[TerrainData.MIN_SIDE_M, TerrainData.MAX_SIDE_M, 100]
			],
			[
				"height_m",
				"Height (m)",
				"From 1 to 20 km; at most twice the width.",
				[TerrainData.MIN_SIDE_M, TerrainData.MAX_SIDE_M, 100]
			],
		]
	],
	[
		"Relief",
		[
			[
				"base_elevation_m",
				"Lowest ground (m)",
				"Height above sea level of flat, unpainted ground.",
				[-500, 5000]
			],
			[
				"contour_interval_m",
				"Contour every (m)",
				"Height between contour lines; 10 m suits hilly country.",
				[1, 100]
			],
		]
	],
	[
		"Grid",
		[
			[
				"grid_start_x",
				"First easting",
				"Grid number printed on the left edge (00-99 repeat every 100 km).",
				[0, 999]
			],
			["grid_start_y", "First northing", "Grid number printed on the bottom edge.", [0, 999]],
		]
	],
	[
		SHEET,
		[
			["country", "Country", "Printed top left of the sheet.", []],
			["map_scale", "Scale", "Printed scale, e.g. 1:25,000.", []],
			["series", "Series", "Map series, e.g. M745.", []],
			["sheet", "Sheet number", "e.g. 5525 II.", []],
			["edition", "Edition", "e.g. 1-DMA.", []],
			[
				"latitude",
				"Latitude, top (°N)",
				"Where the sheet lies; prints the corner coordinates.",
				[-80, 84, 0.0001]
			],
			[
				"longitude",
				"Longitude, left (°E)",
				"Where the sheet lies; prints the corner coordinates.",
				[-180, 180, 0.0001]
			],
			["grid_zone", "Grid zone", "UTM zone of the grid, e.g. 32U.", []],
			["grid_square", "100 km square", "Two letters of the grid square, e.g. NB.", []],
			[
				"gm_angle_mils",
				"Grid-magnetic angle (mils)",
				"Difference between grid and magnetic north; east is plus.",
				[-400, 400]
			],
			["datum", "Datum", "Printed in the margin.", []],
			["ellipsoid", "Ellipsoid", "Printed in the margin.", []],
			[
				"adjoining_sheets",
				"Adjoining sheets",
				"Numbers of the 8 sheets around it, NW to SE, comma separated.",
				[]
			],
		]
	],
]
## The folded section of printed sheet details.
const SHEET := "Sheet details"
const WINDOW := preload("res://ui/controls/oc_menu_window.tscn")

## The form's window and its fields by property.
var window: OCMenuWindow
var fields: Dictionary[String, Control] = {}
var editor: TerrainEditor
var _creating := false
# Under the form: what is wrong with the size, if anything.
var _shape_note := Label.new()
# The sections after the first (a new terrain asks for the first only), and the import offer.
var _more: Array[FoldSection] = []
var _import := Button.new()


func _init(p_editor: TerrainEditor) -> void:
	editor = p_editor
	window = WINDOW.instantiate()
	window.visible = false
	editor.add_child(window)
	var scroll := ScrollContainer.new()  # the standard dialog size; longer forms scroll
	scroll.custom_minimum_size = FormDialog.SIZE
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	(window.get_node("%Slot") as Control).add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	for section: Array in SECTIONS:
		var heading: String = section[0]
		var rows: Array = section[1]
		var fold := FoldSection.add(box, heading, heading != SHEET)
		var grid := GridContainer.new()
		grid.columns = 2
		fold.body.add_child(grid)
		for row: Array in rows:
			_add_row(grid, row)
		if section != SECTIONS[0]:
			_more.append(fold)
	_shape_note.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
	_shape_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_shape_note)
	_import.text = "Import a real place instead..."
	EditorIcons.decorate(_import)
	_import.tooltip_text = "Heights, roads, rivers, towns and woods from online map data."
	_import.pressed.connect(
		func() -> void:
			window.hide()
			TerrainImportDialog.open(editor)
	)
	box.add_child(_import)
	for key: String in ["width_m", "height_m"]:
		(fields[key] as SpinBox).value_changed.connect(_check_shape.unbind(1))
	window.ok_pressed.connect(_apply)
	window.cancel_pressed.connect(window.hide)
	window.close_pressed.connect(window.hide)


func _add_row(grid: GridContainer, row: Array) -> void:
	var label := Label.new()
	label.text = row[1]
	label.theme_type_variation = &"DimLabel"
	label.custom_minimum_size.x = PropertyForm.LABEL_WIDTH
	label.tooltip_text = row[2]
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.add_child(label)
	var limits: Array = row[3]
	var field: Control
	if limits.is_empty():
		field = LineEdit.new()
	else:
		var spin := SpinBox.new()
		spin.min_value = limits[0]
		spin.max_value = limits[1]
		if limits.size() > 2:
			spin.step = limits[2]
		field = spin
	field.custom_minimum_size.x = 280
	field.tooltip_text = row[2]
	grid.add_child(field)
	fields[row[0]] = field


## Show the form: for a new terrain when [param creating], else for the open one's settings.
func open(creating: bool) -> void:
	_creating = creating
	window.window_title = "New Terrain" if creating else "Terrain Settings"
	for fold in _more:
		fold.visible = not creating  # a new terrain: the rest keeps its defaults till later
	_import.visible = creating
	var source := TerrainData.new() if creating else editor.data
	if creating:
		source.name = "New Terrain"
	for key in fields:
		var field := fields[key]
		if field is SpinBox:
			(field as SpinBox).value = source.get(key)
		else:
			(field as LineEdit).text = source.get(key)
	_check_shape()
	window.popup_centered()


# Say what is wrong with the size in the form, and allow OK only when nothing is.
func _check_shape() -> void:
	var problem := TerrainData.shape_problem(
		roundi((fields["width_m"] as SpinBox).value), roundi((fields["height_m"] as SpinBox).value)
	)
	_shape_note.text = problem
	_shape_note.visible = problem != ""
	(window.get_node("%OkButton") as Button).disabled = problem != ""


func _form_values() -> Dictionary:
	var out := {}
	var kinds := TerrainData.new()  # which numbers are whole
	for key in fields:
		var field := fields[key]
		if field is SpinBox:
			var value := (field as SpinBox).value
			out[key] = value if kinds.get(key) is float else value as int
		else:
			out[key] = (field as LineEdit).text
	return out


func _apply() -> void:
	if (window.get_node("%OkButton") as Button).disabled:
		return
	window.hide()
	var values := _form_values()
	if _creating:
		editor.shell.open_document(
			EditorDocument.new("terrains", TerrainEditor.new_terrain(values))
		)
		return
	var before := _snapshot()
	_restore(values)
	editor.doc.act("Terrain settings", _restore.bind(_snapshot()), _restore.bind(before), true)


func _snapshot() -> Dictionary:
	var out := {"elevation": editor.data.elevation.duplicate()}
	for key in fields:
		out[key] = editor.data.get(key)
	return out


func _restore(values: Dictionary) -> void:
	for key: String in values:
		if key == "elevation":
			continue
		editor.data.set(key, values[key])
	editor.data.fit_elevation()
	if values.has("elevation"):
		var img: Image = values["elevation"]
		editor.data.elevation.copy_from(img)
	editor.model.refresh()
	editor.view.show_terrain(editor.model)
