class_name AdjoiningSheets
extends MarginPart
## The adjoining sheets diagram: this sheet in the middle of its eight neighbours, numbered from
## [member TerrainData.adjoining_sheets], or worked out from a 4-figure sheet number.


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


func _draw() -> void:
	if model == null:
		return
	var fs := small_size()
	_text("ADJOINING SHEETS", Vector2(size.x * 0.5, fs), fs, 0.5, true)
	var cell := minf(size.x / 3.0, (size.y - fs * 1.8) / 3.0)
	var origin := Vector2((size.x - cell * 3.0) * 0.5, fs * 1.8)
	var names := neighbours(model.data)
	var k := 0
	for row in 3:
		for col in 3:
			var r := Rect2(origin + Vector2(col, row) * cell, Vector2.ONE * cell)
			var mine := row == 1 and col == 1
			if mine:
				draw_rect(r, Color(0.85, 0.82, 0.76))
			draw_rect(r, INK, false, 1.0)
			var label: String = model.data.sheet if mine else names[k]
			if not mine:
				k += 1
			_text(label, r.get_center() + Vector2(0.0, fs * 0.35), roundi(fs * 0.85), 0.5, mine)
