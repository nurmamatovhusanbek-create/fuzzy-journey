## The world's rivers as smooth lines, drawn by the graphics card: one mesh of lon / lat points that the vertex shader turns with the globe (or lays on the flat map), so they stay sharp at
## every distance and cost the processor nothing while the camera moves. The picture (r = water, g = its bank) lies under the borders: the map shader reads it at the same pixel.
class_name TBRiverLayer
extends SubViewport

const CODE := """shader_type canvas_item;
render_mode unshaded, blend_add;
uniform vec2 ctr; uniform float lon0; uniform float slat0; uniform float clat0; uniform float merc0; uniform float radius; uniform float flat_scale; uniform int mode;
uniform float unit = 1.0;          // buffer pixels per stroke unit
uniform float dpp = 0.03;          // degrees per logical pixel at the view's centre
varying float e; varying float hw; varying float vz; varying float al;
vec3 place(vec2 ll, float lonc) {
	float la = radians(ll.y), lo = radians(ll.x);
	if (mode == 0) {
		float d = lo - lon0, c = cos(la), s = sin(la), cd = cos(d);
		return vec3(ctr.x + radius * c * sin(d), ctr.y - radius * (clat0 * s - slat0 * c * cd), slat0 * s + clat0 * c * cd);
	}
	float w = radians(lonc) - lon0; w -= TAU * floor(w / TAU + 0.5);
	return vec3(ctr.x + (w + lo - radians(lonc)) * flat_scale, ctr.y - (log(tan(PI * 0.25 + la * 0.5)) - merc0) * flat_scale, 1.0);
}
void vertex() {
	float rk = COLOR.g * 10.0;
	float close = smoothstep(0.050, 0.009, dpp);
	hw = mix(0.62, 1.75, close) * clamp(1.22 - rk * 0.105, 0.34, 1.2);                              // great rivers are wide, brooks a hair
	al = smoothstep(mix(0.150, 0.020, clamp((rk - 1.0) / 8.0, 0.0, 1.0)), mix(0.070, 0.009, clamp((rk - 1.0) / 8.0, 0.0, 1.0)), dpp);     // and brooks come in later
	hw *= unit; al *= clamp(hw * 2.2, 0.35, 1.0);
	float mid = COLOR.b * 360.0 - 180.0;                    // the line's own middle: all its points go to the same side of the flat map's seam
	vec3 a = place(VERTEX, mid), b = place(VERTEX + UV * 0.05, mid);
	vec2 d = b.xy - a.xy; d = length(d) > 1e-5 ? normalize(d) : vec2(1.0, 0.0);
	float r = hw + 1.4 * unit + 1.0;
	e = (COLOR.r * 2.0 - 1.0) * r; vz = a.z;
	VERTEX = al > 0.0 ? a.xy + vec2(-d.y, d.x) * e : vec2(-9.0);
}
void fragment() {
	if (vz < 0.02) discard;
	float x = abs(e);
	COLOR = vec4(clamp(hw - x + 0.5, 0.0, 1.0) * al, clamp((hw + 1.4 * unit - x) / (1.4 * unit), 0.0, 1.0) * al, 0.0, 1.0);
}
"""
static var _mesh: ArrayMesh
var mat: ShaderMaterial

static func _build() -> ArrayMesh:
	var raw := FileAccess.get_file_as_bytes("res://data/rivers.bin.gz").decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var V := PackedVector2Array(); var T := PackedVector2Array(); var C := PackedColorArray(); var I := PackedInt32Array()
	var o := 2; var k: float = 180.0 / 32767.0
	for li in raw.decode_u16(0):
		var rk: int = raw[o]; var n: int = raw.decode_u16(o + 1); o += 3
		var pts := PackedVector2Array(); pts.resize(n)
		for i in n: pts[i] = Vector2(raw.decode_s16(o + i * 4) * k, raw.decode_s16(o + i * 4 + 2) * k)
		o += n * 4
		var mid: float = (pts[n / 2].x + 180.0) / 360.0; var base := V.size()
		for i in n:
			var d: Vector2 = pts[mini(n - 1, i + 1)] - pts[maxi(0, i - 1)]
			d = d.normalized() if d.length() > 1e-6 else Vector2.RIGHT
			for side in 2:
				V.append(pts[i]); T.append(d); C.append(Color(float(side), float(rk) * 0.1, mid))
			if i > 0:
				var b: int = base + i * 2
				I.append_array(PackedInt32Array([b - 2, b - 1, b, b - 1, b + 1, b]))
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = V; a[Mesh.ARRAY_TEX_UV] = T; a[Mesh.ARRAY_COLOR] = C; a[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

func setup() -> void:
	if _mesh == null: _mesh = _build()
	disable_3d = true; transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED; render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	mat = ShaderMaterial.new(); mat.shader = Shader.new(); mat.shader.code = CODE
	var mi := MeshInstance2D.new(); mi.mesh = _mesh; mi.material = mat
	mi.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(mi)
	RenderingServer.canvas_item_set_custom_rect(mi.get_canvas_item(), true, Rect2(-1e6, -1e6, 2e6, 2e6))          # the vertex shader moves everything: never cull by the lon / lat box

func draw_view(px: Vector2i, params: Dictionary) -> void:
	if size != px: size = px
	for k in params: mat.set_shader_parameter(k, params[k])
	render_target_update_mode = SubViewport.UPDATE_ONCE
