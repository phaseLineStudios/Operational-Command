class_name PointLayer
extends MapLayer
## Point features (buildings, landmarks ...): the brush's symbol, sized
## [member TerrainBrush.symbol_size_m] times the point's scale (or the point's own footprint, as
## imported buildings have), centred and rotated, and beside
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
# The labels, drawn above the other layers' features (roads run over the symbols).
var _text := Control.new()


func _init() -> void:
	_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.z_index = 2
	_text.draw.connect(_draw_text)
	add_child(_text)


func _rebuild() -> void:
	_items.clear()
	if model == null:
		return
	for p in model.data.points:
		var brush := model.find_brush(p.brush_id)
		var shows := (
			brush
			and (brush.symbol or brush.label_elevation or brush.point_label != "" or p.label != "")
		)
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
	var marked := SpotHeights.Spacing.new(spot_spacing_m)
	for it in _items:
		if it.brush.label_elevation:
			marked.add(it.point.pos)
	var summits := SpotHeights.summits(model.data, spot_spacing_m, summit_rise_m)
	var spots := summits + SpotHeights.junctions(model)
	for i in spots.size():
		var pos := spots[i]
		# summits are spaced already; a junction keeps clear of every height
		var gap := spot_spacing_m * (0.5 if i < summits.size() else 1.0)
		if not model.contains(pos) or marked.near(pos, gap):
			continue
		var item := Item.new()
		item.point = TerrainPoint.new()
		item.point.pos = pos
		item.brush = highest if i == 0 and highest and not summits.is_empty() else spot
		_items.append(item)
		marked.add(pos)


## The lines of text beside a point of [param brush] on ground [param ground_m] high;
## [param own] is the point's own label, in place of the brush's.
static func label_lines(brush: TerrainBrush, ground_m: float, own := "") -> PackedStringArray:
	var out: PackedStringArray = []
	var name := own if own != "" else brush.point_label
	if name != "":
		out.append(name)
	if brush.label_elevation:
		out.append(brush.label_format % roundi(ground_m + brush.height_m))
		if brush.height_m > 0.0:
			out.append("(%d)" % roundi(brush.height_m))
	return out


func _draw() -> void:
	for it in _items:
		var b := it.brush
		var size := it.point.footprint(b.symbol_size_m)
		if b.symbol:
			draw_set_transform(it.point.pos, deg_to_rad(it.point.rot))
			draw_texture_rect(b.symbol, Rect2(-size * 0.5, size), false)
			draw_set_transform(Vector2.ZERO)
	_text.queue_redraw()


func _draw_text() -> void:
	var font := get_theme_default_font()
	for it in _items:
		var b := it.brush
		var lines := label_lines(b, model.elevation_m_at(it.point.pos), it.point.label)
		var fs := roundi(label_size * b.label_scale)
		var size := it.point.footprint(b.symbol_size_m)
		var at := it.point.pos + Vector2(size.x * 0.6, font.get_ascent(fs) * 0.4)
		at.y -= (lines.size() - 1) * fs * 0.5
		for text in lines:
			draw_halo_text(_text, font, at, text, fs, b.label_color)
			at.y += fs
