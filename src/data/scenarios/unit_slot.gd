class_name UnitSlot
extends Resource
## A deployment slot the player fills with a unit before the mission, e.g. "1st Platoon (ALPHA)".

## Unique key within the scenario, e.g. "PLT_1".
@export var key: String = ""
@export var title: String = ""
## Radio callsign of the unit placed in this slot.
@export var callsign: String = ""
## Unit roles ([member UnitData.role]) the slot accepts.
@export var allowed_roles: Array[String] = []
## Where the unit starts, in map metres.
@export var start_position_m: Vector2 = Vector2.ZERO
## Exercise gear: it fires blanks and laser hits (MILES) that only put other units with MILES
## out of action, never hurt anyone; see [member SimUnit.miles].
@export var miles: bool = false
## Voice it speaks in on the radio, one of [method RadioVoices.ids]; empty: one no other unit
## has.
@export var voice: String = ""


func _validate_property(property: Dictionary) -> void:
	RadioVoices.offer(property)


func to_dict() -> Dictionary:
	return {
		"key": key,
		"title": title,
		"callsign": callsign,
		"allowed_roles": allowed_roles.duplicate(),
		"start_position_m": DictReader.vec2_to_dict(start_position_m),
		"miles": miles,
		"voice": voice,
	}


static func from_dict(r: DictReader) -> UnitSlot:
	var s := UnitSlot.new()
	s.key = r.string("key")
	s.title = r.string("title")
	s.callsign = r.string("callsign")
	s.allowed_roles = r.strings("allowed_roles")
	s.start_position_m = r.vec2("start_position_m")
	s.miles = r.boolean("miles")
	s.voice = r.string("voice")
	return s
