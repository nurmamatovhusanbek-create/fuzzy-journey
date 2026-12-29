## The scale of a chart: the round figure its axis ends at. The chart itself is TBIns.Tale (the realm over time).
class_name TBStatChart
extends RefCounted

static func nice(v: float) -> float:
	var e := pow(10.0, floorf(log(maxf(v, 0.001)) / log(10.0)))
	for m in [1.0, 2.0, 4.0, 6.0, 8.0, 10.0]:
		if m * e >= v: return m * e
	return v
