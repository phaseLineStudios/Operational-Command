class_name AmmoEffect
extends Resource
## What one ammunition type does to a target.

## Damage against personnel and soft targets.
@export var damage: float = 0.0
## Damage against vehicles.
@export var vehicle_damage: float = 0.0
## Preferred against vehicle targets.
@export var anti_vehicle: bool = false
## Free-form tags, e.g. "mine" or "ap".
@export var tags: Array[String] = []
