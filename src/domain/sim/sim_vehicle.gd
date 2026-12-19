class_name SimVehicle
extends RefCounted
## One vehicle of a unit in a mission: its crew, its weapons and what shape it is in. Teams
## riding in it point at it ([member SimTeam.vehicle]).

## What a penetrating hit has done to it.
enum State { WORKING, IMMOBILISED, WEAPONS_OUT, DESTROYED }

## The vehicle type.
var data: VehicleData
var state: State = State.WORKING
## Crew still aboard and fit.
var crew: int
## Its weapons and stowed rounds.
var weapons: Array[SimWeapon] = []
## Put out of the exercise by a MILES hit: it fires no more, and lasers look for another one.
var miles_out := false


func _init(p_data: VehicleData, p_weapons: Array[SimWeapon]) -> void:
	data = p_data
	crew = p_data.crew
	weapons = p_weapons
