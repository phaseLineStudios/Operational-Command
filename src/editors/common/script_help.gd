class_name ScriptHelp
extends HSplitContainer
## The scripting help, a small wiki: on the left a search box and the pages in a tree
## (Getting started, Recipes, Functions, Objects, Events); on the right the page, whose links
## open other pages; Back, Forward and Start; examples copy with a click. Opened by the
## circled question mark (or F1) on every script box; one stays open and is reused.

const WINDOW := preload("res://ui/controls/oc_menu_window.tscn")
## The window's size, made smaller on small screens.
const SIZE := Vector2(1320, 800)

static var _open_ref: WeakRef = null

var pages: ScriptPages
var tree := Tree.new()
var search := LineEdit.new()
var page_text := RichTextLabel.new()

var _back := Button.new()
var _forward := Button.new()
var _status := Label.new()
var _history: Array[String] = []
var _at := -1
var _codes: Array[Array] = []
var _items: Dictionary[String, TreeItem] = {}
var _showing := false


## Open the help over the editor [param from] is in, at [param page] (the start page when
## empty or unknown); an open help goes to that page instead.
static func open(from: Control, host: ScriptHost, page := "") -> ScriptHelp:
	var help: ScriptHelp = _open_ref.get_ref() if _open_ref else null
	if help and help.is_inside_tree():
		if page != "":
			help.show_page(page)
		help.window().move_to_front()
		return help
	var parent := _editor_of(from)
	var window_node: OCMenuWindow = WINDOW.instantiate()
	window_node.window_title = "Scripting Help"
	parent.add_child(window_node)
	(window_node.get_node("%CancelButton") as Control).hide()
	help = ScriptHelp.new(host)
	var room := parent.get_viewport_rect().size * 0.92
	help.custom_minimum_size = SIZE.min(room - Vector2(40, 140))
	(window_node.get_node("%Slot") as Control).add_child(help)
	window_node.ok_pressed.connect(window_node.queue_free)
	window_node.close_pressed.connect(window_node.queue_free)
	window_node.popup_centered()
	help.show_page(page)
	_open_ref = weakref(help)
	return help


func _init(host: ScriptHost) -> void:
	pages = ScriptPages.new(host)
	split_offset = 380
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 360
	search.placeholder_text = "Search the help"
	search.clear_button_enabled = true
	search.text_changed.connect(func(_t: String) -> void: _fill_tree())
	side.add_child(search)
	tree.hide_root = true
	tree.allow_reselect = true  # a second click on a heading closes it again
	tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tree.item_selected.connect(_on_tree_selected)
	side.add_child(tree)
	add_child(side)
	var main := VBoxContainer.new()
	var bar := HBoxContainer.new()
	for b: Array in [[_back, "◀ Back", -1], [_forward, "Forward ▶", 1]]:
		var button: Button = b[0]
		button.text = b[1]
		var step: int = b[2]
		button.pressed.connect(func() -> void: _go(step))
		bar.add_child(button)
	var start := Button.new()
	start.text = "Start"
	start.pressed.connect(func() -> void: show_page(ScriptPages.START))
	bar.add_child(start)
	_status.theme_type_variation = &"DimLabel"
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bar.add_child(_status)
	main.add_child(bar)
	page_text.bbcode_enabled = true
	page_text.selection_enabled = true
	page_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_text.add_theme_constant_override(&"table_h_separation", 18)
	page_text.meta_clicked.connect(_on_link)
	main.add_child(page_text)
	add_child(main)
	_fill_tree()


## Show the page [param name] (the start page if there is none), remembered for Back.
func show_page(name: String, remember := true) -> void:
	var p := pages.find_word(name)
	if p == null:
		p = pages.find(ScriptPages.START)
	if p == null:
		page_text.text = "The help pages are missing (%s)." % ScriptPages.ROOT
		return
	if remember:
		_history.resize(_at + 1)
		if _history.is_empty() or _history[-1] != p.name:
			_history.append(p.name)
		_at = _history.size() - 1
	page_text.text = MarkdownText.to_bbcode(p.text, pages.link_title)
	page_text.scroll_to_line(0)
	_codes = MarkdownText.code_blocks(p.text)
	_status.text = ""
	_back.disabled = _at <= 0
	_forward.disabled = _at >= _history.size() - 1
	_select(p.name)


## The name of the page on screen.
func current() -> String:
	return _history[_at] if _at >= 0 else ""


## The window the help is in.
func window() -> Control:
	var at: Node = self
	while at and not at is OCMenuWindow:
		at = at.get_parent()
	return at as Control if at else self


func _go(step: int) -> void:
	var to := _at + step
	if to >= 0 and to < _history.size():
		_at = to
		show_page(_history[to], false)


func _on_link(meta: Variant) -> void:
	var link := str(meta)
	if link.begins_with("page:"):
		show_page(link.trim_prefix("page:"))
	elif link.begins_with("copy:"):
		var i := link.trim_prefix("copy:").to_int()
		if i >= 0 and i < _codes.size():
			DisplayServer.clipboard_set(str(_codes[i][1]))
			_status.text = "Example copied: paste it into a script box with Ctrl+V."


func _on_tree_selected() -> void:
	var item := tree.get_selected()
	if _showing or item == null:
		return
	var name: String = item.get_metadata(0) if item.get_metadata(0) != null else ""
	if name != "":
		show_page(name)
	else:
		item.collapsed = not item.collapsed


# The pages in sections and groups, or, while searching, the pages that match.
func _fill_tree() -> void:
	tree.clear()
	_items.clear()
	var root := tree.create_item()
	var words := search.text.strip_edges()
	if words != "":
		var found := pages.search(words)
		var head := tree.create_item(root)
		head.set_text(0, "%d page(s) found" % found.size() if found else "Nothing found")
		head.set_selectable(0, false)
		for p in found:
			_page_item(head, p)
		return
	var start := pages.find(ScriptPages.START)
	if start:
		_page_item(root, start)
	for section: Array in ScriptPages.SECTIONS:
		var folder: String = section[0]
		var head := _heading(root, str(section[1]))
		head.collapsed = folder != "lessons"
		var group := ""
		var under := head
		for p in pages.in_section(folder):
			if p.folder == "methods":  # under its object
				under = _items.get(p.group, head)
			elif p.group != group or folder == "objects":
				group = p.group
				under = _heading(head, group) if group != "" else head
			var item := _page_item(under, p)
			if folder == "objects" and p.folder == "objects":
				item.collapsed = true
	if current() != "":
		_select(current())


func _heading(parent: TreeItem, text: String) -> TreeItem:
	var item := tree.create_item(parent)
	item.set_text(0, text)
	item.set_custom_color(0, Color(0.7, 0.8, 0.95))
	item.collapsed = true
	return item


func _page_item(parent: TreeItem, p: ScriptPages.Page) -> TreeItem:
	var item := tree.create_item(parent)
	var title := p.title
	if p.number != "":
		title = "%d. %s" % [p.number.to_int(), title]
	item.set_text(0, title)
	item.set_tooltip_text(0, p.summary)
	item.set_metadata(0, p.name)
	_items[p.name] = item
	return item


# Mark [param name] in the tree, opening the sections around it.
func _select(name: String) -> void:
	var item: TreeItem = _items.get(name)
	if item == null:
		return
	var up := item.get_parent()
	while up:
		up.collapsed = false
		up = up.get_parent()
	_showing = true
	item.select(0)
	tree.scroll_to_item(item)
	_showing = false


# The outermost control around [param from]: the editor, whose theme the window takes.
static func _editor_of(from: Control) -> Control:
	var at := from
	while at.get_parent() is Control:
		at = at.get_parent() as Control
	return at
