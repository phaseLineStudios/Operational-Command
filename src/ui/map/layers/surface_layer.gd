class_name SurfaceLayer
extends MapLayer
## Area features (woods, water, towns ...): touching areas of the same brush are
## merged so they share one outline, then drawn by brush z order. Fills with a
## [member TerrainBrush.fill_screen] are printed as halftone screens (MapScreen.gdshader), under
## every outline.

## Halftone screens for fills.
const SCREEN_SHADER := preload("res://assets/shaders/MapScreen.gdshader")
## The press's uneven ink, shared with the rest of the sheet.
const INK_GRAIN := preload("res://assets/textures/map_paper/ink_grain.png")

## Smooth polygon and outline edges.
@export var antialias: bool = true


## One brush's merged areas.
class Group:
	extends RefCounted

	var brush: TerrainBrush
	## Merged outlines (filled and stroked).
	var outlines: Array[PackedVector2Array] = []
	## Holes left inside merged outlines (stroked).
	var holes: Array[PackedVector2Array] = []
	## The outlines cut around their holes (filled): a filled polygon cannot have holes.
	var fills: Array[PackedVector2Array] = []


var _groups: Array[Group] = []
# Canvas item the screened fills are drawn into, behind this layer's own drawing.
var _screens := RID()
var _screen_material := ShaderMaterial.new()


func _init() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_screen_material.shader = SCREEN_SHADER
	_screen_material.set_shader_parameter("ink_grain", INK_GRAIN)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _screens.is_valid():
		RenderingServer.free_rid(_screens)


## The screen angle in radians for ink of [param c]: the printer's angles for cyan (blues and
## greens), magenta (reds), yellow and black (greys), so overlapping screens do not beat.
static func screen_angle(c: Color) -> float:
	if c.s < 0.12:
		return deg_to_rad(45.0)
	if c.h >= 0.08 and c.h < 0.2:
		return 0.0
	if c.h < 0.08 or c.h >= 0.8:
		return deg_to_rad(75.0)
	return deg_to_rad(15.0)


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


## [param outlines] with [param holes] cut out. A surface has no holes, so a piece around a hole
## is split in two through it.
static func cut_holes(
	outlines: Array[PackedVector2Array], holes: Array[PackedVector2Array]
) -> Array[PackedVector2Array]:
	var pieces := outlines
	for hole in holes:
		var box := Rect2(hole[0], Vector2.ZERO)
		for p in hole:
			box = box.expand(p)
		var cut: Array[PackedVector2Array] = []
		for piece in pieces:
			var around := Rect2(piece[0], Vector2.ZERO)
			for p in piece:
				around = around.expand(p)
			if not around.intersects(box):
				cut.append(piece)
				continue
			# halves to the left and right of the hole's middle, so neither encloses the hole
			around = around.grow(1.0)
			var x := box.get_center().x
			for half: Rect2 in [
				Rect2(around.position, Vector2(x - around.position.x, around.size.y)),
				Rect2(Vector2(x, around.position.y), Vector2(around.end.x - x, around.size.y)),
			]:
				var rect := PackedVector2Array(
					[
						half.position,
						Vector2(half.end.x, half.position.y),
						half.end,
						Vector2(half.position.x, half.end.y)
					]
				)
				for part in Geometry2D.intersect_polygons(piece, rect):
					for left in Geometry2D.clip_polygons(part, hole):
						if not Geometry2D.is_polygon_clockwise(left):
							cut.append(left)
		pieces = cut
	return pieces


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
		g.fills = cut_holes(g.outlines, g.holes) if not g.holes.is_empty() else g.outlines
		_groups.append(g)
	_groups.sort_custom(func(a: Group, b: Group) -> bool: return a.brush.z_index < b.brush.z_index)


func _draw() -> void:
	if not _screens.is_valid():
		_screens = RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(_screens, get_canvas_item())
		RenderingServer.canvas_item_set_draw_behind_parent(_screens, true)
		RenderingServer.canvas_item_set_material(_screens, _screen_material.get_rid())
	RenderingServer.canvas_item_clear(_screens)
	for g in _groups:
		var b := g.brush
		var tex: Texture2D = b.symbol if b.draw_mode == TerrainBrush.DrawMode.SYMBOL_TILED else null
		for poly in g.fills:
			if Geometry2D.triangulate_polygon(poly).is_empty():
				continue
			if b.fill_color.a > 0.0 and b.fill_screen > 0.0:
				_screen(poly, b.fill_color, b.fill_screen)
			elif b.fill_color.a > 0.0:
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


# [param poly] printed as a screen of [param color] at [param coverage] (coverage and angle ride
# in the UVs, see MapScreen.gdshader).
func _screen(poly: PackedVector2Array, color: Color, coverage: float) -> void:
	var colors := PackedColorArray()
	colors.resize(poly.size())
	colors.fill(color)
	var uvs := PackedVector2Array()
	uvs.resize(poly.size())
	uvs.fill(Vector2(coverage, screen_angle(color)))
	RenderingServer.canvas_item_add_polygon(_screens, poly, colors, uvs)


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
