extends Node

signal locale_changed(locale: String)

const SUPPORTED_LOCALES := ["en"]
var _locale := "en"
var _catalogs: Dictionary = {}


func _ready() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://localization/en.json"))
	assert(data is Dictionary, "Localization catalog must be an object: en")
	_catalogs["en"] = data
	_locale = "en"
	TranslationServer.set_locale(_locale)


func get_locale() -> String:
	return _locale


func set_locale(locale: String) -> bool:
	if locale != "en":
		return false
	_locale = "en"
	TranslationServer.set_locale("en")
	return true


static func locale_for_system(_system_locale: String) -> String:
	return "en"


func t(key: String, placeholders: Dictionary = {}) -> String:
	var active: Dictionary = _catalogs.get("en", {})
	var value := str(active.get(key, key))
	for token: Variant in placeholders:
		value = value.replace("{%s}" % str(token), str(placeholders[token]))
	return value


func catalog(locale: String = "en") -> Dictionary:
	return (_catalogs.get(locale, _catalogs.get("en", {})) as Dictionary).duplicate(true)
