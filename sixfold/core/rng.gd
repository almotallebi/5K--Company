class_name Rng
## Small repeatable random generator. Its whole state is one integer, so a save can carry it.
var x: int

func _init(seed_value: int) -> void:
	x = (seed_value * 2654435761 + 1013904223) & 0xffffffff
	if x == 0: x = 88172645
	for i in 4: next()

func next() -> int:
	x ^= (x << 13) & 0xffffffff
	x ^= x >> 17
	x ^= (x << 5) & 0xffffffff
	return x

func below(n: int) -> int:
	return (next() >> 3) % n

func pick(a: Array) -> Variant:
	return a[below(a.size())]

func shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := below(i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
