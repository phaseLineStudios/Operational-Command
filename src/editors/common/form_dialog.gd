class_name FormDialog
extends RefCounted
## A house-style dialog holding a [PropertyForm] (and anything else put in [member box]).
## OK runs the callback with the form; the dialog is freed when it closes.

const WINDOW := preload("res://ui/controls/oc_menu_window.tscn")

var window: OCMenuWindow
var form := PropertyForm.new()
## Holds the form; add more controls here.
var box := VBoxContainer.new()
## Scrolls [member box]; set its minimum size for bigger contents.
var scroll := ScrollContainer.new()


## A dialog titled [param title] over [param parent]; [param on_ok] gets the form and returns
## true to close.
func _init(parent: Control, title: String, on_ok: Callable) -> void:
	window = WINDOW.instantiate()
	window.window_title = title
	parent.add_child(window)
	scroll.custom_minimum_size = Vector2(620, 420)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(form)
	scroll.add_child(box)
	(window.get_node("%Slot") as Control).add_child(scroll)
	var w := window
	var f := form
	w.ok_pressed.connect(
		func() -> void:
			if on_ok.call(f):
				w.queue_free()
	)
	w.cancel_pressed.connect(w.queue_free)
	w.close_pressed.connect(w.queue_free)


## Show it, centred once its contents are laid out.
func show() -> void:
	var w := window  # the caller may drop this dialog object; the window lives on in the tree
	w.modulate.a = 0.0
	w.popup()
	var centre := func() -> void:
		if is_instance_valid(w):
			w.popup_centered()
			w.modulate.a = 1.0
	w.get_tree().process_frame.connect(centre, CONNECT_ONE_SHOT)
