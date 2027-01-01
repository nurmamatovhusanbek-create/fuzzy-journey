## The two ways something moves on the map.
## An attack is a red ribbon (draw): it rises out of the ground at its tail, widens towards its head and lies in the land's light. While it is still being weighed, chevrons walk along it.
## A march is a road of pale links (road), one link for each turn on the way: the first is where the army will be after this turn, the last one carries the head.
class_name TBMapArrow

const STEP := 7.0                    # px between two ribs of the ribbon

static func length(p: PackedVector2Array) -> float:
	var l := 0.0
	for i in range(1, p.size()): l += p[i - 1].distance_to(p[i])
	return l

## a line bowed to one side: always up the screen, so an arrow never hangs
static func bow(a: Vector2, b: Vector2, n: int = 24, k: float = 0.16) -> PackedVector2Array:
	var d := b - a; var l := d.length(); var out := PackedVector2Array(); out.resize(n)
	var nrm := Vector2(d.y, -d.x) / maxf(l, 0.001)
	if nrm.y > 0.0 or (absf(nrm.y) < 0.05 and nrm.x > 0.0): nrm = -nrm
	var h: float = clampf(l * k, 3.0, 64.0)
	for i in n:
		var t := float(i) / float(n - 1)
		out[i] = a.lerp(b, t) + nrm * (4.0 * t * (1.0 - t) * h)
	return out

## a smooth line through the given points (a march from province to province has no corners)
static func smooth(p: PackedVector2Array, per: int = 8) -> PackedVector2Array:
	var n := p.size()
	if n < 3: return p
	var out := PackedVector2Array([p[0]])
	for i in n - 1:
		var a: Vector2 = p[maxi(0, i - 1)]; var b := p[i]; var c := p[i + 1]; var d: Vector2 = p[mini(n - 1, i + 2)]
		for j in range(1, per + 1):
			var t := float(j) / float(per); var t2 := t * t; var t3 := t2 * t
			out.append(0.5 * ((2.0 * b) + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t2 + (3.0 * b - a - 3.0 * c + d) * t3))
	return out

## ribs at even steps between two lengths along the line: [points, directions]
static func _ribs(p: PackedVector2Array, s0: float, s1: float) -> Array:
	var pts := PackedVector2Array(); var n: int = maxi(3, int((s1 - s0) / STEP) + 1); var acc := 0.0; var i := 1; var k := 0
	while k < n and i < p.size():
		var want: float = lerpf(s0, s1, float(k) / float(n - 1)); var l: float = p[i - 1].distance_to(p[i])
		if acc + l >= want - 0.001 or i == p.size() - 1:
			pts.append(p[i - 1].lerp(p[i], clampf((want - acc) / maxf(l, 0.001), 0.0, 1.0))); k += 1
		else: acc += l; i += 1
	var dirs := PackedVector2Array(); dirs.resize(pts.size())
	for j in pts.size(): dirs[j] = (pts[mini(j + 1, pts.size() - 1)] - pts[maxi(j - 1, 0)]).normalized()
	return [pts, dirs]

## draw it along `p` from length s0 to s1. o: {w: width at the neck, al, weigh: still being weighed, phase: how far its chevrons have walked (px), slim}
static func draw(ci: CanvasItem, p: PackedVector2Array, s0: float, s1: float, col: Color, o: Dictionary = {}) -> void:
	var span := s1 - s0
	if p.size() < 2 or span < 6.0: return
	var al: float = o.get("al", 1.0); var w: float = minf(float(o.get("w", 13.0)), maxf(5.0, span * 0.30)); var weigh: bool = o.get("weigh", false)
	var hl: float = minf(w * 1.75, span * 0.62); var hw: float = w * 1.18                                       # the head: its length, half its width
	var rb := _ribs(p, s0, s1 - hl * 0.86); var c: PackedVector2Array = rb[0]; var d: PackedVector2Array = rb[1]; var n := c.size()
	var rt := _ribs(p, s1 - hl, s1); var tip: Vector2 = (rt[0] as PackedVector2Array)[-1]; var hb: Vector2 = (rt[0] as PackedVector2Array)[0]; var hd := (tip - hb).normalized()
	var night: Color = TBTokens.P_NIGHT; var rid := ci.get_canvas_item()
	var tone: float = al * (0.74 if weigh else 0.97)
	var hi: Color = col.lerp(TBTokens.P_BONE, 0.42); var lo: Color = col.darkened(0.38)
	var nh := Vector2(-hd.y, hd.x)
	var barb_l: Vector2 = hb - nh * hw - hd * w * 0.30; var barb_r: Vector2 = hb + nh * hw - hd * w * 0.30
	# the shade on the ground, the dark edge, then the ribbon in two halves that meet in a ridge
	for pass_i in 3:
		var grow: float = [3.0, 1.7, 0.0][pass_i]; var off := Vector2(0.0, 3.0) if pass_i == 0 else Vector2.ZERO
		var v := PackedVector2Array(); var cs := PackedColorArray(); var ix := PackedInt32Array()
		for i in n:
			var t: float = float(i) / float(n - 1); var half: float = w * lerpf(0.17, 0.5, pow(t, 0.8)) + grow; var nn := Vector2(-d[i].y, d[i].x)
			var fade: float = smoothstep(0.0, 0.42, t)
			v.append(c[i] - nn * half + off); v.append(c[i] + off); v.append(c[i] + nn * half + off)
			if pass_i == 2:
				var up: bool = nn.y > 0.0                                                                        # the side that looks up the screen is the lit one
				cs.append(Color(hi if up else lo, tone * fade)); cs.append(Color(col, tone * fade)); cs.append(Color(lo if up else hi, tone * fade))
			else:
				var q := Color(night, (0.30 if pass_i == 0 else 0.80) * al * fade)
				cs.append(Color(q, 0.0) if pass_i == 0 else q); cs.append(q); cs.append(Color(q, 0.0) if pass_i == 0 else q)
			if i > 0:
				var b: int = i * 3
				ix.append_array(PackedInt32Array([b - 3, b - 2, b + 1, b - 3, b + 1, b, b - 2, b - 1, b + 2, b - 2, b + 2, b + 1]))
		RenderingServer.canvas_item_add_triangle_array(rid, ix, v, cs)
		if pass_i < 2:
			var e: float = grow * 1.25
			TBBz.poly(rid, PackedVector2Array([tip + hd * e * 1.3 + off, barb_r + nh * e - hd * e + off, hb - hd * (e - w * 0.02) + off, barb_l - nh * e - hd * e + off]), Color(night, (0.26 if pass_i == 0 else 0.80) * al))
		else:
			var upl: bool = nh.y > 0.0
			TBBz.poly_g(rid, PackedVector2Array([tip, hb, barb_l]), PackedColorArray([Color(hi if upl else col, tone), Color(col, tone), Color(hi if upl else lo, tone)]))
			TBBz.poly_g(rid, PackedVector2Array([tip, barb_r, hb]), PackedColorArray([Color(col if upl else hi, tone), Color(lo if upl else hi, tone), Color(col, tone)]))
	ci.draw_polyline(PackedVector2Array([barb_l, tip, barb_r]), Color(night, 0.9 * al), 1.1, true)
	ci.draw_polyline(PackedVector2Array([(barb_l if nh.y > 0.0 else barb_r).lerp(tip, 0.08), tip.lerp(hb, 0.06)]), Color(hi.lerp(TBTokens.P_BONE, 0.4), 0.8 * al), 1.1, true)
	if not weigh: return
	var gap: float = maxf(16.0, w * 1.5); var run: float = fposmod(float(o.get("phase", 0.0)), gap); var tl := length(c); var s := run                    # chevrons on their way to the head
	while s < tl - 2.0:
		var q := clampf(s / maxf(tl, 1.0), 0.0, 1.0); var fi: float = q * float(n - 1); var i0: int = mini(int(fi), n - 2)
		var at := c[i0].lerp(c[i0 + 1], fi - float(i0)); var dd := d[i0].lerp(d[i0 + 1], fi - float(i0)).normalized(); var nn2 := Vector2(-dd.y, dd.x)
		var hf: float = w * lerpf(0.17, 0.5, pow(q, 0.8)) * 0.62
		ci.draw_polyline(PackedVector2Array([at - nn2 * hf - dd * hf * 0.9, at, at + nn2 * hf - dd * hf * 0.9]), Color(TBTokens.P_BONE, 0.85 * al * smoothstep(0.1, 0.5, q)), 1.8, true)
		s += gap

## a march's line through its provinces: the zigzag from centre to centre is evened out first, so the road sweeps. `at` of the result: how far along the line each turn ends
const PER := 8
static func march(p: PackedVector2Array) -> Dictionary:
	var q := p.duplicate()
	for pass_i in 2:
		var o := q.duplicate()
		for i in range(1, q.size() - 1): q[i] = o[i - 1] * 0.25 + o[i] * 0.5 + o[i + 1] * 0.25
	var line: PackedVector2Array = smooth(q, PER) if q.size() > 2 else bow(q[0], q[1])
	var at := PackedFloat32Array()
	if q.size() > 2:
		var l := 0.0
		for i in range(1, line.size()):
			l += line[i - 1].distance_to(line[i])
			if i % PER == 0: at.append(l)
	else: at.append(length(line))
	return {"line": line, "at": at}

## the road along `p` from s0 to s1, cut where a turn ends (`at`). o: {w, al, weigh: still being weighed, go: how much of it has been laid, 0..1, col}
static func road(ci: CanvasItem, p: PackedVector2Array, at: PackedFloat32Array, s0: float, s1: float, o: Dictionary = {}) -> void:
	var span := s1 - s0
	if p.size() < 2 or span < 8.0: return
	var w: float = minf(float(o.get("w", 8.0)), maxf(4.0, span * 0.28)); var al: float = o.get("al", 1.0); var go: float = o.get("go", 1.0); var col: Color = o.get("col", TBTokens.P_BONE)
	var gap: float = w * 0.75; var least: float = w * 2.4
	var cuts := PackedFloat32Array([s0])                                                     # a link too short to be seen joins the next one
	for a in at:
		if a > cuts[-1] + least and a < s1 - least - w: cuts.append(a)
	cuts.append(s1)
	for pass_i in 2:                                                                       # every link's ground first, then the links
		for i in cuts.size() - 1:
			var a0: float = cuts[i] + (gap if i > 0 else 0.0); var last: bool = i == cuts.size() - 2
			var k: float = clampf((go * span - (a0 - s0)) / maxf(cuts[i + 1] - a0, 1.0), 0.0, 1.0)
			if k <= 0.0: break
			var tone: float = al * (1.0 if i == 0 else 0.94)
			_link(ci, p, a0, lerpf(a0 + 2.0, cuts[i + 1], k), w, col, tone * (0.93 if bool(o.get("weigh", false)) else 1.0), last, pass_i == 0, i == 0)

## one link: a flat bar with a notch behind and a point before; the last one ends in the head
static func _link(ci: CanvasItem, p: PackedVector2Array, a: float, b: float, w: float, col: Color, al: float, head: bool, ground: bool, tail: bool) -> void:
	var half: float = w * 0.5; var tip: float = w * 0.42
	var hl: float = minf(w * 2.1, (b - a) * 0.6) if head else 0.0; var hw: float = w * 1.22
	var rb := _ribs(p, a, maxf(a + 2.0, b - (hl if head else tip))); var c: PackedVector2Array = rb[0]; var d: PackedVector2Array = rb[1]; var n := c.size()
	var left := PackedVector2Array(); var right := PackedVector2Array(); var mid := PackedVector2Array()
	for i in n:
		var nn := Vector2(-d[i].y, d[i].x); var hf: float = half * (lerpf(0.35, 1.0, smoothstep(0.0, 0.5, float(i) / float(n - 1))) if tail else 1.0)
		left.append(c[i] - nn * hf); right.append(c[i] + nn * hf); mid.append(c[i] + d[i] * tip)
	var edge := left.duplicate(); var tri := PackedVector2Array()
	if head:
		var rt := _ribs(p, b - hl, b); var pt: Vector2 = (rt[0] as PackedVector2Array)[-1]; var hb: Vector2 = (rt[0] as PackedVector2Array)[0]; var hd := (pt - hb).normalized(); var nh := Vector2(-hd.y, hd.x)
		mid[n - 1] = c[n - 1]
		tri = PackedVector2Array([pt, hb + nh * hw - hd * w * 0.35, hb - nh * hw - hd * w * 0.35, hb])
		edge.append(tri[2]); edge.append(pt); edge.append(tri[1])
	else: edge.append(mid[n - 1])
	for i in range(n - 1, -1, -1): edge.append(right[i])
	edge.append(mid[0]); edge.append(edge[0])
	var night: Color = TBTokens.P_NIGHT
	if ground:
		var sh := PackedVector2Array()
		for q in edge: sh.append(q + Vector2(0.0, 2.5))
		ci.draw_polyline(sh, Color(night, 0.30 * al), 4.5, true)
		ci.draw_polyline(edge, Color(night, 0.88 * al), 3.4, true)
		return
	var rid := ci.get_canvas_item()
	var v := PackedVector2Array(); var cs := PackedColorArray(); var ix := PackedInt32Array()
	var lo: Color = Color(col.lerp(TBTokens.P_BRASS.darkened(0.25), 0.30), al); var hi := Color(col, al)
	for i in n:
		var up: bool = d[i].x < 0.0                                                          # which side looks up the screen
		v.append(left[i]); v.append(mid[i]); v.append(mid[i]); v.append(right[i])
		cs.append(lo if up else hi); cs.append(lo if up else hi); cs.append(hi if up else lo); cs.append(hi if up else lo)
		if i > 0:
			var q: int = i * 4
			ix.append_array(PackedInt32Array([q - 4, q - 3, q + 1, q - 4, q + 1, q, q - 2, q - 1, q + 3, q - 2, q + 3, q + 2]))
	RenderingServer.canvas_item_add_triangle_array(rid, ix, v, cs)
	if head:
		var upl: bool = (tri[0] - tri[3]).x < 0.0
		TBBz.poly(rid, PackedVector2Array([tri[0], tri[3], tri[2]]), lo if upl else hi)
		TBBz.poly(rid, PackedVector2Array([tri[0], tri[1], tri[3]]), hi if upl else lo)
