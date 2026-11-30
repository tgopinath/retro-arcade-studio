extends Node
## Entry scene. Autoloads are ready by now; hand off to the splash screen.
##
## Debug builds that include tests/ can start the performance probe instead:
##   adb shell run-as <pkg> sh -c 'echo "--secs=15" > files/perf_probe.flag'
## (or pass --perf-probe on the desktop command line). The flag file holds the
## probe's arguments and is deleted once read.

const PROBE := "res://tests/perf_probe.tscn"
const PROBE_FLAG := "user://perf_probe.flag"



func _ready() -> void:
	var args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	var flagged := OS.is_debug_build() and FileAccess.file_exists(PROBE_FLAG)
	if flagged:
		Engine.set_meta("probe_args", FileAccess.get_file_as_string(PROBE_FLAG).strip_edges().split(" ", false))
		DirAccess.remove_absolute(PROBE_FLAG)
	if OS.is_debug_build() and (flagged or "--perf-probe" in args) and ResourceLoader.exists(PROBE):
		get_tree().change_scene_to_file.call_deferred(PROBE)
		return
	Router.reset_to.call_deferred(Router.SPLASH)
