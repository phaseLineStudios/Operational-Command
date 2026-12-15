class_name Weather
extends Resource
## Weather at mission start; drives visibility, spotting and ambience.

## Rain intensity, 0 (dry) to 50.
@export_range(0.0, 50.0, 0.05) var rain: float = 0.0
## Fog visibility distance in metres.
@export_range(0.0, 10000.0, 1.0) var fog_m: float = 8000.0
## Direction the wind blows from, in degrees.
@export_range(0.0, 360.0, 1.0) var wind_dir: float = 0.0
## Wind speed in metres per second.
@export_range(0.0, 110.0, 0.5) var wind_speed_m: float = 1.0


## Snow lies, and rain falls as snow, in [param month] (1 to 12): December to February.
static func winter(month: int) -> bool:
	return month in [12, 1, 2]


func to_dict() -> Dictionary:
	return {"rain": rain, "fog_m": fog_m, "wind_dir": wind_dir, "wind_speed_m": wind_speed_m}


static func from_dict(r: DictReader) -> Weather:
	var w := Weather.new()
	w.rain = r.number("rain", w.rain)
	w.fog_m = r.number("fog_m", w.fog_m)
	w.wind_dir = r.number("wind_dir", w.wind_dir)
	w.wind_speed_m = r.number("wind_speed_m", w.wind_speed_m)
	return w
