class_name EquipmentLibrary
extends RefCounted
## Looks up vehicle and weapon types by id, for working out what a unit is made of. The game's
## comes from [method ContentService.library]; tests build their own.

var _vehicle: Callable
var _weapon: Callable


## [param vehicle_of]: func(id) -> VehicleData or null; [param weapon_of]: func(id) -> WeaponData.
func _init(vehicle_of: Callable, weapon_of: Callable) -> void:
	_vehicle = vehicle_of
	_weapon = weapon_of


## A library holding exactly [param vehicles] and [param weapons] (tests, previews).
static func of(vehicles: Array[VehicleData], weapons: Array[WeaponData]) -> EquipmentLibrary:
	var v: Dictionary[String, VehicleData] = {}
	for x in vehicles:
		v[x.id] = x
	var w: Dictionary[String, WeaponData] = {}
	for x in weapons:
		w[x.id] = x
	return EquipmentLibrary.new(
		func(id: String) -> VehicleData: return v.get(id),
		func(id: String) -> WeaponData: return w.get(id)
	)


## The vehicle type [param id], or null.
func vehicle(id: String) -> VehicleData:
	return _vehicle.call(id) if id != "" else null


## The weapon type [param id], or null.
func weapon(id: String) -> WeaponData:
	return _weapon.call(id) if id != "" else null
