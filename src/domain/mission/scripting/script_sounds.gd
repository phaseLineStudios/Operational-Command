class_name ScriptSounds
extends RefCounted
## Sounds mission scripts play ([code]playSound[/code] / [code]stopSound[/code]): any sound file
## under [constant DIR], named without folder or extension. The HQ table plays them.

## A script started the sound [param sound_name] from [param path].
signal played(sound_name: String, path: String, loop: bool, volume_db: float)
## A script started [param sound_name] out in the world: [param place] is its azimuth (degrees,
## 0 north, 90 east), elevation (degrees above the horizon) and distance (metres).
signal played_at(sound_name: String, path: String, loop: bool, volume_db: float, place: Vector3)
## A script stopped the sound [param sound_name].
signal stopped(sound_name: String)

## Folder searched for sounds, with its subfolders.
const DIR := "res://audio"
const _EXTENSIONS: Array[String] = ["wav", "ogg", "mp3"]

static var _paths: Dictionary[String, String] = {}


## The file of sound [param sound_name], or "" if there is none.
static func path_of(sound_name: String) -> String:
	if _paths.is_empty():
		_scan(DIR)
	return _paths.get(sound_name, "")


## Every sound name scripts can play, sorted.
static func names() -> Array[String]:
	if _paths.is_empty():
		_scan(DIR)
	var out: Array[String] = _paths.keys()
	out.sort()
	return out


## Play [param sound_name]; false if there is no such sound.
func play(sound_name: String, loop := false, volume_db := 0.0) -> bool:
	var path := path_of(sound_name)
	if path.is_empty():
		return false
	played.emit(sound_name, path, loop, volume_db)
	return true


## Play [param sound_name] from [param place] (azimuth, elevation, distance); false if there
## is no such sound.
func play_at(sound_name: String, place: Vector3, loop := false, volume_db := 0.0) -> bool:
	var path := path_of(sound_name)
	if path.is_empty():
		return false
	played_at.emit(sound_name, path, loop, volume_db, place)
	return true


## Stop [param sound_name] if it is playing.
func stop(sound_name: String) -> void:
	stopped.emit(sound_name)


static func _scan(dir: String) -> void:
	for sub in DirAccess.get_directories_at(dir):
		_scan(dir.path_join(sub))
	for f in DirAccess.get_files_at(dir):
		var file := f.trim_suffix(".import").trim_suffix(".remap")  # exported games list these
		if file.get_extension().to_lower() in _EXTENSIONS:
			_paths[file.get_basename()] = dir.path_join(file)
