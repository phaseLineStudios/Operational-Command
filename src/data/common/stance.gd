class_name Stance
extends RefCounted
## How a unit is set to act: its side, its fire discipline and its behaviour.
##
## Orders, scenario tasks and the AI all share these. The order of each enum
## matches the legacy files, which stored them as indices.

## Which side a unit fights for.
enum Side { FRIEND, ENEMY }

## When a unit may open fire.
enum CombatMode { FORCED_HOLD_FIRE, DO_NOT_FIRE_UNLESS_FIRED_UPON, OPEN_FIRE }

## How cautiously a unit moves and reacts.
enum Behaviour { CARELESS, SAFE, AWARE, COMBAT, STEALTH }
