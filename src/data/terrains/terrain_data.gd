class_name TerrainData
extends Resource
## A map: its size, grid, heightmap and drawn features.
##
## Pure data. The heightmap stores metres per sample, one sample every
## [member elevation_resolution_m] metres.

## Smallest heightmap side, in samples.
const MIN_ELEVATION_SAMPLES := 8
## Shortest and longest side a terrain may have, in metres.
const MIN_SIDE_M := 1000
const MAX_SIDE_M := 20000
## Most a terrain's long side may be to its short side (so sheets keep a sensible shape).
const MAX_ASPECT := 2.0

## Unique id; equals the content file name.
@export var id: String = ""
@export var name: String = ""
@export var width_m: int = 2000
@export var height_m: int = 2000
## Metres between heightmap samples.
@export var elevation_resolution_m: int = 20

@export_group("Map Metadata")
@export var country: String = "FEDERAL REPUBLIC OF GERMANY"
## Scale printed when the sheet's true printed scale is not known (the map on the table works
## it out from the paper).
@export var map_scale: String = "1:25,000"
@export var edition: String = "1-DMA"
@export var series: String = "M745"
@export var sheet: String = ""
## Geographic position of the map's top-left corner, in degrees (north, east).
@export var latitude: float = 50.55
@export var longitude: float = 9.70
## UTM grid zone designation and 100,000 m square identification of the grid.
@export var grid_zone: String = "32U"
@export var grid_square: String = "NB"
## Angle from grid north to magnetic north in mils, east positive (the declination diagram).
@export var gm_angle_mils: int = -27
@export var datum: String = "EUROPEAN DATUM 1950"
## The datum's ellipsoid.
@export var ellipsoid: String = "INTERNATIONAL 1924"
## The eight neighbouring sheets' numbers, north-west to south-east row by row, comma separated;
## empty works them out from [member sheet].
@export var adjoining_sheets: String = ""

@export_group("Grid")
## Grid reference number of the map's left edge.
@export var grid_start_x: int = 100
## Grid reference number of the map's top edge.
@export var grid_start_y: int = 100

@export_group("Elevation")
## Elevation that heightmap value 0 represents, in metres.
@export var base_elevation_m: int = 0
@export var contour_interval_m: int = 10
## Heightmap, [constant Image.FORMAT_RF], sized by [method elevation_size].
@export var elevation: Image

@export_group("Content")
@export var surfaces: Array[TerrainSurface] = []
@export var lines: Array[TerrainLine] = []
@export var points: Array[TerrainPoint] = []
@export var labels: Array[TerrainLabel] = []


## Schema history of terrain files; see [TerrainMigrations].
static func migrator() -> SchemaMigrator:
	return TerrainMigrations.migrator()


## Heightmap size in samples for the current map size and resolution.
func elevation_size() -> Vector2i:
	var res := maxf(elevation_resolution_m, 1.0)
	return Vector2i(
		maxi(roundi(width_m / res), MIN_ELEVATION_SAMPLES),
		maxi(roundi(height_m / res), MIN_ELEVATION_SAMPLES)
	)


## Make [member elevation] match [method elevation_size], keeping existing samples
## (nearest-neighbour), or create a flat one when there is none.
func fit_elevation() -> void:
	var size := elevation_size()
	if elevation == null or elevation.is_empty():
		elevation = Image.create_empty(size.x, size.y, false, Image.FORMAT_RF)
		return
	if elevation.get_format() != Image.FORMAT_RF:
		elevation.convert(Image.FORMAT_RF)
	if elevation.get_size() != size:
		elevation.resize(size.x, size.y, Image.INTERPOLATE_NEAREST)


func to_dict() -> Dictionary:
	var elev := encode_elevation(elevation)
	elev["base_m"] = base_elevation_m
	elev["contour_interval_m"] = contour_interval_m
	return {
		"id": id,
		"name": name,
		"width_m": width_m,
		"height_m": height_m,
		"elevation_resolution_m": elevation_resolution_m,
		"metadata":
		{
			"country": country,
			"map_scale": map_scale,
			"edition": edition,
			"series": series,
			"sheet": sheet,
			"latitude": latitude,
			"longitude": longitude,
			"grid_zone": grid_zone,
			"grid_square": grid_square,
			"gm_angle_mils": gm_angle_mils,
			"datum": datum,
			"ellipsoid": ellipsoid,
			"adjoining_sheets": adjoining_sheets,
		},
		"grid": {"start_x": grid_start_x, "start_y": grid_start_y},
		"elevation": elev,
		"surfaces": surfaces.map(func(s: TerrainSurface) -> Dictionary: return s.to_dict()),
		"lines": lines.map(func(l: TerrainLine) -> Dictionary: return l.to_dict()),
		"points": points.map(func(p: TerrainPoint) -> Dictionary: return p.to_dict()),
		"labels": labels.map(func(l: TerrainLabel) -> Dictionary: return l.to_dict()),
	}


## Why a terrain [param width_m] by [param height_m] metres is not allowed, or "" when it is.
static func shape_problem(width_m: int, height_m: int) -> String:
	if mini(width_m, height_m) < MIN_SIDE_M or maxi(width_m, height_m) > MAX_SIDE_M:
		return "Each side must be %d to %d m." % [MIN_SIDE_M, MAX_SIDE_M]
	var aspect := float(maxi(width_m, height_m)) / mini(width_m, height_m)
	if aspect > MAX_ASPECT + 0.0001:
		return "The long side may be at most twice the short side (now %.2f : 1)." % aspect
	return ""


static func from_dict(r: DictReader) -> TerrainData:
	var t := TerrainData.new()
	t.id = r.string("id")
	t.name = r.string("name")
	t.width_m = r.integer("width_m", t.width_m)
	t.height_m = r.integer("height_m", t.height_m)
	t.elevation_resolution_m = r.integer("elevation_resolution_m", t.elevation_resolution_m)
	var shape := shape_problem(t.width_m, t.height_m)
	if shape != "":  # kept as it is (better than losing features); Terrain Settings says the fix
		r.issues.append("%s: %d x %d m: %s" % [t.id, t.width_m, t.height_m, shape])
	var meta := r.child("metadata")
	t.country = meta.string("country", t.country)
	t.map_scale = meta.string("map_scale", t.map_scale)
	t.edition = meta.string("edition", t.edition)
	t.series = meta.string("series", t.series)
	t.sheet = meta.string("sheet")
	t.latitude = meta.number("latitude", t.latitude)
	t.longitude = meta.number("longitude", t.longitude)
	t.grid_zone = meta.string("grid_zone", t.grid_zone)
	t.grid_square = meta.string("grid_square", t.grid_square)
	t.gm_angle_mils = meta.integer("gm_angle_mils", t.gm_angle_mils)
	t.datum = meta.string("datum", t.datum)
	t.ellipsoid = meta.string("ellipsoid", t.ellipsoid)
	t.adjoining_sheets = meta.string("adjoining_sheets")
	var grid := r.child("grid")
	t.grid_start_x = grid.integer("start_x", t.grid_start_x)
	t.grid_start_y = grid.integer("start_y", t.grid_start_y)
	var elev := r.child("elevation")
	t.base_elevation_m = elev.integer("base_m")
	t.contour_interval_m = elev.integer("contour_interval_m", t.contour_interval_m)
	var w := elev.integer("width")
	var h := elev.integer("height")
	var data := elev.string("data")
	t.elevation = decode_elevation(w, h, data)
	if t.elevation == null and not data.is_empty():
		elev.issues.append("%s: data does not decode to %dx%d samples" % [t.id, w, h])
	t.fit_elevation()
	for s in r.children("surfaces"):
		t.surfaces.append(TerrainSurface.from_dict(s))
	for l in r.children("lines"):
		t.lines.append(TerrainLine.from_dict(l))
	for p in r.children("points"):
		t.points.append(TerrainPoint.from_dict(p))
	for l in r.children("labels"):
		t.labels.append(TerrainLabel.from_dict(l))
	return t


## Heightmap -> {"width", "height", "data"}: base64 of little-endian float32 samples, row by row.
static func encode_elevation(img: Image) -> Dictionary:
	if img == null or img.is_empty():
		return {"width": 0, "height": 0, "data": ""}
	var rf := img
	if img.get_format() != Image.FORMAT_RF:
		rf = img.duplicate()
		rf.convert(Image.FORMAT_RF)
	return {
		"width": rf.get_width(),
		"height": rf.get_height(),
		"data": Marshalls.raw_to_base64(rf.get_data()),
	}


## Inverse of [method encode_elevation]; null when the data is missing or the wrong size.
static func decode_elevation(width: int, height: int, data: String) -> Image:
	if width <= 0 or height <= 0 or data.is_empty():
		return null
	var bytes := Marshalls.base64_to_raw(data)
	if bytes.size() != width * height * 4:
		return null
	return Image.create_from_data(width, height, false, Image.FORMAT_RF, bytes)
