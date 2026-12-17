class_name GridReferenceBox
extends MarginPart
## How to give a grid reference on this sheet, in two panels as on the reference sheet: a sample
## 100 m square with the 100,000 m square identification and grid zone, and the steps worked on
## the sample point (in the sheet's middle square), with the prefixes for reporting further out.


func _draw() -> void:
	if model == null:
		return
	var t := model.data
	var fs := small_size()
	var small := roundi(fs * 0.9)
	var split := size.x * 0.4
	draw_rect(Rect2(Vector2.ZERO, size), INK, false, 1.0)
	draw_line(Vector2(split, 0), Vector2(split, size.y), INK, 1.0)
	draw_line(Vector2(split + 2.5, 0), Vector2(split + 2.5, size.y), INK, 1.0)
	var mid := (model.size_m() * 0.5 / MapGrid.SQUARE_M).floor()
	var east := "%03d" % posmod(t.grid_start_x + int(mid.x), 1000)
	var north := "%03d" % posmod(t.grid_start_y + int(mid.y), 1000)
	var east2 := "%03d" % posmod(t.grid_start_x + int(mid.x) + 1, 1000)
	var north2 := "%03d" % posmod(t.grid_start_y + int(mid.y) + 1, 1000)
	# left: the sample square, the square identification, the grid zone
	var pad := fs * 0.5
	var lw := split - pad * 2.0
	var y := pad + fs
	var cap := roundi(fs * 0.75)
	var center := HORIZONTAL_ALIGNMENT_CENTER
	y = _paragraph("SAMPLE 100 METRE GRID SQUARE", Vector2(pad, y), lw, cap, INK, center)
	var side := minf(lw * 0.5, size.y * 0.26)
	var sq := Rect2(Vector2((split - side) * 0.5, y + fs * 0.6), Vector2.ONE * side)
	draw_rect(sq, INK, false, 1.0)
	for corner: Array in [[sq.position, east, north], [sq.end, east2, north2]]:
		var at: Vector2 = corner[0]
		var e: String = corner[1]
		var n: String = corner[2]
		draw_line(at - Vector2(fs * 0.5, 0), at + Vector2(fs * 0.5, 0), INK, 0.8)
		draw_line(at - Vector2(0, fs * 0.5), at + Vector2(0, fs * 0.5), INK, 0.8)
		_text(n, Vector2(sq.end.x + fs * 0.6, at.y + fs * 0.35), small)
		_text(e, Vector2(at.x, sq.end.y + fs * 1.3), small, 0.5)
	var point := sq.position + sq.size * Vector2(0.3, 0.3)
	_text("x", point + Vector2(0, fs * 0.3), small, 0.5)
	_paragraph("Sample point", point + Vector2(fs * 0.4, fs * 1.0), sq.end.x - point.x - fs, cap)
	y = sq.end.y + fs * 2.6
	for pair: Array in [
		["100,000 M. SQUARE IDENTIFICATION", t.grid_square], ["GRID ZONE DESIGNATION", t.grid_zone]
	]:
		var caption: String = pair[0]
		var value: String = pair[1]
		draw_line(Vector2(pad, y - fs * 1.1), Vector2(split - pad, y - fs * 1.1), INK, 0.8)
		var below := _paragraph(caption, Vector2(pad, y), lw, cap, INK, center)
		_text(value, Vector2(split * 0.5, below + fs * 0.4), fs, 0.5)
		y = below + fs * 2.6
	# right: the steps
	var x := split + pad * 2.0
	var rw := size.x - x - pad
	y = pad + fs
	_text("100 METRE REFERENCE", Vector2(x + rw * 0.5, y), small, 0.5)
	y += fs * 1.3
	var steps: Array[String] = [
		"1. Read the figures labelling the VERTICAL grid line left of the point: " + east,
		"2. Read the figures labelling the HORIZONTAL grid line above the point: " + north,
	]
	for step in steps:
		y = _paragraph(step, Vector2(x, y), rw, small) + fs * 0.3
	_text("Example: %s%s" % [east, north], Vector2(x + rw * 0.5, y + fs * 0.2), small, 0.5)
	y += fs * 1.6
	for block: Array in [
		[
			(
				"WHEN REPORTING ACROSS A 100,000 METRE LINE, PREFIX THE 100,000 METRE SQUARE"
				+ " IDENTIFICATION IN WHICH THE POINT LIES."
			),
			t.grid_square,
		],
		[
			(
				"WHEN REPORTING OUTSIDE THE GRID ZONE DESIGNATION AREA, PREFIX THE GRID ZONE"
				+ " DESIGNATION."
			),
			t.grid_zone + t.grid_square,
		],
	]:
		var text: String = block[0]
		var prefix: String = block[1]
		draw_line(Vector2(split + 4.0, y - fs * 1.0), Vector2(size.x - pad, y - fs * 1.0), INK, 0.8)
		y = _paragraph(text, Vector2(x, y), rw, roundi(fs * 0.8)) + fs * 0.2
		_text("Example: %s%s%s" % [prefix, east, north], Vector2(x + rw * 0.5, y), small, 0.5)
		y += fs * 1.8
