class_name FoldSection
extends VBoxContainer
## A section of a form under a heading that folds it away and back: "[-] SETTINGS". Put the
## section's fields in [member body].

## The section's contents.
var body := VBoxContainer.new()
## The heading, as shown (upper case).
var title: String
var _heading := Label.new()


## A section headed [param text] added to [param box], open when [param open]; returns it.
static func add(box: Container, text: String, open := true) -> FoldSection:
	var section := FoldSection.new()
	section.title = text.to_upper()
	section._heading.theme_type_variation = &"SectionLabel"
	section._heading.mouse_filter = Control.MOUSE_FILTER_STOP
	section._heading.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	section._heading.tooltip_text = "Click to show or hide"
	section._heading.gui_input.connect(section._on_heading_input)
	section.add_child(EditorShell.with_icon(section._heading, text))
	section.add_child(section.body)
	section.set_open(open)
	box.add_child(section)
	return section


## Show or hide the contents.
func set_open(open: bool) -> void:
	body.visible = open
	_heading.text = "[%s] %s" % ["-" if open else "+", title]


## Whether the contents are shown.
func is_open() -> bool:
	return body.visible


func _on_heading_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		set_open(not is_open())
		accept_event()
