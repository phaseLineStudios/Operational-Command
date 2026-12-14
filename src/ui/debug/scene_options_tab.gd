class_name DebugSceneOptions
extends VBoxContainer
## The debug menu's Scene tab: the debug switches of every node in the running scene, found from
## their exports (a name with "debug" in it, or in a group or category called Debug), with each
## property's doc comment as hover text.

## Nodes scanned per frame.
const BATCH := 200

var _status := Label.new()
var _refresh := Button.new()
var _list := VBoxContainer.new()
var _scanning := false


func _init() -> void:
	name = "Scene"
	var row := HBoxContainer.new()
	_refresh.text = "Refresh"
	_refresh.pressed.connect(scan)
	row.add_child(_refresh)
	row.add_child(_status)
	add_child(row)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	add_child(scroll)


## Look through the running scene again.
func scan() -> void:
	if _scanning:
		return
	_scanning = true
	_refresh.disabled = true
	for c in _list.get_children():
		c.queue_free()
	var nodes: Array[Node] = []
	_collect(get_tree().root, nodes)
	var found := 0
	for i in nodes.size():
		var node := nodes[i]
		if is_instance_valid(node):
			var props := debug_props(node)
			if props:
				_add(node, props)
				found += 1
		if i % BATCH == BATCH - 1:
			_status.text = "Scanning %d%%" % (100 * i / nodes.size())
			await get_tree().process_frame
	_status.text = "%d nodes with debug options" % found
	if found == 0:
		var none := Label.new()
		none.text = "No debug options in this scene."
		_list.add_child(none)
	_refresh.disabled = false
	_scanning = false


## The debug switches of [param node]: editable script exports named "*debug*" or under a
## Debug group or category.
static func debug_props(node: Object) -> Array[String]:
	var out: Array[String] = []
	var in_debug := false
	for p: Dictionary in node.get_property_list():
		var n: String = p["name"]
		var usage: int = p["usage"]
		if usage & (PROPERTY_USAGE_CATEGORY | PROPERTY_USAGE_GROUP):
			in_debug = n.containsn("debug")
			continue
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_EDITOR:
			if in_debug or n.containsn("debug"):
				out.append(n)
	return out


## The [code]##[/code] comment above [param prop] in [param source] ("" if none or no source).
static func doc_comment(source: String, prop: String) -> String:
	var lines := source.split("\n")
	var regex := RegEx.create_from_string("\\bvar %s\\b" % prop)
	for i in lines.size():
		if regex.search(lines[i]) == null:
			continue
		var doc := PackedStringArray()
		var j := i - 1
		while j >= 0:
			var line := lines[j].strip_edges()
			if line.begins_with("##"):
				doc.insert(0, line.trim_prefix("##").strip_edges())
			elif not line.begins_with("@export") or doc:
				break
			j -= 1
		return " ".join(doc)
	return ""


func _add(node: Node, props: Array[String]) -> void:
	var header := Label.new()
	header.text = "%s (%s)" % [node.get_path(), node.get_class()]
	header.add_theme_color_override("font_color", Color.YELLOW)
	_list.add_child(header)
	var form := PropertyForm.new()
	var script := node.get_script() as Script
	if script:
		for prop in props:
			form.tooltips[prop] = doc_comment(script.source_code, prop)
	form.build(node, props)
	form.changed.connect(
		func(prop: String) -> void:
			if is_instance_valid(node):
				node.set(prop, form.value(prop))
	)
	_list.add_child(form)
	_list.add_child(HSeparator.new())


func _collect(node: Node, out: Array[Node]) -> void:
	if node is Window and node != get_tree().root:
		return  # the debug menu itself, and other windows
	out.append(node)
	for child in node.get_children():
		_collect(child, out)
