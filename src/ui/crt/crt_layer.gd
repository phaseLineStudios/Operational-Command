class_name CrtLayer
extends CanvasLayer
## The terminal look over the game's screens (autoload [code]Crt[/code]): drawn while a node in
## [constant GROUP] is visible, unless the player turned it off in the settings.

## Screens that want the look put their root in this group.
const GROUP := &"crt_screen"
## Settings key ([code]video[/code] section) that turns the look on or off.
const SETTING := "crt_effect"

## Whether the player wants the look.
var enabled := true:
	set(v):
		enabled = v
		_update()

var _rect := ColorRect.new()


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect.material = ShaderMaterial.new()
	(_rect.material as ShaderMaterial).shader = preload("res://ui/crt/crt_screen.gdshader")
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)
	enabled = SettingsFile.open().get_value("video", SETTING, true)


func _process(_delta: float) -> void:
	_update()


func _update() -> void:
	visible = enabled and wanted(get_tree())


## Whether a visible node of [param tree] asks for the look.
static func wanted(tree: SceneTree) -> bool:
	for n in tree.get_nodes_in_group(GROUP):
		var item := n as CanvasItem
		if item and item.is_visible_in_tree():
			return true
	return false
