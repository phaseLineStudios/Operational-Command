class_name TerrainImport
extends RefCounted
## One real-world area to turn into a terrain: where it is, and [method build] from the downloads
## (Terrarium elevation tiles from AWS Terrain Tiles, OpenStreetMap features from Overpass).
## Pure: [TerrainFetch] downloads. Places on Earth are Vector2(longitude, latitude) in degrees;
## map metres run east (x) and south (y) from the top-left corner, flat over the area.

## Zoom of the elevation tiles read for heights (about 12 m a pixel in central Europe).
const HEIGHT_ZOOM := 13
## Side of an elevation tile, in pixels.
const TILE_PX := 256
## Metres per degree on the sphere the tiles use.
const M_PER_DEG := 6378137.0 * PI / 180.0
## Contour intervals offered, smallest first; the first giving at most this many lines wins.
const CONTOURS: Array[int] = [10, 20, 50, 100]
const MAX_CONTOURS := 40

## Centre of the area.
var centre: Vector2
## Size of the area in metres.
var size_m: Vector2i
## Top-left corner of the area.
var corner: Vector2
## Metres per degree of longitude and latitude at the centre.
var per_deg: Vector2


func _init(p_centre: Vector2, p_size_m: Vector2i) -> void:
	centre = p_centre
	size_m = p_size_m
	per_deg = Vector2(M_PER_DEG * cos(deg_to_rad(centre.y)), M_PER_DEG)
	corner = centre + Vector2(-size_m.x / per_deg.x, size_m.y / per_deg.y) * 0.5


## Map metres of [param geo].
func to_map(geo: Vector2) -> Vector2:
	return Vector2((geo.x - corner.x) * per_deg.x, (corner.y - geo.y) * per_deg.y)


## Map metres of [param lon], [param lat]: as [method to_map], without rounding the degrees to
## a [Vector2]'s single precision first (that is half a metre).
func lonlat_to_map(lon: float, lat: float) -> Vector2:
	return Vector2((lon - corner.x) * per_deg.x, (corner.y - lat) * per_deg.y)


## The place at map metres [param map_m].
func to_geo(map_m: Vector2) -> Vector2:
	return corner + Vector2(map_m.x / per_deg.x, -map_m.y / per_deg.y)


## The elevation tiles (x, y at [constant HEIGHT_ZOOM]) covering the area.
func height_tiles() -> Array[Vector2i]:
	var a := Vector2i(tile_at(corner, HEIGHT_ZOOM).floor())
	var b := Vector2i(tile_at(to_geo(Vector2(size_m)), HEIGHT_ZOOM).floor())
	var out: Array[Vector2i] = []
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			out.append(Vector2i(x, y))
	return out


## Address of an elevation tile.
static func tile_url(z: int, x: int, y: int) -> String:
	return "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/%d/%d/%d.png" % [z, x, y]


## Fractional Web Mercator tile position of [param geo] at zoom [param z].
static func tile_at(geo: Vector2, z: int) -> Vector2:
	var n := float(1 << z)
	var lat := deg_to_rad(clampf(geo.y, -85.05, 85.05))
	return Vector2(
		(geo.x + 180.0) / 360.0 * n, (1.0 - log(tan(lat) + 1.0 / cos(lat)) / PI) * 0.5 * n
	)


## The place at fractional tile position [param tile], zoom [param z].
static func geo_at(tile: Vector2, z: int) -> Vector2:
	var n := float(1 << z)
	var lat := rad_to_deg(atan(sinh(PI * (1.0 - 2.0 * tile.y / n))))
	return Vector2(tile.x / n * 360.0 - 180.0, lat)


## The terrain: heights from [param tiles] (tile position -> Terrarium PNG image at
## [constant HEIGHT_ZOOM]) and features from [param osm] (Overpass JSON).
func build(
	name: String, tiles: Dictionary[Vector2i, Image], osm: Dictionary, cover: Image = null
) -> TerrainData:
	var data := TerrainData.new()
	data.name = name
	data.width_m = size_m.x
	data.height_m = size_m.y
	data.base_elevation_m = 0
	data.latitude = corner.y
	data.longitude = corner.x
	data.country = ""
	data.datum = "WORLD GEODETIC SYSTEM 1984"
	data.ellipsoid = "WGS 84"
	data.gm_angle_mils = 0
	var grid := utm(corner)
	data.grid_zone = grid["zone"]
	data.grid_square = grid["square"]
	var easting: float = grid["easting"]
	var northing: float = grid["northing"]
	data.grid_start_x = posmod(floori(easting / 100.0), 1000)
	data.grid_start_y = posmod(floori(northing / 100.0), 1000)
	_heights(data, tiles)
	if cover:
		var outlines := LandCover.surfaces(cover, Vector2(size_m))
		for brush in outlines:
			for poly: PackedVector2Array in outlines[brush]:
				var s := TerrainSurface.new()
				s.id = data.surfaces.size() + 1
				s.brush_id = brush
				s.points = poly
				data.surfaces.append(s)
	OsmFeatures.add_to(data, osm, self)
	return data


## Fill [member TerrainData.elevation] from the tiles (nearest pixel; 0 m where one is missing)
## and pick a contour interval for the relief.
func _heights(data: TerrainData, tiles: Dictionary[Vector2i, Image]) -> void:
	var bytes: Dictionary[Vector2i, PackedByteArray] = {}
	for key in tiles:
		var img := tiles[key].duplicate() as Image
		img.convert(Image.FORMAT_RGB8)
		bytes[key] = img.get_data()
	var size := data.elevation_size()
	var res := float(data.elevation_resolution_m)
	# longitude is linear in tile x and each row has one latitude: work them out once
	var cols := PackedFloat32Array()
	for x in size.x:
		cols.append(tile_at(to_geo(Vector2(x * res, 0.0)), HEIGHT_ZOOM).x)
	var rows := PackedFloat32Array()
	for y in size.y:
		rows.append(tile_at(to_geo(Vector2(0.0, y * res)), HEIGHT_ZOOM).y)
	var heights := PackedFloat32Array()
	heights.resize(size.x * size.y)
	var low := INF
	var high := -INF
	for y in size.y:
		var ty := floori(rows[y])
		var py := clampi(floori((rows[y] - ty) * TILE_PX), 0, TILE_PX - 1)
		for x in size.x:
			var tx := floori(cols[x])
			var tile: PackedByteArray = bytes.get(Vector2i(tx, ty), PackedByteArray())
			if tile.is_empty():
				continue
			var i := (py * TILE_PX + clampi(floori((cols[x] - tx) * TILE_PX), 0, TILE_PX - 1)) * 3
			var h := tile[i] * 256.0 + tile[i + 1] + tile[i + 2] / 256.0 - 32768.0
			heights[y * size.x + x] = h
			low = minf(low, h)
			high = maxf(high, h)
	data.elevation = Image.create_from_data(
		size.x, size.y, false, Image.FORMAT_RF, heights.to_byte_array()
	)
	for interval in CONTOURS:
		data.contour_interval_m = interval
		if (high - low) / interval <= MAX_CONTOURS:
			break


## UTM grid of [param geo] on WGS 84: "zone" (e.g. "32U"), "square" (100 km square letters),
## "easting" and "northing" in metres.
static func utm(geo: Vector2) -> Dictionary:
	const A := 6378137.0
	const F := 1.0 / 298.257223563
	const K0 := 0.9996
	var e2 := F * (2.0 - F)
	var ep2 := e2 / (1.0 - e2)
	var zone := floori((geo.x + 180.0) / 6.0) + 1
	var lat := deg_to_rad(geo.y)
	var n := A / sqrt(1.0 - e2 * sin(lat) ** 2)
	var t := tan(lat) ** 2
	var c := ep2 * cos(lat) ** 2
	var a := cos(lat) * deg_to_rad(geo.x - ((zone - 1) * 6 - 180 + 3))
	var m := (
		A
		* (
			(1.0 - e2 / 4.0 - 3.0 * e2 ** 2 / 64.0 - 5.0 * e2 ** 3 / 256.0) * lat
			- (3.0 * e2 / 8.0 + 3.0 * e2 ** 2 / 32.0 + 45.0 * e2 ** 3 / 1024.0) * sin(2.0 * lat)
			+ (15.0 * e2 ** 2 / 256.0 + 45.0 * e2 ** 3 / 1024.0) * sin(4.0 * lat)
			- (35.0 * e2 ** 3 / 3072.0) * sin(6.0 * lat)
		)
	)
	var easting := (
		(
			K0
			* n
			* (
				a
				+ (1 - t + c) * a ** 3 / 6
				+ (5 - 18 * t + t * t + 72 * c - 58 * ep2) * a ** 5 / 120
			)
		)
		+ 500000.0
	)
	var northing := (
		K0
		* (
			m
			+ (
				n
				* tan(lat)
				* (
					a * a / 2
					+ (5 - t + 9 * c + 4 * c * c) * a ** 4 / 24
					+ (61 - 58 * t + t * t + 600 * c - 330 * ep2) * a ** 6 / 720
				)
			)
		)
	)
	if geo.y < 0.0:
		northing += 10000000.0
	var band := "CDEFGHJKLMNPQRSTUVWXX"[clampi(floori((geo.y + 80.0) / 8.0), 0, 20)]
	var columns: String = ["STUVWXYZ", "ABCDEFGH", "JKLMNPQR"][zone % 3]
	var rows := "ABCDEFGHJKLMNPQRSTUV"
	var square := (
		columns[clampi(floori(easting / 100000.0) - 1, 0, 7)]
		+ rows[posmod(floori(northing / 100000.0) + (5 if zone % 2 == 0 else 0), 20)]
	)
	return {
		"zone": "%d%s" % [zone, band], "square": square, "easting": easting, "northing": northing
	}
