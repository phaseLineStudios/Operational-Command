class_name PointLayer
extends MapLayer
## Point features (buildings, landmarks ...): the brush's symbol, sized
## [member TerrainBrush.symbol_size_m] times the point's scale, centred and rotated, and beside
## it the brush's label: a name ([member TerrainBrush.point_label]), the ground's elevation
## (spot heights, benchmarks), or an obstruction's top and height.

## Label font size; the map sets it from the map size.
@export var label_size: int = 12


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
	_items.sort_custom(func(a: Item, b: Item) -> bool: return a.brush.z_index < b.brush.z_index)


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
