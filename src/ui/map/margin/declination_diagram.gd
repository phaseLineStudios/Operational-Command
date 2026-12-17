class_name DeclinationDiagram
extends MarginPart
## The declination diagram: tall prongs for grid north (GN), magnetic north (half arrow) and true
## north (star), labelled along their length, with notes beside them: the grid convergence and
## the grid-magnetic (G-M) angle in mils and degrees, and how to convert azimuths. Like the
## real one, its angles are not to scale.

## NATO mils in a full circle.
const MILS := 6400.0
## Smallest angle drawn between two prongs, so they stay apart.
const MIN_DRAWN_DEG := 8.0
## Metres in one degree of latitude.
const M_PER_DEG := 111320.0


## Grid convergence at the sheet's centre in degrees: how far grid north lies east of true north
## (0 when [member TerrainData.grid_zone] names no UTM zone).
static func convergence_deg(t: TerrainData) -> float:
	var digits := ""
	for ch in t.grid_zone:
		if ch < "0" or ch > "9":
			break
		digits += ch
	var zone := digits.to_int()
	if zone < 1 or zone > 60:
		return 0.0
	var lat := t.latitude - t.height_m * 0.5 / M_PER_DEG
	var lon := t.longitude + t.width_m * 0.5 / (M_PER_DEG * cos(deg_to_rad(t.latitude)))
	var from_meridian := deg_to_rad(lon - (6.0 * zone - 183.0))
	return rad_to_deg(atan(tan(from_meridian) * sin(deg_to_rad(lat))))


## [param degrees] as "12 MILS (0.7°) EAST".
static func angle_text(degrees: float) -> String:
	var mils := roundi(absf(degrees) * MILS / 360.0)
	var side := "EAST" if degrees > 0.0 else "WEST" if degrees < 0.0 else ""
	return ("%d MILS (%.1f°) %s" % [mils, absf(degrees), side]).strip_edges()


func _draw() -> void:
	if model == null:
		return
	var t := model.data
	var grid_tn := -convergence_deg(t)  # true north, seen from grid north
	var gm := t.gm_angle_mils * 360.0 / MILS
	var tn_drawn := _spread(grid_tn, 0.0)
	var mn_drawn := _spread(gm, 0.0)
	if signf(tn_drawn) == signf(mn_drawn) and absf(mn_drawn - tn_drawn) < MIN_DRAWN_DEG:
		mn_drawn = tn_drawn + MIN_DRAWN_DEG * (signf(gm) if gm != 0.0 else 1.0)
	var fs := small_size()
	# tall prongs from a foot near the bottom, kept in the left of the column; notes to their right
	var foot := Vector2(size.x * 0.22, size.y * 0.98)
	var length := size.y * 0.9
	var lean := maxf(absf(tn_drawn), absf(mn_drawn))
	var fit := rad_to_deg(asin(clampf(size.x * 0.18 / length, 0.0, 1.0)))
	if lean > fit:
		tn_drawn *= fit / lean
		mn_drawn *= fit / lean
	for prong: Array in [  # labels at different heights, so they never meet
		[0.0, length, "GRID NORTH", "GN", 0.85],
		[mn_drawn, length * 0.8, "MAGNETIC NORTH", "", 0.5],
		[tn_drawn, length * 0.66, "TRUE NORTH", "", 0.3],
	]:
		var deg: float = prong[0]
		var reach: float = prong[1]
		var name: String = prong[2]
		var tip: String = prong[3]
		var label_at: float = prong[4]
		var up := Vector2.UP.rotated(deg_to_rad(deg))
		draw_line(foot, foot + up * reach, INK, 1.0, true)
		_along(name, foot + up * length * label_at, deg, fs)
		if tip != "":
			_text(tip, foot + up * reach + Vector2(0, -fs * 0.4), fs, 0.5, true)
	_star(foot + Vector2.UP.rotated(deg_to_rad(tn_drawn)) * length * 0.66, fs * 0.5)
	_half_arrow(foot, mn_drawn, length * 0.8, fs * 1.4)
	var x := size.x * 0.48
	var y := size.y * 0.06
	var w := size.x - x
	var notes: PackedStringArray = [
		"UTM GRID AND 1983 MAGNETIC NORTH DECLINATION AT CENTER OF SHEET",
		"GRID CONVERGENCE " + angle_text(-grid_tn),
		"G-M ANGLE " + angle_text(gm),
		(
			"TO CONVERT A MAGNETIC AZIMUTH TO A GRID AZIMUTH %s G-M ANGLE"
			% ("ADD" if gm > 0.0 else "SUBTRACT")
		),
		(
			"TO CONVERT A GRID AZIMUTH TO A MAGNETIC AZIMUTH %s G-M ANGLE"
			% ("SUBTRACT" if gm > 0.0 else "ADD")
		),
		"USE DIAGRAM ONLY TO OBTAIN NUMERICAL VALUES",
	]
	for note in notes:
		y = _paragraph(note, Vector2(x, y), w, roundi(fs * 0.85)) + fs * 0.9


# [param text] written up along a prong at [param deg], centred on [param mid].
func _along(text: String, mid: Vector2, deg: float, fs: int) -> void:
	var side := Vector2.RIGHT.rotated(deg_to_rad(deg)) * fs * 0.35
	draw_set_transform(mid - side, deg_to_rad(deg) - PI * 0.5)
	_text(text, Vector2.ZERO, fs, 0.5)
	draw_set_transform(Vector2.ZERO)


# [param a] degrees pushed at least [constant MIN_DRAWN_DEG] away from [param from].
func _spread(a: float, from: float) -> float:
	if a == from:
		return a
	return from + signf(a - from) * maxf(absf(a - from), MIN_DRAWN_DEG)


func _star(at: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var rr := r if i % 2 == 0 else r * 0.42
		pts.append(at + Vector2.UP.rotated(TAU * i / 10.0) * rr)
	draw_colored_polygon(pts, INK)


# The half arrowhead on the east side of the magnetic prong.
func _half_arrow(foot: Vector2, deg: float, length: float, head: float) -> void:
	var up := Vector2.UP.rotated(deg_to_rad(deg))
	var tip := foot + up * length
	var back := tip - up * head
	draw_colored_polygon(
		PackedVector2Array([tip, back, back + up.orthogonal() * -head * 0.35]), INK
	)
