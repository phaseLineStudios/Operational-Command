class_name CrtLayer
extends CanvasLayer
## The terminal look over the game's screens (autoload [code]Crt[/code]): drawn while a node in
## [constant GROUP] is visible, at the player's strength and flicker (settings); 0% is off.

## Screens that want the look put their root in this group.
const GROUP := &"crt_screen"
## The shader's look at 100%; the player's strength scales it.
const LOOK: Dictionary[StringName, float] = {
	&"glow": 0.55, &"scanlines": 0.22, &"fringe": 0.5, &"vignette": 0.45, &"noise": 0.035
}
## Flicker at 100%.
const FLICKER := 0.012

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
	add_to_group(SettingsFile.GROUP)
	apply_settings(SettingsFile.open())


## Take the strength and flicker settings from [param cfg].
func apply_settings(cfg: ConfigFile) -> void:
	var pct: float = SettingsFile.value(cfg, "video/crt_strength")
	var flicker: bool = SettingsFile.value(cfg, "video/crt_flicker")
	var s := pct / 100.0
	var material := _rect.material as ShaderMaterial
	for param in LOOK:
		material.set_shader_parameter(param, LOOK[param] * s)
	material.set_shader_parameter(&"flicker", FLICKER * s if flicker else 0.0)
	enabled = s > 0.0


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
