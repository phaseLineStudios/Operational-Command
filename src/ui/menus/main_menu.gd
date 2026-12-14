extends Control
## The main menu: campaign, quick play, (multiplayer, not built), the editors, settings, quit.

var _editors: VBoxContainer

@onready var _menu: VBoxContainer = %MenuContainer
@onready var _editor: OCMenuButton = %EditorButton


func _ready() -> void:
	Audio.play_music(Audio.menu_music)
	(%CampaignButton as Button).pressed.connect(Session.goto.bind(Session.Screen.CAMPAIGN_SELECT))
	var quick := %ScenariosButton as Button
	quick.disabled = false
	quick.pressed.connect(Session.goto.bind(Session.Screen.QUICK_PLAY))
	(%MultiplayerButton as Button).disabled = true
	(%SettingsButton as Button).pressed.connect(Session.goto.bind(Session.Screen.SETTINGS))
	(%CloseButton as Button).pressed.connect(get_tree().quit)
	_build_editor_menu()


## The editors open in a list below the Editor button.
func _build_editor_menu() -> void:
	var wrapper := VBoxContainer.new()
	_menu.add_child(wrapper)
	_menu.move_child(wrapper, _editor.get_index())
	_editor.reparent(wrapper)
	_editors = VBoxContainer.new()
	_editors.visible = false
	_editors.add_theme_constant_override("separation", 6)
	wrapper.add_child(_editors)
	var editors: Dictionary[String, int] = {
		"Campaign Editor": -1,
		"Scenario Editor": Session.Screen.SCENARIO_EDITOR,
		"Unit Editor": Session.Screen.UNIT_EDITOR,
		"Terrain Editor": Session.Screen.TERRAIN_EDITOR,
	}
	for title in editors:
		var b := Button.new()
		b.text = title
		b.disabled = editors[title] < 0  # shortcut: the other editors come later in phase 8
		if not b.disabled:
			b.pressed.connect(Session.goto.bind(editors[title]))
		_editors.add_child(b)
	_editor.pressed.connect(func() -> void: _editors.visible = not _editors.visible)
