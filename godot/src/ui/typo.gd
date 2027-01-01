## Typography: even lines. A paragraph is broken into lines as a whole and not word by word: up to four lines come out about equally long, a longer text fills its width and ends on a line that is
## neither short nor a single word, and no line ends on "a", "of the", "и", "во" or begins with a dash. The number of lines is the one the plain wrapping gives, so no layout grows. One routine (`breaks`) decides for the
## three ways text wraps in the game: a plain Label (the watcher below ties the words of each line together with no-break spaces), the Para and the chip text (both draw their own lines).
class_name TBTypo
extends RefCounted

static var TLABELS_OFF := false
const NB := " "
const FEW := 4                         # up to this many lines are made equally long
const TAIL := 0.5                      # the last line of a longer text fills at least this part of the width
static var off: bool = OS.get_environment("TB_NO_TYPO") != ""        # tests: the layout without the fix, to count what it repairs

## the watcher: every Label that wraps is looked at whenever it draws
static func install(tree: SceneTree) -> void:
	if tree.has_meta("typo") or off: return
	tree.set_meta("typo", true)
	tree.node_added.connect(_on_added)
	_walk(tree.root)

static func _walk(n: Node) -> void:
	_on_added(n)
	for c in n.get_children(): _walk(c)

static func _on_added(n: Node) -> void:
	if n is Label and not n.has_meta("typo"):
		n.set_meta("typo", true)
		var l: Label = n
		l.draw.connect(func(): _check.call_deferred(l))
		l.resized.connect(func(): _check.call_deferred(l))

static func _check(l: Label) -> void:
	if not is_instance_valid(l) or l.autowrap_mode == TextServer.AUTOWRAP_OFF or not l.is_visible_in_tree() or l is TBBz.TLabel and TLABELS_OFF: return
	var t: String = l.text
	if t != "" and l.size.x >= 60.0 and not (l is TBBz.TLabel): TBKit.fit_label_words(l)      # a word wider than the room is set smaller, never broken in the middle
	if t.length() < 12 or l.size.x < 50.0: return
	var src: String = l.get_meta("typo_src") if l.has_meta("typo_src") and l.get_meta("typo_out") == t else t          # the text as it was written, whatever was tied before
	if not l.has_meta("typo_src") or l.get_meta("typo_src") != src: l.set_meta("typo_n", 0)
	var fs: int = l.get_theme_font_size("font_size")
	var key: String = "%s|%d|%d" % [src, int(l.size.x), fs]
	if l.has_meta("typo_key") and l.get_meta("typo_key") == key: return
	var n: int = int(l.get_meta("typo_n", 0))
	if n >= 12: return                                       # a label that keeps being re-set by its owner is left alone (never a loop)
	l.set_meta("typo_key", key)
	var fixed: String = fix_text(src, l.get_theme_font("font"), fs, l.size.x, l.autowrap_mode, l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER)
	l.set_meta("typo_src", src); l.set_meta("typo_out", fixed)
	if fixed != t:
		l.set_meta("typo_n", n + 1)
		var vc: int = l.visible_characters
		l.text = fixed                                       # the label redraws and is looked at again with its new text
		l.visible_characters = vc                            # assigning a text resets this (a wrapped TLabel then draws nothing)
		var up: Node = l
		for i in 6:                                          # the rows around it re-measure (their height followed the old wrapping)
			if up is Control: (up as Control).update_minimum_size()
			up = up.get_parent()
			if up == null: break

## the text with the words of every line tied together, so that it can only break between the lines chosen for it
static func fix_text(t: String, font: Font, fs: int, width: float, _mode: int = 0, centred: bool = false) -> String:
	var out := PackedStringArray(); var sp: float = font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	for p in t.split("\n"):
		var words: PackedStringArray = p.split(" ", false); var w := PackedFloat32Array()
		if words.size() < 3: out.append(p); continue
		for wd in words: w.append(font.get_string_size(wd, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		var at: PackedInt32Array = breaks(words, w, sp, width - 1.0, centred)
		if at.size() < 2: out.append(p); continue
		var lines := PackedStringArray()
		for i in at.size():
			var e: int = at[i + 1] if i + 1 < at.size() else words.size()
			if i + 1 < at.size() and words[e - 1] == "·" and e - at[i] > 1: e -= 1                       # the dot that parts two facts is not left hanging at the end of a line
			lines.append(NB.join(words.slice(at[i], e)))
		for l in lines:
			if font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width: lines = PackedStringArray(); break       # measured as a whole it is a hair too wide: leave the plain wrapping
		out.append(" ".join(lines) if not lines.is_empty() else p)
	return "\n".join(out)

## where the lines of one paragraph begin (word indices, the first is 0). `w`: the width of every word. Nothing to decide (one line, or a word wider than the room): fewer than two entries.
static func breaks(words: PackedStringArray, w: PackedFloat32Array, sp: float, width: float, centred: bool = false) -> PackedInt32Array:
	var none := PackedInt32Array(); var m: int = w.size(); var n := 1; var x := 0.0; var sum := 0.0
	for i in m:
		if w[i] > width: return none
		sum += w[i] + (sp if i > 0 else 0.0)
		if i > 0 and x + sp + w[i] > width: n += 1; x = w[i]
		else: x += w[i] + (sp if i > 0 else 0.0)
	if n < 2 or off or m > 400: return none
	var even: bool = centred or n <= FEW; var goal: float = minf(width, (sum - sp * (n - 1)) / n) if even else width
	var bad := PackedFloat32Array()                                                     # what it costs to end a line after this word
	for i in m:
		var c := 0.0; var k: int = words[i].length()
		if i < m - 1 and words[i + 1] in ["—", "–", "-", "·", "/"]: c = 0.22
		elif k <= 2 and not words[i].is_valid_int() and not words[i] in ["—", "–", "·", "/"]: c = 0.17
		elif k == 3 and not words[i][2] in [".", ",", ":", "!", "?", ";"]: c = 0.07
		bad.append(c * c * width * width if words[i] != "·" else -0.02 * width * width)           # between two facts is the best place of all
	# best[l][j]: the least cost of setting the words from j on in l lines; the lines are filled from the end
	var best: Array = []; var cut: Array = []
	for l in n + 1:
		var b := PackedFloat32Array(); b.resize(m + 1); b.fill(INF); var q := PackedInt32Array(); q.resize(m + 1); best.append(b); cut.append(q)
	best[0][m] = 0.0
	for l in range(1, n + 1):
		var prev: PackedFloat32Array = best[l - 1]; var cur: PackedFloat32Array = best[l]; var cq: PackedInt32Array = cut[l]
		for j in range(m - l, -1, -1):
			var len_ := -sp
			for e in range(j, m):
				len_ += sp + w[e]
				if len_ > width: break
				if prev[e + 1] == INF: continue
				var d: float = goal - len_; var c: float = d * d
				if e == m - 1 and not even: d = maxf(0.0, width * TAIL - len_); c = d * d * 2.0
				if e == m - 1 and e - j < 2 and len_ < width * 0.6: c += 0.04 * width * width * (2 - (e - j))     # one word, or two, alone at the end
				c += prev[e + 1] + (bad[e] if e < m - 1 else 0.0)
				if c < cur[j]: cur[j] = c; cq[j] = e + 1
		best[l] = cur; cut[l] = cq
	if best[n][0] == INF: return none
	var out := PackedInt32Array(); var j := 0
	for l in range(n, 0, -1): out.append(j); j = cut[l][j]
	return out
