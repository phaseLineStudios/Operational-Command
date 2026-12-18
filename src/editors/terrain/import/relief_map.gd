class_name ReliefMap
extends Control
## A shaded-relief world map from the elevation tiles, to pick an area on: drag to pan, wheel
## to zoom, click to put the area's centre there. Needs [member fetch] before it is shown.

## The area was put somewhere (or resized).
signal area_changed

const SHADER := preload("res://editors/terrain/import/relief.gdshader")
const TILE := TerrainImport.TILE_PX
## Closest and furthest zoom (the tiles' own zoom levels).
const MIN_ZOOM := 2
const MAX_ZOOM := 13
## Tiles kept before the cache starts again.
const CACHE_TILES := 300
## Pixels the mouse may move and still count as a click.
const CLICK_PX := 4.0
const AREA_COLOR := Color(1, 0.722, 0.302)

## Downloads the tiles.
var fetch: TerrainFetch
## Middle of the view (longitude, latitude).
var view_centre := Vector2(9.7, 50.5)
var zoom := 6
## Centre of the area to import; INF until picked.
var area_centre := Vector2.INF
## Size of the area in metres.
var area_m := Vector2i(10000, 10000)

var _tiles: Dictionary[Vector3i, Texture2D] = {}
var _wanted: Array[Vector3i] = []
var _loading: Dictionary[Vector3i, bool] = {}
var _press := Vector2.INF
var _dragged := false
var _overlay := Control.new()


func _ready() -> void:
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # filtering would mix the encoded heights
	material = ShaderMaterial.new()
	(material as ShaderMaterial).shader = SHADER
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_area)
	add_child(_overlay)


## Look at [param geo] closely, and put the area there.
func go_to(geo: Vector2) -> void:
	view_centre = geo
	area_centre = geo
	zoom = maxi(zoom, 10)
	area_changed.emit()
	_redraw()


func _draw() -> void:
	var n := 1 << zoom
	var metres := 40075016.0 * cos(deg_to_rad(view_centre.y)) / (n * TILE)
	(material as ShaderMaterial).set_shader_parameter("metres_per_px", metres)
	var origin := size * 0.5 - TerrainImport.tile_at(view_centre, zoom) * TILE
	var first := ((-origin) / TILE).floor()
	var last := ((size - origin) / TILE).floor()
	_wanted.clear()
	for y in range(maxi(int(first.y), 0), mini(int(last.y), n - 1) + 1):
		for x in range(int(first.x), int(last.x) + 1):
			var key := Vector3i(posmod(x, n), y, zoom)
			var tex: Texture2D = _tiles.get(key)
			if tex:
				draw_texture(tex, origin + Vector2(x, y) * TILE)
			elif not _loading.has(key):
				_wanted.append(key)
	_load_next()


func _draw_area() -> void:
	if not area_centre.is_finite():
		return
	var area := TerrainImport.new(area_centre, area_m)
	var a := _to_screen(area.corner)
	var b := _to_screen(area.to_geo(Vector2(area_m)))
	_overlay.draw_rect(Rect2(a, b - a), Color(AREA_COLOR, 0.12))
	_overlay.draw_rect(Rect2(a, b - a), AREA_COLOR, false, 2.0)
	_overlay.draw_line(
		_to_screen(area_centre) - Vector2(6, 0), _to_screen(area_centre) + Vector2(6, 0), AREA_COLOR
	)
	_overlay.draw_line(
		_to_screen(area_centre) - Vector2(0, 6), _to_screen(area_centre) + Vector2(0, 6), AREA_COLOR
	)


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var under := _to_geo(mb.position)
		zoom = clampi(
			zoom + (1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -1), MIN_ZOOM, MAX_ZOOM
		)
		# keep the place under the mouse where it is
		var tile := TerrainImport.tile_at(under, zoom) - (mb.position - size * 0.5) / TILE
		view_centre = TerrainImport.geo_at(tile, zoom)
		_redraw()
		accept_event()
	elif mb and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_press = mb.position
			_dragged = false
		elif _press.is_finite():
			if not _dragged:
				area_centre = _to_geo(mb.position)
				area_changed.emit()
				_overlay.queue_redraw()
			_press = Vector2.INF
		accept_event()
	var mm := event as InputEventMouseMotion
	if mm and _press.is_finite() and mm.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_dragged = _dragged or mm.position.distance_to(_press) > CLICK_PX
		if _dragged:
			var tile := TerrainImport.tile_at(view_centre, zoom) - mm.relative / TILE
			view_centre = TerrainImport.geo_at(tile, zoom)
			_redraw()
		accept_event()


func _redraw() -> void:
	queue_redraw()
	_overlay.queue_redraw()


func _to_geo(screen: Vector2) -> Vector2:
	var tile := TerrainImport.tile_at(view_centre, zoom) + (screen - size * 0.5) / TILE
	return TerrainImport.geo_at(tile, zoom)


func _to_screen(geo: Vector2) -> Vector2:
	var offset := TerrainImport.tile_at(geo, zoom) - TerrainImport.tile_at(view_centre, zoom)
	return size * 0.5 + offset * TILE


## Start downloads for the tiles the last draw missed, newest view first.
func _load_next() -> void:
	while _loading.size() < TerrainFetch.PARALLEL and not _wanted.is_empty():
		var key: Vector3i = _wanted.pop_back()
		_load(key)


func _load(key: Vector3i) -> void:
	_loading[key] = true
	var body := await fetch.download(TerrainImport.tile_url(key.z, key.x, key.y))
	_loading.erase(key)
	var img := Image.new()
	if not body.is_empty() and img.load_png_from_buffer(body) == OK:
		# shortcut: the cache is simply emptied when full; fine for browsing, an LRU if it thrashes
		if _tiles.size() >= CACHE_TILES:
			_tiles.clear()
		_tiles[key] = ImageTexture.create_from_image(img)
		if key.z == zoom:
			queue_redraw()
	_load_next()
