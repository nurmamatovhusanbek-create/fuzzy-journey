## The tutorial's pointer: a brass ring and a faint glow around the real controls a step talks about, drawn above the dialog (the dialog's own dim stays under it). Ignores the mouse.
class_name TBSpotlight
extends Control

var rects: Array = []                       # global rects of what to ring

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_level = true
	z_index = 5                              # above the dialog it belongs to

func point_at(list: Array) -> void:
	rects = list
	var vp := get_viewport()
	if vp != null: size = vp.get_visible_rect().size
	position = Vector2.ZERO
	queue_redraw()

func _draw() -> void:
	for r in rects:
		var rc: Rect2 = (r as Rect2).grow(6.0)
		var ci := get_canvas_item(); var b := TBTokens.c("brass_lt"); var o: Rect2 = rc.grow(4.0)
		TBBz.outline(ci, TBBz.scoop(o.position.x, o.position.y, o.end.x, o.end.y, 9.0, 0.5), TBTokens.with_a(b, 0.35), 1.2)          # the same scooped corners as every plate
		TBBz.outline(ci, TBBz.scoop(rc.position.x, rc.position.y, rc.end.x, rc.end.y, 7.0, 0.5), TBTokens.with_a(b, 0.95), 2.0)
