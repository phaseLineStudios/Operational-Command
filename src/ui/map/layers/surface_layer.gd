class_name SurfaceLayer
extends MapLayer
## Area features (woods, water, towns ...): touching areas of the same brush are
## merged so they share one outline, then drawn by brush z order.

## Smooth polygon and outline edges.
@export var antialias: bool = true


## One brush's merged areas.
class Group:
	extends RefCounted

	var brush: TerrainBrush
	## Merged outlines (filled and stroked).
	var outlines: Array[PackedVector2Array] = []
	## Holes left inside merged outlines (stroked only).
	var holes: Array[PackedVector2Array] = []


var _groups: Array[Group] = []


func _init() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED


## Merge [param polygons] into separate outlines plus the holes inside them.
static func union(polygons: Array[PackedVector2Array]) -> Array[Array]:
	var outlines: Array[PackedVector2Array] = []
	var boxes: Array[Rect2] = []
	var holes: Array[PackedVector2Array] = []
	for poly in polygons:
		var cur := poly
		var box := _box(cur)
		var i := 0
		while i < outlines.size():
			if not boxes[i].intersects(box, true):
				i += 1
				continue
			var merged := Geometry2D.merge_polygons(outlines[i], cur)
			var outer: Array[PackedVector2Array] = []
			var inner: Array[PackedVector2Array] = []
			for m in merged:
				(inner if Geometry2D.is_polygon_clockwise(m) else outer).append(m)
			if outer.size() != 1:
				i += 1
				continue
			# They overlapped: replace both by the union and check the rest again.
			cur = outer[0]
			box = _box(cur)
			holes.append_array(inner)
			outlines.remove_at(i)
			boxes.remove_at(i)
			i = 0
		outlines.append(cur)
		boxes.append(box)
	return [outlines, holes]


func _rebuild() -> void:
	_groups.clear()
	if model == null:
		return
	var by_brush: Dictionary[TerrainBrush, Array] = {}
	for area in model.areas():
		if not by_brush.has(area.brush):
			by_brush[area.brush] = []
		by_brush[area.brush].append(_clamped(area.polygon))
	for brush in by_brush:
		var polys: Array[PackedVector2Array] = []
		polys.assign(by_brush[brush])
		var parts := union(polys)
		var g := Group.new()
		g.brush = brush
		g.outlines.assign(parts[0])
		g.holes.assign(parts[1])
		_groups.append(g)
	_groups.sort_custom(func(a: Group, b: Group) -> bool: return a.brush.z_index < b.brush.z_index)


func _draw() -> void:
	for g in _groups:
		var b := g.brush
		var tex: Texture2D = b.symbol if b.draw_mode == TerrainBrush.DrawMode.SYMBOL_TILED else null
		for poly in g.outlines:
			if Geometry2D.triangulate_polygon(poly).is_empty():
				continue
			if b.fill_color.a > 0.0:
				draw_colored_polygon(poly, b.fill_color)
			if tex:
				# One texture repeat per symbol spacing; needs texture_repeat on this layer.
				var uvs := PackedVector2Array()
				for p in poly:
					uvs.append(p / maxf(1.0, b.symbol_spacing_px))
				draw_colored_polygon(poly, Color.WHITE, uvs, tex)
		if b.stroke_color.a <= 0.0 or b.stroke_width_px <= 0.0:
			continue
		for poly in g.outlines + g.holes:
			var closed := poly.duplicate()
			closed.append(poly[0])
			draw_polyline(closed, b.stroke_color, b.stroke_width_px, antialias)


func _clamped(poly: PackedVector2Array) -> PackedVector2Array:
	var limit := model.size_m()
	var out := PackedVector2Array()
	for p in poly:
		out.append(p.clamp(Vector2.ZERO, limit))
	return out


static func _box(poly: PackedVector2Array) -> Rect2:
	var r := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		r = r.expand(p)
	return r
