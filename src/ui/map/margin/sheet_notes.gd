class_name SheetNotes
extends MarginPart
## The sheet's publishing notes: projection, grid, datums, contour interval, series and edition.


func _draw() -> void:
	if model == null:
		return
	var t := model.data
	var fs := small_size()
	var y := float(fs)
	var notes: PackedStringArray = [
		"PROJECTION: TRANSVERSE MERCATOR",
		"GRID: UNIVERSAL TRANSVERSE MERCATOR, ZONE %s; GRID LINES EVERY 100 METRES" % t.grid_zone,
		"HORIZONTAL DATUM: " + t.datum,
		"VERTICAL DATUM: MEAN SEA LEVEL",
		"ELEVATIONS IN METRES",
	]
	var issue: PackedStringArray = []
	for pair: Array in [["SERIES ", t.series], ["EDITION ", t.edition], ["SHEET ", t.sheet]]:
		var caption: String = pair[0]
		var value: String = pair[1]
		if value != "":
			issue.append(caption + value)
	if not issue.is_empty():
		notes.append("  ".join(issue))
	for note in notes:
		y = _paragraph(note, Vector2(0.0, y), size.x, fs) + fs * 0.25
