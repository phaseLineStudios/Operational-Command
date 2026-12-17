class_name MapGrid
extends RefCounted
## Military grid references (6, 8 or 10 digits) for a map position, and back.
##
## The map is ruled in 100 m squares numbered from the map's
## [member TerrainData.grid_start_x] / [member TerrainData.grid_start_y]; both
## numbers grow from the top-left corner and run 999 -> 000 into the next 100 km square, as on
## real sheets. A 6-digit reference names a 100 m square, 8 digits a 10 m square, 10 digits a
## 1 m square.

## Side of one numbered grid square, in metres.
const SQUARE_M := 100.0


## The reference of [param pos_m] with [param digits] digits (6, 8 or 10; others give 6).
static func to_reference(pos_m: Vector2, terrain: TerrainData, digits: int = 6) -> String:
	@warning_ignore("integer_division")
	var per_axis := digits / 2 if digits in [6, 8, 10] else 3
	return (
		_axis(pos_m.x, terrain.grid_start_x, per_axis)
		+ _axis(pos_m.y, terrain.grid_start_y, per_axis)
	)


## The position a reference names: the square's centre for 6 digits, its
## corner for 8 and 10. [code]Vector2.INF[/code] if it is not 6, 8 or 10 digits;
## anything but digits (spaces, dashes) is ignored, and so is a grid zone and 100,000 m square
## prefix ("32UNB 160130").
static func to_position(reference: String, terrain: TerrainData) -> Vector2:
	var digits := ""
	var prefix := RegEx.create_from_string("^\\s*(\\d{1,2}\\s*[C-HJ-NP-X])?\\s*([A-HJ-NP-Z]{2})?")
	for ch in reference.to_upper().substr(prefix.search(reference.to_upper()).get_end()):
		if ch >= "0" and ch <= "9":
			digits += ch
	if not digits.length() in [6, 8, 10]:
		return Vector2.INF
	@warning_ignore("integer_division")
	var half := digits.length() / 2
	var east := digits.substr(0, half)
	var north := digits.substr(half)
	var pos := Vector2(
		posmod(east.substr(0, 3).to_int() - terrain.grid_start_x, 1000) * SQUARE_M,
		posmod(north.substr(0, 3).to_int() - terrain.grid_start_y, 1000) * SQUARE_M
	)
	if half == 3:
		return pos + Vector2.ONE * SQUARE_M * 0.5
	var step := SQUARE_M / pow(10.0, half - 3)
	return pos + Vector2(east.substr(3).to_int(), north.substr(3).to_int()) * step


static func _axis(v_m: float, start: int, per_axis: int) -> String:
	var square := floori(v_m / SQUARE_M)
	var offset := clampf(v_m - square * SQUARE_M, 0.0, SQUARE_M - 0.0001)
	var n := posmod(start + square, 1000)
	match per_axis:
		4:
			n = n * 10 + floori(offset / 10.0)
		5:
			n = n * 100 + floori(offset)
	return str(n).pad_zeros(per_axis)
