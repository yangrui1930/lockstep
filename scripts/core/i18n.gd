extends RefCounted
## Interface languages. English text is the key (tr("Levels")); other languages
## come from data/i18n/<code>.txt, one "English<TAB>translation" pair per line,
## with \n for line breaks and # for comments.
##
## The built-in font has no Chinese glyphs, so a subset of Noto Sans SC is
## added as its fallback (decision 0007). Without it the web build would show
## boxes: a browser page can't reach system fonts.

const LANGUAGES: PackedStringArray = ["en", "zh"]
## Shown on the language switch, always in their own language.
const NAMES := {"en": "English", "zh": "中文"}
const TABLE_DIR := "res://data/i18n/"
## Only the characters data/i18n/zh.txt uses; regenerate with tools/gen/subset_font.py.
const CJK_FONT := "res://assets/fonts/NotoSansSC-Medium-subset.otf"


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


## The language to show: a saved choice wins; "auto" follows the OS (or
## browser) locale.
static func resolve(setting: String, os_locale: String) -> String:
	if LANGUAGES.has(setting):
		return setting
	return "zh" if os_locale.to_lower().begins_with("zh") else "en"


## Loads every non-English table into the TranslationServer and gives the
## default font a Chinese fallback. Call once at startup.
static func install() -> void:
	var cjk: Font = load(CJK_FONT)
	var base: Font = ThemeDB.fallback_font
	if cjk != null and base != null and not base.fallbacks.has(cjk):
		var chain: Array[Font] = base.fallbacks
		chain.append(cjk)
		base.fallbacks = chain
	for code in LANGUAGES:
		if code == "en":
			continue
		var path: String = TABLE_DIR + code + ".txt"
		if not FileAccess.file_exists(path):
			push_warning("I18n: missing %s" % path)
			continue
		TranslationServer.add_translation(make_translation(parse_table(FileAccess.get_file_as_string(path)), code))
