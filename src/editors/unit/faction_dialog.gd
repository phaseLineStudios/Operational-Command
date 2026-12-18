class_name FactionDialog
extends RefCounted
## Edit the factions (unit categories): add one with a name and flag, rename, change a flag,
## delete one no unit belongs to. Saved when the dialog is confirmed.

## Fields of a faction.
const PROPS: Array[String] = ["title", "editor_icon_path"]


## The factions in a picker: flag and name, [param current] picked; ids in item metadata.
static func choice(current: String) -> OptionButton:
	var option := OptionButton.new()
	for c in Content.all_unit_categories():
		option.add_icon_item(Paths.texture(c.editor_icon_path), c.title)
		option.set_item_metadata(option.item_count - 1, c.id)
		if c.id == current:
			option.select(option.item_count - 1)
	return option


## Open over [param host]; [param done] runs after a change was saved. A faction named in
## [param in_use] (e.g. the open unit's, saved or not) is never deleted.
static func open(host: Control, done: Callable, in_use := "") -> void:
	var list := ResourceListField.new()
	var dialog := FormDialog.new(
		host,
		"Factions",
		func(_form: PropertyForm) -> bool:
			_save(list.items, host, in_use)
			done.call()
			return true
	)
	list.icon_of = func(c: UnitCategory) -> Texture2D: return Paths.texture(c.editor_icon_path)
	list.setup(
		host,
		Content.all_unit_categories(),
		UnitCategory.new,
		func(c: UnitCategory) -> String: return c.title if c.title else "(no name)",
		PROPS
	)
	dialog.box.add_child(list)
	dialog.show()


static func _save(kept: Array[Resource], host: Control, in_use: String) -> void:
	var used: Dictionary[String, bool] = {in_use: true}
	for u in Content.all_units():
		used[u.category_id] = true
	var left: Dictionary[String, bool] = {}
	for r in kept:
		var c := r as UnitCategory
		if c.id.is_empty():
			c.id = id_for(c.title)
		left[c.id] = true
		Content.save("unit_categories", c)
	for c in Content.all_unit_categories():
		if left.has(c.id):
			continue
		if used.has(c.id):
			_tell(host, "%s still has units; it was kept." % c.title)
		elif Content.delete("unit_categories", c.id) != OK:
			_tell(host, "%s could not be deleted (it ships with the game)." % c.title)


## A new faction's id from its [param title]: lower case, underscores, unused.
static func id_for(title: String) -> String:
	var base := title.to_lower().strip_edges()
	var id := ""
	for ch in base:
		id += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	id = id.strip_edges().trim_prefix("_").trim_suffix("_")
	if id.is_empty():
		id = "faction"
	var out := id
	var n := 2
	while Content.ids("unit_categories").has(out):
		out = "%s_%d" % [id, n]
		n += 1
	return out


static func _tell(host: Control, text: String) -> void:
	var shell := host.get_node_or_null("Shell") as EditorShell
	if shell:
		shell.notify(text)
