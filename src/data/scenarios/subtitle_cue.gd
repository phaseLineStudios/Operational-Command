class_name SubtitleCue
extends Resource
## One subtitle line shown during the intro video.

## Seconds from video start.
@export var start_time: float = 0.0
## Seconds from video start.
@export var end_time: float = 0.0
@export_multiline var text: String = ""


func to_dict() -> Dictionary:
	return {"start_time": start_time, "end_time": end_time, "text": text}


static func from_dict(r: DictReader) -> SubtitleCue:
	var c := SubtitleCue.new()
	c.start_time = r.number("start_time")
	c.end_time = r.number("end_time")
	c.text = r.string("text")
	return c
