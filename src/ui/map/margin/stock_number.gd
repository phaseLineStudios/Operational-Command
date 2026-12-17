class_name StockNumber
extends MarginPart
## The sheet's stock number and series code, as printed at its bottom right.


## A stock number for the sheet with id [param id]: the same one every time.
static func nsn(id: String) -> String:
	var h := absi(hash(id))
	return "NSN 7643-01-%03d-%04d" % [h % 1000, (h / 1000) % 10000]


func _draw() -> void:
	if model == null:
		return
	var t := model.data
	var fs := small_size()
	var x := size.x
	_text(nsn(t.id), Vector2(x, fs * 1.1), fs, 1.0)
	var code := (t.series + t.sheet.replace(" ", "")).to_upper()
	_text(code + "   EDITION " + t.edition, Vector2(x, fs * 2.4), fs, 1.0, true)
