extends Node
## Local save storage for the whole studio.
##
## All persistent data lives in one JSON file split into named sections
## ("settings", "scores", "economy", per-game sections, ...). Writes are
## debounced and atomic (temp file + rename), and are flushed when the app is
## paused or closed so Android process kills don't lose progress.
## export_blob()/import_blob() are the hook for optional cloud sync later.

signal saved
signal reset_done

const SAVE_VERSION := 1
const DEFAULT_PATH := "user://save_v1.json"
const FLUSH_DELAY := 0.75

var data: Dictionary = {}
var path := DEFAULT_PATH
var _dirty := false
var _timer := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_data()


## Returns a section dictionary, creating it if missing. Mutate it, then call mark_dirty().
func section(key: String) -> Dictionary:
	if not data.has(key) or typeof(data[key]) != TYPE_DICTIONARY:
		data[key] = {}
	return data[key]


func mark_dirty() -> void:
	_dirty = true
	_timer = 0.0


func _process(delta: float) -> void:
	if not _dirty:
		return
	_timer += delta
	if _timer >= FLUSH_DELAY:
		flush()


func flush() -> void:
	if not _dirty and FileAccess.file_exists(path):
		return
	data["_version"] = SAVE_VERSION
	data["_saved_at"] = int(Time.get_unix_time_from_system())
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("SaveManager: cannot write %s (%s)" % [tmp, FileAccess.get_open_error()])
		return
	f.store_string(JSON.stringify(data))
	f.close()
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))
	if err != OK:
		push_error("SaveManager: rename failed (%s)" % err)
		return
	_dirty = false
	saved.emit()


func load_data() -> void:
	data = {}
	if FileAccess.file_exists(path):
		var text := FileAccess.get_file_as_string(path)
		var parsed = JSON.parse_string(text)
		if typeof(parsed) == TYPE_DICTIONARY:
			data = _migrate(parsed)
		else:
			push_warning("SaveManager: save file unreadable, starting fresh")
			_backup_corrupt()
	_dirty = false


## Switch to another file (used by tests). Loads it immediately.
func use_path(new_path: String) -> void:
	flush()
	path = new_path
	load_data()


func reset_all() -> void:
	data = {}
	_dirty = true
	flush()
	reset_done.emit()


func export_blob() -> String:
	return JSON.stringify(data)


## Merge a blob from another device: keeps the larger value for numbers and
## the union for dictionaries, so neither device loses progress.
func import_blob(blob: String) -> bool:
	var parsed = JSON.parse_string(blob)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	data = _merge(data, parsed)
	mark_dirty()
	return true


func _merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate(true)
	for k in b:
		if not out.has(k):
			out[k] = b[k]
		elif typeof(out[k]) == TYPE_DICTIONARY and typeof(b[k]) == TYPE_DICTIONARY:
			out[k] = _merge(out[k], b[k])
		elif typeof(out[k]) in [TYPE_INT, TYPE_FLOAT] and typeof(b[k]) in [TYPE_INT, TYPE_FLOAT]:
			out[k] = max(out[k], b[k])
	return out


func _migrate(d: Dictionary) -> Dictionary:
	# Future versions add migration steps here keyed on d["_version"].
	return d


func _backup_corrupt() -> void:
	var g := ProjectSettings.globalize_path(path)
	DirAccess.rename_absolute(g, g + ".corrupt")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_PREDELETE:
		if _dirty:
			flush()


# --- typed helpers (JSON turns ints into floats) ---------------------------

static func as_int(v, fallback := 0) -> int:
	if typeof(v) in [TYPE_INT, TYPE_FLOAT]:
		return int(v)
	return fallback
