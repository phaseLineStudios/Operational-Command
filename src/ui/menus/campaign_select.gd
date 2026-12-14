extends Control
## Pick a campaign, then start a new save, continue the last one or load (or delete) another.

var _campaigns: Array[CampaignData] = []
var _campaign: CampaignData
var _to_delete: CampaignSave

@onready var _list: ItemList = %CampaignList
@onready var _continue: OCMenuButton = %ContinueLast
@onready var _load: OCMenuButton = %SelectSave
@onready var _new: OCMenuButton = %NewSave
@onready var _poster: TextureRect = %CampaignPoster
@onready var _description: RichTextLabel = %CampaignDescription
@onready var _load_dialog: OCMenuContentLoad = %SelectSaveDialog
@onready var _new_dialog: OCMenuWindow = %NewSaveDialog
@onready var _new_name: LineEdit = %NewSaveName
@onready var _delete: OCMenuButton = %SaveDeleteButton
@onready var _confirm: OCMenuConfirmation = %ConfirmationDialog


func _ready() -> void:
	(%BackToMainMenu as Button).pressed.connect(Session.goto.bind(Session.Screen.MAIN_MENU))
	_list.item_selected.connect(_show)
	_new.pressed.connect(_new_dialog.popup_centered)
	_continue.pressed.connect(func() -> void: _open(Session.saves.last(_campaign.id)))
	_load.pressed.connect(_open_load_dialog)
	_load_dialog.ok_pressed.connect(_load_selected)
	_load_dialog.cancel_pressed.connect(_load_dialog.hide)
	_load_dialog.close_pressed.connect(_load_dialog.hide)
	_load_dialog.content_selected.connect(func(_i: int) -> void: _delete.disabled = false)
	_delete.pressed.connect(_ask_delete)
	_new_dialog.ok_pressed.connect(_create)
	_new_dialog.cancel_pressed.connect(_new_dialog.hide)
	_new_dialog.close_pressed.connect(_new_dialog.hide)
	_confirm.ok_pressed.connect(_delete_confirmed)
	_confirm.cancel_pressed.connect(_confirm.hide)
	_confirm.close_pressed.connect(_confirm.hide)
	for c in Content.all_campaigns():
		_campaigns.append(c)
		_list.add_item(c.title)
	if not _campaigns.is_empty():
		_list.select(0)
		_show(0)


func _show(index: int) -> void:
	_campaign = _campaigns[index]
	_poster.texture = Paths.texture(_campaign.preview_path)
	_description.text = _campaign.description
	var count := Session.saves.list(_campaign.id).size()
	_continue.disabled = count == 0
	_load.disabled = count == 0
	_continue.text = "Continue Last Save" if count > 0 else "Continue (No Saves)"
	_load.text = "Load Save (%d)" % count if count > 0 else "Load Save (No Saves)"


func _create() -> void:
	_open(Session.saves.create(_campaign.id, _new_name.text.strip_edges()))


func _open(s: CampaignSave) -> void:
	if s:
		Session.open_campaign(_campaign, s)


func _open_load_dialog() -> void:
	var list := _load_dialog.content_list
	list.clear()
	_delete.disabled = true
	for s in Session.saves.list(_campaign.id):
		var played := Time.get_datetime_string_from_unix_time(s.last_played_timestamp, true)
		list.set_item_metadata(list.add_item("%s (Last played: %s)" % [s.save_name, played]), s)
	_load_dialog.popup_centered()


func _selected_save() -> CampaignSave:
	var picked := _load_dialog.content_list.get_selected_items()
	if picked.is_empty():
		return null
	return _load_dialog.content_list.get_item_metadata(picked[0]) as CampaignSave


func _load_selected() -> void:
	var s := _selected_save()
	_load_dialog.hide()
	_open(s)


func _ask_delete() -> void:
	_to_delete = _selected_save()
	if _to_delete == null:
		return
	_load_dialog.hide()
	_confirm.window_title = "Delete Save"
	_confirm.description = "Are you sure you want to delete %s?" % _to_delete.save_name
	_confirm.popup_centered()


func _delete_confirmed() -> void:
	Session.saves.delete(_to_delete.save_id)
	_confirm.hide()
	_show(_campaigns.find(_campaign))
