class_name PauseMenu
extends Control
## The in-mission menu (pause_menu key): resume, restart, settings, leave. The game stands still
## while it is open. Restarting or leaving asks first, as the mission's progress is lost.

const CONFIRMATION := preload("res://ui/controls/oc_menu_confirmation.tscn")

var _confirm: OCMenuConfirmation
var _on_yes: Callable

@onready var _menu: Control = %MenuContainer
@onready var _settings: SettingsMenu = %SettingsDisplay


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	(%Resume as Button).pressed.connect(close)
	(%Restart as Button).pressed.connect(
		_ask.bind("Restart the mission?", Session.goto.bind(Session.Screen.TABLE))
	)
	(%Settings as Button).pressed.connect(_show_settings.bind(true))
	_settings.back_requested.connect(_show_settings.bind(false))
	(%Scenarios as Button).pressed.connect(_ask.bind("Leave the mission?", Session.leave_mission))
	(%MainMenu as Button).pressed.connect(
		_ask.bind("Leave the mission?", Session.goto.bind(Session.Screen.MAIN_MENU))
	)
	var testing := Session.mode == Session.Mode.PLAYTEST
	(%Scenarios as Button).visible = not testing
	(%MainMenu as Button).visible = not testing
	(%ExitEditor as Button).visible = testing
	(%ExitEditor as Button).pressed.connect(
		_ask.bind("Leave the play-test?", Session.leave_mission)
	)
	_confirm = CONFIRMATION.instantiate()
	_confirm.visible = false
	add_child(_confirm)
	_confirm.ok_pressed.connect(func() -> void: _on_yes.call())
	_confirm.cancel_pressed.connect(_confirm.hide)
	_confirm.close_pressed.connect(_confirm.hide)


## Open the menu and stop the game.
func open() -> void:
	visible = true
	_show_settings(false)
	if Session.scenario:
		(%Info as Label).text = Session.scenario.title.to_upper()
	get_tree().paused = true


## Close the menu and go on.
func close() -> void:
	visible = false
	_confirm.hide()
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"pause_menu"):
		get_viewport().set_input_as_handled()
		if _settings.visible:
			_show_settings(false)
		else:
			close()


func _show_settings(on: bool) -> void:
	_settings.visible = on
	_menu.visible = not on


func _ask(question: String, then: Callable) -> void:
	_on_yes = then
	_confirm.window_title = question
	_confirm.description = "The mission's progress will be lost."
	_confirm.popup_centered()
