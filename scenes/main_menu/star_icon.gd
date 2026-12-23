extends Control
## A single earned star, for counters.


func _draw() -> void:
	MenuKit.draw_star(self, Vector2(1, 1), true)
