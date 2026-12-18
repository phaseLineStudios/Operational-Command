class_name RadioVoices
extends RefCounted
## The voices spoken on the radio, from [constant PATH]: each has an id (what scripts and the
## editor name it by), a Piper model under res://third_party/piper/voices, and for a model with
## many speakers the speaker's number.

const PATH := "res://data/voice/radio_voices.json"
## The voice of HQ: scripted messages from no unit and no station.
const HQ := "norman"

static var _all: Array[Dictionary] = []


## Every voice, in the order units get them.
static func all() -> Array[Dictionary]:
	if _all.is_empty():
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if j is Array:
			for v: Variant in j:
				if v is Dictionary:
					_all.append(v)
	return _all


## The ids of every voice.
static func ids() -> Array[String]:
	var out: Array[String] = []
	for v in all():
		out.append(str(v.get("id", "")))
	return out


## The voice with [param id]; empty if there is none.
static func find(id: String) -> Dictionary:
	for v in all():
		if v.get("id", "") == id:
			return v
	return {}


## Offer the voices as a list in the editor for [param property] named "voice" (empty first:
## chosen automatically). For [method Object._validate_property] of things that speak.
static func offer(property: Dictionary) -> void:
	if property["name"] == "voice":
		property["hint"] = PROPERTY_HINT_ENUM
		property["hint_string"] = ",".join(PackedStringArray([""] + ids()))
