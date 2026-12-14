class_name OCMenuTabContainer
extends TabContainer
## Tabs in the house style: sounds when the mouse moves onto a tab and when one is chosen.

@export var sounds := UiSounds.new()

var _hovered := -1


func _ready() -> void:
	var bar := get_tab_bar()
	bar.gui_input.connect(_on_bar_input)
	bar.mouse_exited.connect(func() -> void: _hovered = -1)
	tab_changed.connect(func(i: int) -> void: sounds.play_click(is_tab_disabled(i)))


func _on_bar_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion == null:
		return
	var bar := get_tab_bar()
	var i := -1
	for t in get_tab_count():
		if bar.get_tab_rect(t).has_point(motion.position):
			i = t
	if i != _hovered and i >= 0:
		sounds.play_hover(is_tab_disabled(i))
	_hovered = i
