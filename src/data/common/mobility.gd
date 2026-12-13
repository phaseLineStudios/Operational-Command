class_name Mobility
extends RefCounted
## How a unit moves; selects movement costs and pathfinding grids.
##
## The order matches the legacy files, which stored the profile as an index.

## Movement profile.
enum Profile { TRACKED, WHEELED, FOOT, RIVERINE }
