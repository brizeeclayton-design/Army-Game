extends Control
## The rubber band drawn while picking several soldiers.
@export var planner: Planner
func _process(_dt: float) -> void:
	queue_redraw()
func _draw() -> void:
	if planner and planner.boxing and planner.box.size.length() > 8.0:
		draw_rect(planner.box, Color(1, .8, .2, .12))
		draw_rect(planner.box, Color(1, .8, .2, .9), false, 2.0)
