extends SceneTree

# Run from the staged game directory so a missing PCK entry cannot fall
# through to the editor's copy of the same file.
func _initialize() -> void:
	var source := OS.get_cmdline_user_args()[0]
	var count := 0
	for name in DirAccess.get_files_at(source.path_join("assets")):
		if not name.ends_with(".png"):
			continue
		var mapping := ConfigFile.new()
		if mapping.load(source.path_join("assets/"+name+".import"))!=OK:
			push_error("Missing import for "+name)
			quit(1)
			return
		var path: String = mapping.get_value("remap","path","")
		var imported := source.path_join(path.trim_prefix("res://"))
		if path.is_empty() or not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=FileAccess.get_sha256(imported):
			push_error("Missing or outdated packed sprite "+name)
			quit(1)
			return
		count += 1
	print("Packed art verified ",count)
	quit(0 if count>0 else 1)
