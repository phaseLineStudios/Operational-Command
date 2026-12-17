class_name SheetTitle
extends MarginPart
## The sheet's name, series and edition in large letters, as at the foot of the reference sheet.


func _draw() -> void:
	if model == null:
		return
	var t := model.data
	var parts: PackedStringArray = [t.name.to_upper()]
	if t.series != "":
		parts.append(t.series)
	if t.edition != "":
		parts.append("EDITION " + t.edition)
	var big := roundi(heading_size() * 1.6)
	_text("   ".join(parts), Vector2(0, size.y * 0.5 + big * 0.35), big, 0.0, true)
