@tool
class_name OCMenuConfirmation
extends OCMenuWindow
## A yes / no question in the house style.

## The question, in BBCode.
@export_multiline var description: String = "":
	set(v):
		description = v
		if is_node_ready():
			(%DialogText as RichTextLabel).text = v


func _ready() -> void:
	super._ready()
	(%DialogText as RichTextLabel).text = description
