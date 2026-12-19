extends GdUnitTestSuite
## Every file in assets/third_party must have an entry in assets/credits.json (see ART.md).

const THIRD_PARTY := "res://assets/third_party"
const CREDITS := "res://assets/credits.json"
const IGNORED := [".gitkeep", "LICENSE", "LICENSE.txt", "OFL.txt"]


func test_every_third_party_file_is_credited() -> void:
	var credits = JSON.parse_string(FileAccess.get_file_as_string(CREDITS))
	assert_object(credits).is_not_null()
	var credited := {}
	for entry in credits.get("assets", []):
		for key in ["file", "title", "author", "source", "license"]:
			assert_bool(entry.has(key)).override_failure_message("credits entry missing %s: %s" % [key, entry]).is_true()
		credited[entry.get("file", "")] = true
	for file in _files(THIRD_PARTY):
		var rel := file.trim_prefix("res://")
		if file.get_file() in IGNORED or file.ends_with(".import"):
			continue
		assert_bool(credited.has(rel)).override_failure_message("%s has no entry in credits.json" % rel).is_true()


func _files(path: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(path):
		out.append(path.path_join(f))
	for d in DirAccess.get_directories_at(path):
		out.append_array(_files(path.path_join(d)))
	return out
