class_name LandCover
extends RefCounted
## Woodland, brushland and marsh for an imported terrain, from ESA WorldCover 2021: a land cover
## map of the world in 10 m cells, classified from satellite images. Its files are tiled GeoTIFFs
## of 3 x 3 degrees; only the tiles under the area are downloaded ([method download]), then the
## classes are traced into outlines ([method surfaces]).

## A WorldCover file, by its south-west corner ("N48E009").
const URL := (
	"https://esa-worldcover.s3.eu-central-1.amazonaws.com/v200/2021/map/"
	+ "ESA_WorldCover_10m_2021_v200_%s_Map.tif"
)
## Cells per degree in the files, and degrees per file.
const PX_PER_DEG := 12000
const FILE_DEG := 3
## Bytes read from the start of a file for its tile table.
const HEADER_BYTES := 65536
## Brush for each WorldCover class (trees, shrubland, herbaceous wetland, mangroves). The other
## classes (grass, crops, bare ground, built-up, water) stay open ground or come from OpenStreetMap.
const BRUSHES := {10: "woodland", 20: "brushland", 90: "marsh", 95: "marsh"}
## Size of the cells the classes are traced in, in metres.
const CELL_M := 20.0
## Patches and clearings smaller than this (square metres) are left out, as a 1:25k sheet does.
const MIN_AREA_M2 := 10000.0

## Why [method download] failed.
var error := ""


## The WorldCover classes over [param area], one byte per cell of about [constant CELL_M], or
## null when a download failed. Cells with no file (open sea) are 0.
func download(fetch: TerrainFetch, area: TerrainImport) -> Image:
	var far := area.to_geo(Vector2(area.size_m))
	var start := Vector2((area.corner.x + 180.0) * PX_PER_DEG, (90.0 - area.corner.y) * PX_PER_DEG)
	var end := Vector2((far.x + 180.0) * PX_PER_DEG, (90.0 - far.y) * PX_PER_DEG)
	var origin := Vector2i(start.floor())
	var mosaic := Image.create_empty(
		ceili(end.x) - origin.x, ceili(end.y) - origin.y, false, Image.FORMAT_L8
	)
	for lat in range(_file_corner(far.y), _file_corner(area.corner.y) + 1, FILE_DEG):
		for lon in range(_file_corner(area.corner.x), _file_corner(far.x) + 1, FILE_DEG):
			# the file's top-left cell, counted like origin
			var file_origin := Vector2i(
				(lon + 180) * PX_PER_DEG, (90 - lat - FILE_DEG) * PX_PER_DEG
			)
			if not await _add_file(fetch, file_name(lat, lon), file_origin - origin, mosaic):
				return null
	var cells := (Vector2(area.size_m) / CELL_M).ceil()
	var exact := Rect2i(
		Vector2i((start - Vector2(origin)).round()), Vector2i((end - start).round())
	)
	var classes := mosaic.get_region(exact.intersection(Rect2i(Vector2i.ZERO, mosaic.get_size())))
	classes.resize(int(cells.x), int(cells.y), Image.INTERPOLATE_NEAREST)
	return classes


## Outlines of each brush in [param classes] (from [method download]) over a sheet of
## [param size_m] metres: brush id -> polygons in map metres, holes cut out.
static func surfaces(classes: Image, size_m: Vector2) -> Dictionary[String, Array]:
	var w := classes.get_width()
	var h := classes.get_height()
	var full := Rect2i(0, 0, w, h)
	var masks: Dictionary[String, BitMap] = {}
	var gaps: Dictionary[String, BitMap] = {}
	for brush: String in BRUSHES.values():
		if not masks.has(brush):
			masks[brush] = BitMap.new()
			masks[brush].create(full.size)
			gaps[brush] = BitMap.new()
			gaps[brush].create(full.size)
			gaps[brush].set_bit_rect(full, true)
	var bytes := classes.get_data()
	for y in h:
		for x in w:
			var brush: String = BRUSHES.get(bytes[y * w + x], "")
			if brush != "":
				masks[brush].set_bit(x, y, true)
				gaps[brush].set_bit(x, y, false)
	var cell := size_m / Vector2(w, h)
	var out: Dictionary[String, Array] = {}
	for brush in masks:
		# close then open: fill one-cell gaps, drop one-cell specks (the gaps mirror it)
		for step: int in [1, -1, -1, 1]:
			masks[brush].grow_mask(step, full)
			gaps[brush].grow_mask(-step, full)
		var outlines := _polygons(masks[brush], cell, false)
		if not outlines.is_empty():
			out[brush] = SurfaceLayer.cut_holes(outlines, _polygons(gaps[brush], cell, true))
	return out


## The WorldCover file name for the file whose south-west corner is [param lat], [param lon].
static func file_name(lat: int, lon: int) -> String:
	return (
		"%s%02d%s%03d" % ["N" if lat >= 0 else "S", absi(lat), "E" if lon >= 0 else "W", absi(lon)]
	)


## The tile table of a tiled 8-bit GeoTIFF from its first bytes [param header]: image width,
## tile size, and each tile's byte offset and length. Empty when it is not one this can read.
static func tiff_tiles(header: PackedByteArray) -> Dictionary:
	if header.size() < 8 or header.slice(0, 4) != PackedByteArray([0x49, 0x49, 42, 0]):
		return {}  # only little-endian, non-Big TIFF
	var ifd := header.decode_u32(4)
	if ifd + 2 > header.size():
		return {}
	var tags := {}
	for i in header.decode_u16(ifd):
		var at := ifd + 2 + 12 * i
		if at + 12 > header.size():
			return {}
		# [type, count, value or offset]; a single short sits in the value's first two bytes
		tags[header.decode_u16(at)] = [
			header.decode_u16(at + 2), header.decode_u32(at + 4), header.decode_u32(at + 8)
		]
	for needed: int in [256, 259, 322, 323, 324, 325]:
		if not tags.has(needed):
			return {}
	var compression: Array = tags[259]
	var predictor: Array = tags.get(317, [3, 1, 1])
	if compression[2] & 0xFFFF != 8 or predictor[2] & 0xFFFF != 1:
		return {}  # deflate without a predictor, as WorldCover is
	var offset_tag: Array = tags[324]
	var count_tag: Array = tags[325]
	var offsets := _longs(header, offset_tag)
	var counts := _longs(header, count_tag)
	if offsets.is_empty() or offsets.size() != counts.size():
		return {}
	var width: Array = tags[256]
	var tile: Array = tags[322]
	return {
		"width": width[2] & 0xFFFF if width[0] == 3 else width[2],
		"tile": tile[2] & 0xFFFF if tile[0] == 3 else tile[2],
		"offsets": offsets,
		"counts": counts,
	}


# The south-west corner (degrees) of the file holding [param deg].
static func _file_corner(deg: float) -> int:
	return floori(deg / FILE_DEG) * FILE_DEG


# Copy the tiles of file [param name] that lie on [param mosaic] into it; the file's first cell
# lands on [param at]. False when a download failed.
func _add_file(fetch: TerrainFetch, name: String, at: Vector2i, mosaic: Image) -> bool:
	var url := URL % name
	var header := await fetch.download(
		url, "", PackedStringArray(["Range: bytes=0-%d" % (HEADER_BYTES - 1)])
	)
	if header.is_empty():
		if fetch.last_code in [403, 404]:
			return true  # no file: open sea
		error = "Land cover: " + fetch.last_error
		return false
	var table := tiff_tiles(header)
	if table.is_empty():
		error = "Land cover: %s is not a file this can read" % name
		return false
	var tile: int = table["tile"]
	var width: int = table["width"]
	var across := ceili(float(width) / tile)
	var want := Rect2i(-at, mosaic.get_size()).intersection(Rect2i(0, 0, width, width))
	var urls := PackedStringArray()
	var ranges := PackedStringArray()
	var places: Array[Vector2i] = []
	var offsets: PackedInt64Array = table["offsets"]
	var counts: PackedInt64Array = table["counts"]
	for ty in range(want.position.y / tile, ceili(float(want.end.y) / tile)):
		for tx in range(want.position.x / tile, ceili(float(want.end.x) / tile)):
			var i := ty * across + tx
			urls.append(url)
			ranges.append("%d-%d" % [offsets[i], offsets[i] + counts[i] - 1])
			places.append(Vector2i(tx, ty) * tile)
	var bodies := await fetch.many(urls, ranges)
	for i in bodies.size():
		var cells := bodies[i].decompress(tile * tile, FileAccess.COMPRESSION_DEFLATE)
		if cells.size() != tile * tile:
			error = "Land cover: a tile of %s did not arrive whole" % name
			return false
		var img := Image.create_from_data(tile, tile, false, Image.FORMAT_L8, cells)
		mosaic.blit_rect(img, Rect2i(0, 0, tile, tile), at + places[i])
	return true


static func _longs(header: PackedByteArray, tag: Array) -> PackedInt64Array:
	var out := PackedInt64Array()
	var count: int = tag[1]
	var at: int = tag[2]
	if tag[0] != 4 or at + count * 4 > header.size():
		return out  # only LONG tables within the header
	for i in count:
		out.append(header.decode_u32(at + i * 4))
	return out


# Outlines of the set cells of [param mask], scaled by [param cell] metres, without the ones
# under [constant MIN_AREA_M2]; [param enclosed] keeps only those clear of the sheet's edge.
static func _polygons(mask: BitMap, cell: Vector2, enclosed: bool) -> Array[PackedVector2Array]:
	var size := Vector2(mask.get_size())
	var out: Array[PackedVector2Array] = []
	for poly in mask.opaque_to_polygons(Rect2i(Vector2i.ZERO, mask.get_size()), 1.0):
		var box := Rect2(poly[0], Vector2.ZERO)
		for p in poly:
			box = box.expand(p)
		# within two cells of the edge (the clean-up shrinks edge patches by one): open ground
		# around the patches, not a hole in one
		if enclosed and not Rect2(Vector2.ONE * 2.0, size - Vector2.ONE * 4.0).encloses(box):
			continue
		var scaled := PackedVector2Array()
		for p in poly:
			# cell edges trace a cell short of the sheet's edge, and the clean-up shrinks edge
			# patches by one more: what comes that close touches the edge
			var snapped := p
			for axis in 2:
				if p[axis] <= 2.0:
					snapped[axis] = 0.0
				elif p[axis] >= size[axis] - 2.0:
					snapped[axis] = size[axis]
			scaled.append(snapped * cell)
		var area := 0.0
		for i in scaled.size():
			area += scaled[i].cross(scaled[(i + 1) % scaled.size()])
		if absf(area) * 0.5 >= MIN_AREA_M2:
			out.append(scaled)
	return out
