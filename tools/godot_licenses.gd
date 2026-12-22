extends SceneTree
## Writes the license texts of the Godot engine that runs this script.
## Use: godot --headless --script res://tools/godot_licenses.gd -- <folder>
## `tools/release.sh` puts the files in each download.


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() != 1:
		printerr("Use: godot --headless --script res://tools/godot_licenses.gd -- <folder>")
		quit(1)
		return
	var folder: String = args[0]
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		printerr("Cannot make the folder %s" % folder)
		quit(1)
		return
	var ok: bool = _write(folder.path_join("GODOT-LICENSE.txt"), _engine_text())
	ok = _write(folder.path_join("GODOT-THIRD-PARTY.txt"), _third_party_text()) and ok
	quit(0 if ok else 1)


func _engine_text() -> String:
	return "Godot Engine %s\n\n%s\n" % [
		Engine.get_version_info().get("string", ""), Engine.get_license_text()]


## The copyright notices first, then the full text of each license.
func _third_party_text() -> String:
	var text: String = "Parts of the Godot Engine that come from other people\n\n"
	for entry: Dictionary in Engine.get_copyright_info():
		text += "== %s ==\n" % entry.get("name", "")
		for part: Dictionary in entry.get("parts", []):
			text += "Files: %s\n" % ", ".join(PackedStringArray(part.get("files", [])))
			for line: String in part.get("copyright", []):
				text += "Copyright: %s\n" % line
			text += "License: %s\n" % part.get("license", "")
		text += "\n"
	var licenses: Dictionary = Engine.get_license_info()
	var names: Array = licenses.keys()
	names.sort()
	for license_name: String in names:
		text += "\n==== License text: %s ====\n\n%s\n" % [license_name, licenses[license_name]]
	return text


func _write(path: String, text: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("Cannot write %s" % path)
		return false
	file.store_string(text)
	file.close()
	return true
