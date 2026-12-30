class_name Combat
## Exact, dice-free combat. preview() is what the player sees and what strike() does.

static func _pct(v: int, p: int) -> int: return v * (100 + p) / 100
static func dmg(a: int, d: int) -> int: return clampi((30 * a + d / 2) / maxi(1, d), 5, 95)
static func _weak(v: int, hp: int) -> int: return v * (100 + hp) / 200

static func city_strength(g: Game, c: Dictionary) -> int:
	var v: int = (12 + c.pop) * 100
	if "walls" in c.b: v = _pct(v, 50)
	var mts := 0
	for j in g.nb(c.at):
		if g.s.tiles[j].t == "mountain": mts += 1
	if mts >= 2: v = _pct(v, 20)
	var m: int = g.mil_at[c.at]
	if m >= 0: v += Rules.unit(g.U[m].k).def * 33
	return v

static func match_up(a: String, d: String) -> int:
	var at: String = Rules.unit(a).get("type", "")
	var dt: String = Rules.unit(d).get("type", "")
	if at == "spear" and dt == "mounted": return 50
	if at == "sword" and dt in ["foot", "spear"]: return 25
	if at == "siege": return -50
	return 0

static func defence(g: Game, u: Dictionary, against: String, why: Array) -> int:
	var ud := Rules.unit(u.k)
	var v: int = maxi(1, ud.def) * 100
	if g.afloat(u):
		v = 400
		why.append("The defender is on the water")
		return v
	var td: int = Rules.terrain(g.s.tiles[u.at].t).def
	if td > 0:
		v = _pct(v, td)
		why.append("+%d%% cover from %s" % [td, String(Rules.terrain(g.s.tiles[u.at].t).n).to_lower()])
	if u.fort == 1:
		v = _pct(v, 20)
		why.append("+20% for digging in")
	if ud.get("type", "") == "spear" and Rules.unit(against).get("type", "") == "mounted":
		v = _pct(v, 50)
		why.append("+50% for spears against riders")
	return v

static func flank(g: Game, pid: int, target: int, me: int) -> int:
	var n := 0
	for j in g.nb(target):
		var m: int = g.mil_at[j]
		if m >= 0 and m != me and g.U[m].p == pid and not g.afloat(g.U[m]): n += 1
	return mini(3, n) * 10

static func can(g: Game, u: Dictionary, to: int) -> String:
	var ud := Rules.unit(u.k)
	if ud.atk == 0: return "This unit can't fight"
	if u.hit == 1 or u.mp <= 0: return "This unit has already acted"
	if g.afloat(u): return "Land first"
	if Hex.dist(u.at, to, g.w) > ud.rg: return "Too far away"
	var foe := g.foe_at(to, u.p)
	if foe < 0: return "Nothing to attack here"
	if not g.at_war(u.p, foe): return "You are at peace"
	if ud.has("boat") and Hex.dist(u.at, to, g.w) > 1: return "Too far away"
	return ""

static func preview(g: Game, u: Dictionary, to: int) -> Dictionary:
	var ud := Rules.unit(u.k)
	var helps := []
	var hurts := []
	var a: int = ud.atk * 100
	if u.vet == 1: a = _pct(a, 10)
	if u.hp < 100:
		a = _weak(a, u.hp)
		hurts.append("−%d%% from wounds" % ((100 - u.hp) / 2))
	if g.s.tiles[u.at].v == 1 and ud.rg == 1 and not ud.has("boat"):
		a = _pct(a, -20)
		hurts.append("−20% fighting from a river")
	var fl := flank(g, u.p, to, u.id)
	if fl > 0:
		a = _pct(a, fl)
		helps.append("+%d%% for friends beside the target" % fl)
	var near := Hex.dist(u.at, to, g.w) <= 1
	var cid: int = g.city_at[to]
	if cid >= 0:
		var c: Dictionary = g.C[cid]
		if ud.get("type", "") == "siege":
			a = _pct(a, 50)
			helps.append("+50% siege against a city")
		var d := city_strength(g, c)
		if "walls" in c.b: hurts.append("Walls: defence half again as strong")
		var deal := dmg(a, d)
		var takes: bool = near and ud.rg == 1
		var dies: bool = deal >= c.hp and takes
		if not takes: deal = mini(deal, c.hp - 1)
		var back: int = 0 if dies or not near else dmg((9 + c.pop) * 100, maxi(1, ud.def) * 100)
		return {"deal": mini(deal, c.hp), "take": mini(back, u.hp), "kills": dies, "city": true, "target": cid, "helps": helps, "hurts": hurts, "left": maxi(0, c.hp - deal)}
	var mid: int = g.mil_at[to]
	if mid < 0:
		return {"deal": 0, "take": 0, "kills": false, "capture": true, "city": false, "target": g.civ_at[to], "helps": helps, "hurts": hurts, "left": 0}
	var e: Dictionary = g.U[mid]
	var ed := Rules.unit(e.k)
	var mu := match_up(u.k, e.k)
	if mu != 0:
		a = _pct(a, mu)
		if mu > 0: helps.append("+%d%% %s against %s" % [mu, ud.n, ed.n])
		else: hurts.append("−%d%% siege against units" % -mu)
	var why := []
	var dv := defence(g, e, u.k, why)
	hurts.append_array(why)
	var deal := mini(dmg(a, dv), e.hp)
	var kills: bool = deal >= e.hp
	var back := 0
	if not kills and Hex.dist(u.at, to, g.w) <= ed.rg and not g.afloat(e) and ed.atk > 0:
		var ba := _pct(_weak(ed.atk * 100, e.hp - deal), match_up(e.k, u.k))
		back = mini(dmg(ba, defence(g, u, e.k, [])), u.hp)
	return {"deal": deal, "take": back, "kills": kills, "city": false, "target": mid, "helps": helps, "hurts": hurts, "left": e.hp - deal}

static func strike(g: Game, u: Dictionary, to: int, ev: Array) -> void:
	var pv := preview(g, u, to)
	var ud := Rules.unit(u.k)
	u.hit = 1
	u.mp = 0
	u.fort = 0
	u.still = 0
	ev.append({"e": "hit", "u": u.id, "k": u.k, "from": u.at, "to": to, "deal": pv.deal, "take": pv.take, "p": u.p, "foe": g.foe_at(to, u.p)})
	u.hp -= pv.take
	if pv.city:
		var c: Dictionary = g.C[pv.target]
		c.hp -= pv.deal
		if u.hp <= 0:
			g.remove_unit(u)
			ev.append({"e": "died", "k": u.k, "at": u.at, "p": u.p})
		elif pv.kills: _capture(g, u, c, ev)
		return
	if pv.has("capture"):
		_take_civilian(g, u, to, ev)
		if ud.rg == 1 and not (ud.has("boat") or Rules.terrain(g.s.tiles[to].t).has("water")): g.place(u, to)
		return
	var e: Dictionary = g.U[pv.target]
	e.hp -= pv.deal
	if u.hp <= 0:
		g.remove_unit(u)
		ev.append({"e": "died", "k": u.k, "at": u.at, "p": u.p})
	if e.hp <= 0:
		g.remove_unit(e)
		ev.append({"e": "died", "k": e.k, "at": to, "p": e.p})
		if ud.rg == 1 and u.hp > 0 and Movement.can_stand(g, u, to):
			if g.civ_at[to] >= 0 and g.U[g.civ_at[to]].p != u.p: _take_civilian(g, u, to, ev)
			g.place(u, to)

static func _take_civilian(g: Game, u: Dictionary, to: int, ev: Array) -> void:
	var c: Dictionary = g.U[g.civ_at[to]]
	ev.append({"e": "scattered", "k": c.k, "at": to, "p": c.p, "by": u.p})
	g.remove_unit(c)

static func _capture(g: Game, u: Dictionary, c: Dictionary, ev: Array) -> void:
	var old: int = c.p
	if g.mil_at[c.at] >= 0: g.remove_unit(g.U[g.mil_at[c.at]])
	if g.civ_at[c.at] >= 0: g.remove_unit(g.U[g.civ_at[c.at]])
	c.p = u.p
	c.hp = 40
	c.pop = maxi(1, c.pop - 1)
	c.food = 0
	c.build = ""
	c.prod = 0
	c.b.erase("walls")
	g.recount()
	g.place(u, c.at)
	ev.append({"e": "captured", "c": c.id, "p": u.p, "from": old, "at": c.at})
	g.look(u.p)
	Victory.fallen(g, old, ev)
