class_name TerrainMap
extends Control
## The paper map: terrain at 1 px per metre inside a printed margin with title,
## map details and grid numbers. Layers from bottom to top: areas, lines,
## points, contours, grid, labels, stamps, minefields, path-grid debug.
##
## "Map" positions are pixels in this control; "terrain" positions are metres
## from the terrain's top-left corner.

## Top margin as a share of the map's shorter side.
const MARGIN_TOP := 0.055
## Printed ink for the sheet's lines, symbols and lettering.
const INK_SHADER := preload("res://assets/shaders/MapInk.gdshader")
## Left and right margins, and the gap under the map, as a share of the map's shorter side.
const MARGIN_SIDE := 0.05
## The bottom margin's band (legend, scales, guides) as a share of the map's shorter side.
const MARGIN_BOTTOM := 0.4
## Margin body text size as a share of the map's shorter side.
const MARGIN_TEXT_SIZE := 0.0075
## Title font size as a share of the map's shorter side.
const TITLE_SIZE := 0.018
## Grid number font size as a share of the map's shorter side.
const LABEL_SIZE := 0.01
## Contour label font size as a share of the map's shorter side.
const CONTOUR_LABEL_SIZE := 0.006
## Distance between contour labels along a line as a share of the map's shorter side (400 m on a
## 3 km sheet), so a larger map, printed smaller, is not crowded with them.
const CONTOUR_LABEL_EVERY := 0.4 / 3.0

## The map shown; null shows "NO TERRAIN DATA".
var model: TerrainModel
## Where terrain (0, 0) sits in this control.
var terrain_origin := Vector2.ZERO

@onready var _frame: MapFrame = $Frame
@onready var _margin: MapMargin = $Margin
@onready var _terrain: Control = $Terrain
@onready var _contours: ContourLayer = $Terrain/Contours
@onready var _points: PointLayer = $Terrain/Points
@onready var _stamps: StampLayer = $Terrain/Stamps
@onready var _minefields: MinefieldLayer = $Terrain/Minefields
@onready var _path_grid: PathGridOverlay = $Terrain/PathGrid


func _ready() -> void:
	var ink := ShaderMaterial.new()
	ink.shader = INK_SHADER
	ink.set_shader_parameter("ink_grain", SurfaceLayer.INK_GRAIN)
	for printed: CanvasItem in [_frame, _margin, _terrain]:
		printed.material = ink
	for layer in _layers():  # what the sheet was printed with; stamps and overlays came later
		var overlay := layer is StampLayer or layer is MinefieldLayer or layer is PathGridOverlay
		layer.use_parent_material = not overlay
	show_terrain(model)


## Show [param m] (null clears the map) and size this control to fit it.
func show_terrain(m: TerrainModel) -> void:
	model = m
	if not is_node_ready():
		return
	if m:
		var terrain_size := m.size_m()
		var side := minf(terrain_size.x, terrain_size.y)
		var margin := roundf(side * MARGIN_SIDE)
		terrain_origin = Vector2(margin, roundf(side * MARGIN_TOP))
		var band := roundf(side * MARGIN_BOTTOM)
		# under the map: its numbers in one margin, the band, half a margin of paper
		size = terrain_size + terrain_origin + Vector2(margin, 1.5 * margin + band)
		custom_minimum_size = size
		_terrain.position = terrain_origin
		_terrain.size = terrain_size
		_frame.terrain_rect = Rect2(terrain_origin, terrain_size)
		_frame.title_size = roundi(side * TITLE_SIZE)
		_frame.label_size = roundi(side * LABEL_SIZE)
		_contours.label_size = roundi(side * CONTOUR_LABEL_SIZE)
		_contours.label_every_m = side * CONTOUR_LABEL_EVERY
		_points.label_size = roundi(side * CONTOUR_LABEL_SIZE)
		_margin.text_size = roundi(side * MARGIN_TEXT_SIZE)
		_margin.legend.contours = _contours
		_margin.legend.brushes = Content.all_brushes()
		_margin.slope.contours = _contours
		var top := terrain_origin.y + terrain_size.y + margin
		_margin.band = Rect2(margin, top, terrain_size.x, band)
	_frame.size = size
	_frame.model = m
	_margin.model = m
	_margin.scales.scale_text = _frame.scale_text()
	for layer in _layers():
		layer.model = m


## Print the sheet at 1 : [param scale] (its true scale on the paper it is printed on).
func set_print_scale(scale: float) -> void:
	_frame.print_scale = scale
	_frame.queue_redraw()
	_margin.scales.scale_text = _frame.scale_text()
	_margin.scales.queue_redraw()


## Redraw every layer after the terrain changed; call [method TerrainModel.refresh] first.
## With [param only] (layer names, e.g. Contours), redraw just those: a quick preview while
## dragging, before a full refresh.
func refresh(only: Array[StringName] = []) -> void:
	if only.is_empty():
		_frame.refresh()
		_margin.refresh()
	for layer in _layers():
		if only.is_empty() or layer.name in only:
			layer.refresh()


## Show the stamps among a scenario's [param drawings].
func show_drawings(drawings: Array[ScenarioDrawing]) -> void:
	_stamps.show_drawings(drawings)


## Mark [param fields] as [param side] sees them.
func show_minefields(fields: Array[SimZone], side: Stance.Side) -> void:
	_minefields.show_minefields(fields, side)


## Shade the map by [param grid]'s movement costs; null hides the overlay.
func show_path_grid(grid: PathGrid) -> void:
	_path_grid.grid = grid


## A terrain position as a map position.
func terrain_to_map(pos_m: Vector2) -> Vector2:
	return pos_m + terrain_origin


## A map position as a terrain position.
func map_to_terrain(pos: Vector2) -> Vector2:
	return pos - terrain_origin


## Whether the map position [param pos] is on the terrain (not the margin).
func is_inside_terrain(pos: Vector2) -> bool:
	return model != null and model.contains(map_to_terrain(pos))


## Whether the map position [param pos] is anywhere on the map sheet.
func is_inside_map(pos: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(pos)


## [param pos_m] moved onto the terrain if it lies outside.
func clamp_to_terrain(pos_m: Vector2) -> Vector2:
	return pos_m.clamp(Vector2.ZERO, model.size_m()) if model else pos_m


func _layers() -> Array[MapLayer]:
	var out: Array[MapLayer] = []
	for child in _terrain.get_children():
		if child is MapLayer:
			out.append(child)
	return out
