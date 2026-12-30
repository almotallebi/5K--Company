class_name Hex
## Hex grid maths. Tiles are stored in rows; odd rows sit half a tile to the right.

static func neighbors(i: int, w: int, h: int) -> PackedInt32Array:
	var c := i % w
	var r := i / w
	var o := r & 1
	var out := PackedInt32Array()
	if r > 0:
		if c + o < w: out.append((r - 1) * w + c + o)
	if c + 1 < w: out.append(i + 1)
	if r + 1 < h:
		if c + o < w: out.append((r + 1) * w + c + o)
		if c + o - 1 >= 0: out.append((r + 1) * w + c + o - 1)
	if c > 0: out.append(i - 1)
	if r > 0:
		if c + o - 1 >= 0: out.append((r - 1) * w + c + o - 1)
	return out

static func dist(a: int, b: int, w: int) -> int:
	var ar := a / w
	var br := b / w
	var aq := a % w - (ar - (ar & 1)) / 2
	var bq := b % w - (br - (br & 1)) / 2
	return (absi(aq - bq) + absi(ar - br) + absi(aq + ar - bq - br)) / 2

static func within(i: int, n: int, w: int, h: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var c := i % w
	var r := i / w
	for rr in range(maxi(0, r - n), mini(h, r + n + 1)):
		for cc in range(maxi(0, c - n - 1), mini(w, c + n + 2)):
			var j := rr * w + cc
			if dist(i, j, w) <= n: out.append(j)
	return out
