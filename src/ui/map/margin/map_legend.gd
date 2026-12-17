class_name MapLegend
extends MarginPart
## The legend: one entry for every brush this sheet uses, its sample drawn by the map's own
## layers on a small terrain of samples, so a brush looks the same here as on the map; then the
## contours. Lines first (roads before the rest), then areas, then points.

## Order of feature kinds in the legend.
const KIND_ORDER: Array[TerrainBrush.FeatureType] = [
	TerrainBrush.FeatureType.LINEAR,
	TerrainBrush.FeatureType.AREA,
	TerrainBrush.FeatureType.POINT,
]

## The map's contour layer, whose look the contour entries copy.
var contours: ContourLayer

var _surfaces := SurfaceLayer.new()
var _lines := LineLayer.new()
var _points := PointLayer.new()
# Entries: [title, sample box]; contour entries have a title starting "Contour".
var _entries: Array[Array] = []


func _init() -> void:
	super()
	clip_contents = true
	for layer: MapLayer in [_surfaces, _lines, _points]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)


## The brushes [param m]'s features use, by id, in legend order.
static func used_brushes(m: TerrainModel) -> Dictionary[String, TerrainBrush]:
	var ids: Array[String] = []
	for features: Array in [m.data.lines, m.data.surfaces, m.data.points]:
		for f: Variant in features:
			var id: String = (f as Object).get("brush_id")
			if not ids.has(id):
				ids.append(id)
	var found: Array[Array] = []
	for id in ids:
		var b := m.find_brush(id)
		if b and b.legend_title != "":
			found.append([id, b])
	found.sort_custom(
		func(a: Array, b: Array) -> bool:
			var ba: TerrainBrush = a[1]
			var bb: TerrainBrush = b[1]
			var ka := KIND_ORDER.find(ba.feature_type)
			var kb := KIND_ORDER.find(bb.feature_type)
			if ka != kb:
				return ka < kb
			if ba.road_bias != bb.road_bias:
				return ba.road_bias < bb.road_bias
			return ba.legend_title < bb.legend_title
	)
	var out: Dictionary[String, TerrainBrush] = {}
	for pair in found:
		out[pair[0]] = pair[1]
	return out


func _rebuild() -> void:
	_entries.clear()
	for layer: MapLayer in [_surfaces, _lines, _points]:
		layer.size = size
		layer.model = null
	if model == null or size.x < 1.0 or size.y < 1.0:
		return
	var brushes := used_brushes(model)
	var count := brushes.size() + 2  # and the two contours
	var top := heading_size() * 1.6
	var row := text_size * 2.4
	var rows := maxi(1, floori((size.y - top) / row))
	var cols := ceili(float(count) / rows)
	var col_w := size.x / cols
	var box := Vector2(minf(col_w * 0.32, text_size * 6.0), row * 0.62)
	var sample := TerrainData.new()
	sample.width_m = ceili(size.x)
	sample.height_m = ceili(size.y)
	sample.base_elevation_m = roundi(model.elevation_m_at(model.size_m() * 0.5))
	var i := 0
	for id in brushes:
		var r := _cell(i, rows, col_w, row, top, box)
		_entries.append([brushes[id].legend_title, r])
		_add_sample(sample, id, brushes[id], r)
		i += 1
	for title: String in ["Contour, index", "Contour, intermediate"]:
		_entries.append([title, _cell(i, rows, col_w, row, top, box)])
		i += 1
	var sample_model := TerrainModel.new(sample, brushes)
	_points.label_size = small_size()
	for layer: MapLayer in [_surfaces, _lines, _points]:
		layer.model = sample_model


func _draw() -> void:
	if model == null:
		return
	_text("LEGEND", Vector2(size.x * 0.5, heading_size()), heading_size(), 0.5, true)
	var fs := small_size()
	for e in _entries:
		var title: String = e[0]
		var r: Rect2 = e[1]
		if title.begins_with("Contour") and contours:
			var index := title.ends_with("index")
			var color := contours.thick_color if index else contours.line_color
			var y := r.get_center().y
			var w := contours.line_px * (1.6 if index else 1.0)
			draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), color, w, true)
		_text(title, Vector2(r.end.x + fs * 0.6, r.get_center().y + fs * 0.35), fs)


func _cell(i: int, rows: int, col_w: float, row: float, top: float, box: Vector2) -> Rect2:
	@warning_ignore("integer_division")
	var col := i / rows
	var at := Vector2(col * col_w, top + (i % rows) * row + (row - box.y) * 0.5)
	return Rect2(at, box)


# A sample of [param b] filling [param r] on the [param sample] terrain.
func _add_sample(sample: TerrainData, id: String, b: TerrainBrush, r: Rect2) -> void:
	match b.feature_type:
		TerrainBrush.FeatureType.LINEAR:
			var l := TerrainLine.new()
			l.brush_id = id
			l.width_px = _typical_width(id)
			var y := r.get_center().y
			l.points = PackedVector2Array([Vector2(r.position.x, y), Vector2(r.end.x, y)])
			sample.lines.append(l)
		TerrainBrush.FeatureType.AREA:
			var s := TerrainSurface.new()
			s.brush_id = id
			s.points = PackedVector2Array(
				[r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
			)
			sample.surfaces.append(s)
		_:
			var p := TerrainPoint.new()
			p.brush_id = id
			p.pos = r.get_center()
			sample.points.append(p)


# The width lines of brush [param id] are mostly drawn at on this sheet.
func _typical_width(id: String) -> float:
	var widths: Array[float] = []
	for l in model.data.lines:
		if l.brush_id == id:
			widths.append(l.width_px)
	if widths.is_empty():
		return 0.0
	widths.sort()
	return widths[widths.size() / 2]
