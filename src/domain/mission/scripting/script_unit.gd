class_name ScriptUnit
extends ScriptObject
## A unit as scripts see it: unit("ALPHA").strength, .say("..."), .giveToCommander(), ...

## Fields: name -> [help, returns].
const FIELDS: Dictionary[String, Array] = {
	"id": ["The unit's id in the scenario.", "text"],
	"callsign": ['Its callsign, e.g. "ALPHA".', "text"],
	"title": ['What kind of unit it is, e.g. "Rifle Platoon".', "text"],
	"side": ['"friend" or "enemy".', "text"],
	"playable": ["True for the player's own units.", "true/false"],
	"role": ['Its deployment role, e.g. "RECON".', "text"],
	"position": ["Where it is.", "Position"],
	"grid": ["Its 6-digit grid reference.", "text"],
	"strength": ["Soldiers left: crews and men on foot.", "number"],
	"vehicles": ["Vehicles it started with, wrecks included.", "number"],
	"vehiclesLeft": ["Vehicles still working with a crew.", "number"],
	"onFoot": ["True while some of its troops are out of their vehicles.", "true/false"],
	"isDestroyed":
	["True once it is destroyed, has surrendered or is out of the exercise (MILES).", "true/false"],
	"inCombat": ["True while it sees an enemy.", "true/false"],
	"morale": ['"steady", "shaken" or "broken".', "text"],
	"fuel": ["Fuel left, in percent.", "number"],
	"miles": ["True while it uses MILES exercise gear and fires blanks.", "true/false"],
	"milesOut": ["True once MILES hits put it out of the exercise.", "true/false"],
}
## Methods: name -> [params, help, returns].
const METHODS: Dictionary[String, Array] = {
	"gridRef": ["digits", "Its grid reference with 6, 8 or 10 digits.", "text"],
	"say": ["text", "The unit says the text on the radio, in its own voice.", ""],
	"setFuel": ["percent", "Set its fuel, 0 to 100.", ""],
	"setAmmo": ["percent", "Set every kind of ammunition it carries, 0 to 100.", ""],
	"resetMiles": ["", "The umpire puts it back in the exercise: its MILES hits are cleared.", ""],
	"removeMiles": ["", "Take off its MILES gear: from now on it fires live rounds.", ""],
	"withdraw":
	["", "Take it off the map: it leaves the mission (an exercise enemy sent home).", "true/false"],
	"dismount": ["", "Its troops get out and stay on foot until mountUp().", "true/false"],
	"mountUp": ["", "Its troops get in where there is room, until it next moves.", "true/false"],
	"distanceTo": ["unitOrPosition", "Metres to another unit or a position.", "number"],
	"giveToCommander":
	["", "Hand it to its side's commander now; its remaining tasks are dropped.", "true/false"],
	"takeFromCommander":
	["", "Take it from its side's commander; it holds where it is.", "true/false"],
}

## The unit in the simulation.
var unit: SimUnit
var _system_ref: WeakRef


func _init(p_unit: SimUnit, system: TriggerSystem) -> void:
	unit = p_unit
	_system_ref = weakref(system)


## Put the type's docs in [param host].
static func document(host: ScriptHost) -> void:
	host.types["Unit"] = ScriptTypeDocs.from_tables(FIELDS, METHODS)


func type_name() -> String:
	return "Unit"


func text() -> String:
	return unit.callsign


func field(name: String) -> Variant:
	var s: TriggerSystem = _system_ref.get_ref()
	match name:
		"id":
			return unit.id
		"callsign":
			return unit.callsign
		"title":
			return unit.template.title
		"side":
			return "friend" if unit.side == Stance.Side.FRIEND else "enemy"
		"playable":
			return unit.playable
		"role":
			return unit.template.role
		"position":
			return unit.position_m
		"grid":
			return MapGrid.to_reference(unit.position_m, s.world.terrain_data, 6)
		"strength":
			return unit.strength
		"vehicles":
			return unit.vehicles.size()
		"vehiclesLeft":
			var left := 0
			for v in unit.vehicles:
				left += int(v.state == SimVehicle.State.WORKING and v.crew > 0)
			return left
		"onFoot":
			return Loadout.any_on_foot(unit)
		"isDestroyed":
			return not unit.is_active()
		"inCombat":
			return not s.world.spotting.targets_of(unit).is_empty()
		"morale":
			return str(SimUnit.MoraleState.find_key(unit.morale_state())).to_lower()
		"fuel":
			return unit.fuel / SimUnit.FUEL_CAPACITY * 100.0
		"miles":
			return unit.miles
		"milesOut":
			return unit.miles_out()
	return super.field(name)


func method(run: ScriptRun, name: String, args: Array) -> Variant:
	var s: TriggerSystem = _system_ref.get_ref()
	var bad := ScriptTypeDocs.check_args("Unit", name, METHODS, args)
	if bad:
		return bad
	match name:
		"gridRef":
			var digits: int = args[0] if args[0] is int else 6
			return MapGrid.to_reference(unit.position_m, s.world.terrain_data, digits)
		"say":
			s.radio.broadcast(ScriptValues.text(args[0]), unit)
			return null
		"setFuel":
			if typeof(args[0]) not in [TYPE_INT, TYPE_FLOAT]:
				return ScriptValues.fail("setFuel needs a number")
			var pct: float = args[0]
			unit.fuel = clampf(pct, 0.0, 100.0) / 100.0 * SimUnit.FUEL_CAPACITY
			return null
		"setAmmo":
			if typeof(args[0]) not in [TYPE_INT, TYPE_FLOAT]:
				return ScriptValues.fail("setAmmo needs a number")
			var share: float = args[0]
			var caps := unit.ammo_caps
			for t: Ammo.Type in caps:
				var want := roundi(caps[t] * clampf(share, 0.0, 100.0) / 100.0)
				var have: int = unit.ammo.get(t, 0)
				SupplySystem.change_ammo(s.world, unit, t, want - have)
			return null
		"resetMiles":
			unit.reset_miles()
			return null
		"removeMiles":
			unit.miles = false
			unit.reset_miles()
			return null
		"withdraw":
			return s.world.withdraw(unit)
		"dismount":
			return s.world.orders.dismount(unit) == SimOrders.Result.OK
		"mountUp":
			return s.world.orders.mount(unit) == SimOrders.Result.OK
		"distanceTo":
			var other: Variant = args[0]
			if other is ScriptUnit:
				return unit.position_m.distance_to((other as ScriptUnit).unit.position_m)
			if other is Vector2:
				var to: Vector2 = other
				return unit.position_m.distance_to(to)
			return ScriptValues.fail("distanceTo needs a unit or a position")
		"giveToCommander":
			var c: Commander = s.commanders.get(unit.side)
			if c == null or unit.playable:
				return false
			var r := s.tasks.runner_for(unit)
			if r:
				r.cancel()
			c.give(unit)
			return true
		"takeFromCommander":
			var c: Commander = s.commanders.get(unit.side)
			if c == null:
				return false
			c.withhold(unit)
			return true
	return super.method(run, name, args)
