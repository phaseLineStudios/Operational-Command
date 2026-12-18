class_name AreaMap
extends Control
## A world map to pick an area on: the OpenStreetMap street map, or shaded relief from the
## elevation tiles ([member relief]). Drag to pan, wheel to zoom, click to put the area's centre
## there. Needs [member fetch] before it is shown.

## The area was put somewhere (or resized).
signal area_changed

const SHADER := preload("res://editors/terrain/import/relief.gdshader")
const TILE := TerrainImport.TILE_PX
## Street map tiles (OpenStreetMap's standard map).
const STREET_URL := "https://tile.openstreetmap.org/%d/%d/%d.png"
## Furthest and closest zoom (the tiles' own zoom levels), street map and relief.
const MIN_ZOOM := 2
const MAX_ZOOM := 17
const MAX_RELIEF_ZOOM := 15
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
var area_m := Vector2i(10000, 10000):
	set(v):
		area_m = v
		_overlay.queue_redraw()
## Shaded relief instead of the street map.
var relief := false:
	set(v):
		relief = v
		material = _relief if relief else null
		# the relief's tiles hold heights in their colours: filtering would mix them
		texture_filter = TEXTURE_FILTER_NEAREST if relief else TEXTURE_FILTER_LINEAR
		zoom = mini(zoom, MAX_RELIEF_ZOOM if relief else MAX_ZOOM)
		queue_redraw()

# Tiles by address.
var _tiles: Dictionary[String, Texture2D] = {}
var _wanted: Array[String] = []
var _loading: Dictionary[String, bool] = {}
var _relief := ShaderMaterial.new()
var _press := Vector2.INF
var _dragged := false
var _overlay := Control.new()


func _ready() -> void:
	clip_contents = true
	_relief.shader = SHADER
	relief = relief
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
	_relief.set_shader_parameter("metres_per_px", metres)
	var origin := size * 0.5 - TerrainImport.tile_at(view_centre, zoom) * TILE
	var first := ((-origin) / TILE).floor()
	var last := ((size - origin) / TILE).floor()
	_wanted.clear()
	for y in range(maxi(int(first.y), 0), mini(int(last.y), n - 1) + 1):
		for x in range(int(first.x), int(last.x) + 1):
			var url := _url(posmod(x, n), y)
			var tex: Texture2D = _tiles.get(url)
			if tex:
				draw_texture(tex, origin + Vector2(x, y) * TILE)
			elif not _loading.has(url):
				_wanted.append(url)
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
			zoom + (1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -1),
			MIN_ZOOM,
			MAX_RELIEF_ZOOM if relief else MAX_ZOOM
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
		var url: String = _wanted.pop_back()
		_load(url)


func _url(x: int, y: int) -> String:
	return TerrainImport.tile_url(zoom, x, y) if relief else STREET_URL % [zoom, x, y]


func _load(url: String) -> void:
	_loading[url] = true
	var body := await fetch.download(url)
	_loading.erase(url)
	var img := Image.new()
	if not body.is_empty() and img.load_png_from_buffer(body) == OK:
		# shortcut: the cache is simply emptied when full; fine for browsing, an LRU if it thrashes
		if _tiles.size() >= CACHE_TILES:
			_tiles.clear()
		_tiles[url] = ImageTexture.create_from_image(img)
		queue_redraw()
	_load_next()
