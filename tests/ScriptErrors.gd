extends Logger
## Counts GDScript runtime errors for the tests. A bad call or a value of the
## wrong type stops only the function it happens in: the test carries on
## without the rest of its checks and could still report OK. push_error()
## and engine errors are not counted (tests cause those on purpose: a full
## disk, a broken file); the monkey test counts everything itself.
##   const ScriptErrors := preload("res://tests/ScriptErrors.gd")
##   var script_errors := ScriptErrors.new()
##   OS.add_logger(script_errors)          # first thing
##   failures += script_errors.report()    # last thing

var found: Array[String] = []
var _mutex := Mutex.new()


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type != ERROR_TYPE_SCRIPT:
		return
	_mutex.lock()
	found.append("%s:%d %s() %s %s" % [file, line, function, code, rationale])
	_mutex.unlock()


func _log_message(_message: String, _error: bool) -> void:
	pass


## Prints each one as a failure; returns how many there were.
func report() -> int:
	_mutex.lock()
	var list := found.duplicate()
	_mutex.unlock()
	for e in list:
		print("  FAIL script error: ", e)
	return list.size()
