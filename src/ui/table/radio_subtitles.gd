class_name RadioSubtitles
extends Control
## The player's transmission as subtitles at the bottom of the screen: words as they are
## recognised, numbers written as digits, with the words that could come next, and the units'
## replies. Enter opens a box to type an order instead of speaking it. The player's subtitle
## settings choose what shows, the text size, the box's opacity and whether callsigns lead.

## An order was typed and sent.
signal typed(text: String)

## Seconds the finished transmission stays up.
@export var result_display_s := 2.0
## Most next-word suggestions shown.
@export var max_suggestions := 8
## Seconds a reply stays up, plus [member reply_s_per_char] for each character.
@export var reply_s := 2.0
## Extra seconds a reply stays up per character.
@export var reply_s_per_char := 0.06

## [code]subtitles/mode[/code]: 0 off, 1 the player's transmissions, 2 all radio traffic.
var mode := 2

var _net: RadioNet
var _hide := Timer.new()
var _live := false  # the player is talking: replies wait
var _speaker := true

@onready var _label: Label = %SubtitleLabel
@onready var _input: LineEdit = %TypedOrder
@onready var _suggestions: HBoxContainer = %SuggestionsContainer


func _ready() -> void:
	visible = false
	_hide.one_shot = true
	_hide.timeout.connect(hide)
	add_child(_hide)
	_input.text_changed.connect(_suggest)
	_input.text_submitted.connect(_on_submitted)
	_input.gui_input.connect(_on_input_key)
	add_to_group(SettingsFile.GROUP)
	apply_settings(SettingsFile.open())


## Take the subtitle settings from [param cfg].
func apply_settings(cfg: ConfigFile) -> void:
	mode = SettingsFile.value(cfg, "subtitles/mode")
	var size: int = SettingsFile.value(cfg, "subtitles/size")
	var background: float = SettingsFile.value(cfg, "subtitles/background")
	_speaker = SettingsFile.value(cfg, "subtitles/speaker")
	_label.add_theme_font_size_override(&"font_size", size)
	_input.add_theme_font_size_override(&"font_size", size)
	for panel: Control in [%SubtitlePanel, %SuggestionsPanel]:
		panel.self_modulate.a = background / 100.0


## Suggest words from [param net].
func listen(net: RadioNet) -> void:
	_net = net


## Show the words recognised so far, with suggestions.
func show_partial(text: String) -> void:
	if mode == 0:
		return
	_live = true
	_hide.stop()
	visible = true
	_label.text = _written(text) + " _"
	_suggest(text)


## Show the whole transmission for a moment.
func show_result(text: String) -> void:
	_live = false
	if mode == 0:
		return
	visible = true
	_label.text = _written(text)
	_suggest("", false)
	_hide.start(result_display_s)


## Show a unit's reply for a while ([param speaker] its callsign, may be empty), when the
## settings show all radio traffic and the player is not talking or typing.
func show_reply(speaker: String, text: String) -> void:
	if mode < 2 or _live or _input.visible:
		return
	visible = true
	var lead := "%s: " % speaker if _speaker and not speaker.is_empty() else ""
	_label.text = lead + _written(text)
	_suggest("", false)
	_hide.start(reply_s + reply_s_per_char * text.length())


## Open the box for typing an order.
func open_typing() -> void:
	_hide.stop()
	visible = true
	_label.hide()
	_input.clear()
	_input.show()
	_input.grab_focus()
	_suggest("")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"radio_type") and not _input.visible:
		open_typing()
		get_viewport().set_input_as_handled()


func _close_typing() -> void:
	_input.release_focus()
	_input.hide()
	_label.show()
	visible = false


func _on_submitted(text: String) -> void:
	_close_typing()
	if text.strip_edges().is_empty():
		return
	typed.emit(text)


func _on_input_key(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_close_typing()
		_input.accept_event()


func _written(text: String) -> String:
	return _net.parser.with_digits(text) if _net else text


func _suggest(text: String, show := true) -> void:
	for child in _suggestions.get_children():
		child.queue_free()
	if not show or _net == null:
		return
	for word: String in _net.suggestions.next_words(text).slice(0, max_suggestions):
		var label := Label.new()
		label.text = word
		label.add_theme_color_override(&"font_color", Color(0.7, 0.9, 0.7, 0.8))
		_suggestions.add_child(label)
