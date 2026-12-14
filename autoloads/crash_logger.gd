extends Node
## Autoload "CrashLogger" (must load first): mirrors every engine log and
## error line, with script backtraces, into a persistent file in user://
## so crashes can be traced after the fact. The engine default logger still
## prints everything to stdout/logcat; this sink only adds the file copy.
## Boot milestones are recorded through log_line() to bisect startup crashes.

const LOG_PATH := "user://math_duel_log.txt"

var _file_broken := false
var _writing := false


class _Sink:
	extends Logger
	var write_fn: Callable

	func _log_message(message: String, error: bool) -> void:
		if write_fn.is_valid():
			write_fn.call(("ERROR " if error else "") + message)

	func _log_error(message: String, function: String, line: int, file: String, code: String, _editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		if not write_fn.is_valid():
			return
		var text := "[ERR type=%d] %s @ %s:%d in %s() code=%s" % [error_type, message, file, line, function, code]
		for bt in script_backtraces:
			for i in range(bt.get_frame_count()):
				text += "\n  at %s:%d %s()" % [bt.get_frame_file(i), bt.get_frame_line(i), bt.get_frame_function(i)]
		write_fn.call(text)


func _ready() -> void:
	var sink := _Sink.new()
	sink.write_fn = Callable(self, "_append_file")
	OS.add_logger(sink)
	# Start each session with a fresh log file: keeps only the latest run,
	# which is the one needed when tracing a crash report.
	var fresh := FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if fresh:
		fresh.close()
	log_line("=== Math Duel boot ===")
	var gpu := OS.get_video_adapter_driver_info()
	log_line("engine=%s | os=%s %s | display=%s | renderer=%s | gpu=%s | data_dir=%s" % [
		Engine.get_version_info().get("string", "?"),
		OS.get_name(), OS.get_version(),
		DisplayServer.get_name(),
		ProjectSettings.get_setting("rendering/renderer/rendering_method", "?"),
		str(gpu),
		OS.get_data_dir(),
	])


## Records one milestone line. Goes through print() so it lands both in the
## log file (via the sink above) and on stdout/logcat (default logger).
func log_line(text: String) -> void:
	print("[BootLog] ", text)


func _append_file(text: String) -> void:
	if _file_broken or _writing:
		return
	_writing = true
	var stamp := Time.get_datetime_string_from_system(true)
	var mode := FileAccess.READ_WRITE if FileAccess.file_exists(LOG_PATH) else FileAccess.WRITE
	var f := FileAccess.open(LOG_PATH, mode)
	if f == null:
		_file_broken = true # stop trying: logcat still receives everything
		_writing = false
		return
	f.seek_end()
	f.store_line("[%s] %s" % [stamp, text])
	f.flush()
	f.close()
	_writing = false
