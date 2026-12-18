@icon("res://icons/TerrainBrush.svg")
class_name TerrainBrush
extends Resource
## How one kind of terrain feature (road, woodland, river, ...) is drawn and how
## it affects movement, line of sight and combat.
##
## Designers make one .tres per feature kind in res://assets/terrain_brushes/;
## its file name is the brush id that terrain files refer to.

## Geometry the brush is used with.
enum FeatureType { LINEAR, AREA, POINT }
## How lines and outlines are drawn. PATTERN follows [member dash_pattern].
enum DrawMode { SOLID, DASHED, DOTTED, HATCHED, SYMBOL_TILED, PATTERN }
## How tiled symbols are rotated.
enum SymbolAlign { ALONG_TANGENT, SCREEN_UP }
## Heading the brush is listed under in the map legend, in the legend's order.
enum LegendGroup {
	POPULATED_PLACES,
	ROADS,
	RAILROADS,
	BRIDGES,
	BOUNDARIES,
	CULTURAL,
	OBSTRUCTIONS,
	RELIEF,
	DRAINAGE,
	VEGETATION,
}

## Name shown in the map legend and editor palette.
@export var legend_title: String = ""
## Heading the brush is listed under in the map legend.
@export var legend_group: LegendGroup = LegendGroup.CULTURAL
@export var feature_type: FeatureType = FeatureType.LINEAR
@export var draw_mode: DrawMode = DrawMode.SOLID
## Draw order; higher draws on top.
@export var z_index: int = 0

@export_group("Outline")
@export var stroke_color: Color = Color(0.15, 0.85, 0.3, 0.9)
@export_range(0.5, 12.0, 0.5) var stroke_width_px: float = 2.0
@export var dash_px: float = 8.0
@export var gap_px: float = 6.0
## For [constant DrawMode.PATTERN]: alternating on and off lengths in px, repeated; an "on" of
## 0 is a dot. A line's casing stays solid under a patterned core.
@export var dash_pattern: PackedFloat32Array = []
## Cross ticks along a line every this many px (railways, boundaries); 0 for none.
@export var tick_spacing_px: float = 0.0
## Length of each cross tick in px.
@export var tick_length_px: float = 4.0
## Ticks on the left of the line's direction only (a boundary's inside).
@export var tick_one_side: bool = false
## A thin line down the middle of a line (a divided highway's median); transparent for none.
@export var centre_color: Color = Color(0, 0, 0, 0)
@export var centre_width_px: float = 1.0

@export_group("Fill (Area Features)")
@export var fill_color: Color = Color(0.1, 0.6, 0.2, 0.25)
## Printed as a halftone screen of ink dots covering this share of the paper, so from a little
## way off the fill reads as [member fill_color]; 0 prints it solid.
@export_range(0.0, 0.9, 0.05) var fill_screen: float = 0.0
@export var hatch_spacing_px: float = 8.0
@export var hatch_angle_deg: float = 45.0

@export_group("Symbol (Tiled)")
@export var symbol: Texture2D
@export var symbol_spacing_px: float = 24.0
@export var symbol_size_m: float = 1.0
@export var symbol_align: SymbolAlign = SymbolAlign.ALONG_TANGENT
## Points: print the ground's elevation beside the symbol (spot heights, benchmarks), as
## [member label_format] with the elevation for %d.
@export var label_elevation: bool = false
## Points: the elevation label's format ("(%d)" for a water surface).
@export var label_format: String = "%d"
## Points: height of the feature above the ground in m (obstructions); the label then gives the
## top's elevation and, below it, this height in brackets.
@export var height_m: float = 0.0
## Lines: width new lines of this brush get, in map px (roads: the road's width on the sheet);
## 0 draws them in the brush's own stroke.
@export var line_width_px: float = 0.0
## Points: text printed beside the symbol ("Tower", "Substation"); empty for none. A point's own
## [member TerrainPoint.label] replaces it.
@export var point_label: String = ""
## Points: colour of the label text.
@export var label_color: Color = Color(0.1, 0.09, 0.09)
## Points: label size relative to the map's label size.
@export var label_scale: float = 1.0

@export_group("Movement cost (multiplier)")
@export var mv_tracked: float = 1.0
@export var mv_wheeled: float = 1.0
@export var mv_foot: float = 1.0
@export var mv_riverine: float = 1.0

@export_group("LOS & Spotting")
## Fraction of visibility lost per metre of line of sight through the feature.
@export_range(0.0, 1.0, 0.01) var los_attenuation_per_m: float = 0.0
## Metres taken off spotting range for units inside the feature.
@export var spotting_penalty_m: float = 0.0

@export_group("Cover & Concealment")
## Fraction of incoming damage absorbed.
@export_range(0.0, 1.0, 0.05) var cover_reduction: float = 0.0
## How hard units inside are to spot, 0–1.
@export_range(0.0, 1.0, 0.05) var concealment: float = 0.0

@export_group("Special")
## (Roads) Routing preference multiplier; below 1 is preferred.
@export var road_bias: float = 1.0
## (Bridges) Max mass in tons that can cross; 0 = unlimited or not a bridge.
@export var bridge_capacity_tons: float = 0.0


## Movement cost multiplier for [param profile].
func movement_multiplier(profile: Mobility.Profile) -> float:
	match profile:
		Mobility.Profile.TRACKED:
			return mv_tracked
		Mobility.Profile.WHEELED:
			return mv_wheeled
		Mobility.Profile.FOOT:
			return mv_foot
		Mobility.Profile.RIVERINE:
			return mv_riverine
	return 1.0


## Visibility lost along [param length_m] of line of sight through this feature, 0–1.
func los_attenuation_for_length(length_m: float) -> float:
	return clampf(los_attenuation_per_m * maxf(length_m, 0.0), 0.0, 1.0)
