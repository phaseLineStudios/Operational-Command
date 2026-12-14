class_name LoadingScreen
extends Control
## Covers the table while a mission is set up: the scenario's card (title, description,
## preview picture) and what is being done.


## Show the card of [param scenario] with [param message].
func open(scenario: ScenarioData, message: String) -> void:
	(%CardTitle as Label).text = scenario.title
	(%CardDesc as RichTextLabel).text = scenario.description
	var preview := scenario.preview_path
	(%CardImage as TextureRect).texture = (
		load(preview) as Texture2D if preview != "" and ResourceLoader.exists(preview) else null
	)
	say(message)
	visible = true


## Show [param message] as what is being done.
func say(message: String) -> void:
	(%LoadingLabel as Label).text = message
