class_name UnitCategory
extends Resource
## Groups unit templates in the editors, e.g. "US Army" or "NVA".

## Unique id; equals the content file name.
@export var id: String = ""
@export var title: String = ""
## Icon shown next to the category in editor lists.
@export_file("*.png", "*.svg") var editor_icon_path: String = ""


func to_dict() -> Dictionary:
	return {"id": id, "title": title, "editor_icon_path": editor_icon_path}


static func from_dict(r: DictReader) -> UnitCategory:
	var c := UnitCategory.new()
	c.id = r.string("id")
	c.title = r.string("title")
	c.editor_icon_path = r.string("editor_icon_path")
	return c


## Schema history of unit category files. v1 only adds the version key.
static func migrator() -> SchemaMigrator:
	return SchemaMigrator.new("unit category", [func(d: Dictionary) -> Dictionary: return d])
