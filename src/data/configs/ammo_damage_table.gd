class_name AmmoDamageTable
extends Resource
## Damage of each ammunition type. The game's table is res://assets/configs/ammo_damage.tres.

## Effect per ammunition type; types not listed do nothing.
@export var effects: Dictionary[Ammo.Type, AmmoEffect] = {}

var _none := AmmoEffect.new()


## The effect of [param type]; a zero effect when the type is not listed.
func effect(type: Ammo.Type) -> AmmoEffect:
	return effects.get(type, _none)
