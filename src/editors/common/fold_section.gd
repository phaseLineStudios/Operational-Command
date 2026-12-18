class_name FoldSection
extends VBoxContainer
## A section of a form under a heading that folds it away and back: "[-] (icon) SETTINGS". Put
## the section's fields in [member body].

## The section's contents.
var body := VBoxContainer.new()
## The heading, as shown (upper case).
var title: String
var _mark := Label.new()


## A section headed [param text] added to [param box], open when [param open]; returns it.
static func add(box: Container, text: String, open := true) -> FoldSection:
	var section := FoldSection.new()
	section.title = text.to_upper()
	var heading := Label.new()
	heading.text = section.title
	heading.theme_type_variation = &"SectionLabel"
	section._mark.theme_type_variation = &"SectionLabel"
	var row := EditorShell.with_icon(heading, text)
	if row == heading:
		row = HBoxContainer.new()
		row.add_child(heading)
	row.add_child(section._mark)
	row.move_child(section._mark, 0)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.tooltip_text = "Click to show or hide"
	row.gui_input.connect(section._on_heading_input)
	section.add_child(row)
	section.add_child(section.body)
	section.set_open(open)
	box.add_child(section)
	return section


## Show or hide the contents.
func set_open(open: bool) -> void:
	body.visible = open
	_mark.text = "[-]" if open else "[+]"


## Whether the contents are shown.
func is_open() -> bool:
	return body.visible


func _on_heading_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		set_open(not is_open())
		accept_event()
