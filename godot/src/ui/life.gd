## What a control does when it is touched. One value per control and reason ("hot", "down", "on"...) runs from 0 to 1 and back over a tenth of a second, and the control draws itself
## between its two states instead of jumping from one to the other. Everything goes through TBFx: with Effects off or Reduce motion the value is simply 0 or 1.
## Nothing runs while nothing changes: a tween lives only until its value has arrived, so a still screen still draws no frames.
##
##   func _draw():
##       var hot: float = TBLife.follow(self, "hot", is_hovered())        # 0..1, eased; asks for the next frames itself while it moves
##       TBLife.press(self, is_pressed())                                  # the control gives under the finger and springs back
class_name TBLife
extends RefCounted

const IN := 0.10                       # to warm up
const OUT := 0.22                      # to cool down: slower, so a pointer passing over a row of buttons leaves a trail

## the eased value of `key` on this control; when `on` has changed since the last call it starts moving. Safe to call from _draw().
static func follow(c: Control, key: String, on: bool, t_in: float = IN, t_out: float = OUT, min_level: int = TBFx.LIGHT) -> float:
	var goal: float = 1.0 if on else 0.0
	var kv := StringName("life_" + key); var kg := StringName("life_" + key + "_to")
	if not c.has_meta(kg) or not TBFx.on(min_level) or not c.is_inside_tree():
		c.set_meta(kg, goal); c.set_meta(kv, goal)
		return goal
	if float(c.get_meta(kg)) != goal:
		c.set_meta(kg, goal)
		_run(c, key, float(c.get_meta(kv)), goal, t_in if on else t_out)
	return float(c.get_meta(kv))

## where the value stands now, without steering it
static func value(c: Control, key: String) -> float: return float(c.get_meta(StringName("life_" + key), 0.0))

static func _run(c: Control, key: String, from: float, to: float, secs: float) -> void:
	var kv := StringName("life_" + key); var kt := StringName("life_" + key + "_tw")
	var old: Variant = c.get_meta(kt) if c.has_meta(kt) else null
	if old is Tween and (old as Tween).is_valid(): (old as Tween).kill()
	var tw := c.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float): c.set_meta(kv, v); c.queue_redraw(), from, to, maxf(0.01, secs * absf(to - from)))
	c.set_meta(kt, tw)

## a value that runs once from 0 to 1 (a flash, a sweep of light) and rests at 0 again
static func flash(c: Control, key: String, secs: float = 0.4, min_level: int = TBFx.LIGHT) -> void:
	if not TBFx.on(min_level) or not c.is_inside_tree(): return
	var kv := StringName("life_" + key)
	var kt := StringName("life_" + key + "_tw")
	var old: Variant = c.get_meta(kt) if c.has_meta(kt) else null
	if old is Tween and (old as Tween).is_valid(): (old as Tween).kill()
	var tw := c.create_tween()
	tw.tween_method(func(v: float): c.set_meta(kv, v if v < 1.0 else 0.0); c.queue_redraw(), 0.0, 1.0, secs)
	c.set_meta(kt, tw)

## the control gives under the finger (to `to` of its size) and springs back when it is let go. The size of its box, and so the layout, does not change.
static func press(c: Control, down: bool, to: float = 0.955) -> void:
	if not c.has_meta("life_dn"): c.set_meta("life_dn", false)
	if bool(c.get_meta("life_dn")) == down: return
	c.set_meta("life_dn", down)
	if not TBFx.on(TBFx.LIGHT) or not c.is_inside_tree(): c.scale = Vector2.ONE; return
	c.pivot_offset = c.size * 0.5
	var old: Variant = c.get_meta("life_dn_tw") if c.has_meta("life_dn_tw") else null
	if old is Tween and (old as Tween).is_valid(): (old as Tween).kill()
	var tw := c.create_tween()
	if down: tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(c, "scale", Vector2(to, to), 0.06)
	else: tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(c, "scale", Vector2.ONE, 0.26)
	c.set_meta("life_dn_tw", tw)

## something new arrived here: the control swells and settles
static func pop(c: Control, by: float = 1.10, secs: float = 0.34) -> void:
	if not TBFx.on(TBFx.LIGHT) or not c.is_inside_tree(): return
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2(by, by)
	c.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(c, "scale", Vector2.ONE, secs)

## every button of the game presses, whoever drew it: one watcher on the tree
static func install(tree: SceneTree) -> void:
	if tree.has_meta("life"): return
	tree.set_meta("life", true)
	tree.node_added.connect(_on_added)
static func _on_added(n: Node) -> void:
	if not (n is BaseButton) or n.has_meta("life_btn"): return
	n.set_meta("life_btn", true)
	var b: BaseButton = n
	var wide := func() -> float: return clampf(1.0 - 7.0 / maxf(60.0, b.size.x), 0.90, 0.985)          # a wide row gives by the same few pixels as a small key
	b.button_down.connect(func(): TBLife.press(b, true, wide.call()))
	b.button_up.connect(func(): TBLife.press(b, false))
