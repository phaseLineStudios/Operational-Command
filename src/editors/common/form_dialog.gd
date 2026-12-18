class_name FormDialog
extends RefCounted
## A house-style dialog holding a [PropertyForm] (and anything else put in [member box]), with
## more fields in folding sections under it ([method add_section]). OK runs the callback with
## the form; the dialog is freed when it closes.

const WINDOW := preload("res://ui/controls/oc_menu_window.tscn")
## Size of every dialog's contents; longer ones scroll.
const SIZE := Vector2(720, 560)

var window: OCMenuWindow
var form := PropertyForm.new()
## Holds the form; add more controls here.
var box := VBoxContainer.new()
## Scrolls [member box], [constant SIZE] big unless set otherwise.
var scroll := ScrollContainer.new()
## The forms of [method add_section], in order.
var sections: Array[PropertyForm] = []


## A dialog titled [param title] over [param parent]; [param on_ok] gets the form and returns
## true to close.
func _init(parent: Control, title: String, on_ok: Callable) -> void:
	window = WINDOW.instantiate()
	window.window_title = title
	parent.add_child(window)
	scroll.custom_minimum_size = SIZE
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


## A folding section titled [param title] under the form, with [param props] of
## [param target] ([param scripts] as code), open when [param open]; returns its form.
func add_section(
	title: String, target: Object, props: Array[String], open := true, scripts: Array[String] = []
) -> PropertyForm:
	var section := FoldSection.add(box, title, open)
	var more := PropertyForm.new()
	more.script_setup = form.script_setup
	more.build(target, props, scripts)
	section.body.add_child(more)
	sections.append(more)
	return more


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
