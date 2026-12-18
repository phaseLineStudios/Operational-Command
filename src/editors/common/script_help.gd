class_name ScriptHelp
extends RefCounted
## The scripting help: a Guide tab (the language, with examples) and a Functions tab (every
## function, object and event, with a search box). Opened by the circled question mark on
## every script box.

const WINDOW := preload("res://ui/controls/oc_menu_window.tscn")
const SIZE := Vector2(860, 620)


## Open the help over the editor [param from] sits in; [param host] gives the reference.
static func open(from: Control, host: ScriptHost) -> OCMenuWindow:
	var parent := _editor_of(from)
	var window: OCMenuWindow = WINDOW.instantiate()
	window.window_title = "Scripting Help"
	parent.add_child(window)
	(window.get_node("%CancelButton") as Control).hide()
	var tabs := TabContainer.new()
	tabs.custom_minimum_size = SIZE
	tabs.add_child(_page("Guide", MarkdownText.to_bbcode(ScriptReference.GUIDE)))
	tabs.add_child(_functions(host))
	(window.get_node("%Slot") as Control).add_child(tabs)
	window.ok_pressed.connect(window.queue_free)
	window.close_pressed.connect(window.queue_free)
	window.popup_centered()
	return window


static func _page(title: String, bbcode: String) -> RichTextLabel:
	var text := RichTextLabel.new()
	text.name = title
	text.bbcode_enabled = true
	text.selection_enabled = true
	text.text = bbcode
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return text


static func _functions(host: ScriptHost) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = "Functions"
	var search := LineEdit.new()
	search.placeholder_text = "Search functions, fields and events"
	search.clear_button_enabled = true
	box.add_child(search)
	var reference := ScriptReference.functions_text(host)
	var list := _page("List", MarkdownText.to_bbcode(reference))
	box.add_child(list)
	search.text_changed.connect(
		func(words: String) -> void: list.text = MarkdownText.to_bbcode(filter(reference, words))
	)
	return box


## The lines of [param reference] that hold [param words] (case ignored), under their
## headings; everything when [param words] is empty.
static func filter(reference: String, words: String) -> String:
	var want := words.strip_edges().to_lower()
	if want == "":
		return reference
	var out := PackedStringArray()
	var headings := PackedStringArray()
	for line in reference.split("\n"):
		if line.begins_with("#"):
			var level := line.length() - line.lstrip("#").length()
			headings.resize(level - 1)
			headings.append(line)
		elif line.begins_with("- ") and line.to_lower().contains(want):
			for h in headings:
				if h != "" and not h in out:
					out.append(h)
			out.append(line)
	return "\n".join(out) if not out.is_empty() else 'Nothing matches "%s".' % words


# The outermost control around [param from]: the editor, whose theme the window takes.
static func _editor_of(from: Control) -> Control:
	var at := from
	while at.get_parent() is Control:
		at = at.get_parent() as Control
	return at
