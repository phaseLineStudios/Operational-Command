class_name DeclinationDiagram
extends MarginPart
## The declination diagram: true north (star), grid north (GN) and magnetic north (MN, half
## arrow) at the centre of the sheet, with the grid convergence and the grid-magnetic (G-M)
## angle in mils and degrees. Like the real one, its angles are not to scale.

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
	var top := heading_size() * 1.2
	var foot := Vector2(size.x * 0.5, size.y - 5.4 * fs * 1.3)
	var length := foot.y - top - fs * 1.5
	_prong(foot, 0.0, length, "GN")
	_prong(foot, tn_drawn, length * 0.92, "")
	_star(foot + Vector2.UP.rotated(deg_to_rad(tn_drawn)) * length * 0.92, fs * 0.45)
	_prong(foot, mn_drawn, length * 0.85, "MN")
	_half_arrow(foot, mn_drawn, length * 0.85, fs * 0.9)
	var y := foot.y + fs * 1.6
	for line: String in [
		"UTM GRID AND 1983 MAGNETIC NORTH",
		"DECLINATION AT CENTER OF SHEET",
		"GRID CONVERGENCE " + angle_text(-grid_tn),
		"G-M ANGLE " + angle_text(gm),
	]:
		_text(line, Vector2(size.x * 0.5, y), fs, 0.5)
		y = _next(y, fs)


# [param a] degrees pushed at least [constant MIN_DRAWN_DEG] away from [param from].
func _spread(a: float, from: float) -> float:
	if a == from:
		return a
	return from + signf(a - from) * maxf(absf(a - from), MIN_DRAWN_DEG)


func _prong(foot: Vector2, deg: float, length: float, label: String) -> void:
	var tip := foot + Vector2.UP.rotated(deg_to_rad(deg)) * length
	draw_line(foot, tip, INK, 1.2, true)
	if label != "":
		_text(label, tip + Vector2(0.0, -small_size() * 0.4), small_size(), 0.5, true)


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
