class_name TerrainMigrations
extends RefCounted
## Schema history of terrain files ([TerrainData]).

const _COPIED_KEYS := [
	"id", "name", "width_m", "height_m", "elevation_resolution_m", "metadata", "grid"
]


## Migrator for terrain files.
static func migrator() -> SchemaMigrator:
	return SchemaMigrator.new("terrain", [_v0_to_v1])


## Pre-rewrite file -> v1: features move to the top level and refer to brushes
## by id; elevation (raw float data, or the older PNG) becomes one raw block.
static func _v0_to_v1(old: Dictionary) -> Dictionary:
	var out := {}
	for key: String in _COPIED_KEYS:
		if old.has(key):
			out[key] = old[key]
	var elev := _legacy_elevation(SchemaMigrator.dict_or_empty(old.get("elevation")))
	var meta := SchemaMigrator.dict_or_empty(old.get("elev_meta"))
	elev["base_m"] = meta.get("base_elevation_m", 0)
	elev["contour_interval_m"] = meta.get("contour_interval_m", 10)
	out["elevation"] = elev
	var content := SchemaMigrator.dict_or_empty(old.get("content"))
	for key: String in ["surfaces", "lines", "points", "labels"]:
		var features := []
		var list: Variant = content.get(key)
		if list is Array:
			for item: Variant in list:
				if item is Dictionary:
					features.append(_feature(SchemaMigrator.dict_or_empty(item)))
		out[key] = features
	return out


static func _legacy_elevation(old: Dictionary) -> Dictionary:
	var raw: Variant = old.get("raw")
	if raw is Dictionary:
		var r: Dictionary = raw
		return {"width": r.get("width", 0), "height": r.get("height", 0), "data": r.get("data", "")}
	var png: Variant = old.get("png_b64")
	if png is String and png != "":
		var b64: String = png
		var img := Image.new()
		if img.load_png_from_buffer(Marshalls.base64_to_raw(b64)) == OK:
			return TerrainData.encode_elevation(img)
		# Keep the bytes and an impossible size so the loader reports the broken heightmap.
		return {"width": 0, "height": 0, "data": b64}
	return {"width": 0, "height": 0, "data": ""}


static func _feature(old: Dictionary) -> Dictionary:
	var out := old.duplicate()
	var path: Variant = out.get("brush_path")
	if path is String:
		var text: String = path
		out["brush_id"] = text.get_file().get_basename()
	out.erase("brush_path")
	out.erase("type")  # every legacy surface was "polygon"
	return out
