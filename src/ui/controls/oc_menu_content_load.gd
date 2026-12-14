@tool
class_name OCMenuContentLoad
extends OCMenuWindow
## A dialog to pick one entry from a list, e.g. a save to load.

## An entry was selected.
signal content_selected(index: int)

## The entries.
@onready var content_list: ItemList = %ContentList


func _ready() -> void:
	super._ready()
	if not Engine.is_editor_hint():
		content_list.item_selected.connect(content_selected.emit)
