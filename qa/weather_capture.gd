extends SceneTree
## Desktop graphical capture, or a headless rehearsal of the same inputs.
func _initialize() -> void:
	var demo = load(ProjectSettings.globalize_path("res://../qa/weather_view.gd")).new()
	root.add_child.call_deferred(demo)
