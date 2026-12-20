class_name UnitReports
extends RefCounted
## What units say when asked for a report (status, position, contacts, supply), and how
## they name places and enemies on the radio.
##
## Enemy callsigns are designations the friendly side gives its contacts: the first time
## an enemy is named it is described ("enemy armour platoon") and given its designation;
## after that the designation alone is used.

## Spoken names of unit kinds.
const KIND_NAMES: Dictionary[UnitData.Kind, String] = {
	UnitData.Kind.INFANTRY: "infantry",
	UnitData.Kind.MECHANIZED: "mechanized infantry",
	UnitData.Kind.MOTORIZED: "motorized infantry",
	UnitData.Kind.ARMOR: "armour",
	UnitData.Kind.ANTI_TANK: "anti tank",
	UnitData.Kind.ANTI_AIR: "air defence",
	UnitData.Kind.ARTILLERY: "artillery",
	UnitData.Kind.MORTAR: "mortar",
	UnitData.Kind.RECON: "recon",
	UnitData.Kind.ENGINEER: "engineer",
	UnitData.Kind.MEDICAL: "medical",
	UnitData.Kind.SUPPLY: "supply",
	UnitData.Kind.HQ: "headquarters",
	UnitData.Kind.NONE: "forces",
}
## Most contacts named in one contact report.
const MAX_CONTACTS := 3
## An enemy that fired on the observer this recently is reported as engaging it, in seconds.
const ENGAGING_S := 30.0
## Counts said as words; larger ones as digits.
const NUMBER_WORDS: Array[String] = [
	"no",
	"one",
	"two",
	"three",
	"four",
	"five",
	"six",
	"seven",
	"eight",
	"nine",
	"ten",
	"eleven",
	"twelve",
	"thirteen",
	"fourteen",
	"fifteen",
	"sixteen",
	"seventeen",
	"eighteen",
	"nineteen",
	"twenty",
]

## Side the reports are for.
var side: Stance.Side
## Enemies already named to the player.
var designated: Dictionary[SimUnit, bool] = {}

var _world: SimWorld


func _init(world: SimWorld, p_side := Stance.Side.FRIEND) -> void:
	_world = world
	side = p_side


## The report [param u] gives when asked for [param kind], or about the enemy
## [param about] (a callsign) when given.
func report(u: SimUnit, kind: RadioOrder.ReportKind, about := "") -> String:
	if not about.is_empty():
		return enemy_report(u, about)
	match kind:
		RadioOrder.ReportKind.POSITION:
			return position_report(u)
		RadioOrder.ReportKind.CONTACT:
			return contact_report(u)
		RadioOrder.ReportKind.SUPPLY:
			return supply_report(u)
	return status_report(u)


## "Status light damage. Position grid 3 4 5 6 7 8. Moving north."
func status_report(u: SimUnit) -> String:
	var pct := u.strength_ratio() * 100.0
	var status := "nominal"
	if pct < 25.0:
		status = "critical"
	elif pct < 50.0:
		status = "damaged"
	elif pct < 75.0:
		status = "light damage"
	var parts: Array[String] = ["Status " + status]
	var up := vehicles_up(u)
	if up != "":
		parts.append(up)
	parts.append("Position grid " + grid_words(u.position_m))
	match u.morale_state():
		SimUnit.MoraleState.SHAKEN:
			parts.append("Morale shaken")
		SimUnit.MoraleState.BROKEN:
			parts.append("Morale broken")
	parts.append(sentence(task(u)))
	return ". ".join(parts) + "."


## "3 of 4 M60A3 up, 2 of 2 M901 ITV up": per vehicle type, how many still drive with a crew;
## "" for a unit without vehicles.
static func vehicles_up(u: SimUnit) -> String:
	var titles: Array[String] = []
	var up: Dictionary[String, int] = {}
	var total: Dictionary[String, int] = {}
	for v in u.vehicles:
		var title := v.data.title
		if not total.has(title):
			titles.append(title)
		total[title] = total.get(title, 0) + 1
		var working := v.state == SimVehicle.State.WORKING and v.crew > 0 and not v.miles_out
		up[title] = up.get(title, 0) + int(working)
	var parts := PackedStringArray()
	for title in titles:
		parts.append("%d of %d %s up" % [up[title], total[title], title])
	return ", ".join(parts)


## "Position grid 3 4 5 6 7 8. Moving east, 30 kilometres per hour."
func position_report(u: SimUnit) -> String:
	var text := "Position grid %s. " % grid_words(u.position_m)
	if u.is_moving():
		var speed := roundi(_world.movement.speed_mps(_world, u) * 3.6)
		var heading := RadioOrder.direction_name(u.mover.destination_m - u.position_m)
		return text + "Moving %s, %d kilometres per hour." % [heading, speed]
	return text + "Stationary."


## "2 hostile contacts. BORIS, three T-72s moving west at grid 3 4 5 6 7 8. Two BMP-2s
## stationary at grid ..., designated IVAN."
func contact_report(u: SimUnit) -> String:
	var seen := _world.spotting.targets_of(u).filter(func(t: SimUnit) -> bool: return t.is_active())
	if seen.is_empty():
		return "No hostile contacts."
	seen.sort_custom(
		func(a: SimUnit, b: SimUnit) -> bool:
			return u.position_m.distance_to(a.position_m) < u.position_m.distance_to(b.position_m)
	)
	var parts: Array[String] = ["%d hostile contact%s" % [seen.size(), _plural(seen.size())]]
	for t: SimUnit in seen.slice(0, MAX_CONTACTS):
		if designated.has(t):
			parts.append("%s, %s" % [t.callsign, sale(t, u)])
		else:
			designated[t] = true
			parts.append("%s, designated %s" % [sentence(sale(t, u)), t.callsign])
	var more := seen.size() - MAX_CONTACTS
	if more > 0:
		parts.append("Plus %d more" % more)
	return ". ".join(parts) + "."


## What [param u] can tell of the enemy [param callsign]: "BORIS, three T-72s moving west at
## grid 3 4 5 6 7 8. Two vehicles knocked out." Only of an enemy it sees.
func enemy_report(u: SimUnit, callsign: String) -> String:
	var enemy := _world.unit_by_callsign(callsign)
	if enemy == null or enemy.side == side or enemy not in _world.spotting.targets_of(u):
		return "No contact with %s." % callsign.to_upper()
	designated[enemy] = true
	var text := "%s, %s." % [enemy.callsign, sale(enemy, u)]
	var out := 0
	for v in enemy.vehicles:
		out += int(v.state == SimVehicle.State.DESTROYED or v.miles_out)
	if out > 0:
		text += " %s vehicle%s knocked out." % [sentence(count_words(out)), _plural(out)]
	if not enemy.is_active():
		text += " Out of action."
	elif enemy.morale_state() == SimUnit.MoraleState.BROKEN:
		text += " They look broken."
	return text


## Size, activity, location and equipment of [param enemy] as [param observer] sees it:
## "three T-72s and one BMP-2 moving west at grid 3 4 5 6 7 8"; "about twenty infantry ..."
## for one without vehicles.
func sale(enemy: SimUnit, observer: SimUnit) -> String:
	var titles: Array[String] = []
	var counts: Dictionary[String, int] = {}
	for v in enemy.vehicles:
		if v.state == SimVehicle.State.DESTROYED or v.miles_out:
			continue
		if not counts.has(v.data.title):
			titles.append(v.data.title)
		counts[v.data.title] = counts.get(v.data.title, 0) + 1
	var what := PackedStringArray()
	for title in titles:
		what.append("%s %s%s" % [count_words(counts[title]), title, _plural(counts[title])])
	var size := " and ".join(what)
	if titles.is_empty():
		var men := roundi(maxf(enemy.strength - enemy.miles_loss, 0.0))
		size = (
			"%s%s %s"
			% [
				"about " if men > 5 else "",
				count_words(men if men <= 10 else roundi(men / 5.0) * 5),
				(
					KIND_NAMES[enemy.template.kind]
					if enemy.template.kind != UnitData.Kind.NONE
					else "men"
				),
			]
		)
	var activity := "stationary"
	if _world.time_s - observer.fired_on_by.get(enemy.id, -INF) < ENGAGING_S:
		activity = "engaging us"
	elif enemy.is_moving():
		activity = (
			"moving " + RadioOrder.direction_name(enemy.mover.destination_m - enemy.position_m)
		)
	return "%s %s at grid %s" % [size, activity, grid_words(enemy.position_m)]


## [param n] as said on the radio: "three", "fifteen"; digits above twenty.
static func count_words(n: int) -> String:
	return NUMBER_WORDS[n] if n >= 0 and n < NUMBER_WORDS.size() else str(n)


## "Ammunition low. Fuel nominal."
func supply_report(u: SimUnit) -> String:
	var worst := SimUnit.Level.OK
	for t: Ammo.Type in u.ammo_caps:
		worst = maxi(worst, u.ammo_level(t)) as SimUnit.Level
	const AMMO: Array[String] = ["nominal", "low", "critical", "winchester"]
	var text := "Ammunition %s." % AMMO[worst]
	if u.uses_fuel():
		const FUEL: Array[String] = ["nominal", "low", "critical", "empty"]
		text += " Fuel %s." % FUEL[u.fuel_level()]
	return text


## What [param u] is doing, in a few words ("moving north", "holding position").
func task(u: SimUnit) -> String:
	match u.mover.state:
		UnitMover.State.MOVING:
			return "moving " + RadioOrder.direction_name(u.mover.destination_m - u.position_m)
		UnitMover.State.PAUSED:
			return "movement paused"
		UnitMover.State.BLOCKED:
			return "movement blocked"
	match u.posture:
		SimUnit.Posture.DEFEND:
			return "defending"
		SimUnit.Posture.RECON:
			return "observing"
	return "holding position"


## Name for [param enemy]: its designation if already named, otherwise its description and
## its new designation ("enemy armour platoon, designated BORIS"). Marks it named.
func name_contact(enemy: SimUnit) -> String:
	if designated.has(enemy):
		return enemy.callsign
	designated[enemy] = true
	return "%s, designated %s" % [sentence(describe(enemy)), enemy.callsign]


## "enemy armour platoon"
func describe(u: SimUnit) -> String:
	var who := "friendly" if u.side == side else "enemy"
	var size := ""
	if u.template.size != UnitData.Size.NONE:
		var name: String = UnitData.Size.keys()[u.template.size]
		size = " " + name.to_lower()
	return "%s %s%s" % [who, KIND_NAMES[u.template.kind], size]


## Grid reference of [param pos_m] as spoken digits: "3 4 5 6 7 8".
func grid_words(pos_m: Vector2) -> String:
	return " ".join(MapGrid.to_reference(pos_m, _world.terrain_data).split(""))


## [param s] with its first letter in upper case.
static func sentence(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1) if not s.is_empty() else s


static func _plural(n: int) -> String:
	return "" if n == 1 else "s"
