extends "res://tests/test_case.gd"
## Every string the game shows through tr() has a Chinese entry, entries keep
## their %d/%s placeholders, and the table holds nothing the game no longer uses.

const I18n = preload("res://scripts/core/i18n.gd")
const LevelLibrary = preload("res://scripts/core/level_library.gd")

const SOURCE_DIRS := ["res://scenes", "res://scripts"]


func _zh() -> Dictionary:
	return I18n.parse_table(FileAccess.get_file_as_string(I18n.TABLE_DIR + "zh.txt"))


func _consts(path: String) -> Dictionary:
	return (load(path) as GDScript).get_script_constant_map()


## Literal tr("...") / translate("...") calls plus the data shown through tr().
func _used_keys() -> Dictionary:
	var keys: Dictionary = {}
	var re := RegEx.create_from_string('(?:\\btr|\\.translate)\\("((?:[^"\\\\]|\\\\.)*)"\\)')
	for dir in SOURCE_DIRS:
		for path in _gd_files(dir):
			for m in re.search_all(FileAccess.get_file_as_string(path)):
				keys[m.get_string(1).c_unescape()] = path
	var settings: Dictionary = _consts("res://scenes/settings/settings.gd")
	keys[settings["RESET_TEXT"]] = "settings"
	keys[settings["RESET_CONFIRM"]] = "settings"
	keys[_consts("res://scenes/game/game.gd")["KEYS_HINT"]] = "game"
	for hint in _consts("res://scenes/levels/level_select.gd")["WORLD_HINTS"]:
		keys[hint] = "level_select"
	for section in _consts("res://scenes/credits/credits.gd")["SECTIONS"]:
		for text in section:
			if text != "":
				keys[text] = "credits"
	for w in LevelLibrary.WORLDS:
		keys[w["name"]] = "worlds"
	for i in LevelLibrary.count():
		keys[LevelLibrary.get_level(i).title] = "levels"
	return keys


func _gd_files(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var d := DirAccess.open(dir)
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		out.append_array(_gd_files(dir.path_join(sub)))
	return out


func test_every_used_string_has_chinese() -> void:
	var zh := _zh()
	var used := _used_keys()
	assert_true(used.size() > 80, "found only %d keys; is the scan broken?" % used.size())
	for key in used:
		assert_true(zh.has(key), "no Chinese for %s (from %s)" % [JSON.stringify(key), used[key]])


func test_no_stale_entries() -> void:
	var used := _used_keys()
	for key in _zh():
		assert_true(used.has(key), "zh.txt entry no longer used: %s" % JSON.stringify(key))


func test_placeholders_match() -> void:
	var re := RegEx.create_from_string("%[ds]")
	var zh := _zh()
	for key in zh:
		var a: Array = re.search_all(key).map(func(m: RegExMatch) -> String: return m.get_string())
		var b: Array = re.search_all(zh[key]).map(func(m: RegExMatch) -> String: return m.get_string())
		assert_eq(b, a, "placeholders differ for %s" % JSON.stringify(key))


func test_parse_table() -> void:
	var t := I18n.parse_table("# comment\n\nPlay\t开始\nA\\nB\t甲\\n乙\nbroken line\nEmpty\t\n")
	assert_eq(t.size(), 2)
	assert_eq(t["Play"], "开始")
	assert_eq(t["A\nB"], "甲\n乙")


func test_resolve() -> void:
	assert_eq(I18n.resolve("auto", "zh_CN"), "zh")
	assert_eq(I18n.resolve("auto", "zh-TW"), "zh")
	assert_eq(I18n.resolve("auto", "en_US"), "en")
	assert_eq(I18n.resolve("en", "zh_CN"), "en")
	assert_eq(I18n.resolve("zh", "en_US"), "zh")
	assert_eq(I18n.resolve("bogus", "fr"), "en")


## The bundled font is a subset; a new character in zh.txt needs
## tools/gen/subset_font.py rerun, or it would fall back to boxes on the web.
func test_cjk_font_covers_every_chinese_character() -> void:
	var font: Font = load(I18n.CJK_FONT)
	assert_true(font != null, "cannot load " + I18n.CJK_FONT)
	if font == null:
		return
	var missing: PackedStringArray = []
	for text in _zh().values():
		for i in text.length():
			var c: int = text.unicode_at(i)
			if c > 0x7F and not font.has_char(c) and not missing.has(String.chr(c)):
				missing.append(String.chr(c))
	assert_true(missing.is_empty(), "font lacks: %s (rerun tools/gen/subset_font.py)" % "".join(missing))


func test_install_adds_the_fallback() -> void:
	I18n.install()
	I18n.install()
	var count := 0
	for f in ThemeDB.fallback_font.fallbacks:
		if f.resource_path == I18n.CJK_FONT:
			count += 1
	assert_eq(count, 1, "the Chinese font is a fallback of the default font, once")


func test_translation_object() -> void:
	var t: Translation = I18n.make_translation({"Play": "开始"}, "zh")
	assert_eq(String(t.get_message("Play")), "开始")
	assert_eq(t.locale, "zh")
