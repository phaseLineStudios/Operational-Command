class_name DateTimeField
extends HBoxContainer
## A date and time picked as numbers (year, month, day, hour, minute), so it is always valid;
## read and written as "YYYY-MM-DDTHH:MM:SS".

## The date or time was changed.
signal changed

var _parts: Array[SpinBox] = []


func _init() -> void:
	# year, month, day, hour, minute: [min, max, shown before it]
	var limits: Array[Array] = [
		[1900, 2100, ""], [1, 12, "-"], [1, 31, "-"], [0, 23, "  "], [0, 59, ":"]
	]
	for l in limits:
		if l[2] != "":
			var gap := Label.new()
			gap.text = l[2]
			add_child(gap)
		var spin := SpinBox.new()
		spin.min_value = l[0]
		spin.max_value = l[1]
		spin.custom_minimum_size.x = 96 if l[0] == 1900 else 64
		spin.value_changed.connect(_on_changed.unbind(1))
		add_child(spin)
		_parts.append(spin)
	_parts[0].tooltip_text = "Year"
	_parts[1].tooltip_text = "Month"
	_parts[2].tooltip_text = "Day"
	_parts[3].tooltip_text = "Hour (24 h)"
	_parts[4].tooltip_text = "Minute"


## Show [param iso], e.g. "1983-06-21T05:30:00" (seconds are dropped).
func set_text(iso: String) -> void:
	var d := Time.get_datetime_dict_from_datetime_string(iso, false)
	var keys: Array[String] = ["year", "month", "day", "hour", "minute"]
	for i in keys.size():
		var v: float = d.get(keys[i], _parts[i].min_value)
		_parts[i].set_value_no_signal(v)
	_fit_day()


## The date and time as "YYYY-MM-DDTHH:MM:00".
func text() -> String:
	var year := int(_parts[0].value)
	var month := int(_parts[1].value)
	var day := mini(int(_parts[2].value), days_in(year, month))
	return (
		"%04d-%02d-%02dT%02d:%02d:00"
		% [year, month, day, int(_parts[3].value), int(_parts[4].value)]
	)


## The number of days in [param month] (1 to 12) of [param year].
static func days_in(year: int, month: int) -> int:
	if month == 2 and year % 4 == 0 and (year % 100 != 0 or year % 400 == 0):
		return 29
	return [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month - 1]


func _on_changed() -> void:
	_fit_day()
	changed.emit()


# No 31 February: the day stops at the month's last.
func _fit_day() -> void:
	_parts[2].max_value = days_in(int(_parts[0].value), int(_parts[1].value))
