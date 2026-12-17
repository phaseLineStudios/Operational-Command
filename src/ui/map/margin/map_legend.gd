class_name MapLegend
extends MarginPart
## The legend: every terrain brush under the reference sheet's headings, each sample drawn by
## the map's own layers on a small terrain of samples (so a brush looks the same here as on the
## map), with what the map draws by itself: road bridges, contours and depression contours.

## Kinds of legend row.
enum Kind { HEADING, BRUSH, ROAD_BRIDGE, INDEX_CONTOUR, CONTOUR, DEPRESSION }
## Legend headings, in order.
const HEADINGS: Dictionary[TerrainBrush.LegendGroup, String] = {
	TerrainBrush.LegendGroup.POPULATED_PLACES: "POPULATED PLACES",
	TerrainBrush.LegendGroup.ROADS: "ROADS",
	TerrainBrush.LegendGroup.RAILROADS: "RAILROADS",
	TerrainBrush.LegendGroup.BRIDGES: "BRIDGES",
	TerrainBrush.LegendGroup.BOUNDARIES: "BOUNDARIES",
	TerrainBrush.LegendGroup.CULTURAL: "MISCELLANEOUS CULTURAL FEATURES",
	TerrainBrush.LegendGroup.OBSTRUCTIONS: "OBSTRUCTIONS",
	TerrainBrush.LegendGroup.RELIEF: "RELIEF",
	TerrainBrush.LegendGroup.DRAINAGE: "DRAINAGE",
	TerrainBrush.LegendGroup.VEGETATION: "VEGETATION",
}
## Columns the legend is set in.
const COLUMNS := 2

## Brushes to list; the map sets every brush the game has.
var brushes: Dictionary[String, TerrainBrush] = {}
## The map's contour layer, whose look the contour rows copy.
var contours: ContourLayer

var _surfaces := SurfaceLayer.new()
var _lines := LineLayer.new()
var _points := PointLayer.new()
# Rows: [kind, text, text baseline, sample box].
var _rows: Array[Array] = []


func _init() -> void:
	super()
	clip_contents = true
	for layer: MapLayer in [_surfaces, _lines, _points]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.use_parent_material = true
		add_child(layer)


## [param all] in legend order: for each heading that has any, [group, ids], the ids roads
## first (by [member TerrainBrush.road_bias]), then by title.
static func ordered(all: Dictionary[String, TerrainBrush]) -> Array[Array]:
	var out: Array[Array] = []
	for group: TerrainBrush.LegendGroup in HEADINGS:
		var ids: Array[String] = []
		for id in all:
			if all[id].legend_group == group and all[id].legend_title != "":
				ids.append(id)
		ids.sort_custom(
			func(a: String, b: String) -> bool:
				if all[a].road_bias != all[b].road_bias:
					return all[a].road_bias < all[b].road_bias
				return all[a].legend_title < all[b].legend_title
		)
		if (
			not ids.is_empty()
			or group in [TerrainBrush.LegendGroup.BRIDGES, TerrainBrush.LegendGroup.RELIEF]
		):
			out.append([group, ids])
	return out


func _rebuild() -> void:
	_rows.clear()
	for layer: MapLayer in [_surfaces, _lines, _points]:
		layer.size = size
		layer.model = null
	if model == null or size.x < 1.0 or size.y < 1.0:
		return
	var fs := small_size()
	var row := fs * 1.55
	var top := heading_size() * 2.0
	var col_w := size.x / COLUMNS
	var box := Vector2(col_w * 0.2, row * 0.7)
	var sample := TerrainData.new()
	sample.width_m = ceili(size.x)
	sample.height_m = ceili(size.y)
	sample.base_elevation_m = roundi(model.elevation_m_at(model.size_m() * 0.5))
	var at := Vector2(0, top)  # column, baseline
	for block in ordered(brushes):
		var group: TerrainBrush.LegendGroup = block[0]
		var entries: Array[Array] = []
		for id: String in block[1]:
			entries.append([Kind.BRUSH, brushes[id].legend_title, id])
		if group == TerrainBrush.LegendGroup.BRIDGES:
			entries.push_front([Kind.ROAD_BRIDGE, "Road", ""])
		elif group == TerrainBrush.LegendGroup.RELIEF:
			entries.append([Kind.INDEX_CONTOUR, "Index contour", ""])
			entries.append([Kind.CONTOUR, "Non-index contour", ""])
			entries.append([Kind.DEPRESSION, "Depression contour", ""])
		if at.y + row * 2.0 > size.y:  # a heading needs one entry under it
			at = Vector2(at.x + 1, top)
		_rows.append([Kind.HEADING, HEADINGS[group], Vector2(at.x * col_w, at.y), Rect2()])
		at.y += row
		for e in entries:
			if at.y + row * 0.3 > size.y:
				at = Vector2(at.x + 1, top)
			var x := at.x * col_w
			var r := Rect2(Vector2(x + col_w - box.x - fs, at.y - row * 0.55), box)
			var kind: Kind = e[0]
			var id: String = e[2]
			_rows.append([kind, e[1], Vector2(x + fs, at.y), r])
			_add_sample(sample, kind, id, r)
			# an obstruction's label takes two lines
			at.y += row * (1.7 if id != "" and brushes[id].height_m > 0.0 else 1.0)
		at.y += row * 0.35
	var sample_model := TerrainModel.new(sample, brushes)
	_points.label_size = small_size()
	for layer: MapLayer in [_surfaces, _lines, _points]:
		layer.model = sample_model


func _draw() -> void:
	if model == null:
		return
	_text("LEGEND", Vector2(size.x * 0.5, heading_size() * 1.1), heading_size(), 0.5, true)
	var fs := small_size()
	for r in _rows:
		var kind: Kind = r[0]
		var text: String = r[1]
		var at: Vector2 = r[2]
		var box: Rect2 = r[3]
		if kind == Kind.HEADING:
			_text(text, at, text_size)
			continue
		_text(text, at, fs)
		draw_line(
			Vector2(at.x + _width(text, fs) + fs * 0.3, at.y),
			Vector2(box.position.x - fs * 0.4, at.y),
			INK,
			0.6
		)
		if kind in [Kind.INDEX_CONTOUR, Kind.CONTOUR, Kind.DEPRESSION]:
			_contour_sample(kind, box)


# A contour row's sample: the line (an index contour broken by its elevation), and a depression
# contour's ticks.
func _contour_sample(kind: Kind, box: Rect2) -> void:
	if contours == null:
		return
	var index := kind == Kind.INDEX_CONTOUR
	var color := contours.thick_color if index else contours.line_color
	var w := maxf(0.5, contours.line_px * (1.6 if index else 1.0))
	var y := box.get_center().y
	var a := Vector2(box.position.x, y)
	var b := Vector2(box.end.x, y)
	if not index:
		draw_line(a, b, color, w, true)
		if kind == Kind.DEPRESSION:
			var x := a.x + 2.0
			while x < b.x:
				draw_line(Vector2(x, y), Vector2(x, y + box.size.y * 0.35), color, w)
				x += box.size.x / 6.0
		return
	var fs := small_size()
	var label := str(model.data.contour_interval_m * 15)
	var half := _width(label, fs) * 0.5 + fs * 0.3
	var mid := box.get_center().x
	draw_line(a, Vector2(mid - half, y), color, w, true)
	draw_line(Vector2(mid + half, y), b, color, w, true)
	_text(label, Vector2(mid, y + fs * 0.35), fs, 0.5, false, color)


# The sample for a row of [param kind] (brush [param id]) in [param r] on [param sample].
func _add_sample(sample: TerrainData, kind: Kind, id: String, r: Rect2) -> void:
	if kind == Kind.ROAD_BRIDGE:
		if brushes.has("water"):
			_area(
				sample,
				"water",
				Rect2(r.position + Vector2(r.size.x * 0.3, 0), r.size * Vector2(0.4, 1))
			)
		if brushes.has("primary_road"):
			_line(sample, "primary_road", r, false)
		return
	if kind != Kind.BRUSH:
		return
	var b := brushes[id]
	match b.feature_type:
		TerrainBrush.FeatureType.LINEAR:
			# streams wind, as in the reference's legend; a dam does not
			var wavy := b.legend_group == TerrainBrush.LegendGroup.DRAINAGE
			_line(sample, id, r, wavy and b.bridge_capacity_tons <= 0.0)
		TerrainBrush.FeatureType.AREA:
			_area(sample, id, r)
		_:
			var p := TerrainPoint.new()
			p.brush_id = id
			var labelled := b.label_elevation or b.point_label != ""
			p.pos = Vector2(
				r.position.x + (r.size.y * 0.5 if labelled else r.size.x * 0.5), r.get_center().y
			)
			sample.points.append(p)


func _line(sample: TerrainData, id: String, r: Rect2, wavy: bool) -> void:
	var l := TerrainLine.new()
	l.brush_id = id
	l.width_px = _typical_width(id)
	var y := r.get_center().y
	if wavy:
		for i in 13:
			var t := i / 12.0
			l.points.append(
				Vector2(r.position.x + r.size.x * t, y + sin(t * TAU * 1.5) * r.size.y * 0.25)
			)
	else:
		l.points = PackedVector2Array([Vector2(r.position.x, y), Vector2(r.end.x, y)])
	sample.lines.append(l)


func _area(sample: TerrainData, id: String, r: Rect2) -> void:
	var s := TerrainSurface.new()
	s.brush_id = id
	s.points = PackedVector2Array(
		[r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	)
	sample.surfaces.append(s)


# The width lines of brush [param id] are mostly drawn at on this sheet; roads not on it are
# drawn at a road's width (hard surface wider than loose).
func _typical_width(id: String) -> float:
	var widths: Array[float] = []
	for l in model.data.lines:
		if l.brush_id == id:
			widths.append(l.width_px)
	if widths.is_empty():
		var bias := brushes[id].road_bias
		return 4.0 if bias < 0.75 else 2.0 if bias < 1.0 else 0.0
	widths.sort()
	return widths[widths.size() / 2]
