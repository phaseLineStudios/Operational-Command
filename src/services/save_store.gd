class_name SaveStore
extends RefCounted
## Campaign saves on disk: one JSON file per save in [member dir], written atomically.

## Where saves live.
var dir: String


func _init(p_dir := "user://saves") -> void:
	dir = p_dir


## A new save of [param campaign_id], written to disk; [param save_name] empty names it by
## date.
func create(campaign_id: String, save_name := "") -> CampaignSave:
	var now := int(Time.get_unix_time_from_system())
	var s := CampaignSave.new()
	s.campaign_id = campaign_id
	s.save_id = "save_%d_%04d" % [now, randi() % 10000]
	while FileAccess.file_exists(_path(s.save_id)):
		s.save_id = "save_%d_%04d" % [now, randi() % 10000]
	s.save_name = save_name if save_name != "" else "Save " + Time.get_datetime_string_from_system()
	s.created_timestamp = now
	s.last_played_timestamp = now
	write(s)
	return s


## The save [param save_id], or null if it is missing or broken.
func read(save_id: String) -> CampaignSave:
	var r := DataFile.read(_path(save_id), CampaignSave.migrator())
	if not r.ok:
		Log.warn("saves", r.error)
		return null
	var s := CampaignSave.from_dict(r.reader)
	s.save_id = save_id
	return s


## Write [param s], stamped as last played now.
func write(s: CampaignSave) -> Error:
	DirAccess.make_dir_recursive_absolute(dir)
	s.last_played_timestamp = int(Time.get_unix_time_from_system())
	var err := DataFile.write(_path(s.save_id), CampaignSave.migrator(), s.to_dict())
	if err != OK:
		Log.error("saves", "cannot write save %s: %s" % [s.save_id, error_string(err)])
	return err


## Delete the save [param save_id]; true if it is gone.
func delete(save_id: String) -> bool:
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(_path(save_id))) == OK


## The saves of [param campaign_id], last played first.
func list(campaign_id: String) -> Array[CampaignSave]:
	var out: Array[CampaignSave] = []
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".json"):
			var s := read(file.get_basename())
			if s and s.campaign_id == campaign_id:
				out.append(s)
	out.sort_custom(
		func(a: CampaignSave, b: CampaignSave) -> bool:
			return a.last_played_timestamp > b.last_played_timestamp
	)
	return out


## The last played save of [param campaign_id], or null.
func last(campaign_id: String) -> CampaignSave:
	var saves := list(campaign_id)
	return saves[0] if not saves.is_empty() else null


func _path(save_id: String) -> String:
	return dir.path_join(save_id + ".json")
