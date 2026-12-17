class_name AdjoiningSheets
extends MarginPart
## The adjoining sheets diagram: this sheet, boxed, in the middle of its eight neighbours
## (dashed), numbered from [member TerrainData.adjoining_sheets] or worked out from a 4-figure
## sheet number, and the 1:250,000 sheet it falls within.


## The eight neighbours of [param t] from north-west to south-east, row by row ("" unknown):
## its own list, else ±1 on the number's two pairs (row, column), ±2 on an "L" (1:50,000) sheet.
static func neighbours(t: TerrainData) -> PackedStringArray:
	var given := t.adjoining_sheets.split(",", true)
	if given.size() == 8:
		for i in 8:
			given[i] = given[i].strip_edges()
		return given
	var out: PackedStringArray = []
	out.resize(8)
	var re := RegEx.create_from_string("^([A-Z]*)\\s*(\\d{2})(\\d{2})")
	var m := re.search(t.sheet.strip_edges().to_upper())
	if m == null:
		return out
	var prefix := m.get_string(1)
	var step := 2 if prefix == "L" else 1
	var i := 0
	for dr: int in [-1, 0, 1]:
		for dc: int in [-1, 0, 1]:
			if dr == 0 and dc == 0:
				continue
			var row := m.get_string(2).to_int() + dr * step
			var col := m.get_string(3).to_int() + dc * step
			out[i] = "%s%02d%02d" % [prefix, row, col]
			i += 1
	return out


## The 1:250,000 sheet (International Map of the World numbering) the point [param lat],
## [param lon] (degrees, northern hemisphere) falls within, as "NM 32-5".
static func index_250k(lat: float, lon: float) -> String:
	var band := floori(lat / 4.0)  # A = 0-4° N
	var zone := floori((lon + 180.0) / 6.0) + 1
	var row := floori(band * 4.0 + 4.0 - lat)  # 4 rows of 1° from the top
	var col := floori((lon - (zone * 6.0 - 186.0)) / 2.0)  # 3 columns of 2°
	return "N%s %d-%d" % [char(65 + band), zone, clampi(row, 0, 3) * 3 + clampi(col, 0, 2) + 1]


func _draw() -> void:
	if model == null:
		return
	var t := model.data
	var fs := small_size()
	var small := roundi(fs * 0.8)
	_text("ADJOINING SHEETS", Vector2(size.x * 0.5, heading_size()), text_size, 0.5, true)
	var note := "For index purposes only - not necessarily an indication of published maps."
	_text(note, Vector2(size.x * 0.5, heading_size() + fs * 1.1), small, 0.5)
	var top := heading_size() + fs * 1.8
	var cell := minf(size.x / 3.0, (size.y - top - fs * 1.8) / 3.0)
	var origin := Vector2((size.x - cell * 3.0) * 0.5, top)
	var names := neighbours(t)
	var k := 0
	for row in 3:
		for col in 3:
			var r := Rect2(origin + Vector2(col, row) * cell, Vector2.ONE * cell)
			if row == 1 and col == 1:
				continue
			_dashed_rect(r)
			_text(names[k], r.get_center() + Vector2(0, fs * 0.35), small, 0.5)
			k += 1
	var mine := Rect2(origin + Vector2.ONE * cell, Vector2.ONE * cell).grow_individual(
		cell * 0.15, 0, cell * 0.15, 0
	)
	draw_rect(mine, Color.WHITE)
	draw_rect(mine, INK, false, 1.6)
	var lines: PackedStringArray = [t.name.to_upper(), t.series, t.sheet]
	var y := mine.get_center().y - fs * 0.9
	for line in lines:
		_text(line, Vector2(mine.get_center().x, y), small, 0.5)
		y += fs * 1.1
	var lat := t.latitude - t.height_m * 0.5 / DeclinationDiagram.M_PER_DEG
	var within := (
		"Sheet %s falls within %s, 1:250,000." % [t.name.to_upper(), index_250k(lat, t.longitude)]
	)
	_text(within, Vector2(size.x * 0.5, size.y - fs * 0.4), small, 0.5)


func _dashed_rect(r: Rect2) -> void:
	var c: Array[Vector2] = [
		r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)
	]
	for i in 4:
		draw_dashed_line(c[i], c[(i + 1) % 4], INK, 0.8, 5.0)
