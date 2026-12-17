class_name PointLayer
extends MapLayer
## Point features (buildings, landmarks ...): the brush's symbol, sized
## [member TerrainBrush.symbol_size_m] times the point's scale, centred and rotated, and beside
## it the brush's label: a name ([member TerrainBrush.point_label]), the ground's elevation
## (spot heights, benchmarks), or an obstruction's top and height. Summits and road junctions
## get a spot elevation by themselves ([SpotHeights]), the highest summit the bigger one.

## Label font size; the map sets it from the map size.
@export var label_size: int = 12
## Least distance between the spot elevations the map adds, in m.
@export var spot_spacing_m: float = 400.0
## How far a summit must stand above the ground around it to be marked, in m.
@export var summit_rise_m: float = 2.0


## A point ready to draw.
class Item:
	extends RefCounted

	var point: TerrainPoint
	var brush: TerrainBrush


var _items: Array[Item] = []


func _rebuild() -> void:
	_items.clear()
	if model == null:
		return
	for p in model.data.points:
		var brush := model.find_brush(p.brush_id)
		var shows := brush and (brush.symbol or brush.label_elevation or brush.point_label != "")
		if not shows or not model.contains(p.pos):
			continue
		var item := Item.new()
		item.point = p
		item.brush = brush
		_items.append(item)
	_add_spot_heights()
	_items.sort_custom(func(a: Item, b: Item) -> bool: return a.brush.z_index < b.brush.z_index)


# A spot elevation on each summit, then each road junction, that has no height printed near it.
func _add_spot_heights() -> void:
	var spot := model.find_brush("spot_height")
	var highest := model.find_brush("spot_height_highest")
	if spot == null:
		return
	var marked: Array[Vector2] = []
	for it in _items:
		if it.brush.label_elevation:
			marked.append(it.point.pos)
	var summits := SpotHeights.summits(model.data, spot_spacing_m, summit_rise_m)
	var spots := summits + SpotHeights.junctions(model)
	for i in spots.size():
		var pos := spots[i]
		# summits are spaced already; a junction keeps clear of every height
		var gap := spot_spacing_m * (0.5 if i < summits.size() else 1.0)
		if (
			not model.contains(pos)
			or marked.any(func(m: Vector2) -> bool: return m.distance_to(pos) < gap)
		):
			continue
		var item := Item.new()
		item.point = TerrainPoint.new()
		item.point.pos = pos
		item.brush = highest if i == 0 and highest and not summits.is_empty() else spot
		_items.append(item)
		marked.append(pos)


## The lines of text beside a point of [param brush] on ground [param ground_m] high.
static func label_lines(brush: TerrainBrush, ground_m: float) -> PackedStringArray:
	var out: PackedStringArray = []
	if brush.point_label != "":
		out.append(brush.point_label)
	if brush.label_elevation:
		out.append(brush.label_format % roundi(ground_m + brush.height_m))
		if brush.height_m > 0.0:
			out.append("(%d)" % roundi(brush.height_m))
	return out


func _draw() -> void:
	var font := get_theme_default_font()
	for it in _items:
		var b := it.brush
		var side := b.symbol_size_m * maxf(0.01, it.point.scale)
		if b.symbol:
			draw_set_transform(it.point.pos, deg_to_rad(it.point.rot))
			draw_texture_rect(b.symbol, Rect2(Vector2.ONE * -side * 0.5, Vector2.ONE * side), false)
			draw_set_transform(Vector2.ZERO)
		var lines := label_lines(b, model.elevation_m_at(it.point.pos))
		var fs := roundi(label_size * b.label_scale)
		var at := it.point.pos + Vector2(side * 0.6, font.get_ascent(fs) * 0.4)
		at.y -= (lines.size() - 1) * fs * 0.5
		for text in lines:
			draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, b.label_color)
			at.y += fs
