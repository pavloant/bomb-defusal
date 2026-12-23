extends CanvasLayer
## Scene changes with a wipe. Autoload: Transition. STUB - see docs/DESIGN.md.

var is_busy: bool = false


func change_scene(path: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(path)
