// Whole map in ONE fragment shader: orthographic globe or flat equirect, province borders,
// lens colours (via palette texture), selection/hover rings, relation patterns (war hatch, ally double line, own heavy line), atmosphere.
// Province IDs live in an RG8 texture (u16 little endian); colours/owners in a 4-row palette.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D ids : filter_nearest, repeat_disable;
uniform sampler2D pal : filter_nearest, repeat_disable;
uniform sampler2D coast : filter_linear, repeat_enable;      // R16F, half the id texture's size: distance in id texels (at 4096 wide) from a sea texel to the nearest land texel (data/coast.bin.gz)
uniform vec2 rect_size = vec2(1280.0, 720.0);
uniform vec2 ctr = vec2(640.0, 360.0);          // where the globe (or the flat map's centre) stands in the buffer: the middle, or off to one side on the title
uniform vec2 id_size = vec2(2048.0, 1024.0);
uniform float lon0 = 0.0;
uniform float lat0 = 0.3;
uniform float slat0 = 0.29552;      // sin(lat0), cos(lat0) and the Mercator y of lat0: worked out once on the CPU, not per pixel
uniform float clat0 = 0.95534;
uniform float merc0 = 0.3;
uniform float grid_k = 1.0;        // strength of the lat / long graticule (the title shows it faintly)
uniform float radius = 300.0;
uniform float flat_scale = 200.0;
uniform int mode = 0;            // 0 globe, 1 flat
uniform int sel_id = -1;         // province id (index+1) or -1
uniform int hover_id = -1;
uniform float sel_t = 1.0;        // 0..1 fade-in of the selection
uniform float sel_pulse = 0.0;    // 1 -> 0 right after a new selection: a cream flash on the province (0 = the old picture exactly)
uniform float hover_t = 0.0;      // 0..1 fade of the hover highlight
uniform int hover_prev = -1;      // province whose hover highlight is fading out
uniform float hover_prev_t = 0.0;
uniform int theme = 0;           // 0 standard, 1 parchment
uniform int hc = 0;              // 1 = high-contrast map: 2x borders, lifted land, black sea, no rim light
uniform int strong = 0;          // 1 = colour-vision / high-contrast: relation patterns at full strength
uniform float tpp_k = 1.0;       // buffer scale / the tier's nominal scale: the province lines fade by the nominal texels-per-pixel, so a sharper phone buffer does not make them appear earlier
uniform float lines_d1 = 0.0473;     // province lines start below this many degrees per logical px and are full at lines_d2 (country scale; see TBMapView.LINES_R0)
uniform float lines_d2 = 0.0326;
uniform float px_scale = 1.0;    // render resolution / logical resolution (patterns and strokes are in logical px)
uniform int outline_owner = -1;   // nation whose outer border is outlined in brass (the selected province's owner), others untouched
uniform int hi_owner = -1;       // nation lit on the pick screen (others dim), -1 none
uniform int quality = 2;         // 0 low, 1 medium, 2 high
uniform float dim_others = 0.0;   // 1 while orders are armed: land that is not a target (or the selection) recedes
uniform int atlas = 0;            // 1 = Atlas Ledger look (in game): sea-900 + graticule + coastal glow, fill-darkened nation borders, signal stroke on the player's land
uniform int signal_owner = -1;    // the player's nation (inner 2 px stroke in the accent colour)
uniform vec3 signal_col = vec3(0.89, 0.66, 0.29);
uniform float anim_t = 0.0;       // seconds, drives the marching dashes of the selection
uniform int marching = 1;         // 0 = static dashes (reduced motion)
uniform int tgt_any = 0;          // 1 while move / attack targets are lit
// ---- the painted look (TBMapView.relief): real ground under the nation colours, a sea with depth, smooth strokes. Pictures: tools/gen_relief.py
uniform sampler2D relief_tex : filter_linear_mipmap, repeat_enable;     // grey hill shading of land and sea floor; flat = 0.5
uniform sampler2D seabed_tex : filter_linear_mipmap, repeat_enable;     // depth of the sea, white = shallow; pure white south of 60 S = Antarctica
uniform sampler2D ground_tex : filter_linear_mipmap, repeat_enable;     // colour of the ground (square root)
uniform sampler2D cover_tex : filter_linear_mipmap, repeat_enable;      // r = rugged, g = trees, b = dunes: what the close-up detail is made of
uniform sampler2D lakes_tex : filter_linear_mipmap, repeat_enable;      // signed distance to a lake's shore (0.5 = shore, brighter = water)
uniform sampler2D river_tex : filter_nearest, repeat_disable;            // TBRiverLayer: the rivers of this very view, r = water, g = bank
uniform int river_on = 0;
uniform sampler2D realm_tex : filter_linear, repeat_enable;             // TBRealmField: r = how far another nation's land is, g = how far the front of the player's war is (1 = REALM_R texels or more)
uniform sampler2D lights_tex : filter_linear_mipmap, repeat_enable;     // city lights at night
uniform int realm_on = 0;
uniform sampler2DArray hi_tex : filter_linear_mipmap, repeat_disable;     // TBReliefTiles: hill shading (upper half of a layer) and snow (lower half), 16384 texels round the world
uniform sampler2D hi_index : filter_nearest, repeat_disable;               // tile -> r = layer, g = how far it has faded in
uniform int tiles_on = 0;
uniform float flag_k = 0.0;          // TBFlagLand: how far the countries are filled with their flags; the flags then stand in hi_tex, their places in rows 4 to 6 of the palette
uniform int relief = 0;           // 1 = the painted look
uniform float relief_wash = 1.0;  // how much of the ground's colour shows through (1 political and routes lens, 0 where the colour is the information)
uniform float lights = 0.0;       // strength of the city lights on the night side (0 before 1880)
uniform vec3 grade = vec3(1.0);   // the era's light
uniform float stars = 1.0;
// a province that changes hands: the new colour runs in from `cq_from` (id texels) with a burning edge
const int CQ = 6;
uniform int cq_n = 0;
uniform int cq_id[6];
uniform vec4 cq_col[6];           // rgb = the old colour, a = progress 0..1
uniform vec4 cq_from[6];          // xy = where it starts, z = how far it has to run, w = 1 conquest (embers), 0 = peaceful
uniform sampler2D backdrop : source_color, filter_linear_mipmap, repeat_disable;      // the painting behind the globe on the title and the New Game screens
uniform float backdrop_k = 0.0;    // how much of it shows; 0 = the night sky
uniform float backdrop_y = 0.5;    // the height of the painting that stays in view
uniform vec4 bg_color : source_color = vec4(0.022, 0.024, 0.028, 1.0);


// pixel -> lon/lat (radians). n = view-space normal on the globe (z toward viewer). false if off-map.
bool unproject(vec2 p, out float lon, out float lat, out vec3 n) {
	if (mode == 0) {
		vec2 d = (p - ctr) / radius;
		d.y = -d.y;
		float r2 = dot(d, d);
		if (r2 >= 1.0) return false;
		float z = sqrt(1.0 - r2);
		float s0 = slat0, c0 = clat0;
		lat = asin(clamp(z * s0 + d.y * c0, -1.0, 1.0));
		lon = lon0 + atan(d.x, z * c0 - d.y * s0);
		n = vec3(d, z);
		return true;
	}
	lon = lon0 + (p.x - ctr.x) / flat_scale;
	// Mercator: y = ln tan(pi/4 + lat/2)
	float my = merc0 - (p.y - ctr.y) / flat_scale;
	lat = 2.0 * atan(exp(my)) - PI * 0.5;
	n = vec3(0.0, 0.0, 1.0);
	return abs(my) <= 3.1316;                            // ln tan(pi/4 + 85.05 deg / 2)
}

vec2 tex_coord(float lon, float lat) {
	float u = lon / TAU + 0.5;
	u = u - floor(u);
	return vec2(u * id_size.x, (0.5 - lat / PI) * id_size.y);
}

// texels per screen pixel along x and y (the Jacobian of unproject() followed by tex_coord(), worked out in closed form instead of two more unprojections)
void tex_deriv(float lat, vec3 n, out vec2 dtx, out vec2 dty) {
	if (mode == 0) {
		float z = max(n.z, 0.02);
		float s0 = slat0, c0 = clat0;
		float w = clamp(z * s0 + n.y * c0, -1.0, 1.0);
		float ilat = 1.0 / sqrt(max(1.0 - w * w, 1e-6));
		float Y = z * c0 - n.y * s0;
		float ir = 1.0 / max(n.x * n.x + Y * Y, 1e-6);
		float k = 1.0 / radius;
		// a step of one pixel right: d = (k, 0); down: d = (0, -k)
		float dz_x = -n.x * k / z;
		float dz_y = n.y * k / z;
		float dw_x = s0 * dz_x, dw_y = s0 * dz_y - c0 * k;
		float dY_x = c0 * dz_x, dY_y = c0 * dz_y + s0 * k;
		float dlon_x = (Y * k - n.x * dY_x) * ir, dlon_y = (-n.x * dY_y) * ir;
		dtx = vec2(dlon_x / TAU * id_size.x, -dw_x * ilat / PI * id_size.y);
		dty = vec2(dlon_y / TAU * id_size.x, -dw_y * ilat / PI * id_size.y);
	} else {
		float k = 1.0 / flat_scale;
		dtx = vec2(k / TAU * id_size.x, 0.0);
		dty = vec2(0.0, cos(lat) * k / PI * id_size.y);
	}
}

int id_at(ivec2 t) {
	int w = int(id_size.x);
	t.x = ((t.x % w) + w) % w;
	t.y = clamp(t.y, 0, int(id_size.y) - 1);
	vec4 c = texelFetch(ids, t, 0);
	return int(c.r * 255.0 + 0.5) + int(c.g * 255.0 + 0.5) * 256;
}


// Bilinear-threshold smoothed province id: removes the texel staircase at high zoom.
// Ocean (id 0) is down-weighted so tiny islands do not vanish.
int smooth_id(vec2 t) {
	vec2 tt = t - 0.5;
	ivec2 b = ivec2(floor(tt));
	vec2 fr = tt - floor(tt);
	int i0 = id_at(b);
	int i1 = id_at(b + ivec2(1, 0));
	int i2 = id_at(b + ivec2(0, 1));
	int i3 = id_at(b + ivec2(1, 1));
	float w0 = (1.0 - fr.x) * (1.0 - fr.y);
	float w1 = fr.x * (1.0 - fr.y);
	float w2 = (1.0 - fr.x) * fr.y;
	float w3 = fr.x * fr.y;
	float s0 = w0 + (i1 == i0 ? w1 : 0.0) + (i2 == i0 ? w2 : 0.0) + (i3 == i0 ? w3 : 0.0);
	float s1 = (i1 == i0) ? 0.0 : w1 + (i2 == i1 ? w2 : 0.0) + (i3 == i1 ? w3 : 0.0);
	float s2 = (i2 == i0 || i2 == i1) ? 0.0 : w2 + (i3 == i2 ? w3 : 0.0);
	float s3 = (i3 == i0 || i3 == i1 || i3 == i2) ? 0.0 : w3;
	if (i0 == 0) s0 *= 0.7;
	if (i1 == 0) s1 *= 0.7;
	if (i2 == 0) s2 *= 0.7;
	if (i3 == 0) s3 *= 0.7;
	int best = i0; float bw = s0;
	if (s1 > bw) { best = i1; bw = s1; }
	if (s2 > bw) { best = i2; bw = s2; }
	if (s3 > bw) { best = i3; }
	return best;
}

// ---- close-zoom quality: when a texel covers several pixels the bilinear-threshold edge turns into visible diamonds.
// Here every candidate id gets a quadratic B-spline weight over a 3x3 neighbourhood and the heaviest wins: the borders
// become smooth curves. A little low-frequency domain warp then breaks the remaining straight runs (hand-drawn look).
float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}
int hq_id(vec2 t) {
	vec2 w2 = vec2(vnoise(t * 0.55), vnoise(t * 0.55 + vec2(17.3, 5.1))) - 0.5;
	vec2 tt = t + w2 * 0.9 - 0.5;                       // warp amplitude ~0.45 texel
	ivec2 b = ivec2(floor(tt + 0.5));
	vec2 f = tt - vec2(b);                               // -0.5 .. 0.5
	vec3 wx = vec3(0.5 * (0.5 - f.x) * (0.5 - f.x), 0.75 - f.x * f.x, 0.5 * (0.5 + f.x) * (0.5 + f.x));
	vec3 wy = vec3(0.5 * (0.5 - f.y) * (0.5 - f.y), 0.75 - f.y * f.y, 0.5 * (0.5 + f.y) * (0.5 + f.y));
	int cid[9];
	float cw[9];
	int n = 0;
	for (int j = 0; j < 3; j++) {
		for (int i = 0; i < 3; i++) {
			int id = id_at(b + ivec2(i - 1, j - 1));
			float w = wx[i] * wy[j] * (id == 0 ? 0.72 : 1.0);   // ocean down-weighted so thin islands survive
			bool found = false;
			for (int k = 0; k < n; k++) {
				if (cid[k] == id) { cw[k] += w; found = true; }
			}
			if (!found) { cid[n] = id; cw[n] = w; n++; }
		}
	}
	int best = cid[0]; float bw = cw[0];
	for (int k = 1; k < n; k++) {
		if (cw[k] > bw) { bw = cw[k]; best = cid[k]; }
	}
	return best;
}

int owner_of(int id) {
	if (id == 0) return 0;
	vec4 c = texelFetch(pal, ivec2(id, 1), 0);
	return int(c.r * 255.0 + 0.5) + int(c.g * 255.0 + 0.5) * 256;
}
float flags_of(int id) {
	if (id == 0) return 0.0;
	return floor(texelFetch(pal, ivec2(id, 1), 0).b * 255.0 + 0.5);
}

vec2 wrap_dt(vec2 d) {
	if (d.x > id_size.x * 0.5) d.x -= id_size.x;
	if (d.x < -id_size.x * 0.5) d.x += id_size.x;
	return d;
}


// ---- screen-space strokes. All distances are in LOGICAL px (ex / ey = texel offset of one logical px along screen x / y).
const vec2 D8[8] = vec2[8](vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0), vec2(0.7071, 0.7071), vec2(0.7071, -0.7071), vec2(-0.7071, 0.7071), vec2(-0.7071, -0.7071));

int sid(vec2 tt, bool hqf) {
	if (hqf) return hq_id(tt);
	if (quality >= 2) return smooth_id(tt);
	return id_at(ivec2(floor(tt)));
}

// distance (1..maxr px) from a pixel INSIDE province `target` to its border; 99 when farther
float edge_in(vec2 t, vec2 ex, vec2 ey, int target, bool hqf, int maxr) {
	for (int k = 1; k <= 5; k++) {
		if (k > maxr) break;
		float r = float(k);
		for (int i = 0; i < 8; i++) {
			if (sid(t + (ex * D8[i].x + ey * D8[i].y) * r, hqf) != target) return r;
		}
	}
	return 99.0;
}

// 1 = within `w` px inside the border of province `target`, 2 = within `wo` px outside it, 0 = elsewhere. A cheap nearest-texel probe rejects most pixels first.
float ring_of(vec2 t, vec2 ex, vec2 ey, int id, int target, bool hqf, float w, float wo) {
	float reach = max(w, wo) + 1.5;
	bool inside = id == target;
	bool near = false;
	for (int i = 0; i < 8; i++) {
		int c = id_at(ivec2(floor(t + (ex * D8[i].x + ey * D8[i].y) * reach)));
		if (inside) { if (c != target) near = true; }
		else if (c == target) near = true;
	}
	if (!near) return 0.0;
	if (inside) return edge_in(t, ex, ey, target, hqf, int(ceil(w))) <= w ? 1.0 : 0.0;
	for (int k = 1; k <= 3; k++) {
		if (float(k) > wo) break;
		for (int i = 0; i < 8; i++) {
			if (sid(t + (ex * D8[i].x + ey * D8[i].y) * float(k), hqf) == target) return 2.0;
		}
	}
	return 0.0;
}

// nearest border to another nation's LAND (the sea does not count): x = px distance (1..maxr, 99 none), y = that neighbour's relation class
vec2 nat_edge(vec2 t, vec2 ex, vec2 ey, int own, bool hqf, int maxr) {
	float reach = float(maxr) + 1.5;
	bool near = false;
	for (int i = 0; i < 8; i++) {
		int c = id_at(ivec2(floor(t + (ex * D8[i].x + ey * D8[i].y) * reach)));
		if (c != 0 && owner_of(c) != own) near = true;
	}
	if (!near) return vec2(99.0, 0.0);
	for (int k = 1; k <= 5; k++) {
		if (k > maxr) break;
		for (int i = 0; i < 8; i++) {
			int c = sid(t + (ex * D8[i].x + ey * D8[i].y) * float(k), hqf);
			if (c != 0 && owner_of(c) != own) return vec2(float(k), flags_of(c));
		}
	}
	return vec2(99.0, 0.0);
}

// distance (1..maxr px) from a pixel of nation `own` to the nearest pixel of anything else (sea, other nation, unowned land); 99 when farther
float own_edge(vec2 t, vec2 ex, vec2 ey, int own, bool hqf, int maxr) {
	bool near = false;
	float reach = float(maxr) + 1.5;
	for (int i = 0; i < 8; i++) {
		if (owner_of(id_at(ivec2(floor(t + (ex * D8[i].x + ey * D8[i].y) * reach)))) != own) near = true;
	}
	if (!near) return 99.0;
	for (int k = 1; k <= 3; k++) {
		if (k > maxr) break;
		for (int i = 0; i < 8; i++) {
			if (owner_of(sid(t + (ex * D8[i].x + ey * D8[i].y) * float(k), hqf)) != own) return float(k);
		}
	}
	return 99.0;
}

// the demo's sea: an objectBoundingBox radial gradient (cx 50 %, cy 45 %, r 75 %) over the map rect (+2000 margin each side), seen through the stage scale
vec3 sea_grad(vec2 lp, vec2 sz) {
	float ms = sz.y / 1000.0;
	vec2 c = vec2(0.5 * sz.x, 0.5 * sz.y + (286.0 - 520.0) * ms);
	float t = length(((lp - c) / ms) / vec2(4440.0, 3810.0));
	return mix(vec3(0.0627, 0.0980, 0.1333), vec3(0.0235, 0.0314, 0.0471), clamp(t, 0.0, 1.0));
}

// coverage (0..1) of a graticule line of the given step (degrees) at a point: about 1.5 px wide, dppx / dppy = degrees per logical px along longitude / latitude, gk = cos(lat) on the globe
float grat_cov(float lat_d, float lon_d, float step, float dppx, float dppy, float gk) {
	float dla = abs(fract(lat_d / step + 0.5) - 0.5) * step / max(dppy, 1e-6);
	float dlo = abs(fract(lon_d / step + 0.5) - 0.5) * step * gk / max(dppx, 1e-6);
	return max(clamp(1.5 - dla, 0.0, 1.0), clamp(1.5 - dlo, 0.0, 1.0));
}

// ==== the painted look ==============================================================================================================================
// Edges: near the ground (a texel covers more than a pixel or so) every id in a 3 x 3 neighbourhood gets a smooth B-spline weight. The border between the two heaviest runs where their
// weights are equal, so (difference of weights) / (its slope on the screen) IS the distance to the border in pixels: one evaluation gives lines of any width with clean edges.
struct Edge { int id; float nat; float coast; float prov; float war; float own; float hi; float sel; float tgt; vec2 tg; };          // distances in buffer pixels, 99 = none near

bool lit_tgt(int id) { return id != 0 && texelFetch(pal, ivec2(id, 3), 0).r > 0.5; }
bool hi_nation(int o) { return o != 0 && (o == hi_owner || o == outline_owner); }

// the dashes run round the land an army can reach, not round every district in it; an enemy district among them keeps its own line
bool tgt_edge(int a, int b) { bool la = lit_tgt(a), lb = lit_tgt(b); return la != lb || (la && lb && owner_of(a) != owner_of(b)); }
// one candidate neighbour: which strokes run between `id` and `c`, at distance d
void stroke_to(inout Edge e, int own, float fl, int c, float d, vec2 nrm) {
	int co = owner_of(c);
	if (e.id == 0 || c == 0) e.coast = min(e.coast, d);
	else if (co != own) {
		e.nat = min(e.nat, d);
		float cf = flags_of(c);
		if ((fl == 2.0 && cf == 1.0) || (cf == 2.0 && fl == 1.0)) e.war = min(e.war, d);
	} else e.prov = min(e.prov, d);
	if (signal_owner > 0 && ((c != 0 && co == signal_owner) != (e.id != 0 && own == signal_owner))) e.own = min(e.own, d);
	if ((hi_owner >= 0 || outline_owner >= 0) && hi_nation(co) != hi_nation(own)) e.hi = min(e.hi, d);
	if (sel_id > 0 && (c == sel_id || e.id == sel_id)) e.sel = min(e.sel, d);
	if (tgt_any == 1 && d < e.tgt && tgt_edge(e.id, c)) { e.tgt = d; e.tg = vec2(-nrm.y, nrm.x); }
}

Edge edges_near(vec2 t, vec2 dtx, vec2 dty) {
	vec2 wv = quality >= 2 ? (vec2(vnoise(t * 0.55), vnoise(t * 0.55 + vec2(17.3, 5.1))) - 0.5) * 0.9 : vec2(0.0);           // a little warp breaks the straight runs of the raster
	vec2 jx = dtx + clamp(dFdx(wv), vec2(-0.4), vec2(0.4)), jy = dty + clamp(dFdy(wv), vec2(-0.4), vec2(0.4));
	vec2 tt = t + wv - 0.5;
	ivec2 b = ivec2(floor(tt + 0.5));
	vec2 f = tt - vec2(b);
	vec3 wx = vec3(0.5 * (0.5 - f.x) * (0.5 - f.x), 0.75 - f.x * f.x, 0.5 * (0.5 + f.x) * (0.5 + f.x));
	vec3 wy = vec3(0.5 * (0.5 - f.y) * (0.5 - f.y), 0.75 - f.y * f.y, 0.5 * (0.5 + f.y) * (0.5 + f.y));
	vec3 gx = vec3(f.x - 0.5, -2.0 * f.x, 0.5 + f.x), gy = vec3(f.y - 0.5, -2.0 * f.y, 0.5 + f.y);
	int cid[9]; vec3 cw[9]; int n = 0;                                 // id; weight and its slope in texels
	for (int j = 0; j < 3; j++) {
		for (int i = 0; i < 3; i++) {
			int id = id_at(b + ivec2(i - 1, j - 1));
			vec3 w = vec3(wx[i] * wy[j], gx[i] * wy[j], wx[i] * gy[j]) * (id == 0 ? 0.72 : 1.0);
			bool found = false;
			for (int k = 0; k < n; k++) { if (cid[k] == id) { cw[k] += w; found = true; } }
			if (!found) { cid[n] = id; cw[n] = w; n++; }
		}
	}
	int m = 0;
	for (int k = 1; k < n; k++) { if (cw[k].x > cw[m].x) m = k; }
	Edge e = Edge(cid[m], 99.0, 99.0, 99.0, 99.0, 99.0, 99.0, 99.0, 99.0, vec2(1.0, 0.0));
	if (n == 1) return e;
	int own = owner_of(e.id); float fl = flags_of(e.id);
	for (int k = 0; k < n; k++) {
		if (k == m) continue;
		vec2 g = cw[m].yz - cw[k].yz;
		vec2 gs = vec2(dot(g, jx), dot(g, jy));
		float gl = max(length(gs), 1e-5);
		stroke_to(e, own, fl, cid[k], (cw[m].x - cw[k].x) / gl, gs / gl);
	}
	return e;
}

// far out a pixel covers several texels: eight probes on a circle, and the share of them that lies across a border is the line's coverage (turned back into a distance)
Edge edges_far(vec2 t, vec2 dtx, vec2 dty, float r) {
	Edge e = Edge(quality >= 2 ? smooth_id(t) : id_at(ivec2(floor(t))), 99.0, 99.0, 99.0, 99.0, 99.0, 99.0, 99.0, 99.0, vec2(1.0, 0.0));
	int own = owner_of(e.id); float fl = flags_of(e.id);
	float c_nat = 0.0, c_coast = 0.0, c_war = 0.0, c_own = 0.0, c_hi = 0.0, c_sel = 0.0, c_tgt = 0.0;
	vec2 nrm = vec2(0.0); bool mt = lit_tgt(e.id);
	for (int i = 0; i < 8; i++) {
		vec2 d = D8[i] * r;
		int c = id_at(ivec2(floor(t + dtx * d.x + dty * d.y)));
		if (c == e.id) continue;
		int co = owner_of(c);
		if (e.id == 0 || c == 0) c_coast += 1.0;
		else if (co != own) { c_nat += 1.0; float cf = flags_of(c); if ((fl == 2.0 && cf == 1.0) || (cf == 2.0 && fl == 1.0)) c_war += 1.0; }
		if (signal_owner > 0 && ((c != 0 && co == signal_owner) != (e.id != 0 && own == signal_owner))) c_own += 1.0;
		if ((hi_owner >= 0 || outline_owner >= 0) && hi_nation(co) != hi_nation(own)) c_hi += 1.0;
		if (sel_id > 0 && (c == sel_id || e.id == sel_id)) c_sel += 1.0;
		if (tgt_any == 1 && (mt || lit_tgt(c)) && tgt_edge(e.id, c)) { c_tgt += 1.0; nrm += D8[i]; }
	}
	// a straight edge at distance x leaves acos(x / r) / pi of the circle across it: x = r cos(pi share)
	float q = PI / 8.0;
	if (c_nat > 0.0) e.nat = r * cos(min(c_nat, 4.0) * q);
	if (c_coast > 0.0) e.coast = r * cos(min(c_coast, 4.0) * q);
	if (c_war > 0.0) e.war = r * cos(min(c_war, 4.0) * q);
	if (c_own > 0.0) e.own = r * cos(min(c_own, 4.0) * q);
	if (c_hi > 0.0) e.hi = r * cos(min(c_hi, 4.0) * q);
	if (c_sel > 0.0) e.sel = r * cos(min(c_sel, 4.0) * q);
	if (c_tgt > 0.0) { e.tgt = r * cos(min(c_tgt, 4.0) * q); if (length(nrm) > 0.01) { nrm = normalize(nrm); e.tg = vec2(-nrm.y, nrm.x); } }
	return e;
}
float line(float d, float halfw) { return clamp(halfw - d + 0.5, 0.0, 1.0); }          // coverage of a stroke centred on the border

float fbm2(vec2 p) { return vnoise(p) * 0.65 + vnoise(p * 2.13 + 7.7) * 0.35; }

// close to the ground the pictures run out of detail: crags, trees and dunes are made here, in the raster's own space, so they stand still under the camera. x = light, y = how much darker trees make it
vec2 ground_detail(vec2 t, vec3 cov, float tpp, float hs) {
	vec2 o = vec2(0.0);
	float a = smoothstep(0.55, 0.16, tpp);
	if (a <= 0.0) return o;
	if (cov.r > 0.03) {                                                 // crags: ridged noise lit from the north-west
		vec2 p = t * 1.55; vec2 l = vec2(-0.20, -0.20);
		p += (vec2(vnoise(t * 0.7), vnoise(t * 0.7 + 31.0)) - 0.5) * 1.6;
		float h0 = 1.0 - abs(fbm2(p) * 2.0 - 1.0), h1 = 1.0 - abs(fbm2(p + l) * 2.0 - 1.0);
		o.x += (h0 - h1) * 0.80 * cov.r * a;
	}
	if (cov.g > 0.06) {                                                 // trees: a crown in most cells of a jittered grid, light on its north-west side, a shadow to the south-east
		float b = smoothstep(0.34, 0.13, tpp);
		if (b > 0.0) {
			vec2 q = mat2(vec2(0.83, 0.56), vec2(-0.56, 0.83)) * t * 1.75 + (vec2(vnoise(t * 0.9), vnoise(t * 0.9 + 55.0)) - 0.5) * 1.1;      // turned and warped: no rows
			vec2 c = floor(q); float rnd = hash21(c + 3.7);
			float dens = clamp(cov.g * 1.15 - 0.16 + (vnoise(t * 0.45 + 90.0) - 0.5) * 0.9, 0.0, 1.0);
			if (rnd < dens) {
				vec2 d = fract(q) - 0.5 - (vec2(hash21(c + 11.0), hash21(c + 23.0)) - 0.5) * 0.44;
				float rr = 0.15 + 0.14 * hash21(c + 41.0); float soft = tpp * 1.75 * 0.8;
				float sh = 1.0 - smoothstep(rr - soft, rr + soft, length(d - vec2(0.09, 0.10)));
				float cr = 1.0 - smoothstep(rr - soft, rr + soft, length(d));
				o.x -= sh * (1.0 - cr) * 0.34 * b;
				o.x += cr * (0.05 - dot(d, vec2(0.7071)) * 1.15) * b;
				o.y += cr * 0.55 * b;
			}
		}
	}
	if (cov.b > 0.12) {                                                 // dunes: long warped crests
		float w = dot(t, vec2(0.86, 0.50)) * 5.2 + vnoise(t * 0.8) * 5.0 + vnoise(t * 2.6) * 1.2;
		float s = fract(w / 6.2832);
		o.x += (smoothstep(0.0, 0.72, s) - smoothstep(0.72, 1.0, s) - 0.42) * 0.17 * (cov.b - 0.12) * (1.0 - cov.r) * a * smoothstep(0.42, 0.18, tpp);
	}
	return o;
}

// the tile under a place: x = light (-0.5 .. 0.5), y = snow, z = how much of it is there
vec3 hi_ground(vec2 uv, float lod) {
	vec2 q = vec2(fract(uv.x), uv.y) * vec2(32.0, 16.0); vec2 c = min(floor(q), vec2(31.0, 15.0));
	vec2 ix = texelFetch(hi_index, ivec2(c), 0).rg;
	if (ix.g <= 0.0) return vec3(0.0);
	vec2 f = (q - c) * (512.0 / 520.0) + 4.0 / 520.0; float layer = floor(ix.r * 255.0 + 0.5); float l = clamp(lod, 0.0, 2.0);
	return vec3(textureLod(hi_tex, vec3(f.x, f.y * 0.5, layer), l).r - 128.0 / 255.0, textureLod(hi_tex, vec3(f.x, 0.5 + f.y * 0.5, layer), l).r, ix.g);
}

// the sea: colour by depth, the floor's shape, surf along the coast, the engraver's water lines, ice toward the poles. dpx = logical px to the nearest land
vec3 sea_paint(vec2 uv, vec2 t, float lod, float tpp, float dpx, float ms, float rings, float latd) {
	float d = textureLod(seabed_tex, uv, max(lod - 2.0, 0.0)).r;
	float fl = textureLod(relief_tex, uv, max(lod, 0.0)).r - 0.5;
	vec3 c = mix(vec3(0.046, 0.108, 0.158), vec3(0.060, 0.146, 0.204), smoothstep(0.02, 0.34, d));      // deep water is blue, not black; it turns green over the shelves
	c = mix(c, vec3(0.092, 0.212, 0.268), smoothstep(0.34, 0.66, d));
	c = mix(c, vec3(0.138, 0.285, 0.322), smoothstep(0.66, 0.92, d));
	c *= 1.0 + fl * 1.5;
	float x = dpx / (7.5 * ms);
	float near = clamp(1.0 - x / 5.0, 0.0, 1.0);
	c += vec3(0.022, 0.048, 0.050) * near * near;
	float ring = abs(fract(x) - 0.5) * 7.5 * ms;
	c += vec3(0.075, 0.105, 0.104) * near * near * rings * (1.0 - smoothstep(0.30, 1.10, ring));
	c = mix(c, vec3(0.620, 0.720, 0.690), 0.34 * (1.0 - smoothstep(0.6, 3.2, dpx / ms)) * (0.45 + 0.55 * rings));                    // surf
	if (quality >= 2) {
		float a = smoothstep(0.60, 0.18, tpp);                                 // a light swell once you are close
		if (a > 0.0) c *= 1.0 + (vnoise(vec2(t.x * 1.1 + t.y * 0.5, t.y * 3.4 - t.x * 0.7)) - 0.5) * 0.16 * a;
	}
	if (abs(latd) > 58.0) {
		float la = (t.x / id_size.x - 0.5) * TAU; vec2 pq = vec2(cos(la), sin(la)) * (90.0 - abs(latd)) * 11.4 + 300.0;      // seen from over the pole
		float ic = smoothstep(66.0, 82.0, abs(latd) + (latd < 0.0 ? 5.0 : 0.0) + (fbm2(pq * 0.045) - 0.5) * 13.0);           // pack ice, broken into floes at its edge
		float fr = smoothstep(0.42, 0.56, fbm2(pq * 0.35) + ic * 0.5 - 0.12);
		c = mix(c, vec3(0.560, 0.660, 0.730) * (0.90 + 0.25 * vnoise(pq * 0.9)), ic * fr * 0.62);
	}
	if (latd < -59.0) {
		float ant = smoothstep(0.955, 0.985, d);
		c = mix(c, vec3(0.700, 0.760, 0.810) * (1.0 + fl * 1.7), ant * 0.86);
		c *= 1.0 - 0.45 * smoothstep(0.93, 0.955, d) * (1.0 - ant);
	}
	return c;
}

// outside the globe: stars, the faint band of the Milky Way, the air lit from the upper left
vec3 space(vec2 p) {
	vec3 c = bg_color.rgb;
	if (mode != 0) return c;
	vec2 q = (p - ctr) / radius; float r = length(q);
	vec2 sp = p / px_scale;
	float sky = 1.0 - backdrop_k;
	if (backdrop_k > 0.0) {
		vec2 ts = vec2(textureSize(backdrop, 0)); float k = max(rect_size.x / ts.x, rect_size.y / ts.y); vec2 s = rect_size / (ts * k); vec2 f = p / rect_size;
		vec3 b = textureLod(backdrop, vec2(0.5, backdrop_y) * (1.0 - s) + f * s, max(-log2(k), 0.0)).rgb;
		float lit = mix(0.30, 0.74, smoothstep(0.02, 0.46, f.x)) * mix(0.62, 1.0, smoothstep(1.02, 0.62, f.y));       // darker behind the words at the left and the tools at the foot
		c = mix(c, b * lit * mix(0.58, 1.0, smoothstep(1.0, 1.55, r)), backdrop_k);                                   // and round the globe, so that it stands out
	}
	if (stars > 0.0 && quality >= 1 && sky > 0.02) {
		vec2 rot = vec2(sp.x * 0.88 + sp.y * 0.47, sp.y * 0.88 - sp.x * 0.47);
		float band = exp(-pow((rot.y - rect_size.y / px_scale * 0.16) / (rect_size.y / px_scale * 0.26), 2.0));
		float mist = fbm2(rot * vec2(0.0032, 0.0066) + 3.0) * fbm2(rot * vec2(0.011, 0.016) + 40.0);
		c += vec3(0.040, 0.043, 0.050) * band * smoothstep(0.10, 0.52, mist) * stars * sky;
		for (int k = 0; k < 2; k++) {
			float cell = k == 0 ? 23.0 : 61.0;
			vec2 g = floor(sp / cell); float h = hash21(g + float(k) * 71.0);
			float keep = k == 0 ? 0.20 + 0.30 * band : 0.34;
			if (h < keep) {
				vec2 o = vec2(hash21(g + 5.1), hash21(g + 9.7)) * 0.8 + 0.1;
				float dd = length(sp - (g + o) * cell); float m = hash21(g + 13.3); m = m * m * m;
				float br = (k == 0 ? 0.24 : 0.38) + 0.62 * m;
				vec3 tint = mix(vec3(0.72, 0.82, 1.0), vec3(1.0, 0.86, 0.68), hash21(g + 17.9));
				c += tint * br * exp(-dd * dd / (0.42 + 0.55 * m)) * stars * sky * (k == 0 ? 0.75 : 1.0);
				if (k == 1 && m > 0.55) c += tint * 0.10 * exp(-dd * 0.42) * stars * sky;
			}
		}
	}
	float side = 0.5 + 0.5 * dot(normalize(q + 1e-5), vec2(-0.66, -0.75));
	side = 0.30 + 0.90 * side * side;
	float h = max(r - 1.0, 0.0);
	float veil = clamp(exp(-h * 16.0) * side * 1.6, 0.0, 1.0);
	c *= 1.0 - 0.8 * veil;                                                  // the stars drown in the air
	c += vec3(0.50, 0.56, 0.60) * exp(-h * 64.0) * 0.52 * side;                   // the bright skin
	c += vec3(0.16, 0.21, 0.27) * exp(-h * 17.0) * 0.42 * side;
	c += vec3(0.045, 0.062, 0.088) * exp(-h * 5.0) * 0.45 * side;
	return c;
}

// the flag over a place: rgb, a = 1 where the land has one
vec4 flag_at(int id, vec2 uv, vec2 dx, vec2 dy) {
	vec4 c = floor(texelFetch(pal, ivec2(id, 6), 0) * 255.0 + 0.5);
	if (c.g < 1.0) return vec4(0.0);
	vec4 a = floor(texelFetch(pal, ivec2(id, 4), 0) * 255.0 + 0.5); vec4 b = floor(texelFetch(pal, ivec2(id, 5), 0) * 255.0 + 0.5);
	vec2 m = vec2(a.r + a.g * 256.0, a.b + a.a * 256.0) / 65535.0; vec2 s = vec2(b.r + b.g * 256.0, b.b + b.a * 256.0) / 32767.0;
	vec2 d = uv - m; d.x -= floor(d.x + 0.5);
	vec2 px = max(abs(dx), abs(dy)) / s * vec2(192.0, 128.0);                 // flag texels per pixel of the screen
	float l = clamp(log2(max(max(px.x, px.y), 1e-4)) - 0.35, 0.0, 6.0); vec2 e = vec2(0.5 * exp2(l)) / vec2(192.0, 128.0);
	vec2 q = clamp(d / s + 0.5, e, 1.0 - e) * vec2(192.0, 128.0) - 0.5; vec2 f = fract(q);                     // enlarged, the step between two texels is taken faster: a stripe keeps its edge
	q = (floor(q) + mix(f, f * f * f * (f * (f * 6.0 - 15.0) + 10.0), clamp(1.0 - l, 0.0, 1.0)) + 0.5) / vec2(192.0, 128.0);
	return vec4(textureLod(hi_tex, vec3(q, c.r), l).rgb, 1.0);
}

vec3 painted(vec2 p, vec2 lp, float ms, float lon, float lat, vec3 n, vec2 t) {
	vec2 dtx, dty;
	tex_deriv(lat, n, dtx, dty);
	float tpp = max(max(length(dtx), length(dty)), 0.0001);
	vec2 ex = dtx * px_scale, ey = dty * px_scale;                       // texels per logical px
	float tpl = max(length(ex), length(ey));
	float dpp = tpl * 360.0 / id_size.x;                                  // degrees per logical px
	float lines_k = clamp((lines_d1 - dpp) / (lines_d1 - lines_d2), 0.0, 1.0);
	float close = smoothstep(0.050, 0.011, dpp);                          // 0 = a continent on the screen, 1 = a few provinces
	float latd = degrees(lat);
	vec2 uv = vec2(t.x / id_size.x, clamp(t.y / id_size.y, 0.0, 1.0));
	float lod = log2(max(tpp * 8192.0 / id_size.x, 1e-4));                // mip level of an 8192 wide picture
	float sw = ms * px_scale;                                             // stroke unit in buffer px
	Edge e;
	if (tpp < 0.8) e = edges_near(t, dtx, dty);
	else e = edges_far(t, dtx, dty, max(1.25, 1.35 * sw));
	int id = e.id; int own = owner_of(id); float fl = flags_of(id);
	bool data = relief_wash < 0.5;                                        // a data lens: the colour is the information
	float dcoast = texture(coast, uv).r * (id_size.x / 4096.0) / max(0.5 * (length(ex) + length(ey)), 1e-5);
	float lake = quality >= 1 ? textureLod(lakes_tex, uv, max(lod - 1.0, 0.0)).r : 0.0;
	float txl = 6.0 / max(0.5 * (length(ex) + length(ey)), 1e-5);              // logical px per unit of the water fields
	float gk = mode == 0 ? cos(lat) : 1.0;
	float hs = textureLod(relief_tex, uv, max(lod - 0.35, 0.0)).r - 0.5;
	bool is_tgt = false;
	float wet = 0.0;                                                      // open water: the sun glints on it
	vec3 col;
	if (id == 0) {
		float rings = 0.25 + 0.75 * smoothstep(0.13, 0.05, dpp);
		col = sea_paint(uv, t, lod, tpp, dcoast, ms, rings, latd);
		wet = 1.0;
		float dppx = mode == 1 ? abs(ex.x) * 360.0 / id_size.x : dpp, dppy = mode == 1 ? abs(ey.y) * 360.0 / id_size.x : dpp;
		float w15 = smoothstep(28.0, 44.0, 15.0 / max(dppx, 1e-6));
		float g30 = grat_cov(latd, degrees(lon), 30.0, dppx, dppy, gk), g15 = w15 > 0.0 ? grat_cov(latd, degrees(lon), 15.0, dppx, dppy, gk) * w15 : 0.0;
		col = mix(col, vec3(0.72, 0.70, 0.62), max(g30, g15) * 0.10 * ms * grid_k * clamp(gk * 2.0, 0.0, 1.0));
		if (data) col = mix(vec3(dot(col, vec3(0.3, 0.5, 0.2))), col, 0.7) * 0.55;                       // the sea steps back
	} else {
		vec3 ink = texelFetch(pal, ivec2(id, 0), 0).rgb;
		// ---- the province changes hands: the new colour runs in from the attacker's side
		float ember = 0.0;
		for (int i = 0; i < cq_n; i++) {
			if (cq_id[i] != id) continue;
			vec2 dv = wrap_dt(t - cq_from[i].xy); dv.x *= cos(lat);
			float run = length(dv) / max(cq_from[i].z, 0.5) * 0.80 + (fbm2(t * 0.42) - 0.5) * 0.42 + (vnoise(t * 2.3) - 0.5) * 0.10;
			float k = cq_col[i].a * 1.42 - 0.18 - run;
			ink = mix(cq_col[i].rgb, ink, smoothstep(-0.015, 0.03, k));
			ember = cq_from[i].w * (exp(-max(k, 0.0) * 16.0) * smoothstep(-0.03, 0.01, k) + 0.35 * exp(-abs(k) * 9.0)) * smoothstep(1.0, 0.86, cq_col[i].a);
		}
		vec4 occ = texelFetch(pal, ivec2(id, 2), 0);
		if (occ.a > 0.5) {                                                  // held by an enemy: his colour in soft-edged bands
			float st = abs(mod(lp.x + lp.y, 14.0 * ms) - 7.0 * ms);
			ink = mix(ink, occ.rgb, clamp(st - 3.0 * ms + 0.5, 0.0, 1.0));
		}
		float dn = 1.0, df = 1.0;                                            // how far another nation / the front is: 0 on the border .. 1
		if (realm_on == 1) { vec2 rf = texture(realm_tex, uv).rg; dn = rf.r; df = rf.g; }
		vec3 cov = quality >= 1 ? textureLod(cover_tex, uv, max(lod - 2.0, 0.0)).rgb : vec3(0.0);
		vec2 det = quality >= 2 ? ground_detail(t, cov, tpp, hs) : vec2(0.0);
		vec2 uvg = uv; float grain = 0.0;
		if (quality >= 1 && tpp < 0.5) {                                         // the ground's colour is a small picture: near, its soft squares are broken up and get a grain
			vec2 tr = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * t;
			float na = vnoise(tr * 0.47), nb = vnoise(tr * 0.47 + 31.0), nk = smoothstep(0.5, 0.28, tpp);
			uvg += (vec2(na, nb) - 0.5) * nk * 2.6 / vec2(2048.0, 1024.0);
			grain = (vnoise(tr * 1.7 + vec2(na, nb) * 2.6) - 0.5 + (nb - 0.5) * 0.9) * nk;
		}
		vec3 gr = textureLod(ground_tex, uvg, max(lod - 2.0, 0.0)).rgb; gr *= gr;
		gr *= 1.0 + grain * 0.22;
		float white = smoothstep(0.42, 0.66, gr.b);                              // snow
		if (quality >= 1 && tiles_on == 1) {                                        // the fine tiles: every ridge, and snow only where the ground is high enough
			vec3 hg = hi_ground(uv, lod + 0.75);
			hg.z *= smoothstep(0.066, 0.052, dpp);
			hs = mix(hs, hg.x, hg.z);
			gr = mix(gr, vec3(0.300, 0.262, 0.226), white * hg.z);
			white = mix(white, hg.y, hg.z);
			gr = mix(gr, vec3(0.560, 0.600, 0.635), hg.y * hg.z * 0.86);
		}
		gr = mix(gr, gr * vec3(0.52, 0.62, 0.50), det.y);
		float light = 1.0 + (hs * mix(1.35, 1.75, close) + det.x) * mix(1.0, 0.65, white);
		light += grain * 0.035 * (1.0 - white);
		if (data) {
			col = ink * clamp(1.0 + hs * 0.95, 0.55, 1.4);
		} else {
			float lum = dot(ink, vec3(0.2126, 0.7152, 0.0722));
			vec3 full = max(mix(vec3(lum), ink, 1.34), vec3(0.0)) * 1.28;                         // the nation's ink
			float gl = dot(gr, vec3(0.30, 0.55, 0.15));
			vec3 tint = full * (0.66 + 1.10 * min(gl, 0.62));                                 // ... laid over the ground: woods stay dark, sand stays light under it
			float dpxn = dn * 16.0 * (id_size.x / 2048.0) / max(tpl, 1e-4);                     // logical px to the frontier
			float band = max(1.0 - smoothstep(0.0, 0.85, dn), 1.0 - smoothstep(0.0, 26.0 * ms, dpxn));      // colour gathers along the frontier, on the ground and on the screen
			float w = mix(0.68, 0.76, close);
			w = mix(w, 0.90, band * band);
			if (own == 0) w = 0.12;
			w *= 1.0 - mix(0.45, 0.24, close) * white;
			col = mix(gr * 1.05, tint, w);
			if (own == 0) col *= 0.80;
			float rim = realm_on == 1 && own != 0 ? exp(-dpxn / (5.0 * ms)) : 0.0;
			col += full * 0.16 * rim;                                                       // and lights up just inside the line
			if (df < 1.0) {                                                                // the front: heat that dies away from the line, uneven like fire
				float q = 1.0 - df; float fn = quality >= 2 ? 0.72 + 0.56 * fbm2(t * 0.30) : 1.0;
				float dpxf = df * 16.0 * (id_size.x / 2048.0) / max(tpl, 1e-4);              // ... and never wider than a finger on the screen
				float hot = min(q * q * q, 1.15 * exp(-dpxf / (15.0 * ms))) * fn;
				col = mix(col, vec3(0.80, 0.24, 0.085), clamp(hot * 0.78, 0.0, 0.74));
				col += vec3(0.42, 0.19, 0.045) * hot * hot * 0.55;
			}
		}
		if (flag_k > 0.0 && own != 0) {                                                   // the land is the flag: dyed into the ground, its white the white of bone
			vec4 f = flag_at(id, uv, dtx / id_size, dty / id_size);
			if (f.a > 0.0) {
				vec3 fc = mix(vec3(dot(f.rgb, vec3(0.2126, 0.7152, 0.0722))), f.rgb, 0.80) * vec3(0.845, 0.815, 0.755) + 0.026;
				fc *= 0.84 + 0.40 * clamp(dot(gr, vec3(0.30, 0.55, 0.15)), 0.0, 0.5);
				col = mix(col, fc, flag_k); light = mix(light, 1.0 + hs * 1.15, flag_k);
			}
		}
		col *= clamp(light, 0.34, 1.75);
		col += vec3(0.95, 0.44, 0.10) * ember;
		// ---- rivers and lakes
		if (quality >= 1) {
			float hush = data ? 0.35 : 1.0;
			if (river_on == 1) {
				vec2 rv = texelFetch(river_tex, ivec2(floor(p)), 0).rg;
				col *= 1.0 - 0.30 * min(rv.g, 1.0) * close * hush;
				col = mix(col, vec3(0.125, 0.255, 0.310), min(rv.r, 1.0) * 0.90 * hush);
			}
			float lk = (lake - 0.5) * 2.0 * txl;                                 // logical px inside the shore
			float la = clamp(lk + 0.5, 0.0, 1.0);
			if (la > 0.0) {
				vec3 lc = mix(vec3(0.150, 0.290, 0.325), vec3(0.070, 0.165, 0.215), smoothstep(0.0, 9.0 * ms, lk));
				lc = mix(lc, vec3(0.40, 0.44, 0.43), 0.24 * (1.0 - smoothstep(0.4, 2.2 * ms, lk)));
				if (data) lc = vec3(dot(lc, vec3(0.33))) * 0.55;
				col = mix(col, lc, la); wet = la;
			}
			col = mix(col, vec3(0.030, 0.045, 0.060), 0.60 * line(abs(lk) * px_scale, 0.5 * sw) * (lake > 0.02 ? 1.0 : 0.0) * hush);       // the shore
		}
		// ---- hover, selection, pick, orders
		is_tgt = lit_tgt(id);
		float hv = 0.0;
		if (quality >= 1) {
			if (hover_id > 0 && hover_t > 0.0 && ((own != 0 && own == owner_of(hover_id) && own != signal_owner) || id == hover_id)) hv = hover_t;
			if (hover_prev > 0 && hover_prev_t > 0.0 && ((own != 0 && own == owner_of(hover_prev) && own != signal_owner) || id == hover_prev)) hv = max(hv, hover_prev_t);
		}
		col *= 1.0 + 0.26 * hv; col += 0.014 * hv;
		if (id == sel_id) {
			col = mix(col, vec3(0.788, 0.635, 0.294) * (0.42 + 1.05 * min(dot(col, vec3(0.30, 0.55, 0.15)), 0.62)), 0.40 * sel_t);
			col = mix(col, vec3(0.937, 0.902, 0.812), 0.45 * sel_pulse * sel_pulse);
		}
		if (hi_owner >= 0) col = own == hi_owner ? min(col * 1.16 + 0.03, vec3(1.0)) : mix(vec3(dot(col, vec3(0.33))), col, 0.5) * 0.34;
		if (dim_others > 0.5 && !is_tgt && own != signal_owner && id != sel_id) col = mix(vec3(0.030, 0.052, 0.075), col, 0.42);
	}
	// ---- strokes
	vec3 INK = vec3(0.024, 0.030, 0.042);
	float far_ink = mix(1.0, 0.74, smoothstep(0.8, 2.0, tpp * tpp_k));
	far_ink = mix(far_ink, 1.0, flag_k);                                       // between two flags the line has to hold
	if (id != 0) {
		col *= 1.0 - 0.42 * lines_k * line(e.prov, 0.45 * sw) - 0.13 * lines_k * line(e.prov, 1.5 * sw);
		if (e.nat < 90.0) col *= 1.0 - 0.34 * (1.0 - smoothstep(0.0, 4.2 * sw, e.nat));                      // a soft shadow under the frontier
	}
	col = mix(col, INK, far_ink * max(line(e.nat, mix(0.72, 1.05, close) * sw), 0.92 * line(e.coast, mix(0.62, 0.80, close) * sw)));
	if (e.war < 90.0) {
		col = mix(col, vec3(0.90, 0.30, 0.12), line(e.war, 1.15 * sw));
		col += vec3(0.55, 0.30, 0.08) * line(e.war, 0.35 * sw);
	}
	if (e.own < 90.0) {                                                        // your frontier: brass, lighter down the middle
		col = mix(col, INK, 0.60 * line(e.own, 1.6 * sw));
		col = mix(col, vec3(0.735, 0.570, 0.245), line(e.own, 0.85 * sw));
		col = mix(col, vec3(0.965, 0.850, 0.570), 0.75 * line(e.own, 0.35 * sw));
	}
	if (e.hi < 90.0 && !(signal_owner > 0 && outline_owner == signal_owner && hi_owner < 0)) col = mix(col, vec3(0.937, 0.902, 0.812), line(e.hi, 1.20 * sw));
	if (e.sel < 90.0) {
		col = mix(col, INK, 0.75 * sel_t * line(e.sel, 2.3 * sw));
		col = mix(col, vec3(0.965, 0.935, 0.850), sel_t * line(e.sel, 1.35 * sw));
	}
	if (tgt_any == 1) {
		if (e.tgt < 90.0) {
			float ph = mod(dot(lp, e.tg), 13.0 * ms);
			col = mix(col, INK, 0.6 * line(e.tgt, 2.2 * sw));
			col = mix(col, vec3(0.960, 0.840, 0.530), line(e.tgt, 1.35 * sw) * clamp(8.0 * ms - ph + 0.5, 0.0, 1.0));
		}
		if (!is_tgt) {                                                          // light spills round the lit targets
			float gl = 0.0;
			for (int i = 0; i < 8; i++) {
				vec2 dv = ex * D8[i].x + ey * D8[i].y;
				if (lit_tgt(id_at(ivec2(floor(t + dv * 3.0))))) gl += 0.0625;
				if (lit_tgt(id_at(ivec2(floor(t + dv * 7.0))))) gl += 0.0375;
			}
			col = mix(col, vec3(0.898, 0.780, 0.478), clamp(gl, 0.0, 1.0) * 0.5);
		} else if (id != sel_id) col = col * 1.10 + vec3(0.040, 0.030, 0.012);
	}
	// ---- light
	if (mode == 0) {
		vec3 L = normalize(vec3(-0.46, 0.46, 0.76));
		float nl = dot(n, L);
		float out_k = smoothstep(0.075, 0.125, dpp / max(n.z, 0.2));                      // the whole globe is in view: day and night; close in the light is even
		float day = 0.60 + 0.52 * max(nl, 0.0);
		col *= mix(mix(0.86, 1.06, smoothstep(0.0, 1.0, nl)), day * smoothstep(-0.34, 0.42, nl) + 0.05, out_k * 0.92 + 0.08);
		if (lights > 0.0 && quality >= 1 && nl < 0.42) {
			float cl = textureLod(lights_tex, uv, max(lod - 1.6, 0.0)).r; float hz = textureLod(lights_tex, uv, lod + 1.2).r;       // the lamps, and their haze round the great cities
			col += (vec3(1.0, 0.80, 0.46) * pow(clamp(cl * 2.4, 0.0, 1.0), 1.4) * 1.5 + vec3(1.0, 0.58, 0.22) * hz * 1.1) * lights * smoothstep(0.42, 0.02, nl) * out_k;
		}
		if (wet > 0.0) {                                                            // the sun on open water
			vec3 hv = normalize(L + vec3(0.0, 0.0, 1.0)); float sp = max(dot(n, hv), 0.0);
			col += (vec3(0.52, 0.60, 0.56) * pow(sp, 90.0) * 0.30 + vec3(0.22, 0.40, 0.46) * pow(sp, 14.0) * 0.24) * wet * (data ? 0.4 : 1.0) * mix(0.35, 1.0, out_k);
		}
		float r = length(n.xy); float rim = 1.0 - n.z;
		float side = clamp(0.5 + 0.6 * dot(n.xy, vec2(-0.66, 0.75)), 0.0, 1.0);
		float air = pow(rim, 2.6) * (0.25 + 0.75 * side);
		col = mix(col, vec3(0.235, 0.440, 0.620), clamp(air * 0.80, 0.0, 0.72));                      // seen edge-on, the land sinks into the air
		col += vec3(0.30, 0.52, 0.66) * pow(rim, 9.0) * 0.55 * side;
		float edge = clamp((1.0 - r) * radius, 0.0, 1.0);
		if (edge < 1.0) col = mix(space(ctr + normalize(p - ctr) * radius), col, edge);
	}
	col *= grade;
	float gn = hash21(floor(p) + 0.5) - 0.5;                                     // half a step of noise: no bands in the dark sea
	return clamp(col + gn / 255.0, 0.0, 1.0);
}

void fragment() {
	float ms = rect_size.y / px_scale / 1000.0;           // the demo's map scale on the stage (cam.ms = H / 1080 * 1.08 at H = stage height)
	vec2 p = UV * rect_size;
	vec2 lp = p / px_scale;                              // logical px: pattern pitch and stroke widths
	float lon, lat;
	vec3 n;
	if (!unproject(p, lon, lat, n)) {
		vec3 c = bg_color.rgb;
		if (relief == 1 && atlas == 1) c = space(p);
		else if (mode == 0 && hc == 0) {
			float r = length((p - ctr) / radius);
			float glow = smoothstep(1.14, 1.0, r);
			c += vec3(0.16, 0.27, 0.46) * glow * 0.5;
		}
		COLOR = vec4(c, 1.0);
	} else {
		vec2 t = tex_coord(lon, lat);
		if (relief == 1 && atlas == 1) COLOR = vec4(painted(p, lp, ms, lon, lat, n, t), 1.0);
		else {
		ivec2 ti = ivec2(floor(t));
		vec2 f = t - floor(t);
		// texels per screen pixel (finite differences; robust at the lon seam)
		vec2 dtx, dty;
		tex_deriv(lat, n, dtx, dty);
		float tpp = max(max(length(dtx), length(dty)), 0.0001);
		float tpp_s = tpp * tpp_k;                           // the same, in nominal buffer pixels: stroke fades (province lines, ink, line weight)
		bool hq = quality >= 2 && tpp < 0.5;                 // a texel spans two or more pixels
		int id = hq ? hq_id(t) : ((quality >= 2) ? smooth_id(t) : id_at(ti));
		vec2 ex = dtx * px_scale;                            // texel step of one logical px
		vec2 ey = dty * px_scale;
		float dpp_l = max(length(ex), length(ey)) * 360.0 / id_size.x;      // degrees per logical px
		float lines_k = clamp((lines_d1 - dpp_l) / (lines_d1 - lines_d2), 0.0, 1.0);   // province lines: 0 far out, 1 at country scale and closer

		vec3 col;
		vec3 acc = atlas == 1 ? signal_col : vec3(0.95, 0.77, 0.32);
		int own = owner_of(id);
		float fl = flags_of(id);
		if (id == 0) {
			float lat_d = degrees(lat), lon_d = degrees(lon);
			col = mix(vec3(0.045, 0.11, 0.24), vec3(0.07, 0.17, 0.34), clamp(1.0 - abs(lat) / (PI * 0.5), 0.0, 1.0));
			if (theme == 1) col = mix(vec3(0.62, 0.70, 0.72), vec3(0.70, 0.76, 0.76), clamp(1.0 - abs(lat) / (PI * 0.5), 0.0, 1.0));
			if (hc == 1) col = vec3(0.0, 0.015, 0.04);
			// faint graticule every 15 degrees
			float gl = min(abs(fract(lat_d / 15.0 + 0.5) - 0.5) * 15.0, abs(fract(lon_d / 15.0 + 0.5) - 0.5) * 15.0 * cos(lat));
			if (atlas == 1 && hc == 0) {
				// Bezel sea: radial gradient #101922 -> #06080c (the demo's, in map space scaled to the stage), 5 degree graticule #C9A24B 0.4, coastal glow
				vec2 sz = rect_size / px_scale;
				col = sea_grad(lp, sz);
				float dpp = max(length(ex), length(ey)) * 360.0 / id_size.x;                 // degrees per logical px
				float gk = mode == 0 ? cos(lat) : 1.0;
				float dppx = mode == 1 ? abs(ex.x) * 360.0 / id_size.x : dpp;          // flat (Mercator): lon and lat degrees per px differ by cos(lat)
				float dppy = mode == 1 ? abs(ey.y) * 360.0 / id_size.x : dpp;
				// the graticule: a 30 degree mesh always, and the 15 degree lines between its lines fade in as they spread apart (no finer mesh, and no line that stops where a step changes:
				// the step used to be chosen per pixel, which left short ladders of 5 degree lines wherever the view was most magnified)
				float px15 = 15.0 / max(dppx, 1e-6);
				float w15 = smoothstep(28.0, 44.0, px15);
				float cov30 = grat_cov(lat_d, lon_d, 30.0, dppx, dppy, gk);
				float cov15 = w15 > 0.0 ? grat_cov(lat_d, lon_d, 15.0, dppx, dppy, gk) * w15 : 0.0;
				float gcov = max(cov30, cov15) * 0.4 * ms * grid_k * clamp(gk * 2.0, 0.0, 1.0);
				col = mix(col, vec3(0.788, 0.635, 0.294), gcov);
				if (quality >= 1) {
					// the coastal glow from the distance field (one read) instead of 8 + up to 40 probes of the id texture: land within 5 px of a sea pixel lights it (#6e8fa3 at .06),
					// within 2 px more (#8fb0c2 at .09), both a pixel wide at their edge
					float dtex = texture(coast, vec2(t.x / id_size.x, clamp(t.y / id_size.y, 0.0, 1.0))).r * (id_size.x / 4096.0);
					float dpx = dtex / max(0.5 * (length(ex) + length(ey)), 1e-5);
					col = mix(col, vec3(0.431, 0.561, 0.639), 0.06 * (1.0 - smoothstep(5.0 * ms - 0.5, 5.0 * ms + 0.5, dpx)));
					col = mix(col, vec3(0.561, 0.690, 0.761), 0.09 * (1.0 - smoothstep(2.0 * ms - 0.5, 2.0 * ms + 0.5, dpx)));
				}
			}
			else if (mode == 1 && hc == 0) col = theme == 1 ? col : vec3(0.055, 0.12, 0.24);        // flat map: one flat sea, no graticule (it smears into bands towards the poles)
			else col += vec3(0.05, 0.09, 0.16) * (1.0 - smoothstep(0.0, tpp * 0.18 + 0.01, gl)) * 0.6 * (hc == 1 ? 0.0 : 1.0);
		} else {
			col = texelFetch(pal, ivec2(id, 0), 0).rgb;
			if (hc == 1) col = 0.35 + 0.65 * col;               // land never darker than 3:1 against the black sea
			vec4 occ = texelFetch(pal, ivec2(id, 2), 0);
			if (occ.a > 0.5 && mod(p.x + p.y, 8.0) < 4.0) col = occ.rgb;
			bool is_tgt = texelFetch(pal, ivec2(id, 3), 0).r > 0.5;
			if (atlas == 1) {
				// Bezel: no tint on targets (a dashed brass outline + glow marks them below); hover = brightness(1.28) on the whole nation (your own land: per province,
				// like the demo's departments); the selected province takes a 35 % brass wash
				float hv = 0.0;
				if (quality >= 1) {
					if (hover_id > 0 && hover_t > 0.0) {
						int ho = owner_of(hover_id);
						bool same = (own != 0 && own == ho && own != signal_owner) || id == hover_id;
						if (same) hv = hover_t;
					}
					if (hover_prev > 0 && hover_prev_t > 0.0) {
						int po = owner_of(hover_prev);
						bool same = (own != 0 && own == po && own != signal_owner) || id == hover_prev;
						if (same) hv = max(hv, hover_prev_t);
					}
				}
				col *= 1.0 + 0.28 * hv;
				if (id == sel_id) col = mix(col, vec3(0.788, 0.635, 0.294), 0.35 * sel_t);
				if (id == sel_id && sel_pulse > 0.0) col = mix(col, vec3(0.937, 0.902, 0.812), 0.45 * sel_pulse * sel_pulse);
				if (hi_owner >= 0) col = (own == hi_owner) ? min(col * 1.12 + 0.03, vec3(1.0)) : col * 0.32;
			} else {
				if (is_tgt) {
					col = mix(col, acc, 0.12);   // valid target: 12 % brass tint (+ a 2 px outline below), static
					if (strong == 1 && mod(floor(lp.x / 4.0) + floor(lp.y / 4.0), 2.0) < 1.0) col = mix(col, acc, 0.4);   // dotted fill: not hue alone
				}
				else if (dim_others > 0.5 && id != sel_id) col *= 0.6;
				if (hi_owner >= 0) col = (own == hi_owner) ? min(col * 1.12 + 0.03, vec3(1.0)) : col * 0.32;   // pick screen: the chosen nation lit, the rest at ~30 %
				if (id == sel_id) col = mix(col, min(col * 1.08 + 0.02, vec3(1.0)), sel_t);
				if (id == sel_id && sel_pulse > 0.0) col = mix(col, vec3(0.937, 0.902, 0.812), 0.45 * sel_pulse * sel_pulse);
			}
		}

		if (theme == 1 && id != 0) col = mix(col, vec3(0.86, 0.76, 0.55) * (0.55 + 0.9 * dot(col, vec3(0.33))), 0.62);   // aged-paper wash
		// ---- borders (constant screen width) ----
		float e_nat = 1e4, e_prov = 1e4, e_coast = 1e4, e_war = 1e4, e_tgt = 1e4, e_hi = 1e4;
		float my_tgt = id == 0 ? 0.0 : texelFetch(pal, ivec2(id, 3), 0).r;
		float hcm = hc == 1 ? 2.0 : 1.0;
		if (quality >= 2 && id != 0 && hc == 0 && atlas == 0) {
			// inner rim light along national borders: probe a few pixels out in four directions
			float rim_w = 0.0;
			vec2 dirs[4] = vec2[4](dtx, -dtx, dty, -dty);
			for (int i = 0; i < 4; i++) {
				int n1i = id_at(ivec2(floor(t + dirs[i] * 2.5)));
				int n2i = id_at(ivec2(floor(t + dirs[i] * 5.0)));
				if (n1i != id && n1i != 0 && owner_of(n1i) != own) rim_w += 0.5;
				else if (n2i != id && n2i != 0 && owner_of(n2i) != own) rim_w += 0.22;
			}
			col = mix(col, col * 1.3 + vec3(0.045), clamp(rim_w, 0.0, 1.0) * 0.5);
		}
		// ---- relation patterns on the national borders (never hue alone): war = 45 degree hatch on the shared front, ally = double line,
		// own = heavy line, truce / NAP = dotted, rebels = cross-hatch. Subtle in the standard look, full strength when `strong`.
		if (id != 0 && own != 0 && quality >= 1 && (atlas == 0 || strong == 1) && (fl > 0.5 || strong == 1)) {
			bool band_hq = hq && quality >= 2;
			vec2 ne = nat_edge(t, ex, ey, own, band_hq, strong == 1 ? 5 : 3);
			float dn = ne.x; float nfl = ne.y;
			float lum = dot(col, vec3(0.2126, 0.7152, 0.0722));
			vec3 line_c = lum > 0.42 ? vec3(0.07, 0.05, 0.04) : vec3(0.95, 0.92, 0.82);
			if (dn < 90.0) {
				if ((fl == 1.0 && nfl == 2.0) || (fl == 2.0 && nfl == 1.0)) {
					float ph = mod(lp.x + lp.y, 6.0);
					if (ph < 2.0) col = mix(col, line_c, strong == 1 ? 0.95 : 0.7);
					else if (ph < 3.0 && strong == 1) col = mix(col, vec3(0.93, 0.25, 0.20), 0.8);
				} else if (fl == 1.0 && atlas == 0) {
					if (dn <= (strong == 1 ? 3.0 : 2.0)) col = mix(col, vec3(0.95, 0.77, 0.32), strong == 1 ? 0.95 : 0.8);
				} else if (fl == 3.0) {
					if (dn <= 1.0 || (dn >= 3.0 && dn <= 4.0)) col = mix(col, vec3(0.49, 0.70, 0.91), strong == 1 ? 0.95 : 0.7);
				} else if (fl == 4.0) {
					if (dn <= 2.0 && mod(floor(lp.x / 3.0) + floor(lp.y / 3.0), 2.0) < 1.0) col = mix(col, vec3(0.95, 0.92, 0.82), 0.8);
				}
				if (strong == 1 && dn >= 2.0 && dn <= 3.0 && fl != 1.0) col = mix(col, vec3(0.95, 0.92, 0.82), 0.45);   // light inner stroke
			}
		}
		if (fl == 5.0 && (mod(lp.x + lp.y, 6.0) < 1.0 || mod(lp.x - lp.y, 6.0) < 1.0)) col = mix(col, vec3(0.07, 0.05, 0.04), strong == 1 ? 0.55 : 0.3);
		bool atlas_done = false;
		if (quality >= 2 && atlas == 1) {
			// Bezel strokes, all centred on the edge like an SVG stroke: nation + coast #0A0D12 1.6, province rgba(0,0,0,.55) 0.8, your nation brass 2.4,
			// selection #EFE6CF 2.4 (nation 2.6), targets #E5C77A 2.2 dashed 8 5. Widths are in demo map units (x ms).
			atlas_done = true;
			vec2 pr[4] = vec2[4](ex, -ex, ey, -ey);
			bool b_coast = false, b_nat = false, b_prov = false, b_war = false, near_prov = false;
			float r1 = 0.8 * ms;
			for (int i = 0; i < 4; i++) {
				int nid = sid(t + pr[i] * r1, hq);
				if (nid == id) continue;
				if (id == 0 || nid == 0) { b_coast = true; continue; }
				int nown = owner_of(nid);
				if (nown != own) {
					b_nat = true;
					float nfl = flags_of(nid);
					if ((fl >= 2.0 && fl < 3.0 && nfl == 1.0) || (nfl >= 2.0 && nfl < 3.0 && fl == 1.0)) b_war = true;
				} else near_prov = true;
			}
			if (near_prov && id != 0) {
				float rp = 0.4 * ms;
				for (int i = 0; i < 4; i++) {
					int nid = sid(t + pr[i] * rp, hq);
					if (nid != id && nid != 0 && owner_of(nid) == own) b_prov = true;
				}
			}
			float pa = 0.55 * lines_k;
			if (b_prov) col = mix(col, vec3(0.0), pa);
			float ink_a = mix(1.0, 0.72, smoothstep(0.8, 2.0, tpp_s));
			if (b_nat || b_coast) col = mix(col, vec3(0.039, 0.051, 0.071), ink_a);
			if (b_war) col = mix(col, vec3(0.824, 0.376, 0.247), 0.9);
			// rings centred on a boundary: your nation (brass), the outlined / picked nation (cream), the selected province (cream), lit targets (dashed brass)
			float rs = 1.2 * ms;
			bool s_own = false, s_hi = false, s_sel = false, s_tgt = false;
			bool me_in = signal_owner > 0 && id != 0 && own == signal_owner;
			bool hi_in = (hi_owner >= 0 || outline_owner >= 0) && id != 0 && (own == hi_owner || own == outline_owner);
			bool hi_on = (hi_owner >= 0 || outline_owner >= 0);
			bool tself = my_tgt > 0.5;
			vec2 nrm = vec2(0.0);
			for (int i = 0; i < 4; i++) {
				int nid = sid(t + pr[i] * rs, hq);
				if (signal_owner > 0 && ((nid != 0 && owner_of(nid) == signal_owner) != me_in)) s_own = true;
				if (hi_on) {
					bool hn = nid != 0 && (owner_of(nid) == hi_owner || owner_of(nid) == outline_owner);
					if (hn != hi_in) s_hi = true;
				}
				if (sel_id > 0 && ((nid == sel_id) != (id == sel_id))) s_sel = true;
				if (tgt_any == 1 && nid != id) {
					bool tn = nid != 0 && texelFetch(pal, ivec2(nid, 3), 0).r > 0.5;
					if (tself || tn) { s_tgt = true; nrm += D8[i]; }
				}
			}
			if (s_own) col = vec3(0.788, 0.635, 0.294);
			if (s_hi && !(signal_owner > 0 && (outline_owner == signal_owner) && hi_owner < 0)) col = vec3(0.937, 0.902, 0.812);
			if (s_sel) col = mix(col, vec3(0.937, 0.902, 0.812), sel_t);
			if (s_tgt) {
				// dashes run along the edge: tangent from the probe directions; 8 on / 5 off (x ms)
				vec2 tg = length(nrm) > 0.01 ? vec2(-normalize(nrm).y, normalize(nrm).x) : vec2(1.0, 0.0);
				float ph = mod(dot(lp, tg), 13.0 * ms);
				if (ph < 8.0 * ms) col = vec3(0.898, 0.780, 0.478);
			}
			if (tgt_any == 1 && !tself) {
				// soft brass glow round the lit targets: 6 px drop-shadow at .5
				float gl = 0.0;
				for (int i = 0; i < 8; i++) {
					vec2 dv = ex * D8[i].x + ey * D8[i].y;
					int c1 = id_at(ivec2(floor(t + dv * 3.0)));
					int c2 = id_at(ivec2(floor(t + dv * 6.0)));
					if (c1 != 0 && texelFetch(pal, ivec2(c1, 3), 0).r > 0.5) gl += 0.0625;
					if (c2 != 0 && texelFetch(pal, ivec2(c2, 3), 0).r > 0.5) gl += 0.0375;
				}
				col = mix(col, vec3(0.898, 0.780, 0.478), clamp(gl, 0.0, 1.0) * 0.5);
			}
			// orders armed: land that is not a target (or yours) recedes to .45 over the sea
			if (dim_others > 0.5 && id != 0 && !tself && own != signal_owner && id != sel_id) col = mix(sea_grad(lp, rect_size / px_scale), col, 0.45);
		} else if (quality >= 2) {
			// screen-space: compare smoothed ids one pixel to the right / below
			float lw = (1.0 + 1.3 * smoothstep(0.4, 0.04, tpp_s)) * hcm;          // line weight grows as you zoom in: 1 px far away, ~2.3 px close; 2x in high contrast
			vec2 ox = dtx * lw, oy = dty * lw;
			int nids[2] = hq ? int[2](hq_id(t + ox), hq_id(t + oy)) : int[2](smooth_id(t + ox), smooth_id(t + oy));
			for (int i = 0; i < 2; i++) {
				int nid = nids[i];
				if (nid == id) continue;
				float d = 0.0;
				if (my_tgt > 0.5 || (nid != 0 && texelFetch(pal, ivec2(nid, 3), 0).r > 0.5)) e_tgt = min(e_tgt, d);
				if (id == 0 || nid == 0) { e_coast = min(e_coast, d); continue; }
				int nown = owner_of(nid);
				if (nown != own) {
					e_nat = min(e_nat, d);
					if ((hi_owner >= 0 && (own == hi_owner || nown == hi_owner)) || (outline_owner >= 0 && (own == outline_owner || nown == outline_owner))) e_hi = min(e_hi, d);
					float nfl = flags_of(nid);
					if ((fl >= 2.0 && fl < 3.0 && nfl == 1.0) || (nfl >= 2.0 && nfl < 3.0 && fl == 1.0)) e_war = min(e_war, d);
				} else {
					e_prov = min(e_prov, d);
				}
			}
		} else {
			ivec2 offs[4] = ivec2[4](ivec2(1, 0), ivec2(-1, 0), ivec2(0, 1), ivec2(0, -1));
			float dist[4] = float[4](1.0 - f.x, f.x, 1.0 - f.y, f.y);
			for (int i = 0; i < 4; i++) {
				int nid = id_at(ti + offs[i]);
				if (nid == id) continue;
				float d = dist[i] / tpp;
				if (my_tgt > 0.5 || (nid != 0 && texelFetch(pal, ivec2(nid, 3), 0).r > 0.5)) e_tgt = min(e_tgt, d);
				if (id == 0 || nid == 0) { e_coast = min(e_coast, d); continue; }
				int nown = owner_of(nid);
				if (nown != own) {
					e_nat = min(e_nat, d);
					if ((hi_owner >= 0 && (own == hi_owner || nown == hi_owner)) || (outline_owner >= 0 && (own == outline_owner || nown == outline_owner))) e_hi = min(e_hi, d);
					float nfl = flags_of(nid);
					if ((fl >= 2.0 && fl < 3.0 && nfl == 1.0) || (nfl >= 2.0 && nfl < 3.0 && fl == 1.0)) e_war = min(e_war, d);
				} else if (quality > 0) {
					e_prov = min(e_prov, d);
				}
			}
		}
		if (atlas == 1) {
			if (!atlas_done) {                                                                         // low tiers: plain ink lines
				col = mix(col, vec3(0.0), clamp(1.1 - e_prov, 0.0, 1.0) * 0.55 * lines_k);   // province lines (medium): rgba(0,0,0,.55) like the high tier
				col = mix(col, vec3(0.039, 0.051, 0.071), clamp(1.3 - e_nat, 0.0, 1.0));
				col = mix(col, vec3(0.039, 0.051, 0.071), clamp(1.3 - e_coast, 0.0, 1.0));
				col = mix(col, vec3(0.824, 0.376, 0.247), clamp(1.3 - e_war, 0.0, 1.0));
				col = mix(col, vec3(0.937, 0.902, 0.812), clamp(1.3 - e_hi, 0.0, 1.0));
				col = mix(col, vec3(0.898, 0.780, 0.478), clamp(1.3 - e_tgt, 0.0, 1.0));
			}
		} else {
		float prov_alpha = clamp(2.2 - tpp_s, 0.0, 1.0) * (hc == 1 ? 0.7 : 0.45);
		col = mix(col, col * 0.55, clamp(0.5 + 0.8 - e_prov, 0.0, 1.0) * prov_alpha);
		vec3 nat_line = (theme == 1) ? vec3(0.30, 0.18, 0.08) : vec3(0.04, 0.05, 0.07);
		col = mix(col, nat_line, clamp(1.4 - e_nat + 0.5, 0.0, 1.0) * (hc == 1 ? 1.0 : 0.9));
		col = mix(col, vec3(0.03, 0.07, 0.13) * (hc == 1 ? 0.0 : 1.0), clamp(1.1 - e_coast + 0.5, 0.0, 1.0) * 0.85);
		col = mix(col, vec3(0.93, 0.25, 0.20), clamp(1.8 - e_war + 0.5, 0.0, 1.0));
		col = mix(col, vec3(0.95, 0.77, 0.32), clamp(2.3 - e_hi + 0.5, 0.0, 1.0) * (hi_owner >= 0 ? 1.0 : 0.9));            // pick screen: the chosen nation's outline in brass
		col = mix(col, vec3(0.95, 0.77, 0.32), clamp(1.5 - e_tgt + 0.5, 0.0, 1.0));           // brass outline round valid targets
		}
		// ---- hover (2 px brass, inside the province) and selection (3 px cream inside + 1 px ink outside; 3 + 2 px in high contrast): static, no glow
		if (atlas == 0 && quality >= 1 && hover_id > 0 && hover_id != sel_id && hover_t > 0.01) {
			float hw = 2.0 * hcm;
			float rh = ring_of(t, ex, ey, id, hover_id, hq, hw, 0.0);
			if (rh == 1.0) col = mix(col, vec3(0.949, 0.773, 0.322), hover_t);
		}
		if (atlas == 1) {
		} else if (atlas == 0 && quality >= 1 && sel_id > 0) {
			float rs = ring_of(t, ex, ey, id, sel_id, hq, hc == 1 ? 3.0 : 3.0, hc == 1 ? 2.0 : 1.0);
			if (rs == 1.0) col = mix(col, vec3(0.953, 0.914, 0.824), sel_t);
			else if (rs == 2.0) col = mix(col, vec3(0.137, 0.102, 0.067), sel_t);
		}

		float a = 1.0;
		if (mode == 0) {
			vec3 L = normalize(vec3(-0.35, 0.40, 0.85));
			float nl = max(dot(n, L), 0.0);
			if (hc == 1) col *= 0.88 + 0.14 * nl;
			else col *= (theme == 1) ? (0.80 + 0.3 * nl) : (0.50 + 0.62 * nl);
			col *= hc == 1 ? 1.0 : mix(0.78, 1.0, n.z);       // limb darkening
			float r = length(n.xy);
			col += vec3(0.28, 0.38, 0.52) * smoothstep(0.88, 1.0, r) * (hc == 1 ? 0.0 : 0.28);   // rim glow
			a = smoothstep(1.0, 0.994, r);
			col = mix(bg_color.rgb, col, a);
		}
		COLOR = vec4(col, 1.0);
		}
	}
}
