class_name TerrainImportDialog
extends RefCounted
## File > Import Real Terrain: pick an area on the relief map (or search a place), size it within
## the terrain limits, then download heights, land cover and OpenStreetMap features and open the
## result as a new, unsaved terrain.

const WINDOW := preload("res://ui/controls/oc_menu_window.tscn")
## Credits shown while picking, as the data's licences ask.
const CREDITS := (
	"Map and features: (c) OpenStreetMap contributors, ODbL. Heights: AWS Terrain Tiles (Mapzen,"
	+ " USGS, SRTM and others). Vegetation: ESA WorldCover 2021, CC BY 4.0. Both maps show today:"
	+ " check them against the period."
)

var _editor: TerrainEditor
var _window: OCMenuWindow
var _fetch := TerrainFetch.new()
var _map := AreaMap.new()
var _search := LineEdit.new()
var _name := LineEdit.new()
var _width := SpinBox.new()
var _height := SpinBox.new()
var _status := Label.new()
var _progress := ProgressBar.new()
var _ticker := Timer.new()
var _ok: Button
var _busy := false


## Show the dialog over [param editor].
static func open(editor: TerrainEditor) -> void:
	var dialog := TerrainImportDialog.new(editor)
	dialog._window.set_meta(&"dialog", dialog)  # the window keeps this object alive


func _init(editor: TerrainEditor) -> void:
	_editor = editor
	_window = WINDOW.instantiate()
	_window.window_title = "Import Real Terrain"
	editor.add_child(_window)
	_window.add_child(_fetch)
	_map.fetch = _fetch
	_map.custom_minimum_size = Vector2(1100, 560)
	_map.area_changed.connect(_check)
	var box := VBoxContainer.new()
	var find := HBoxContainer.new()
	_search.placeholder_text = "Place name, e.g. Fulda"
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_submitted.connect(_find.unbind(1))
	find.add_child(_search)
	var find_button := Button.new()
	find_button.text = "Find"
	find_button.pressed.connect(_find)
	find.add_child(find_button)
	var layers := ButtonGroup.new()
	for layer: Array in [["Map", false], ["Relief", true]]:
		var b := Button.new()
		b.text = layer[0]
		b.toggle_mode = true
		b.button_group = layers
		b.button_pressed = layer[1] == _map.relief
		var on_relief: bool = layer[1]
		b.pressed.connect(func() -> void: _map.relief = on_relief)
		find.add_child(b)
	box.add_child(find)
	box.add_child(_map)
	var form := HBoxContainer.new()
	_name.text = "Imported Terrain"
	_name.custom_minimum_size.x = 280
	for row: Array in [["Name", _name], ["Width km", _width], ["Height km", _height]]:
		var label := Label.new()
		label.text = row[0]
		label.theme_type_variation = &"DimLabel"
		form.add_child(label)
		form.add_child(row[1] as Control)
	for spin: SpinBox in [_width, _height]:
		spin.min_value = TerrainData.MIN_SIDE_M / 1000.0
		spin.max_value = TerrainData.MAX_SIDE_M / 1000.0
		spin.step = 0.5
		spin.value = 10.0
		spin.value_changed.connect(_resize.unbind(1))
	box.add_child(form)
	_progress.visible = false
	_progress.show_percentage = false
	_progress.custom_minimum_size.y = 14
	box.add_child(_progress)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)
	_ticker.wait_time = 0.25
	_ticker.timeout.connect(_show_received)
	_window.add_child(_ticker)
	var credits := Label.new()
	credits.text = CREDITS
	credits.theme_type_variation = &"DimLabel"
	credits.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(credits)
	(_window.get_node("%Slot") as Control).add_child(box)
	_ok = _window.get_node("%OkButton")
	_ok.text = "IMPORT"
	_window.ok_pressed.connect(_import)
	_window.cancel_pressed.connect(_close)
	_window.close_pressed.connect(_close)
	_check()
	# centred once laid out: before that the wrapping labels measure one word wide and very tall
	_window.modulate.a = 0.0
	_window.popup()
	var w := _window
	var centre := func() -> void:
		if is_instance_valid(w):
			w.popup_centered()
			w.modulate.a = 1.0
	editor.get_tree().process_frame.connect(centre, CONNECT_ONE_SHOT)


func _close() -> void:
	if is_instance_valid(_window):
		_window.queue_free()


func _find() -> void:
	if _search.text.strip_edges() == "":
		return
	_status.text = "Looking for %s..." % _search.text
	var at := await _fetch.find_place(_search.text.strip_edges())
	if not is_instance_valid(_window):
		return
	if at.is_finite():
		_name.text = _search.text.strip_edges().capitalize()
		_map.go_to(at)
	else:
		_status.text = "No place called %s found. %s" % [_search.text, _fetch.last_error]


func _resize() -> void:
	_map.area_m = Vector2i(roundi(_width.value * 1000), roundi(_height.value * 1000))
	_map.area_changed.emit()


## Say what is missing and allow Import only when the area can be imported.
func _check() -> void:
	var problem := TerrainData.shape_problem(_map.area_m.x, _map.area_m.y)
	if problem == "" and not _map.area_centre.is_finite():
		problem = "Click the map where the terrain's centre should be."
	_status.text = (
		problem
		if problem != ""
		else "Ready to import %.1f x %.1f km." % [_map.area_m.x / 1000.0, _map.area_m.y / 1000.0]
	)
	_ok.disabled = problem != "" or _busy


func _import() -> void:
	if _ok.disabled:
		return
	_busy = true
	_ok.disabled = true
	var area := TerrainImport.new(_map.area_centre, _map.area_m)
	var keys := area.height_tiles()
	var urls := PackedStringArray()
	for k in keys:
		urls.append(TerrainImport.tile_url(TerrainImport.HEIGHT_ZOOM, k.x, k.y))
	_progress.visible = true
	_progress.indeterminate = false
	_progress.max_value = urls.size()
	_progress.value = 0
	_status.text = "Downloading heights..."
	var what := {"text": "heights"}
	var count := func(done: int, total: int) -> void:
		_progress.max_value = total
		_progress.value = done
		_status.text = "Downloading %s: %d of %d tiles..." % [what["text"], done, total]
	_fetch.fetched.connect(count)
	var bodies := await _fetch.many(urls)
	if not is_instance_valid(_window):
		return
	var tiles: Dictionary[Vector2i, Image] = {}
	for i in keys.size():
		var img := Image.new()
		if bodies[i].is_empty() or img.load_png_from_buffer(bodies[i]) != OK:
			_fetch.fetched.disconnect(count)
			_fail("Heights could not be downloaded: %s" % _fetch.last_error)
			return
		tiles[keys[i]] = img
	what["text"] = "land cover"
	_progress.value = 0
	_status.text = "Downloading land cover..."
	var land_cover := LandCover.new()
	var cover := await land_cover.download(_fetch, area)
	if not is_instance_valid(_window):
		return
	_fetch.fetched.disconnect(count)
	if not cover:
		_fail(land_cover.error)
		return
	# the map server does not say how much is coming: a moving bar and the megabytes so far
	_progress.indeterminate = true
	_show_received()
	_ticker.start()
	var south_west := area.to_geo(Vector2(0, area.size_m.y))
	var north_east := area.to_geo(Vector2(area.size_m.x, 0))
	var query := OsmFeatures.query(south_west, north_east)
	var osm := await _fetch.overpass(query)
	if not is_instance_valid(_window):
		return
	_ticker.stop()
	if osm.is_empty():
		_fail(
			"Map features could not be downloaded (%s). Try again in a minute." % _fetch.last_error
		)
		return
	_status.text = "Building the terrain..."
	await _editor.get_tree().process_frame  # let the message show before the work
	var data := area.build(_name.text.strip_edges(), tiles, osm, cover)
	_editor.shell.open_document(EditorDocument.new("terrains", data))
	_close()


func _show_received() -> void:
	_status.text = (
		"Downloading roads, rivers, towns and buildings (this can take a minute): %.1f MB"
		% (_fetch.received_bytes() / 1048576.0)
	)


func _fail(message: String) -> void:
	_busy = false
	_progress.visible = false
	_check()  # the size may have changed meanwhile
	_status.text = message
