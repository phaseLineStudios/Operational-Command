class_name GridReferenceBox
extends MarginPart
## How to give a grid reference on this sheet, worked on a sample point in the sheet's middle
## square, with the grid zone and 100,000 m square identification.


func _draw() -> void:
	if model == null:
		return
	var t := model.data
	var fs := small_size()
	draw_rect(Rect2(Vector2.ZERO, size), INK, false, 1.2)
	var pad := fs * 0.6
	var y := pad + fs
	_text("GRID REFERENCE", Vector2(size.x * 0.5, y), text_size, 0.5, true)
	y = _next(y, text_size)
	var ids := "GRID ZONE %s    100,000 M. SQUARE %s" % [t.grid_zone, t.grid_square]
	_text(ids, Vector2(size.x * 0.5, y), fs, 0.5)
	y = _next(y, fs) + fs * 0.4
	draw_line(Vector2(pad, y - fs), Vector2(size.x - pad, y - fs), INK, 0.8)
	var mid := (model.size_m() * 0.5 / MapGrid.SQUARE_M).floor()
	var east := "%03d" % posmod(t.grid_start_x + int(mid.x), 1000)
	var north := "%03d" % posmod(t.grid_start_y + int(mid.y), 1000)
	var sample := minf(size.x * 0.3, size.y - y - pad)
	_sample(Rect2(pad, y + fs * 0.4, sample, sample - fs), east, north)
	var tx := pad * 2.0 + sample
	var width := size.x - tx - pad
	var steps := [
		"TO GIVE A REFERENCE ON THIS SHEET TO THE NEAREST 100 METRES:",
		(
			"1. Find the first VERTICAL grid line LEFT of the point and read the figures labelling it"
			+ " in the top or bottom margin: "
			+ east
		),
		(
			"2. Find the first HORIZONTAL grid line ABOVE the point and read the figures labelling it"
			+ " in the left or right margin: "
			+ north
		),
		"SAMPLE REFERENCE: %s %s" % [east, north],
		"For 10 metres, add the tenths of a square east and down from the lines to each half.",
		"Beyond this 100,000 m. square, prefix %s." % t.grid_square,
	]
	for s: String in steps:
		y = _paragraph(s, Vector2(tx, y), width, fs) + fs * 0.2


# The sample square: its grid lines labelled, the point marked.
func _sample(r: Rect2, east: String, north: String) -> void:
	var fs := small_size()
	var lead := Vector2(fs * 3.4, fs * 2.0)  # room for the labels, and the lines run into it
	var sq := Rect2(r.position + lead, r.size - lead)
	draw_rect(sq, INK, false, 1.0)
	var corner := sq.position
	draw_line(corner, corner - Vector2(0.0, fs * 0.8), INK, 1.0)
	draw_line(corner, corner - Vector2(fs * 1.0, 0.0), INK, 1.0)
	_text(east, corner - Vector2(0.0, fs * 1.0), fs, 0.5, true)
	_text(north, corner + Vector2(-fs * 1.2, fs * 0.35), fs, 1.0, true)
	draw_circle(sq.position + sq.size * Vector2(0.4, 0.7), fs * 0.25, INK)
