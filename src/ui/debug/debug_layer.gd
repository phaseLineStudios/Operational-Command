class_name DebugLayer
extends CanvasLayer
## Developer tools over every screen (autoload [code]DebugTools[/code]): the metrics display and
## the profiler ([code]debug_profile[/code], F12, writes a [FrameProfile] to the log).

## Frame rate and frame times in the top right corner.
var metrics := MetricsDisplay.new()


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	metrics.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
	metrics.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(metrics)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_profile"):
		Log.info("Profiler", FrameProfile.report(get_tree().root))
		get_viewport().set_input_as_handled()
