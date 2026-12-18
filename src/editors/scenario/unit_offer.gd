class_name UnitOffer
extends VBoxContainer
## The units a scenario offers at unit selection, as two lists side by side: Available and
## Offered. Arrows (or a double click) move the picked units across; a faction picker with
## flags and a search box narrow the Available list.

## Height of the two lists.
const LIST_HEIGHT := 240
## Size of the unit symbols in the lists.
const SYMBOL := Vector2i(30, 20)

var _units: Dictionary[String, UnitData] = {}
var _offer: Array[String] = []
var _faction := OptionButton.new()
var _filter := LineEdit.new()
var _available := ItemList.new()
var _offered := ItemList.new()


## Show the offer of [param ids] (unknown ids stay offered, marked missing).
func setup(ids: Array[String]) -> void:
	for u in Content.all_units():
		_units[u.id] = u
	_offer = ids.duplicate()
	var top := HBoxContainer.new()
	_faction.add_item("All factions")
	_faction.set_item_metadata(0, "")
	for c in Content.all_unit_categories():
		_faction.add_icon_item(Paths.texture(c.editor_icon_path), c.title)
		_faction.set_item_metadata(_faction.item_count - 1, c.id)
	_faction.item_selected.connect(_refresh.unbind(1))
	top.add_child(_faction)
	_filter.placeholder_text = "Search"
	_filter.clear_button_enabled = true
	_filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filter.text_changed.connect(_refresh.unbind(1))
	top.add_child(_filter)
	add_child(top)
	var row := HBoxContainer.new()
	row.add_child(_column("Available", _available))
	var arrows := VBoxContainer.new()
	arrows.alignment = BoxContainer.ALIGNMENT_CENTER
	_arrow(arrows, "chevrons-right", "Offer all shown", _move_all.bind(true))
	_arrow(arrows, "arrow-right", "Offer the picked units (or double-click one)", _move.bind(true))
	_arrow(
		arrows, "arrow-left", "Withdraw the picked units (or double-click one)", _move.bind(false)
	)
	_arrow(arrows, "chevrons-left", "Withdraw all", _move_all.bind(false))
	row.add_child(arrows)
	row.add_child(_column("Offered", _offered))
	add_child(row)
	_available.item_activated.connect(_move.bind(true).unbind(1))
	_offered.item_activated.connect(_move.bind(false).unbind(1))
	_refresh()


## The offered unit ids, in order.
func offered() -> Array[String]:
	return _offer.duplicate()


## Offer ([param on]) or withdraw the unit [param id].
func set_offered(id: String, on: bool) -> void:
	if on and not id in _offer:
		_offer.append(id)
	elif not on:
		_offer.erase(id)
	_refresh()


func _column(title: String, list: ItemList) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var label := Label.new()
	label.text = title
	label.theme_type_variation = &"DimLabel"
	box.add_child(label)
	list.custom_minimum_size.y = LIST_HEIGHT
	list.select_mode = ItemList.SELECT_MULTI
	list.fixed_icon_size = SYMBOL
	box.add_child(list)
	return box


func _arrow(box: Container, icon: String, help: String, pressed: Callable) -> void:
	var b := Button.new()
	b.icon = EditorIcons.named(icon)
	b.tooltip_text = help
	b.pressed.connect(pressed)
	box.add_child(b)


func _refresh() -> void:
	var faction: String = _faction.get_item_metadata(maxi(_faction.selected, 0))
	var search := _filter.text.strip_edges()
	_available.clear()
	for id in _units:
		var u := _units[id]
		if id in _offer or (faction != "" and u.category_id != faction):
			continue
		if search != "" and not u.title.containsn(search):
			continue
		_add(_available, id)
	_offered.clear()
	for id in _offer:
		_add(_offered, id)


func _add(list: ItemList, id: String) -> void:
	var u: UnitData = _units.get(id)
	if u == null:
		list.set_item_metadata(list.add_item("%s (missing)" % id), id)
		return
	var i := list.add_item(
		"%s  %d pts" % [u.title, u.cost], MilSymbol.for_unit(u, Stance.Side.FRIEND).texture(40)
	)
	list.set_item_metadata(i, id)
	var faction := Content.unit_category(u.category_id)
	list.set_item_tooltip(
		i, "%s\n%s, role %s" % [u.title, faction.title if faction else u.category_id, u.role]
	)


func _move(offer: bool) -> void:
	var list := _available if offer else _offered
	for i in list.get_selected_items():
		var id: String = list.get_item_metadata(i)
		if offer and not id in _offer:
			_offer.append(id)
		elif not offer:
			_offer.erase(id)
	_refresh()


func _move_all(offer: bool) -> void:
	var list := _available if offer else _offered
	for i in list.item_count:
		var id: String = list.get_item_metadata(i)
		if offer:
			_offer.append(id)
		else:
			_offer.erase(id)
	_refresh()
