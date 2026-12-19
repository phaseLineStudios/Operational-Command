class_name RadioOrder
extends RefCounted
## One order heard on the radio, as the parser understood it; nothing is resolved yet
## (callsigns, places and grid references are still names).

## What the order asks for. HOLD_FIRE, OPEN_FIRE and RETURN_FIRE set fire discipline.
enum Kind {
	MOVE,
	HOLD,
	CANCEL,
	ATTACK,
	DEFEND,
	RECON,
	FIRE,
	REPORT,
	ENGINEER,
	RETREAT,
	CUSTOM,
	HOLD_FIRE,
	OPEN_FIRE,
	RETURN_FIRE,
	DISMOUNT,
	MOUNT,
}
## What a REPORT order asks about.
enum ReportKind { STATUS, POSITION, CONTACT, SUPPLY }
## Unit of [member distance].
enum Measure { METRES, KILOMETRES, SQUARES }

## [member callsign] of an order to every unit ("all stations"); the net sends it to each.
const EVERYONE := "*"

## Callsign of the unit addressed, upper case; empty when none was heard.
var callsign: String = ""
var kind: Kind = Kind.MOVE
## Compass direction as a unit vector (north is up, -y); zero when none.
var direction: Vector2 = Vector2.ZERO
## Distance in [member measure] units; 0 when none.
var distance: float = 0.0
var measure: Measure = Measure.METRES
## Grid reference digits ("345678"); empty when none.
var grid: String = ""
## Another unit's callsign: the target or the unit to move to.
var target_callsign: String = ""
## A map label's position, when a place name was heard; INF when none.
var place_m: Vector2 = Vector2.INF
## Name of that place, as on the map.
var place_name: String = ""
## Straight line instead of a route.
var direct: bool = false
## Route preference, or -1 when none was given.
var route: int = -1
var report: ReportKind = ReportKind.STATUS
var fire_kind: SimOrders.FireKind = SimOrders.FireKind.HE
var rounds: int = 1
var engineer_task: EngineerTask.Kind = EngineerTask.Kind.MINE
## The mission command, for CUSTOM orders.
var custom: CustomCommand = null
## Words of the transmission that meant nothing to the parser.
var unparsed: PackedStringArray = PackedStringArray()


## The same order for [param p_callsign].
func copy_for(p_callsign: String) -> RadioOrder:
	var o := RadioOrder.new()
	for p in get_property_list():
		var usage: int = p["usage"]
		var key: StringName = p["name"]
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			o.set(key, get(key))
	o.callsign = p_callsign
	return o


## Distance in metres; [param square_m] is the size of a grid square.
func distance_m(square_m: float = MapGrid.SQUARE_M) -> float:
	match measure:
		Measure.KILOMETRES:
			return distance * 1000.0
		Measure.SQUARES:
			return distance * square_m
	return distance


## Name of [member kind] as the voice lines know it ("MOVE").
func kind_name() -> String:
	return Kind.keys()[kind]


## Something to go to was given: a place, grid, unit or direction and distance.
func has_destination() -> bool:
	return (
		place_m.is_finite()
		or not grid.is_empty()
		or not target_callsign.is_empty()
		or (direction != Vector2.ZERO and distance > 0.0)
	)


## Short readable form for logs and tests: "ALPHA MOVE N 500m".
func _to_string() -> String:
	var parts: Array[String] = [callsign, kind_name()]
	if direction != Vector2.ZERO:
		parts.append(RadioOrder.direction_name(direction))
	if distance > 0.0:
		parts.append("%s%s" % [distance, ["m", "km", "sq"][measure]])
	if not grid.is_empty():
		parts.append("grid " + grid)
	if not target_callsign.is_empty():
		parts.append("-> " + target_callsign)
	if not place_name.is_empty():
		parts.append("@ " + place_name)
	return " ".join(parts)


## Spoken name of the compass point closest to [param dir] ("north east").
static func direction_name(dir: Vector2) -> String:
	const NAMES: Array[String] = [
		"east", "south east", "south", "south west", "west", "north west", "north", "north east"
	]
	return NAMES[posmod(roundi(dir.angle() / (PI / 4.0)), 8)]
