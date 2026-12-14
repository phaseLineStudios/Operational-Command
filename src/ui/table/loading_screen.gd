class_name LoadingScreen
extends Control
## Shown while a mission is set up: the mission's card and a boot log of the steps, the current
## one last with a cursor.

## Steps the log keeps on screen.
const LOG_LINES := 6

var _step := ""


## Show [param scenario]'s card and start the log with [param message].
func open(scenario: ScenarioData, message: String) -> void:
	(%CardTitle as Label).text = scenario.title.to_upper()
	(%CardDesc as RichTextLabel).text = scenario.description
	var preview := scenario.preview_path
	(%CardImage as TextureRect).texture = (
		load(preview) as Texture2D if preview != "" and ResourceLoader.exists(preview) else null
	)
	for line in (%Log as Control).get_children():
		line.queue_free()
	_step = ""
	say(message)
	visible = true


## Begin the step [param message]; the step before it goes into the log as done.
func say(message: String) -> void:
	if _step != "":
		var done := Label.new()
		done.theme_type_variation = &"DimLabel"
		done.text = "  %s %s [ OK ]" % [_step.to_upper(), ".".repeat(maxi(3, 40 - _step.length()))]
		var log_box: Control = %Log
		log_box.add_child(done)
		while log_box.get_child_count() > LOG_LINES:
			log_box.get_child(0).free()
	_step = message
	(%LoadingLabel as Label).text = "> %s" % message.to_upper()
