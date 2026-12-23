extends RefCounted

# Independent namespace. Old profiles and old replay slots remain read-only.
const SAVE := "user://festival_parade_v15.json"

static func read_profile() -> Dictionary:
	for path in [SAVE,SAVE+".prev"]:
		if not FileAccess.file_exists(path): continue
		var value = JSON.parse_string(FileAccess.get_file_as_string(path))
		if value is Dictionary and value.get("version") == 15 and value.get("run") is Dictionary and value.run.get("digest") is String and (value.get("best") is float or value.get("best") is int):
			return value
	return {"version":15,"best":0,"run":{}}

static func store(run: Dictionary, best: int) -> bool:
	var path := ProjectSettings.globalize_path(SAVE)
	var file := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not file: return false
	var encoded := JSON.stringify({"version":15,"best":best,"run":run})
	file.store_string(encoded)
	file.flush()
	var success := file.get_error() == OK
	file.close()
	if not success or FileAccess.get_file_as_string(path+".tmp") != encoded: return false
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path+".prev") and DirAccess.remove_absolute(path+".prev") != OK: return false
		if DirAccess.rename_absolute(path,path+".prev") != OK: return false
	return DirAccess.rename_absolute(path+".tmp",path) == OK


