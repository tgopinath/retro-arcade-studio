extends Node
## Offline-first analytics. Events go to an in-memory ring buffer and a
## rolling local log file. No network calls are made; a provider can be
## plugged in later via set_provider() (an object with `track(name, props)`).

const MAX_EVENTS := 200
const LOG_PATH := "user://analytics.log"
const LOG_MAX_BYTES := 256 * 1024

var events: Array[Dictionary] = []
var provider: Object = null
var enabled := true
var session_id := ""


func _ready() -> void:
	session_id = "%d-%d" % [Time.get_unix_time_from_system(), randi() % 10000]
	track("session_start", {"os": OS.get_name(), "version": ProjectSettings.get_setting("application/config/version")})


func set_provider(p: Object) -> void:
	provider = p


func track(event_name: String, props: Dictionary = {}) -> void:
	if not enabled:
		return
	var e := {"t": int(Time.get_unix_time_from_system()), "e": event_name, "p": props}
	events.append(e)
	if events.size() > MAX_EVENTS:
		events.pop_front()
	_append_log(e)
	if provider and provider.has_method("track"):
		provider.track(event_name, props)


func _append_log(e: Dictionary) -> void:
	var mode := FileAccess.READ_WRITE if FileAccess.file_exists(LOG_PATH) else FileAccess.WRITE
	var f := FileAccess.open(LOG_PATH, mode)
	if f == null:
		return
	if f.get_length() > LOG_MAX_BYTES:
		f.close()
		f = FileAccess.open(LOG_PATH, FileAccess.WRITE)
	f.seek_end()
	f.store_line(JSON.stringify(e))
	f.close()
