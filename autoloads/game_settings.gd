extends Node
## Autoload "GameSettings": the single source of truth for persistent settings.
## Other systems read from here instead of keeping their own copies of the values.

signal changed

const SAVE_PATH := "user://math_duel_settings.cfg"
const SAVE_VERSION := 2
const DIFFICULTY_NAMES: Array[String] = ["Pemula", "Mudah", "Sedang", "Sulit", "Custom"]
const TIME_OPTIONS: Array[int] = [5, 10, 15, 20, 60]
const HP_OPTIONS: Array[int] = [5, 10, 20]
const DIFFICULTY_CUSTOM := 4

var difficulty := 0 # 0 Beginner, 1 Easy, 2 Medium, 3 Hard, 4 Custom (fresh installs start at Beginner)
var custom_ops: Array[bool] = [true, true, false, false] # +, -, x, /
var custom_digits := 1 # operand digit count for Custom mode (1-3)
var time_idx := 1 # 10 seconds per question
var hp_idx := 1 # 10 HP
var music_on := true
var sfx_on := true
var volume := 80
var character_idx := 0


func _ready() -> void:
	load_settings()
	apply_volume()
	CrashLogger.log_line("GameSettings ready (character_idx=%d)" % character_idx)


func time_limit() -> float:
	return float(TIME_OPTIONS[time_idx])


func max_hp() -> int:
	return HP_OPTIONS[hp_idx]


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		var ver := int(cfg.get_value("game", "version", 1))
		difficulty = clampi(int(cfg.get_value("game", "difficulty", 0)), 0, 4)
		if ver < 2 and difficulty <= 2:
			difficulty += 1 # legacy data: 0=Easy, 1=Medium, 2=Hard -> shift (Beginner added at the front)
		time_idx = clampi(int(cfg.get_value("game", "time_idx", 1)), 0, TIME_OPTIONS.size() - 1)
		hp_idx = clampi(int(cfg.get_value("game", "hp_idx", 1)), 0, HP_OPTIONS.size() - 1)
		music_on = bool(cfg.get_value("game", "music", true))
		sfx_on = bool(cfg.get_value("game", "sfx", true))
		volume = clampi(int(cfg.get_value("game", "volume", 80)), 0, 100)
		custom_ops = [
			bool(cfg.get_value("game", "custom_plus", true)),
			bool(cfg.get_value("game", "custom_minus", true)),
			bool(cfg.get_value("game", "custom_mul", false)),
			bool(cfg.get_value("game", "custom_div", false)),
		]
		custom_digits = clampi(int(cfg.get_value("game", "custom_digits", 1)), 1, 3)
		var char_count := CharacterCatalog.all().size()
		character_idx = clampi(int(cfg.get_value("game", "character", 0)), 0, maxi(char_count - 1, 0))


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "version", SAVE_VERSION)
	cfg.set_value("game", "difficulty", difficulty)
	cfg.set_value("game", "time_idx", time_idx)
	cfg.set_value("game", "hp_idx", hp_idx)
	cfg.set_value("game", "music", music_on)
	cfg.set_value("game", "sfx", sfx_on)
	cfg.set_value("game", "volume", volume)
	cfg.set_value("game", "custom_plus", custom_ops[0])
	cfg.set_value("game", "custom_minus", custom_ops[1])
	cfg.set_value("game", "custom_mul", custom_ops[2])
	cfg.set_value("game", "custom_div", custom_ops[3])
	cfg.set_value("game", "custom_digits", custom_digits)
	cfg.set_value("game", "character", character_idx)
	cfg.save(SAVE_PATH)
	changed.emit()


func apply_volume() -> void:
	if volume <= 0:
		AudioServer.set_bus_mute(0, true)
		AudioServer.set_bus_volume_db(0, -80.0)
	else:
		AudioServer.set_bus_mute(0, false)
		AudioServer.set_bus_volume_db(0, linear_to_db(float(volume) / 100.0))
