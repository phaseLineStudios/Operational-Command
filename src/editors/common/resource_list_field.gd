class_name ResourceListField
extends VBoxContainer
## A list of resources to add to, edit (in a [FormDialog]) and delete from. Works on copies;
## read [member items] when the surrounding dialog is confirmed.

## The list changed (an item was added, edited or deleted).
signal changed

## The edited copies.
var items: Array[Resource] = []
## Optional picture beside each item: takes the item, returns a [Texture2D] or null.
var icon_of := Callable()
## Passed to each item's form: words a text property may take ([member PropertyForm.choices]).
var choices: Dictionary[String, PackedStringArray] = {}
## Passed to the dialogs' [member PropertyForm.blank_words].
var blank_words: Dictionary[String, String] = {}
## Passed to the dialogs' [member PropertyForm.lists].
var lists: Dictionary[String, Array] = {}
var _host: Control
var _make: Callable
var _title_of: Callable
var _props: Array[String] = []
var _scripts: Array[String] = []
var _script_setup := Callable()
var _list := ItemList.new()


## Edit copies of [param p_items]; [param make] makes a new one, [param title_of] names one,
## [param props] are edited ([param scripts] as code). Dialogs open over [param host].
func setup(
	host: Control,
	p_items: Array,
	make: Callable,
	title_of: Callable,
	props: Array[String],
	scripts: Array[String] = [],
	script_setup := Callable()
) -> void:
	_host = host
	for r: Resource in p_items:
		items.append(r.duplicate(true))
	_make = make
	_title_of = title_of
	_props = props
	_scripts = scripts
	_script_setup = script_setup
	_list.custom_minimum_size.y = 120
	_list.fixed_icon_size = Vector2i(24, 16)
	_list.item_activated.connect(_edit)
	add_child(_list)
	var row := HBoxContainer.new()
	var actions: Dictionary[String, Callable] = {
		"Add": _add, "Edit": _edit_selected, "Delete": _delete
	}
	for text in actions:
		var button := Button.new()
		button.text = text
		EditorIcons.decorate(button)
		button.pressed.connect(actions[text])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
	add_child(row)
	_refresh()


func _refresh() -> void:
	_list.clear()
	for r in items:
		var icon: Texture2D = icon_of.call(r) if icon_of.is_valid() else null
		_list.add_item(str(_title_of.call(r)), icon)


func _add() -> void:
	var r: Resource = _make.call()
	_open(r, true)


func _edit_selected() -> void:
	var picked := _list.get_selected_items()
	if not picked.is_empty():
		_edit(picked[0])


func _edit(i: int) -> void:
	_open(items[i], false)


func _open(r: Resource, is_new: bool) -> void:
	var dialog := FormDialog.new(
		_host,
		"Add" if is_new else "Edit",
		func(form: PropertyForm) -> bool:
			form.apply(r)
			if is_new:
				items.append(r)
			_refresh()
			changed.emit()
			return true
	)
	dialog.form.script_setup = _script_setup
	dialog.form.choices = choices
	dialog.form.blank_words = blank_words
	dialog.form.lists = lists
	dialog.form.build(r, _props, _scripts)
	dialog.show()


func _delete() -> void:
	var picked := _list.get_selected_items()
	if not picked.is_empty():
		items.remove_at(picked[0])
		_refresh()
		changed.emit()
