extends Node
## Entry scene. Autoloads are ready by now; hand off to the splash screen.


func _ready() -> void:
	Router.reset_to.call_deferred(Router.SPLASH)
