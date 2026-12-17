class_name MapMargin
extends Control
## The sheet's bottom margin, as on a 1:50,000 military sheet: declination diagram and notes,
## bar scales and slope guide, grid reference box, elevation guide and adjoining sheets, and
## the legend of the brushes this sheet uses. Laid out across [member band], in map px.

## Columns as [left, right] shares of the band's width, and the parts' [top, bottom] shares of
## its height, in the order of [method _parts].
const LAYOUT: Array[Rect2] = [
	Rect2(0.0, 0.0, 0.18, 0.62),  # declination
	Rect2(0.0, 0.64, 0.18, 0.36),  # notes
	Rect2(0.2, 0.0, 0.28, 0.6),  # scales
	Rect2(0.2, 0.62, 0.28, 0.38),  # slope guide
	Rect2(0.5, 0.0, 0.21, 0.56),  # grid reference box
	Rect2(0.5, 0.6, 0.1, 0.4),  # elevation guide
	Rect2(0.61, 0.6, 0.1, 0.4),  # adjoining sheets
	Rect2(0.73, 0.0, 0.27, 1.0),  # legend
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

## The legend, which also needs the contour style.
var legend := MapLegend.new()
## The bar scales, which print the sheet's scale.
var scales := ScaleBars.new()

var _list: Array[MarginPart] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list = [
		DeclinationDiagram.new(),
		SheetNotes.new(),
		scales,
		SlopeGuide.new(),
		GridReferenceBox.new(),
		ElevationGuide.new(),
		AdjoiningSheets.new(),
		legend,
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
