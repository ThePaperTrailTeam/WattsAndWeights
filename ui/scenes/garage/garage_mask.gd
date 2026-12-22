class_name GarageMask
extends Control
## Shows its children only inside some shapes. The sides of the shapes are hard.
## The garage uses it for the light: the lit room shows only where the light falls.

var shapes: Array[PackedVector2Array] = []:
	set(value):
		shapes = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_children = CanvasItem.CLIP_CHILDREN_ONLY


func _draw() -> void:
	for shape: PackedVector2Array in shapes:
		draw_colored_polygon(shape, Color.WHITE)
