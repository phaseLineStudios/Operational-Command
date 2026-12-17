class_name SheetNotices
extends MarginPart
## The sheet's notices: where to send corrections, its distribution, the light it can be read
## under, and its datum in large red letters.


func _draw() -> void:
	if model == null:
		return
	var fs := small_size()
	var w := size.x
	var y := float(fs)
	var center := HORIZONTAL_ALIGNMENT_CENTER
	var note := "USERS SHOULD REFER CORRECTIONS, ADDITIONS AND COMMENTS TO THE DIVISION ENGINEER."
	y = _paragraph(note, Vector2(0, y), w, fs, INK, center) + fs * 0.9
	_text("LIMITED DISTRIBUTION", Vector2(w * 0.5, y), text_size, 0.5, true, RED)
	y = _next(y, text_size)
	var limits := (
		"Distribution authorized to the Department of Defense and its contractors only. Refer"
		+ " other requests to the issuing agency. Destroy by any method that will prevent"
		+ " disclosure of contents."
	)
	y = _paragraph(limits, Vector2(0, y), w, fs, RED, center) + fs * 0.9
	_text("THIS MAP IS RED-LIGHT READABLE", Vector2(w * 0.5, y), fs, 0.5, true, RED)
	y = _next(y, fs)
	_text("THIS MAP IS BLUE/GREEN-LIGHT READABLE", Vector2(w * 0.5, y), fs, 0.5, true, BLUE)
	var big := roundi(heading_size() * 1.5)
	_text(model.data.datum, Vector2(w * 0.5, size.y - big * 0.2), big, 0.5, true, RED)
