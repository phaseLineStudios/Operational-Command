class_name ScenarioTree
extends Tree
## The scenario's contents as a tree: player slots, units with their task plans, triggers.
## Picking a row selects that thing on the map.

## A row was picked.
signal picked(pick: ScenarioPick)

const ICON_PX := 20


func _ready() -> void:
	hide_root = true
	item_selected.connect(_on_selected)


## Show [param data]; [param overlay] gives the unit symbols.
func rebuild(data: ScenarioData, overlay: ScenarioOverlay) -> void:
	clear()
	var root := create_item()
	var slots := _group(root, "Slots")
	for i in data.deployment.slots.size():
		var s := data.deployment.slots[i]
		_row(slots, s.title, ScenarioOverlay.SLOT_ICON, ScenarioPick.Kind.SLOT, i)
	var units := _group(root, "Units")
	for i in data.units.size():
		var u := data.units[i]
		var row := _row(units, u.callsign, overlay.unit_symbol(u), ScenarioPick.Kind.UNIT, i)
		var chain := ScenarioEdits.unit_chain(data, i)
		for n in chain.size():
			var t := data.tasks[chain[n]]
			var title := "%d. %s" % [n + 1, t.type_name().capitalize()]
			_row(
				row,
				title,
				ScenarioOverlay.task_icon(t.type_name()),
				ScenarioPick.Kind.TASK,
				chain[n]
			)
	var triggers := _group(root, "Triggers")
	for i in data.triggers.size():
		var t := data.triggers[i]
		_row(triggers, t.title, ScenarioOverlay.TRIGGER_ICON, ScenarioPick.Kind.TRIGGER, i)
	var areas := _group(root, "Commander Areas")
	var all_areas := ScenarioEdits.areas(data)
	for i in all_areas.size():
		_row(areas, all_areas[i].name, null, ScenarioPick.Kind.AREA, i)
	var mines := _group(root, "Minefields")
	for i in data.minefields.size():
		var m := data.minefields[i]
		var title := "%s minefield %d" % [ScenarioEdits.label(Stance.Side.keys(), m.side), i + 1]
		_row(mines, title, null, ScenarioPick.Kind.MINEFIELD, i)


## Highlight the row of [param pick] (null: none).
func show_selected(pick: ScenarioPick) -> void:
	var item := get_root().get_next_in_tree() if get_root() else null
	while item:
		var meta: Variant = item.get_metadata(0)
		if meta is Vector2i:
			var key: Vector2i = meta
			if pick and key == Vector2i(pick.kind, pick.index):
				set_block_signals(true)
				item.select(0)
				set_block_signals(false)
				scroll_to_item(item)
				return
		item = item.get_next_in_tree()
	deselect_all()


func _group(root: TreeItem, title: String) -> TreeItem:
	var item := create_item(root)
	item.set_text(0, title)
	item.set_selectable(0, false)
	return item


func _row(
	parent: TreeItem, title: String, icon: Texture2D, kind: ScenarioPick.Kind, index: int
) -> TreeItem:
	var item := create_item(parent)
	item.set_text(0, title)
	item.set_icon(0, icon)
	item.set_icon_max_width(0, ICON_PX)
	item.set_metadata(0, Vector2i(kind, index))
	return item


func _on_selected() -> void:
	var item := get_selected()
	var meta: Variant = item.get_metadata(0) if item else null
	if meta is Vector2i:
		var key: Vector2i = meta
		picked.emit(ScenarioPick.new(key.x as ScenarioPick.Kind, key.y))
