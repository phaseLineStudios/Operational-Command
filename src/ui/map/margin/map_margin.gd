class_name MapMargin
extends Control
## The sheet's bottom margin, as on a 1:50,000 military sheet (see [constant LAYOUT]). Laid out
## across [member band], in map px.

## Each part's place as shares of the band: x, y, width, height, in the order of [member _list].
## Left to right as on the reference sheet: legend over the sheet's title; conversion graph and
## slope guide; declination diagram; scales, datum list, grid reference box and notices;
## boundaries, adjoining sheets, elevation guide and stock number.
const LAYOUT: Array[Rect2] = [
	Rect2(0.0, 0.0, 0.4, 0.88),  # legend
	Rect2(0.0, 0.9, 0.55, 0.1),  # sheet title
	Rect2(0.42, 0.0, 0.09, 0.42),  # conversion graph
	Rect2(0.42, 0.46, 0.09, 0.5),  # slope guide
	Rect2(0.52, 0.0, 0.085, 0.88),  # declination
	Rect2(0.61, 0.0, 0.22, 0.24),  # scales
	Rect2(0.61, 0.25, 0.22, 0.12),  # datum list
	Rect2(0.61, 0.38, 0.22, 0.32),  # grid reference box
	Rect2(0.61, 0.72, 0.22, 0.28),  # notices
	Rect2(0.85, 0.0, 0.15, 0.27),  # boundaries
	Rect2(0.85, 0.29, 0.15, 0.27),  # adjoining sheets
	Rect2(0.85, 0.58, 0.15, 0.33),  # elevation guide
	Rect2(0.85, 0.92, 0.15, 0.08),  # stock number
]

## The terrain the sheet shows.
var model: TerrainModel:
	set(v):
		model = v
		for part in _list:
			part.model = v

## The band under the map the margin fills, in map px.
var band := Rect2():
	set(v):
		band = v
		_layout()

## Body text size in px.
var text_size: int = 14:
	set(v):
		text_size = v
		for part in _list:
			part.text_size = v

## The legend, which lists the brushes and copies the contours.
var legend := MapLegend.new()
## The bar scales, which print the sheet's scale.
var scales := ScaleBars.new()
## The slope guide, which needs how often index contours come.
var slope := SlopeGuide.new()

var _list: Array[MarginPart] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list = [
		legend,
		SheetTitle.new(),
		ConversionGraph.new(),
		slope,
		DeclinationDiagram.new(),
		scales,
		SheetNotes.new(),
		GridReferenceBox.new(),
		SheetNotices.new(),
		BoundariesDiagram.new(),
		AdjoiningSheets.new(),
		ElevationGuide.new(),
		StockNumber.new(),
	]
	for part in _list:
		add_child(part)


## Redraw every part after the terrain changed.
func refresh() -> void:
	for part in _list:
		part.refresh()


func _layout() -> void:
	position = band.position
	size = band.size
	for i in _list.size():
		var r := LAYOUT[i]
		_list[i].position = (r.position * band.size).round()
		_list[i].size = (r.size * band.size).round()
		_list[i].refresh()
