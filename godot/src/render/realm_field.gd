## How far every place is from the next nation's land, and from the front of the player's wars, as a picture the map shader reads (`realm_tex`: r, g; 0 = on the line, 1 = REACH texels or
## more away). The GPU works it out in two sweeps, first along the rows and then along the columns, which is exact and cheap; it runs only when a border or a war changes, and only over
## the part of the world that changed. The three pictures are nested viewports: a child is always drawn before its parent, so the map that asks for it sees the finished field in the same frame.
class_name TBRealmField
extends SubViewport

const W := 2048
const H := 1024
const REACH := 16
const HEAD := "shader_type canvas_item;\nrender_mode unshaded, blend_disabled;\n"
static var CODE_OWN: String = HEAD + """
uniform sampler2D ids : filter_nearest, repeat_disable;
uniform sampler2D pal : filter_nearest, repeat_disable;
uniform ivec2 id_size = ivec2(4096, 2048);
void fragment() {
	ivec2 t = ivec2(floor(UV * vec2(%d.0, %d.0))) * (id_size.x / %d);
	vec4 c = texelFetch(ids, t, 0);
	int id = int(c.r * 255.0 + 0.5) + int(c.g * 255.0 + 0.5) * 256;
	vec4 o = texelFetch(pal, ivec2(id, 1), 0);
	COLOR = id == 0 ? vec4(0.0, 0.0, 0.0, 1.0) : vec4(o.rg, (8.0 + floor(o.b * 255.0 + 0.5)) / 255.0, 1.0);
}
""" % [W, H, W]
static var FUN: String = """
uniform sampler2D own : filter_nearest, repeat_disable;
const int REACH = %d;
ivec3 at(ivec2 t) { t.x = (t.x + %d) %% %d; vec4 c = texelFetch(own, ivec2(t.x, clamp(t.y, 0, %d)), 0); return ivec3(floor(c.rgb * 255.0 + 0.5)); }
bool land(ivec3 a) { return a.z >= 8; }
bool other(ivec3 a, ivec3 b) { return land(b) && a.xy != b.xy; }
bool front(ivec3 a, ivec3 b) { return (a.z == 9 && b.z == 10) || (a.z == 10 && b.z == 9); }
""" % [REACH, W, W, H - 1]
static var CODE_ROW: String = HEAD + FUN + """
void fragment() {
	ivec2 t = ivec2(floor(UV * vec2(%d.0, %d.0)));
	ivec3 a = at(t); vec2 d = vec2(1.0);
	if (land(a)) {
		float k = max(cos((0.5 - UV.y) * PI), 0.25) / float(REACH);
		for (int i = 1; i <= REACH * 2; i++) {
			float x = float(i) * k; if (x >= 1.0) break;
			ivec3 l = at(t - ivec2(i, 0)), r = at(t + ivec2(i, 0));
			if (d.x >= 1.0 && (other(a, l) || other(a, r))) d.x = x;
			if (front(a, l) || front(a, r)) { d.y = x; break; }
		}
	}
	COLOR = vec4(d, 0.0, 1.0);
}
""" % [W, H]
static var CODE_COL: String = HEAD + FUN + """
uniform sampler2D row : filter_nearest, repeat_disable;
void fragment() {
	ivec2 t = ivec2(floor(UV * vec2(%d.0, %d.0)));
	ivec3 a = at(t); vec2 d = vec2(1.0);
	if (land(a)) {
		d = texelFetch(row, t, 0).rg;
		for (int s = -1; s <= 1; s += 2) {
			for (int i = 1; i < REACH; i++) {
				float y = float(i) / float(REACH); if (y >= max(d.x, d.y)) break;
				ivec2 q = ivec2(t.x, clamp(t.y + s * i, 0, %d)); ivec3 b = at(q);
				vec2 h = texelFetch(row, q, 0).rg;
				if (other(a, b)) d.x = min(d.x, y); else if (b.xy == a.xy && h.x < 1.0) d.x = min(d.x, length(vec2(h.x, y)));
				if (front(a, b)) d.y = min(d.y, y); else if (b.xy == a.xy && h.y < 1.0) d.y = min(d.y, length(vec2(h.y, y)));
			}
		}
	}
	COLOR = vec4(d, 0.0, 1.0);
}
""" % [W, H, H - 1]

var _own: SubViewport
var _row: SubViewport
var _stages: Array = []                    # [viewport, clip, rect]
var updates := 0                           # for the tests

func setup(ids: Texture2D, pal: Texture2D, id_w: int, id_h: int) -> void:
	_row = SubViewport.new(); _own = SubViewport.new()
	add_child(_row); _row.add_child(_own)
	for a in [[_own, CODE_OWN], [_row, CODE_ROW], [self, CODE_COL]]:
		var vp: SubViewport = a[0]
		vp.disable_3d = true; vp.size = Vector2i(W, H); vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		var clip := Control.new(); clip.clip_contents = true; clip.size = Vector2(W, H)
		var r := ColorRect.new(); r.size = Vector2(W, H)
		var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = a[1]; r.material = m
		vp.add_child(clip); clip.add_child(r)
		_stages.append([vp, clip, r])
	var mo: ShaderMaterial = _stages[0][2].material
	mo.set_shader_parameter("ids", ids); mo.set_shader_parameter("pal", pal); mo.set_shader_parameter("id_size", Vector2i(id_w, id_h))
	for i in [1, 2]: _stages[i][2].material.set_shader_parameter("own", _own.get_texture())
	_stages[2][2].material.set_shader_parameter("row", _row.get_texture())

## draw the field again: all of it, or the texels in `area` and what lies within reach of them
func update(area: Rect2i = Rect2i(0, 0, W, H)) -> void:
	if area.size.x <= 0: return
	var y := Rect2i(area.position - Vector2i(REACH * 2, REACH), area.size + Vector2i(REACH * 4, REACH * 2)).intersection(Rect2i(0, 0, W, H))
	if y.position.x <= 0 or y.end.x >= W: y = Rect2i(0, y.position.y, W, y.size.y)                            # round the date line
	for st in _stages:
		var vp: SubViewport = st[0]
		var r := Rect2(y)
		if vp.render_target_update_mode == SubViewport.UPDATE_ONCE: r = r.merge(Rect2(st[1].position, st[1].size))      # one is still waiting to be drawn
		st[1].position = r.position; st[1].size = r.size; st[2].position = -r.position
		vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS if updates == 0 else SubViewport.CLEAR_MODE_NEVER
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	updates += 1
