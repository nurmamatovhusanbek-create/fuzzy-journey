## The tutorial's pointer: four brass corners round the real controls a step talks about, drawn above the dialog (the dialog's own dim stays under it). Ignores the mouse.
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

## controls that stand in one column or row are one thing to look at: one frame round all of them
static func groups(list: Array) -> Array:
	var out: Array = []
	for r in list:
		var rc: Rect2 = r
		var hit := false
		for i in out.size():
			if (out[i] as Rect2).grow(28.0).intersects(rc):
				out[i] = (out[i] as Rect2).merge(rc); hit = true; break
		if not hit: out.append(rc)
	return out

func _draw() -> void:
	var b := TBTokens.c("brass_lt")
	for r in groups(rects):                                                          # four corners, not a box: the control stays the thing you read
		var o: Rect2 = (r as Rect2).grow(10.0)
		var arm: float = clampf(minf(o.size.x, o.size.y) * 0.28, 10.0, 26.0)
		draw_rect(o, TBTokens.with_a(b, 0.05))
		for q in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			var c: Vector2 = o.position + o.size * q; var sx: float = 1.0 - 2.0 * q.x; var sy: float = 1.0 - 2.0 * q.y
			draw_polyline(PackedVector2Array([c + Vector2(arm * sx, 0), c, c + Vector2(0, arm * sy)]), TBTokens.with_a(TBTokens.BZ_SHADOW, 0.6), 4.0)
			draw_polyline(PackedVector2Array([c + Vector2(arm * sx, 0), c, c + Vector2(0, arm * sy)]), b, 2.0)
