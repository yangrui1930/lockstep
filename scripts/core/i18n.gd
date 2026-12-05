extends RefCounted
## Interface languages. English text is the key (tr("Levels")); other languages
## come from data/i18n/<code>.txt, one "English<TAB>translation" pair per line,
## with \n for line breaks and # for comments.
##
## The web build stays English: the built-in font has no Chinese glyphs and a
## browser page can't reach system fonts (decision 0007). Desktop builds fall
## back to the system's Chinese font.

const LANGUAGES: PackedStringArray = ["en", "zh"]
## Shown on the language switch, always in their own language.
const NAMES := {"en": "English", "zh": "中文"}
const TABLE_DIR := "res://data/i18n/"


static func parse_table(text: String) -> Dictionary:
	var out: Dictionary = {}
	for line in text.split("\n", false):
		if line.begins_with("#") or line.strip_edges().is_empty():
			continue
		var parts: PackedStringArray = line.split("\t", true, 1)
		if parts.size() != 2 or parts[1].is_empty():
			continue
		out[parts[0].replace("\\n", "\n")] = parts[1].replace("\\n", "\n")
	return out


static func make_translation(table: Dictionary, locale: String) -> Translation:
	var t := Translation.new()
	t.locale = locale
	for key in table:
		t.add_message(key, table[key])
	return t


## The language to show: a saved choice wins; "auto" follows the OS locale.
## Web builds are always English (no Chinese font there).
static func resolve(setting: String, os_locale: String, is_web: bool) -> String:
	if is_web:
		return "en"
	if LANGUAGES.has(setting):
		return setting
	return "zh" if os_locale.to_lower().begins_with("zh") else "en"


## Loads every non-English table into the TranslationServer once.
static func install() -> void:
	for code in LANGUAGES:
		if code == "en":
			continue
		var path: String = TABLE_DIR + code + ".txt"
		if not FileAccess.file_exists(path):
			push_warning("I18n: missing %s" % path)
			continue
		TranslationServer.add_translation(make_translation(parse_table(FileAccess.get_file_as_string(path)), code))
