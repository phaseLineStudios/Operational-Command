class_name TerrainEffectsConfig
extends Resource
## Tunables for how terrain, elevation and weather modify combat and line of sight.
##
## The game's instance is res://assets/configs/terrain_effects.tres.

## Elevation bonus: accuracy *= 1 + k_elev_acc_per_m * clamp(dh, -elev_cap_m, elev_cap_m).
@export var k_elev_acc_per_m: float = 0.01
## Largest height difference counted, in metres.
@export var elev_cap_m: float = 30.0
## Cover reduces damage: damage *= 1 - cover * cover_damage_scale.
@export_range(0.0, 2.0, 0.01) var cover_damage_scale: float = 1.0
## Range at which concealment has full effect; it scales linearly below this.
@export_range(10.0, 2000.0, 5.0) var conceal_full_effect_range_m: float = 300.0
## Spacing of line-of-sight ray samples, in metres.
@export_range(1.0, 50.0, 1.0) var los_raycast_step_m: float = 10.0
## Observer eye height above ground, in metres.
@export var los_attacker_eye_h_m: float = 1.6
## Target height above ground, in metres.
@export var los_target_h_m: float = 1.2
## Accuracy lost at worst weather: accuracy *= 1 - severity * penalty.
@export_range(0.0, 1.0, 0.01) var weather_acc_penalty_at_severity1: float = 0.4
## Accuracy lost when the attacker is moving.
@export_range(0.0, 1.0, 0.01) var moving_fire_penalty: float = 0.2
## Extra cover for a dug-in defender.
@export_range(0.0, 1.0, 0.01) var dug_in_cover_bonus: float = 0.15
## Accuracy never drops below this.
@export_range(0.01, 1.0, 0.01) var min_accuracy: float = 0.1
## Damage never drops below this.
@export_range(0.01, 1.0, 0.01) var min_damage: float = 0.1
## Log every modifier calculation.
@export var debug: bool = false
