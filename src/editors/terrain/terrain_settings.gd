class_name TerrainSettings
extends RefCounted
## The terrain editor's settings form (size, grid, sheet details), also the New Terrain form.

## Terrain settings the form edits: property, label, and [min, max] (and a step) for numbers.
const SETTINGS: Array[Array] = [
	["name", "Name", []],
	["width_m", "Width (m)", [TerrainData.MIN_SIDE_M, TerrainData.MAX_SIDE_M, 100]],
	["height_m", "Height (m)", [TerrainData.MIN_SIDE_M, TerrainData.MAX_SIDE_M, 100]],
	["grid_start_x", "Grid start X", [0, 999]],
	["grid_start_y", "Grid start Y", [0, 999]],
	["base_elevation_m", "Base elevation (m)", [-500, 5000]],
	["contour_interval_m", "Contour interval (m)", [1, 100]],
	["country", "Country", []],
	["map_scale", "Map scale", []],
	["edition", "Edition", []],
	["series", "Series", []],
	["sheet", "Sheet", []],
	["latitude", "Latitude, top (deg N)", [-80, 84, 0.0001]],
	["longitude", "Longitude, left (deg E)", [-180, 180, 0.0001]],
	["grid_zone", "Grid zone", []],
	["grid_square", "100 km square", []],
	["gm_angle_mils", "G-M angle (mils, east +)", [-400, 400]],
	["datum", "Datum", []],
	["ellipsoid", "Ellipsoid", []],
	["adjoining_sheets", "Adjoining sheets (NW..SE, 8, commas)", []],
]
const WINDOW := preload("res://ui/controls/oc_menu_window.tscn")

## The form's window and its fields by property.
var window: OCMenuWindow
var fields: Dictionary[String, Control] = {}
var editor: TerrainEditor
var _creating := false
# Under the form: what is wrong with the size, if anything.
var _shape_note := Label.new()


func _init(p_editor: TerrainEditor) -> void:
	editor = p_editor
	window = WINDOW.instantiate()
	window.visible = false
	editor.add_child(window)
	var grid := GridContainer.new()
	grid.columns = 2
	(window.get_node("%Slot") as Control).add_child(grid)
	for row in SETTINGS:
		var label := Label.new()
		label.text = row[1]
		grid.add_child(label)
		var limits: Array = row[2]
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
		field.custom_minimum_size.x = 240
		grid.add_child(field)
		fields[row[0]] = field
	_shape_note.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
	_shape_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(window.get_node("%Slot") as Control).add_child(_shape_note)
	for key: String in ["width_m", "height_m"]:
		(fields[key] as SpinBox).value_changed.connect(_check_shape.unbind(1))
	window.ok_pressed.connect(_apply)
	window.cancel_pressed.connect(window.hide)
	window.close_pressed.connect(window.hide)


## Show the form: for a new terrain when [param creating], else for the open one's settings.
func open(creating: bool) -> void:
	_creating = creating
	window.window_title = "New Terrain" if creating else "Terrain Settings"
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
