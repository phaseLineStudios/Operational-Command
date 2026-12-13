class_name IntelItem
extends Resource
## A document or photo pinned to the briefing's intel board.

## What the item shows.
enum Kind { DOCUMENT, IMAGE }

@export var id: String = ""
@export var title: String = ""
@export var kind: Kind = Kind.DOCUMENT
## The document text or image file. Not [code]resource_path[/code], which Resource owns.
@export_file var content_path: String = ""
## Position on the board, 0–1 in each axis.
@export var board_position: Vector2 = Vector2.ZERO


func to_dict() -> Dictionary:
	return {
		"id": id,
		"title": title,
		"kind": Kind.find_key(kind),
		"content_path": content_path,
		"board_position": DictReader.vec2_to_dict(board_position),
	}


static func from_dict(r: DictReader) -> IntelItem:
	var i := IntelItem.new()
	i.id = r.string("id")
	i.title = r.string("title")
	i.kind = r.enum_index("kind", Kind.keys(), i.kind) as Kind
	i.content_path = r.string("content_path")
	i.board_position = r.vec2("board_position")
	return i
