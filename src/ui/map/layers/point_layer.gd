class_name PointLayer
extends MapLayer
## Point features (buildings, landmarks ...): the brush's symbol, sized
## [member TerrainBrush.symbol_size_m] times the point's scale, centred and rotated; spot heights
## ([member TerrainBrush.label_elevation]) print the ground's elevation beside it.

## Elevation label font size; the map sets it from the map size.
@export var label_size: int = 12
## Colour of elevation labels.
@export var label_color: Color = Color(0.08, 0.07, 0.07)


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
		if brush == null or brush.symbol == null or not model.contains(p.pos):
			continue
		var item := Item.new()
		item.point = p
		item.brush = brush
		_items.append(item)
	_items.sort_custom(func(a: Item, b: Item) -> bool: return a.brush.z_index < b.brush.z_index)


func _draw() -> void:
	var font := get_theme_default_font()
	for it in _items:
		var side := it.brush.symbol_size_m * maxf(0.01, it.point.scale)
		draw_set_transform(it.point.pos, deg_to_rad(it.point.rot))
		draw_texture_rect(
			it.brush.symbol, Rect2(Vector2.ONE * -side * 0.5, Vector2.ONE * side), false
		)
		draw_set_transform(Vector2.ZERO)
		if it.brush.label_elevation:
			var text := str(roundi(model.elevation_m_at(it.point.pos)))
			var at := it.point.pos + Vector2(side * 0.6, font.get_ascent(label_size) * 0.4)
			draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, label_color)
