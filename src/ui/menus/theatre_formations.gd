class_name TheatreFormations
extends RefCounted
## The formations on the main menu's theatre board: NATO's forces in and around the Central
## Region and the Warsaw Pact forces facing them, as stationed in autumn 1983. Each moves between
## its garrison and a training or deployment area, as on an exercise. Read from [constant PATH].
##
## Fields: [code]short[/code] (board label), [code]name[/code], [code]nation[/code],
## [code]parent[/code] (higher command), [code]hq[/code], [code]units[/code] (main subordinate
## formations), [code]east[/code] (Warsaw Pact), [code]kind[/code] / [code]size[/code]
## ([enum UnitData.Kind] / [enum UnitData.Size]), [code]path[/code] (garrison, then destination,
## Vector2 lon / lat), [code]places[/code] (their names), [code]activity[/code],
## [code]period[/code] (seconds out and back).

## The formation table; enums by name, paths as [lon, lat] pairs.
const PATH := "res://ui/menus/theatre_formations.json"

static var _all: Array[Dictionary] = []


## All formations, NATO first; read once.
static func all() -> Array[Dictionary]:
	if not _all.is_empty():
		return _all
	var read := JsonFile.read(PATH)
	if not read.ok:
		Log.warn("ui", read.error)
		return _all
	var rows: Array = read.data.get("formations", [])
	for row: Dictionary in rows:
		var f := row.duplicate()
		var kind: int = UnitData.Kind.get(str(row["kind"]), UnitData.Kind.INFANTRY)
		var size: int = UnitData.Size.get(str(row["size"]), UnitData.Size.DIVISION)
		f["kind"] = kind
		f["size"] = size
		var rows_path: Array = row["path"]
		var path: Array[Vector2] = []
		for pair: Array in rows_path:
			var lon: float = pair[0]
			var lat: float = pair[1]
			path.append(Vector2(lon, lat))
		f["path"] = path
		_all.append(f)
	return _all
