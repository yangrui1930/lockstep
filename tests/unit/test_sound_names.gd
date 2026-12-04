extends "res://tests/test_case.gd"
## Every Audio.play("name") in the game's scripts must have a generated WAV, and
## every generated effect should be used somewhere. Audio.play ignores unknown
## names at runtime, so without this test a typo would just be silence.

const SFX_DIR := "res://assets/audio/sfx/"
const SCRIPT_DIRS := ["res://scenes", "res://scripts"]


func _scripts(dir: String, out: PackedStringArray) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_scripts(dir.path_join(d), out)


func _used_names() -> Dictionary:
	var re := RegEx.create_from_string("Audio\\.play\\(\"([a-z_]+)\"")
	var used: Dictionary = {}
	var files := PackedStringArray()
	for d in SCRIPT_DIRS:
		_scripts(d, files)
	for path in files:
		for m in re.search_all(FileAccess.get_file_as_string(path)):
			used[m.get_string(1)] = path
	return used


func test_every_played_sound_exists() -> void:
	var used := _used_names()
	assert_true(used.size() >= 10, "found %d sound names; is the regex still right?" % used.size())
	for sound in used:
		assert_true(ResourceLoader.exists(SFX_DIR + sound + ".wav"), "%s plays '%s' but %s%s.wav does not exist" % [used[sound], sound, SFX_DIR, sound])


func test_every_generated_sound_is_used() -> void:
	var used := _used_names()
	for f in DirAccess.get_files_at(SFX_DIR):
		if f.ends_with(".wav"):
			assert_true(used.has(f.get_basename()), "%s is generated but never played" % f)
