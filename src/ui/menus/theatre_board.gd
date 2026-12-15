class_name TheatreBoard
extends Control
## The main menu's big board: a radar sweep over its parent [TextureRect]'s Central Europe map,
## with NATO and Warsaw Pact formations drifting on short tracks; a blip lights up as the sweep
## passes and fades after.

## The map picture's Web Mercator window: px = lon * SCALE + OFFSET.x, py = OFFSET.y - y * SCALE
## (y = Mercator degrees); made with the picture (main_menu_map_crt.png).
const SCALE := 46.3353
const OFFSET := Vector2(56.175, 3179.4113)
## Formations: name, side (true: Warsaw Pact), waypoints (lon, lat), seconds out and back.
const TRACKS: Array[Dictionary] = [
	{
		"name": "8 GDA",
		"east": true,
		"path": [Vector2(11.33, 50.98), Vector2(10.32, 50.98)],
		"period": 160.0
	},
	{
		"name": "1 GTA",
		"east": true,
		"path": [Vector2(13.74, 51.05), Vector2(12.37, 51.34)],
		"period": 200.0
	},
	{
		"name": "3 SA",
		"east": true,
		"path": [Vector2(11.63, 52.13), Vector2(11.08, 52.25)],
		"period": 140.0
	},
	{
		"name": "2 GTA",
		"east": true,
		"path": [Vector2(13.15, 53.18), Vector2(11.40, 53.63)],
		"period": 220.0
	},
	{
		"name": "20 GA",
		"east": true,
		"path": [Vector2(13.82, 52.83), Vector2(13.30, 52.66)],
		"period": 120.0
	},
	{
		"name": "CS 1 A",
		"east": true,
		"path": [Vector2(14.00, 49.69), Vector2(12.90, 49.75)],
		"period": 180.0
	},
	{
		"name": "I GE CORPS",
		"east": false,
		"path": [Vector2(9.73, 52.37), Vector2(10.56, 52.96)],
		"period": 170.0
	},
	{
		"name": "I BR CORPS",
		"east": false,
		"path": [Vector2(8.53, 52.02), Vector2(10.30, 52.27)],
		"period": 210.0
	},
	{
		"name": "V CORPS",
		"east": false,
		"path": [Vector2(8.68, 50.11), Vector2(9.55, 50.50)],
		"period": 190.0
	},
	{
		"name": "11 ACR",
		"east": false,
		"path": [Vector2(9.68, 50.55), Vector2(9.98, 50.78)],
		"period": 90.0
	},
	{
		"name": "VII CORPS",
		"east": false,
		"path": [Vector2(9.18, 48.78), Vector2(11.08, 49.45)],
		"period": 240.0
	},
	{
		"name": "2 ACR",
		"east": false,
		"path": [Vector2(11.08, 49.45), Vector2(11.92, 50.25)],
		"period": 150.0
	},
]

## Seconds per turn of the sweep.
@export var sweep_period := 6.0
@export var friendly_color := Color(0.8, 0.92, 1.0)
## Lighter than the map's red, so hostile contacts stand out on Warsaw Pact ground.
@export var hostile_color := Color(1.0, 0.45, 0.38)
@export var backing_color := Color(0.011, 0.014, 0.02, 0.85)

var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_font = get_theme_font(&"font", &"Label")


func _process(_delta: float) -> void:
	queue_redraw()


## Picture pixel of [param lonlat] (degrees) on the board's map.
static func project(lonlat: Vector2) -> Vector2:
	var y := rad_to_deg(log(tan(PI / 4.0 + deg_to_rad(lonlat.y) / 2.0)))
	return Vector2(lonlat.x * SCALE + OFFSET.x, OFFSET.y - y * SCALE)


## Where formation [param track] is (lon, lat) at [param t] seconds: there and back along its
## waypoints, easing at the ends.
static func position_at(track: Dictionary, t: float) -> Vector2:
	var path: Array = track["path"]
	var period: float = track["period"]
	var phase := fmod(t, period) / period
	var f := 0.5 - 0.5 * cos(phase * TAU)  # 0 -> 1 -> 0
	var legs := path.size() - 1
	var at := f * legs
	var i := mini(int(at), legs - 1)
	var a: Vector2 = path[i]
	var b: Vector2 = path[i + 1]
	return a.lerp(b, at - i)


## A grid reference for [param lonlat] that ticks over as a formation moves.
static func grid_text(lonlat: Vector2) -> String:
	return "32U %03d %03d" % [int(lonlat.x * 1000.0) % 1000, int(lonlat.y * 1000.0) % 1000]


func _draw() -> void:
	var map := get_parent() as TextureRect
	if map == null or map.texture == null:
		return
	var tex := map.texture.get_size()
	var scale := minf(map.size.x / tex.x, map.size.y / tex.y)
	var centre := MapBlip.point_in(map, tex * 0.5)
	var reach := tex.length() * 0.5 * scale
	var now := Time.get_ticks_msec() / 1000.0
	var sweep := fmod(now / sweep_period, 1.0) * TAU
	_draw_sweep(centre, reach, sweep)
	for track in TRACKS:
		var lonlat := position_at(track, now)
		var p := MapBlip.point_in(map, project(lonlat))
		var angle := fposmod((p - centre).angle(), TAU)
		var since := fposmod(sweep - angle, TAU) / TAU  # 0: just swept
		var glow := 0.55 + 0.45 * exp(-since * 4.0)
		_draw_contact(p, track, lonlat, glow)


func _draw_sweep(centre: Vector2, reach: float, sweep: float) -> void:
	# a wedge behind the beam, fading as it trails: one fan, brightest at the beam
	var steps := 24
	var pts := PackedVector2Array([centre])
	var cols := PackedColorArray([Color(friendly_color, 0.0)])
	for i in steps + 1:
		pts.append(centre + Vector2.from_angle(sweep - i * 0.6 / steps) * reach)
		cols.append(Color(friendly_color, 0.22 * (1.0 - float(i) / steps)))
	draw_polygon(pts, cols)
	var col := Color(friendly_color, 0.5)
	draw_line(centre, centre + Vector2.from_angle(sweep) * reach, col, 1.5, true)
	for r: float in [0.25, 0.5, 0.75]:
		draw_arc(centre, reach * r, 0.0, TAU, 96, Color(friendly_color, 0.06), 1.0, true)


func _draw_contact(p: Vector2, track: Dictionary, lonlat: Vector2, glow: float) -> void:
	var east: bool = track["east"]
	var col := Color(hostile_color if east else friendly_color, glow)
	var name := str(track["name"])
	var grid := grid_text(lonlat)
	# a dark plate under symbol and label, so contacts read over the red bloc and its lines
	if _font != null:
		var w := maxf(_font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x, 60.0)
		draw_rect(Rect2(p + Vector2(-11, -11), Vector2(w + 28, 26)), backing_color)
	if east:  # hostile: a diamond
		var pts := PackedVector2Array(
			[p + Vector2(0, -8), p + Vector2(8, 0), p + Vector2(0, 8), p + Vector2(-8, 0)]
		)
		draw_colored_polygon(pts, Color(col, glow * 0.25))
		pts.append(pts[0])
		draw_polyline(pts, col, 2.0, true)
	else:  # friendly: a rectangle
		draw_rect(Rect2(p - Vector2(8, 5), Vector2(16, 10)), Color(col, glow * 0.2))
		draw_rect(Rect2(p - Vector2(8, 5), Vector2(16, 10)), col, false, 2.0)
	draw_circle(p, 2.0, col)
	if _font == null:
		return
	draw_string(_font, p + Vector2(13, -1), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)
	draw_string(
		_font, p + Vector2(13, 11), grid, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(col, glow * 0.7)
	)
