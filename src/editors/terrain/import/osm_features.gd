class_name OsmFeatures
extends RefCounted
## OpenStreetMap features for an imported terrain: the Overpass query ([method query]) and the
## answer turned into terrain lines, areas, symbols and place names ([method add_to]), clipped to
## the sheet. The tables below (OSM key -> value -> brush id) drive both.

## Linear features (ways).
const LINES := {
	"highway":
	{
		"motorway": "divided_highway",
		"trunk": "divided_highway",
		"primary": "primary_road",
		"secondary": "primary_road",
		"tertiary": "secondary_road",
		"unclassified": "secondary_road",
		"residential": "secondary_road",
		"living_street": "secondary_road",
		"track": "trail",
	},
	"railway": {"rail": "railway"},
	"power": {"line": "powerline"},
	"waterway":
	{
		"river": "perennial_stream",
		"canal": "perennial_stream",
		"stream": "creek",
		"ditch": "intermittent_stream",
		"drain": "intermittent_stream",
	},
	"aeroway": {"runway": "runway"},
}
## Area features (closed ways and multipolygons).
const AREAS := {
	"natural": {"wood": "woodland", "scrub": "brushland", "wetland": "marsh", "water": "water"},
	"landuse":
	{
		"forest": "woodland",
		"reservoir": "water",
		"residential": "populated_sparse",
		"commercial": "populated_area",
		"industrial": "populated_area",
		"retail": "populated_area",
		"orchard": "orchard",
		"vineyard": "vineyard",
		"cemetery": "cemetery",
	},
}
## Map symbols (nodes, or the middle of a way or multipolygon).
const POINTS := {
	"amenity": {"place_of_worship": "church", "hospital": "hospital", "school": "school"},
	"man_made": {"tower": "tower", "mast": "tower"},
	"landuse": {"quarry": "quarry"},
	"power": {"substation": "substation"},
}
## Place names printed, by OSM place kind: label size in map px (metres), about a printed sheet's.
const PLACES := {
	"city": 110,
	"town": 80,
	"village": 55,
	"suburb": 45,
	"hamlet": 38,
	"locality": 30,
	"isolated_dwelling": 26,
	"farm": 26,
}
## Label size of named peaks and lakes.
const FEATURE_NAME_SIZE := 30
## Lakes smaller than this (square metres) go unnamed.
const NAMED_LAKE_M2 := 20000.0
## Smallest building side drawn, in metres, so sheds still show.
const MIN_BUILDING_M := 4.0
## Drawn width of road lines (others use their brush's width).
const LINE_WIDTH_PX := {
	"divided_highway": 14.0,
	"primary_road": 10.0,
	"secondary_road": 4.0,
	"loose_surface_road": 3.0,
	"trail": 1.5,
}
## Points closer to a straight run than this are dropped, in metres.
const SIMPLIFY_M := 2.0


## The Overpass query for everything the tables name between [param south_west] and
## [param north_east] (longitude, latitude).
static func query(south_west: Vector2, north_east: Vector2) -> String:
	var bbox := "(%.6f,%.6f,%.6f,%.6f)" % [south_west.y, south_west.x, north_east.y, north_east.x]
	var parts := PackedStringArray()
	for pair: Array in [
		[LINES, "way"], [AREAS, "nwr"], [POINTS, "nwr"], [{"place": PLACES}, "node"]
	]:
		var table: Dictionary = pair[0]
		for key: String in table:
			var values: Dictionary = table[key]
			parts.append('%s["%s"~"^(%s)$"]%s;' % [pair[1], key, "|".join(values.keys()), bbox])
	parts.append('way["building"]%s;' % bbox)
	parts.append('node["natural"="peak"]["name"]%s;' % bbox)
	return "[out:json][timeout:180];(%s);out geom;" % "".join(parts)


## Add the features of [param osm] (Overpass JSON) inside [param area] to [param data].
static func add_to(data: TerrainData, osm: Dictionary, area: TerrainImport) -> void:
	var sheet := PackedVector2Array(
		[Vector2.ZERO, Vector2(area.size_m.x, 0), Vector2(area.size_m), Vector2(0, area.size_m.y)]
	)
	var bounds := Rect2(Vector2.ZERO, Vector2(area.size_m))
	var elements: Array = osm.get("elements", [])
	for e: Dictionary in elements:
		var tags: Dictionary = e.get("tags", {})
		var kind: String = e.get("type", "")
		var shapes := _shapes(e, area)
		if shapes.is_empty() or shapes[0].is_empty():
			continue
		var place: String = tags.get("place", "")
		if (
			kind == "node"
			and tags.has("name")
			and (PLACES.has(place) or tags.get("natural") == "peak")
		):
			if bounds.has_point(shapes[0][0]):
				_label(data, tags["name"], shapes[0][0], PLACES.get(place, FEATURE_NAME_SIZE))
			continue
		var brush := _brush(POINTS, tags)
		if tags.get("substation") == "minor_distribution":
			brush = ""  # a street transformer box, not a map landmark
		if brush != "":
			var at := _middle(shapes[0])
			if bounds.has_point(at):
				var point := TerrainPoint.new()
				point.id = data.points.size() + 1
				point.brush_id = brush
				point.pos = at
				data.points.append(point)
			continue
		if tags.has("building") and kind == "way":
			var house := _building(shapes[0])
			if bounds.has_point(house.pos):
				house.id = data.points.size() + 1
				data.points.append(house)
			continue
		brush = _brush(AREAS, tags)
		if brush == "water" and tags.has("name") and tags.get("water", "") != "river":
			var at := _middle(shapes[0])
			if bounds.has_point(at) and absf(_area_m2(shapes[0])) >= NAMED_LAKE_M2:
				_label(data, tags["name"], at, FEATURE_NAME_SIZE)
		if brush != "" and kind != "node":
			for ring in shapes:
				if ring.size() < 4 or ring[0] != ring[-1]:
					continue
				for part in Geometry2D.intersect_polygons(simplify(ring, SIMPLIFY_M), sheet):
					var surface := TerrainSurface.new()
					surface.id = data.surfaces.size() + 1
					surface.brush_id = brush
					surface.points = part
					data.surfaces.append(surface)
			continue
		brush = _line_brush(tags)
		if brush != "" and kind == "way":
			for part in Geometry2D.intersect_polyline_with_polygon(
				simplify(shapes[0], SIMPLIFY_M), sheet
			):
				var line := TerrainLine.new()
				line.id = data.lines.size() + 1
				line.brush_id = brush
				line.points = part
				line.width_px = LINE_WIDTH_PX.get(brush, 0.0)
				data.lines.append(line)


## A building symbol for the footprint [param outline]: the smallest rectangle around it.
static func _building(outline: PackedVector2Array) -> TerrainPoint:
	var house := TerrainPoint.new()
	house.brush_id = "building"
	var hull := Geometry2D.convex_hull(outline)
	var best := Rect2(Vector2.ZERO, Vector2.INF)
	for i in hull.size() - 1:
		# the smallest rectangle lies along one of the hull's sides
		var angle := (hull[i + 1] - hull[i]).angle()
		var box := Rect2(hull[0].rotated(-angle), Vector2.ZERO)
		for p in hull:
			box = box.expand(p.rotated(-angle))
		if box.get_area() < best.get_area():
			best = box
			house.rot = rad_to_deg(angle)
	house.pos = best.get_center().rotated(deg_to_rad(house.rot))
	house.size_m = best.size.max(Vector2.ONE * MIN_BUILDING_M)
	return house


# [param text] and [param px] come straight from the OSM tags and tables.
static func _label(data: TerrainData, text: Variant, at: Vector2, px: Variant) -> void:
	var label := TerrainLabel.new()
	label.id = data.labels.size() + 1
	label.text = str(text)
	label.pos = at
	label.size = px
	data.labels.append(label)


static func _area_m2(ring: PackedVector2Array) -> float:
	var sum := 0.0
	for i in ring.size() - 1:
		sum += ring[i].cross(ring[i + 1])
	return sum * 0.5


## Join open [param parts] end to end into closed rings (a multipolygon's outline is often
## split over several ways). A ring that cannot be closed is closed straight.
static func rings(parts: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var open := parts.duplicate()
	var out: Array[PackedVector2Array] = []
	while not open.is_empty():
		var ring: PackedVector2Array = open.pop_back()
		var grew := true
		while grew and ring[0] != ring[-1]:
			grew = false
			for i in open.size():
				var part: PackedVector2Array = open[i]
				if part[-1] == ring[-1]:
					part = part.duplicate()
					part.reverse()
				elif part[0] != ring[-1]:
					continue
				ring.append_array(part.slice(1))
				open.remove_at(i)
				grew = true
				break
		if ring[0] != ring[-1]:
			ring.append(ring[0])
		if ring.size() >= 4:
			out.append(ring)
	return out


## [param points] with every point dropped that lies within [param tolerance] of the straight
## run past it (Douglas-Peucker).
static func simplify(points: PackedVector2Array, tolerance: float) -> PackedVector2Array:
	if points.size() < 3:
		return points
	var keep := PackedByteArray()
	keep.resize(points.size())
	keep[0] = 1
	keep[-1] = 1
	var spans: Array[Vector2i] = [Vector2i(0, points.size() - 1)]
	while not spans.is_empty():
		var span: Vector2i = spans.pop_back()
		var far := -1
		var most := tolerance
		for i in range(span.x + 1, span.y):
			var on := Geometry2D.get_closest_point_to_segment(
				points[i], points[span.x], points[span.y]
			)
			if on.distance_to(points[i]) > most:
				most = on.distance_to(points[i])
				far = i
		if far >= 0:
			keep[far] = 1
			spans.append(Vector2i(span.x, far))
			spans.append(Vector2i(far, span.y))
	var out := PackedVector2Array()
	for i in points.size():
		if keep[i] == 1:
			out.append(points[i])
	return out


## The outlines of element [param e] in map metres: one point for a node, the way's line, or a
## multipolygon's outer rings with its holes cut out.
static func _shapes(e: Dictionary, area: TerrainImport) -> Array[PackedVector2Array]:
	if e.get("type") == "node":
		return [PackedVector2Array([_map(e, area)])]
	if e.get("type") == "way":
		return [_line(e.get("geometry", []), area)]
	var outer: Array[PackedVector2Array] = []
	var inner: Array[PackedVector2Array] = []
	var members: Array = e.get("members", [])
	for m: Dictionary in members:
		if m.get("type") != "way":
			continue
		var part := _line(m.get("geometry", []), area)
		if part.size() >= 2:
			(inner if m.get("role") == "inner" else outer).append(part)
	return cut_holes(rings(outer), rings(inner))


## [param outlines] with [param holes] cut out. A surface has no holes, so a piece around a hole
## is split in two through it; the map joins pieces of one kind back together when drawn.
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


static func _line(geometry: Variant, area: TerrainImport) -> PackedVector2Array:
	var out := PackedVector2Array()
	for g: Dictionary in geometry as Array:
		out.append(_map(g, area))
	return out


static func _map(e: Dictionary, area: TerrainImport) -> Vector2:
	var lon: float = e.get("lon", 0.0)
	var lat: float = e.get("lat", 0.0)
	return area.lonlat_to_map(lon, lat)


# The average of the corners (a closed outline's repeated first corner counted once).
static func _middle(points: PackedVector2Array) -> Vector2:
	var count := points.size()
	if count > 1 and points[0] == points[-1]:
		count -= 1
	var sum := Vector2.ZERO
	for i in count:
		sum += points[i]
	return sum / maxf(count, 1.0)


static func _brush(table: Dictionary, tags: Dictionary) -> String:
	for key: String in table:
		var values: Dictionary = table[key]
		if values.has(tags.get(key, "")):
			return values[tags[key]]
	return ""


static func _line_brush(tags: Dictionary) -> String:
	var brush := _brush(LINES, tags)
	if brush == "trail" and tags.get("tracktype", "") in ["grade1", "grade2"]:
		return "loose_surface_road"
	if brush == "railway" and tags.get("tracks", "") == "2":
		return "railway_double"
	return brush
