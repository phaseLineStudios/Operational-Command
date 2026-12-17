class_name ProtractorFace
extends Control
## The face printed on the table's protractor, laid out like a military triangle scale
## protractor: mils round the edge, degrees and (in red) back azimuths inside them, a cross with
## N E S W, and three triangular coordinate scales (roamers) drawn at the map sheet's own scale,
## so they measure off the sheet on the table. The roamers and two round holes are cut through
## the plastic ([method holes]). Drawn once into a texture ([ProtractorPrint]).

## Side of the plate, which the print covers edge to edge, in metres.
const PLATE_M := 0.1
## Radius of the plate's rounded corners, as a share of its side.
const CORNER := 0.04
## Lengths a roamer's legs may take, in ground metres.
const NICE_M: Array[float] = [
	25.0, 50.0, 100.0, 200.0, 250.0, 500.0, 1000.0, 2000.0, 2500.0, 5000.0, 10000.0
]
## Roamers as [right-angle corner (share of the face), longest leg on the plate in metres]:
## the big one bottom right, one top left, a small one bottom left.
const ROAMERS: Array[Array] = [
	[Vector2(0.76, 0.76), 0.034],
	[Vector2(0.38, 0.34), 0.021],
	[Vector2(0.3, 0.66), 0.012],
]
## Black ink.
const INK := Color(0.05, 0.05, 0.06)
## Red ink (back azimuths, the scale's name).
const RED := Color(0.76, 0.1, 0.17)
## The printer's typeface.
# gdlint: disable=max-line-length
const FONT := preload("res://assets/fonts/ibm_plex_sans_condensed/IBMPlexSansCondensed-Medium.ttf")
# gdlint: enable=max-line-length

## Gap between a roamer's scales and the edge of its cut, as a share of the face.
const CUT_GAP := 0.006

## The map sheet's scale: ground metres per metre of sheet.
var sheet_scale := 50000.0


## The longest of [constant NICE_M] that is at most [param paper_m] long on a sheet at
## [param scale] (the shortest if none fits).
static func nice_length(paper_m: float, scale: float) -> float:
	var best := NICE_M[0]
	for m in NICE_M:
		if m / scale <= paper_m:
			best = m
	return best


## [param ground_m] ground metres in px on a face [param face_px] wide, for a sheet at
## [param scale].
static func ground_px(ground_m: float, scale: float, face_px: float) -> float:
	return ground_m / scale / PLATE_M * face_px


## The holes cut through the plate, in px on a face [param face_px] wide for a sheet at
## [param scale]: the three roamers, the centre hole and the pin hole above it.
static func holes(scale: float, face_px: float) -> Array[PackedVector2Array]:
	var s := face_px
	var out: Array[PackedVector2Array] = []
	for r in ROAMERS:
		var share: Vector2 = r[0]
		var paper_m: float = r[1]
		var corner := share * s
		var leg := ground_px(nice_length(paper_m, scale), scale, s)
		var gap := s * CUT_GAP
		out.append(
			PackedVector2Array(
				[
					corner + Vector2(-gap, -gap),
					corner + Vector2(-leg, -gap),
					corner + Vector2(-gap, -leg)
				]
			)
		)
	var c := Vector2.ONE * s * 0.5
	out.append(_circle(c, s * 0.009))
	out.append(_circle(c + Vector2.UP * s * 0.27, s * 0.033))
	return out


## What the plate's rounded corners cut off its square, in px on a face [param face_px] wide:
## for each corner the corner square less its quarter circle.
static func corners(face_px: float) -> Array[PackedVector2Array]:
	var r := face_px * CORNER
	var out: Array[PackedVector2Array] = []
	for k in 4:
		var sx := 1.0 if k & 1 else -1.0
		var sy := 1.0 if k & 2 else -1.0
		var tip := Vector2.ONE * face_px * 0.5 + Vector2(sx, sy) * face_px * 0.5
		var centre := tip - Vector2(sx, sy) * r
		var poly := PackedVector2Array([tip + Vector2(sx, sy) * r * 0.01])  # just past the tip
		for i in 13:  # the quarter circle from one side to the other
			var t := PI * 0.5 * i / 12.0
			poly.append(centre + Vector2(sx * cos(t), sy * sin(t)) * r)
		out.append(poly)
	return out


## [param n] with thousands separated by commas ("6,100").
static func grouped(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out


func _draw() -> void:
	var s := size.x
	_mils(s)
	_degrees(s)
	_cross(s)
	for h in holes(sheet_scale, s):  # the cut edges
		draw_polyline(h + PackedVector2Array([h[0]]), INK, s * 0.0024, true)
	for r in ROAMERS:
		var corner: Vector2 = r[0]
		var paper_m: float = r[1]
		_roamer(corner * s, nice_length(paper_m, sheet_scale))
	var fs := roundi(s * 0.024)
	_text("MILITARY SCALE PROTRACTOR", Vector2(s * 0.67, s * 0.2), fs, INK)
	_text("FOR SHEETS AT 1:%s" % grouped(roundi(sheet_scale)), Vector2(s * 0.67, s * 0.24), fs, RED)
	var small := roundi(s * 0.02)
	var y := s * 0.43
	for line: String in [
		"Outer scale - Mils", "Center scale - Degrees", "Inner scale - Back azimuths"
	]:
		_text(line, Vector2(s * 0.3, y), small, INK)
		y += small * 1.35


# The mil scale: ticks every 20 mils round the edge, long every 100, numbered every 200, along
# rays from the centre to the outer border.
func _mils(s: float) -> void:
	var c := Vector2.ONE * s * 0.5
	var edge := 0.0  # from the plate's edge
	var inner := s * 0.085
	draw_rect(Rect2(Vector2.ONE * inner, Vector2.ONE * (s - 2.0 * inner)), INK, false, s * 0.0035)
	var fs := roundi(s * 0.024)
	for m in range(0, 6400, 20):
		var dir := Vector2.UP.rotated(m / 6400.0 * TAU)
		var out := c + dir * _to_square(dir, s * 0.5 - edge)
		var long := m % 100 == 0
		var tick := s * (0.025 if long else 0.014)
		draw_line(out, out - dir * tick, INK, s * (0.003 if long else 0.002), true)
		if m % 200 == 0:
			var at := c + dir * _to_square(dir, s * 0.5 - s * 0.06)
			_along_edge(str(m), at, dir, fs, INK)


# The degree scale inside the mils: a tick every degree (long every 5), the degree in black
# and its back azimuth in red under it every 5.
func _degrees(s: float) -> void:
	var c := Vector2.ONE * s * 0.5
	var inner := s * 0.085
	var fs := roundi(s * 0.017)
	for d in 360:
		var dir := Vector2.UP.rotated(deg_to_rad(d))
		var at := c + dir * _to_square(dir, s * 0.5 - inner)
		var long := d % 5 == 0
		draw_line(at, at - dir * s * (0.012 if long else 0.006), INK, s * 0.0018, true)
		if long:
			var row := c + dir * _to_square(dir, s * 0.5 - inner - s * 0.025)
			_along_edge(str(d), row, dir, fs, INK)
			row = c + dir * _to_square(dir, s * 0.5 - inner - s * 0.045)
			_along_edge(str((d + 180) % 360), row, dir, fs, RED)


# The cross through the centre with N E S W at its ends.
func _cross(s: float) -> void:
	var c := Vector2.ONE * s * 0.5
	var reach := s * 0.5 - s * 0.17
	var w := s * 0.0024
	draw_line(c + Vector2.UP * reach, c + Vector2.DOWN * reach, INK, w, true)
	draw_line(c + Vector2.LEFT * reach, c + Vector2.RIGHT * reach, INK, w, true)
	var fs := roundi(s * 0.034)
	for p: Array in [
		["N", Vector2.UP], ["E", Vector2.RIGHT], ["S", Vector2.DOWN], ["W", Vector2.LEFT]
	]:
		var letter: String = p[0]
		var dir: Vector2 = p[1]
		_text(letter, c + dir * (reach + s * 0.02) + Vector2(0, fs * 0.35), fs, INK)


# A roamer: a triangle cut out of the plastic, its right angle at [param corner] (px), legs of
# [param ground_m] running left and up, scaled along both legs from 0 at the corner.
func _roamer(corner: Vector2, ground_m: float) -> void:
	var s := size.x
	var leg := ground_px(ground_m, sheet_scale, s)
	var w := s * 0.002
	draw_line(corner, corner + Vector2.LEFT * leg, INK, w, true)
	draw_line(corner, corner + Vector2.UP * leg, INK, w, true)
	# ticks between the numbered ones: as many of 5, 2 or 1 as stay apart
	var per := 5 if leg / 50.0 >= s * 0.004 else 2 if leg / 20.0 >= s * 0.004 else 1
	var minor := per * 10
	var fs := roundi(clampf(leg * 0.075, s * 0.011, s * 0.018))
	var every := 1 if leg / 10.0 >= fs * 1.4 else 2  # number every other one when crowded
	for k in minor + 1:
		var major := k % per == 0
		var t := s * (0.012 if major else 0.006)
		var x := corner + Vector2.LEFT * leg * k / minor
		var y := corner + Vector2.UP * leg * k / minor
		draw_line(x, x + Vector2.DOWN * t, INK, w, true)
		draw_line(y, y + Vector2.RIGHT * t, INK, w, true)
		var n := roundi(float(k) / per)
		if major and (n % every == 0 or n == 10):
			var label := grouped(roundi(ground_m)) if n == 10 else str(n)
			_text(label, x + Vector2(0, t + fs * 1.05), fs, INK)
			_text(label, y + Vector2(t + fs * 0.4 + _width(label, fs) * 0.5, fs * 0.35), fs, INK)
	# the scale's name: 1 over the sheet's scale, in metres
	var at := corner + Vector2(-leg * 0.75, -leg * 0.55)  # above the cut's long side
	var name_fs := roundi(fs * 1.05)
	_text("1", at, name_fs, INK)
	var bar := _width(grouped(roundi(sheet_scale)), name_fs) * 0.6
	draw_line(at + Vector2(-bar, name_fs * 0.3), at + Vector2(bar, name_fs * 0.3), INK, w, true)
	_text(grouped(roundi(sheet_scale)), at + Vector2(0, name_fs * 1.25), name_fs, INK)
	_text("METERS", at + Vector2(0, name_fs * 2.4), name_fs, INK)


# A circle of [param r] round [param c] as a polygon.
static func _circle(c: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 48:
		out.append(c + Vector2.RIGHT.rotated(TAU * i / 48.0) * r)
	return out


# Distance from the face's centre along [param dir] to a square [param half] from it.
static func _to_square(dir: Vector2, half: float) -> float:
	return half / maxf(absf(dir.x), absf(dir.y))


# [param text] centred on [param at], turned to read along the face's edge it is near: upright
# along the top and bottom, sideways down the sides.
func _along_edge(text: String, at: Vector2, dir: Vector2, fs: int, color: Color) -> void:
	var turn := 0.0
	if absf(dir.x) > absf(dir.y) + 0.001:
		turn = PI * 0.5 if dir.x > 0.0 else -PI * 0.5
	draw_set_transform(at, turn)
	_text(text, Vector2(0, fs * 0.35), fs, color)
	draw_set_transform(Vector2.ZERO)


# [param text] centred on x [param at].x with its baseline at [param at].y.
func _text(text: String, at: Vector2, fs: int, color: Color) -> void:
	var w := _width(text, fs)
	draw_string(FONT, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


func _width(text: String, fs: int) -> float:
	return FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
