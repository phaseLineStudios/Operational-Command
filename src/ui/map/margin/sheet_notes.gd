class_name SheetNotes
extends MarginPart
## The sheet's technical notes as a dotted-leader list: ellipsoid, grid, projection, datums and
## printer.


func _draw() -> void:
	if model == null:
		return
	var t := model.data
	var fs := small_size()
	var rows: Array[Array] = [
		["ELLIPSOID", t.ellipsoid],
		["GRID", "100 METRE UTM ZONE %s" % t.grid_zone],
		["PROJECTION", "TRANSVERSE MERCATOR"],
		["VERTICAL DATUM", "MEAN SEA LEVEL"],
		["HORIZONTAL DATUM", t.datum],
	]
	var printer := t.edition.get_slice("-", 1).strip_edges() if "-" in t.edition else ""
	if printer != "":
		rows.append(["PRINTED BY", printer])
	var x0 := size.x * 0.12
	var x1 := size.x * 0.88
	var y := float(fs)
	for row in rows:
		var key: String = row[0]
		var value: String = row[1]
		if value == "":
			continue
		_text(key, Vector2(x0, y), fs)
		_text(value, Vector2(x1, y), fs, 1.0)
		_dots(x0 + _width(key, fs), x1 - _width(value, fs), y, fs)
		y += fs * 1.25
