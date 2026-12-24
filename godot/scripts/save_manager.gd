extends Node
class_name KingdomSaveManager

const SCHEMA_VERSION := 1
const SLOT_COUNT := 3
const LEGACY_PATH := "user://cat_kingdom.save"
var last_error := ""

func get_slot_path(slot: int) -> String:
	return "user://cat_kingdom_slot_%d.save" % clampi(slot, 1, SLOT_COUNT)

func slot_has_save(slot: int) -> bool:
	var safe_slot := clampi(slot, 1, SLOT_COUNT)
	if FileAccess.file_exists(get_slot_path(safe_slot)):
		return true
	return safe_slot == 1 and FileAccess.file_exists(LEGACY_PATH)

func has_any_save() -> bool:
	for slot in range(1, SLOT_COUNT + 1):
		if slot_has_save(slot):
			return true
	return false

func get_slot_summary(slot: int) -> String:
	if not slot_has_save(slot):
		return "ПУСТО"
	var config := load_config(slot)
	var day := int(config.get_value("progress", "game_day", 1))
	var coins := int(config.get_value("progress", "coins", 0))
	var story := int(config.get_value("progress", "story_stage", 0))
	return "ДЕНЬ %d · %d МОНЕТ · СЮЖЕТ %d" % [day, coins, story]

func load_config(slot: int) -> ConfigFile:
	var safe_slot := clampi(slot, 1, SLOT_COUNT)
	var config := ConfigFile.new()
	last_error = ""
	var path := get_slot_path(safe_slot)
	var load_error := config.load(path)
	if load_error == OK:
		var version := int(config.get_value("meta", "schema_version", 0))
		if version > SCHEMA_VERSION:
			last_error = "Слот %d создан более новой версией игры." % safe_slot
			push_warning(last_error)
			return ConfigFile.new()
		if version < SCHEMA_VERSION:
			_migrate_config(config, version)
			save_config(safe_slot, config)
		return config

	# Preserve the old single-file save from previous CAT KINGDOM Windows builds.
	if safe_slot == 1 and FileAccess.file_exists(LEGACY_PATH):
		var legacy := ConfigFile.new()
		var legacy_error := legacy.load(LEGACY_PATH)
		if legacy_error == OK:
			_migrate_config(legacy, 0)
			save_config(1, legacy)
			return legacy
		last_error = "Не удалось прочитать старое сохранение: %s" % error_string(legacy_error)
		push_warning(last_error)
	return ConfigFile.new()

func save_config(slot: int, config: ConfigFile) -> bool:
	var safe_slot := clampi(slot, 1, SLOT_COUNT)
	config.set_value("meta", "schema_version", SCHEMA_VERSION)
	config.set_value("meta", "saved_at", Time.get_datetime_string_from_system())
	var save_error := config.save(get_slot_path(safe_slot))
	if save_error != OK:
		last_error = "Не удалось сохранить слот %d: %s" % [safe_slot, error_string(save_error)]
		push_error(last_error)
		return false
	last_error = ""
	return true

func _migrate_config(config: ConfigFile, from_version: int) -> void:
	# Version 0 was the original flat ConfigFile. Its sections are retained as-is;
	# absent fields are supplied by the live game's defaults during load.
	if from_version < 1:
		config.set_value("meta", "schema_version", 1)
