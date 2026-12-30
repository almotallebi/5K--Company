class_name SaveStore
## Saves: written to a temporary file, checked, then swapped in. The one before stays as a backup.
static var root := "user://saves/"

static func _path(slot: String) -> String: return root + slot.validate_filename() + ".json"

static func pack(g: Game, title: String) -> String:
	var body := JSON.stringify(g.s)
	var h: Dictionary = g.s.players.filter(func(p): return p.human)[0] if g.s.players.any(func(p): return p.human) else g.s.players[0]
	var cap: String = g.C[h.cap].n if h.cap >= 0 else ""
	return JSON.stringify({"app": "sixfold", "v": Game.VERSION, "title": title, "at": Time.get_unix_time_from_system(),
		"turn": g.s.turn, "civ": h.civ, "city": cap, "over": g.s.over, "sum": body.sha256_text(), "state": body})

static func write(slot: String, g: Game, title: String) -> bool:
	DirAccess.make_dir_recursive_absolute(root)
	var path := _path(slot)
	var text := pack(g, title)
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null: return false
	f.store_string(text)
	f.close()
	if FileAccess.get_file_as_string(path + ".tmp") != text: return false
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path + ".bak"): DirAccess.remove_absolute(path + ".bak")
		if DirAccess.rename_absolute(path, path + ".bak") != OK: return false
	return DirAccess.rename_absolute(path + ".tmp", path) == OK

static func _open(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK or not j.data is Dictionary: return {}
	var d: Dictionary = j.data
	if d.get("app") != "sixfold" or not d.get("state") is String: return {}
	if d.state.sha256_text() != d.get("sum"): return {}
	return d

static func read(slot: String) -> Dictionary:
	## {game, recovered, err}
	for k in 2:
		var d := _open(_path(slot) + (".bak" if k == 1 else ""))
		if d.is_empty(): continue
		if int(d.v) > Game.VERSION: return {"err": "This save is from a newer version of Sixfold."}
		var j := JSON.new()
		if j.parse(d.state) != OK: continue
		var st = Rules.ints(j.data)
		if check(st) != "": continue
		var g := Game.load_state(st)
		if g.legal() != "": continue
		return {"game": g, "recovered": k == 1, "err": ""}
	return {"err": "This save is damaged and has no working backup."}

static func check(st: Variant) -> String:
	## Shape and ranges, before anything uses the data.
	if not st is Dictionary: return "not a game"
	for k in ["v", "seed", "w", "h", "turn", "last", "cur", "next", "rng"]:
		if not st.get(k) is int: return "missing " + k
	for k in ["tiles", "players", "cities", "units", "offers"]:
		if not st.get(k) is Array: return "missing " + k
	var n: int = st.w * st.h
	if st.w < 5 or st.h < 5 or n > 10000 or st.tiles.size() != n: return "map size"
	if st.players.is_empty() or st.cur < 0 or st.cur >= st.players.size(): return "players"
	var np: int = st.players.size()
	for t in st.tiles:
		if not t is Dictionary or not Rules.d().terrain.has(t.get("t", "")): return "tile"
		if not t.has_all(["r", "v", "k", "o", "x"]): return "tile"
		if t.r != "" and not Rules.d().resources.has(t.r): return "resource"
		if t.k != "" and not Rules.d().works.has(t.k): return "works"
	for q in st.players:
		if not q is Dictionary or not q.has_all(["id", "civ", "human", "skill", "alive", "gold", "cul", "sci", "topic", "known", "seen", "war", "met", "truce", "since", "hold", "cap", "founded"]): return "player"
		if not Rules.d().civs.has(q.civ) or q.seen.size() != n or q.war.size() != np: return "player"
		for t in q.known:
			if not Rules.d().techs.has(t): return "technology"
	var ids := {}
	for u in st.units:
		if not u is Dictionary or not u.has_all(["id", "k", "p", "at", "hp", "mp", "hit", "fort", "still", "vet", "rest"]): return "unit"
		if not Rules.d().units.has(u.k) or u.at < 0 or u.at >= n or u.p < 0 or u.p >= np or ids.has(u.id): return "unit"
		ids[u.id] = 1
	for c in st.cities:
		if not c is Dictionary or not c.has_all(["id", "p", "n", "at", "pop", "food", "prod", "build", "b", "cul", "hp", "focus", "cap", "bought"]): return "city"
		if c.at < 0 or c.at >= n or c.p < 0 or c.p >= np or ids.has(c.id) or not Economy.FOCUS.has(c.focus): return "city"
		if c.build != "" and not (Rules.d().units.has(c.build) or Rules.d().buildings.has(c.build)): return "city"
		ids[c.id] = 1
	for q in st.players:
		if q.cap >= 0 and not ids.has(q.cap): return "capital"
	return ""

static func list() -> Array:
	var out := []
	if not DirAccess.dir_exists_absolute(root): return out
	for f in DirAccess.get_files_at(root):
		if not f.ends_with(".json"): continue
		var d := _open(root + f)
		if d.is_empty(): d = _open(root + f + ".bak")
		if d.is_empty(): out.append({"slot": f.trim_suffix(".json"), "title": f.trim_suffix(".json"), "bad": true, "at": 0})
		else: out.append({"slot": f.trim_suffix(".json"), "title": d.title, "turn": int(d.turn), "civ": d.civ, "city": d.city, "at": d.at, "over": d.over, "bad": false})
	out.sort_custom(func(a, b): return a.at > b.at)
	return out

static func remove(slot: String) -> void:
	for x in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_path(slot) + x): DirAccess.remove_absolute(_path(slot) + x)
