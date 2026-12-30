extends SceneTree
## Rule tests. Usage: godot --headless -s tests/run.gd [-- group]
var fails := 0
var checks := 0
var name_now := ""

func ok(v: bool, what: String) -> void:
	checks += 1
	if not v:
		fails += 1
		print("  FAIL %s: %s" % [name_now, what])

func eq(a: Variant, b: Variant, what: String) -> void: ok(a == b, "%s (got %s, wanted %s)" % [what, a, b])

func field(n := 2) -> Game:
	## A flat 15x11 grass world: every bonus in a test is put there on purpose.
	var tiles := []
	for i in 165: tiles.append({"t": "grass", "r": "", "v": 0, "k": "", "o": -1, "x": 0})
	var ps := []
	var z := []
	z.resize(n)
	z.fill(0)
	var seen := []
	seen.resize(165)
	seen.fill(1)
	var civs := ["ashari", "drask", "veyra", "korrum"]
	for i in n: ps.append({"id": i, "civ": civs[i], "human": i == 0, "skill": 1, "alive": true, "gold": 100, "cul": 0, "sci": 0, "topic": "", "known": [], "seen": seen.duplicate(), "war": z.duplicate(), "met": z.duplicate(), "truce": z.duplicate(), "since": z.duplicate(), "hold": 0, "cap": -1, "founded": 0, "grudge": -1})
	return Game.load_state({"v": 1, "seed": 5, "kind": "continents", "size": "small", "skill": 1, "w": 15, "h": 11, "turn": 20, "last": 120, "cur": 0, "next": 1, "rng": 12345, "tiles": tiles, "players": ps, "cities": [], "units": [], "offers": [], "over": false, "winner": -1, "how": ""})

func put(g: Game, k: String, p: int, at: int) -> Dictionary:
	var u := g.add_unit(k, p, at)
	u.mp = Rules.unit(k).mv
	g.look(p)
	return u

func town(g: Game, p: int, at: int) -> Dictionary:
	var cur: int = g.s.cur
	g.s.cur = p
	var u := put(g, "settler", p, at)
	var r := g.apply({"do": "found", "u": u.id})
	ok(r.ok, "founding: " + r.err)
	g.s.cur = cur
	return g.C[g.city_at[at]]

func war(g: Game) -> void: Diplomacy.declare(g, 0, 1, [])

func _init() -> void:
	var only := OS.get_cmdline_user_args()
	var t0 := Time.get_ticks_msec()
	var ran := 0
	for m in get_method_list():
		var n: String = m.name
		if not n.begins_with("test_"): continue
		if not only.is_empty() and not n.contains(only[0]): continue
		name_now = n.trim_prefix("test_")
		ran += 1
		call(n)
	print("%s  %d tests, %d checks, %d failed, %d ms" % ["PASS" if fails == 0 and ran > 0 else "FAIL", ran, checks, fails, Time.get_ticks_msec() - t0])
	quit(1 if fails > 0 or ran == 0 else 0)

# --- World
func test_world_same_seed_same_map() -> void:
	for kind in WorldGen.KINDS:
		var a := WorldGen.generate(481516, kind, 22, 14, 4)
		var b := WorldGen.generate(481516, kind, 22, 14, 4)
		eq(JSON.stringify(a).sha256_text(), JSON.stringify(b).sha256_text(), kind + " repeats")
		ok(JSON.stringify(a) != JSON.stringify(WorldGen.generate(481517, kind, 22, 14, 4)), kind + " changes with the seed")

func test_world_content_and_fair_starts() -> void:
	var over := 0
	var n := 0
	for kind in WorldGen.KINDS:
		var seen := {}
		var got := {"river": 0, "ruin": 0, "mark": 0, "res": 0}
		for sd in range(1, 9):
			var m := WorldGen.generate(sd, kind, 22, 14, 4)
			ok(not m.is_empty(), "%s %d has a world" % [kind, sd])
			if m.is_empty(): continue
			n += 1
			if m.spread > 15: over += 1
			for a in m.starts:
				for b in m.starts: ok(a == b or Hex.dist(a, b, 22) >= 5, "starts are apart")
			for t in m.tiles:
				seen[t.t] = 1
				got.river += t.v
				got.ruin += 1 if t.x == 1 else 0
				got.mark += 1 if t.x == 2 else 0
				got.res += 1 if t.r != "" else 0
		for t in ["ocean", "coast", "grass", "fertile", "desert", "forest", "mountain"]: ok(seen.has(t), "%s has %s" % [kind, t])
		for k in got: ok(got[k] > 0, "%s has a %s" % [kind, k])
	ok(over * 10 <= n, "starts within 15%% in at least 9 of 10 worlds (%d of %d over)" % [over, n])

func test_world_sizes_and_player_counts() -> void:
	for a in [["small", 3], ["medium", 5], ["large", 5]]:
		var sz: Array = Rules.d().sizes[a[0]]
		var m := WorldGen.generate(9, "continents", sz[0], sz[1], a[1])
		ok(not m.is_empty() and m.starts.size() == a[1], "%s with %d" % a)

func test_hex_distance() -> void:
	for i in 165:
		for j in Hex.neighbors(i, 15, 11):
			eq(Hex.dist(i, j, 15), 1, "neighbour distance")
			ok(i in Hex.neighbors(j, 15, 11), "neighbours agree")
	eq(Hex.neighbors(80, 15, 11).size(), 6, "six sides")
	eq(Hex.within(80, 2, 15, 11).size(), 19, "two rings")

# --- Economy
func test_economy_city_yield() -> void:
	var g := field()
	var c := town(g, 0, 80)
	eq(c.pop, 2, "a capital starts with two citizens")
	## Centre 2 food 1+1 production 1+2 gold; two grass tiles of 2 food, 1 production.
	var y := Economy.city_yield(g, c)
	eq([y.food, y.prod, y.gold, y.sci, y.cul, y.net], [6, 4, 3, 4, 2, 2], "capital yield")
	c.b = ["granary", "library", "monument"]
	y = Economy.city_yield(g, c)
	eq([y.food, y.sci, y.cul], [8, 7, 4], "buildings add")
	g.s.players[0].known = ["philosophy"]
	eq(Economy.city_yield(g, c).sci, 8, "philosophy adds a fifth")

func test_economy_terraces_and_works() -> void:
	var g := field()
	var c := town(g, 0, 80)
	var i: int = g.nb(80)[0]
	g.s.tiles[i].v = 1
	eq(Economy.tile_yield(g, i, 0).food, 3, "river adds food")
	ok(not g.apply({"do": "improve", "t": i}).ok, "farms need Agriculture")
	g.s.players[0].known = ["agriculture"]
	ok(g.apply({"do": "improve", "t": i}).ok, "farm built")
	eq(g.s.players[0].gold, 80, "farm paid for")
	var y := Economy.tile_yield(g, i, 0)
	eq([y.food, y.prod], [5, 2], "Ashari river terrace")
	eq(Economy.tile_yield(g, i, 1).food, 4, "others get a plain farm")
	ok(not g.apply({"do": "improve", "t": i}).ok, "one improvement a tile")
	ok(i in Economy.worked(g, c), "citizens move to the better tile")

func test_economy_growth_and_starving() -> void:
	var g := field()
	var c := town(g, 0, 80)
	c.food = Economy.box(2) - 2
	Economy.tick(g, 0, [])
	eq(c.pop, 3, "grows when the box is full")
	c.pop = 9
	c.food = 0
	for i in g.tiles_of(c.id): g.s.tiles[i].t = "mountain"
	Economy.tick(g, 0, [])
	eq(c.pop, 8, "starves when short")
	ok(c.food >= 0, "food never negative")

func test_economy_upkeep_and_debt() -> void:
	var g := field()
	var c := town(g, 0, 80)
	c.b = ["granary", "monument"]
	c.build = "workshop"
	for k in 5: put(g, "warrior", 0, 120 + k)
	var b := Economy.budget(g, 0)
	eq([b.buildings, b.units], [2, 2], "one gold a building, one for each unit past three")
	eq(b.net_gold, b.gold - 4, "net is income less upkeep")
	g.s.players[0].gold = 0
	for k in 6: put(g, "warrior", 0, 130 + k)
	Economy.tick(g, 0, [])
	eq(g.s.players[0].gold, 0, "no negative treasury")
	eq(g.units_of(0)[0].hp, 90, "unpaid units lose health")

func test_economy_build_buy_borders() -> void:
	var g := field()
	var c := town(g, 0, 80)
	eq(g.tiles_of(c.id).size(), 7, "one ring to begin")
	ok(not g.apply({"do": "build", "c": c.id, "k": "library"}).ok, "library needs Writing")
	ok(g.apply({"do": "build", "c": c.id, "k": "monument"}).ok, "monument allowed")
	eq(Economy.buy_cost(g, c), 50, "two gold a point")
	ok(g.apply({"do": "buy", "c": c.id}).ok, "bought")
	ok("monument" in c.b and g.s.players[0].gold == 50, "built and paid")
	ok(not g.apply({"do": "build", "c": c.id, "k": "monument"}).ok, "one of each")
	g.apply({"do": "build", "c": c.id, "k": "warrior"})
	ok(not g.apply({"do": "buy", "c": c.id}).ok, "one purchase a turn")
	c.cul = 19
	Economy.tick(g, 0, [])
	eq(g.tiles_of(c.id).size(), 19, "culture widens the border")

func test_economy_strategic_resources() -> void:
	var g := field()
	var c := town(g, 0, 80)
	g.s.players[0].known = ["hunting", "husbandry"]
	eq(Economy.can_build(g, c, "rider"), "Needs horses", "no horses, no riders")
	g.s.tiles[81].r = "horses"
	eq(Economy.can_build(g, c, "rider"), "", "one source is enough")
	put(g, "rider", 0, 100)
	put(g, "rider", 0, 101)
	ok(Economy.can_build(g, c, "rider") != "", "a source supports two")
	g.s.players[0].known.append("masonry")
	eq(Economy.cost(g, c, "walls"), 50, "walls")
	g.s.tiles[79].r = "stone"
	eq(Economy.cost(g, c, "walls"), 33, "stone makes walls cheaper")

# --- Technology
func test_tech_prerequisites() -> void:
	var g := field()
	g.s.players[0].known = ["agriculture"]
	ok(Technology.can(g, 0, "writing"), "Writing after Agriculture")
	ok(not Technology.can(g, 0, "bronze"), "Bronze needs Mining")
	ok(not g.apply({"do": "research", "k": "bronze"}).ok, "the command refuses too")
	ok(not Technology.can(g, 0, "agriculture"), "not twice")
	g.s.players[0].known = ["writing"]
	ok(not Technology.can(g, 0, "philosophy"), "a new era needs two topics from the last")
	g.s.players[0].known = ["writing", "mining"]
	ok(Technology.can(g, 0, "philosophy"), "and opens with two")

func test_tech_tree_is_sound() -> void:
	var t: Dictionary = Rules.d().techs
	var g := field()
	for step in t.size() + 1:
		var o := Technology.open(g, 0)
		if o.is_empty(): break
		g.s.players[0].known.append(o[0])
	eq(g.s.players[0].known.size(), t.size(), "every topic can be reached")
	for s in ["units", "buildings", "works"]:
		for k in Rules.d()[s]: ok(Rules.d()[s][k].tech == "" or t.has(Rules.d()[s][k].tech), k + " has a real topic")

func test_tech_research_completes() -> void:
	var g := field()
	town(g, 0, 80)
	g.apply({"do": "research", "k": "mining"})
	g.s.players[0].sci = Rules.tech("mining").cost - 1
	Technology.add(g, 0, 5, [])
	ok("mining" in g.s.players[0].known, "learned")
	eq(g.s.players[0].sci, 4, "spare science carries over")

# --- Movement
func test_movement_terrain_costs() -> void:
	var g := field()
	var u := put(g, "warrior", 0, 80)
	eq(Movement.reach(g, u).size(), 18, "two steps on grass")
	for j in g.nb(80): g.s.tiles[j].t = "forest"
	eq(Movement.reach(g, u).size(), 6, "forest takes both")
	for j in g.nb(80): g.s.tiles[j].t = "mountain"
	eq(Movement.reach(g, u).size(), 6, "one step is always possible from rest")
	u.mp = 1
	eq(Movement.reach(g, u).size(), 0, "but not when tired")
	for j in g.nb(80): g.s.tiles[j].t = "coast"
	u.mp = 2
	eq(Movement.reach(g, u).size(), 0, "no sea without Sailing")
	g.s.players[0].known = ["sailing"]
	eq(Movement.reach(g, u).size(), 6, "Sailing opens the coast")

func test_movement_rivers_zones_stacking() -> void:
	var g := field(2)
	var u := put(g, "rider", 0, 75)
	var free_n := Movement.reach(g, u).size()
	for r in 11: g.s.tiles[r * 15 + 2].v = 1
	ok(Movement.reach(g, u).size() < free_n, "a river stops riders")
	g.s.players[0].known = ["engineering"]
	eq(Movement.reach(g, u).size(), free_n, "Engineering bridges it")
	var g2 := field(2)
	war(g2)
	var a := put(g2, "warrior", 0, 80)
	put(g2, "warrior", 1, 82)
	g2.look(0)
	eq(Movement.reach(g2, a)[81], 0, "stopping beside an enemy ends the move")
	ok(not Movement.reach(g2, a).has(82), "can't walk onto an enemy")
	put(g2, "warrior", 0, 79)
	ok(not Movement.reach(g2, a).has(79), "one army a tile")
	ok(not g2.apply({"do": "move", "u": a.id, "to": 10}).ok, "out of reach is refused")

func test_movement_borders() -> void:
	var g := field(2)
	town(g, 1, 82)
	var u := put(g, "warrior", 0, 80)
	ok(not Movement.reach(g, u).has(81), "borders are closed in peace")
	ok(Movement.reach(g, put(g, "scout", 0, 79)).has(81), "scouts pass")
	war(g)
	ok(Movement.reach(g, u).has(81), "and open in war")

# --- Combat
func test_combat_documented_example() -> void:
	## The numbers shown in the design document and on the map screen.
	var g := field(2)
	war(g)
	var a := put(g, "archer", 0, 80)
	var r := put(g, "rider", 1, 82)
	r.hp = 62
	g.s.tiles[82].t = "desert"
	put(g, "spearman", 0, 81)
	g.look(0)
	var pv := Combat.preview(g, a, 82)
	eq([pv.deal, pv.take, pv.left], [51, 0, 11], "archers against riders")

func test_combat_preview_is_exact() -> void:
	var kinds := ["scout", "warrior", "spearman", "archer", "rider", "swordsman", "catapult"]
	for a in kinds:
		for b in kinds:
			var g := field(2)
			war(g)
			var x := put(g, a, 0, 80)
			var y := put(g, b, 1, 81)
			g.s.tiles[81].t = "forest"
			g.look(0)
			var pv := Combat.preview(g, x, 81)
			ok(g.apply({"do": "attack", "u": x.id, "to": 81}).ok, "%s attacks %s" % [a, b])
			eq([100 - x.hp, 100 - y.hp], [pv.take, pv.deal], "%s against %s" % [a, b])
			ok(not g.apply({"do": "attack", "u": x.id, "to": 81}).ok, "one attack a turn")

func test_combat_position_matters() -> void:
	var g := field(2)
	war(g)
	var a := put(g, "warrior", 0, 80)
	var e := put(g, "warrior", 1, 81)
	g.look(0)
	var base: int = Combat.preview(g, a, 81).deal
	g.s.tiles[81].t = "mountain"
	ok(Combat.preview(g, a, 81).deal < base, "high ground protects")
	g.s.tiles[81].t = "grass"
	e.fort = 1
	ok(Combat.preview(g, a, 81).deal < base, "digging in protects")
	e.fort = 0
	put(g, "warrior", 0, g.nb(81)[0])
	ok(Combat.preview(g, a, 81).deal > base, "flanking helps")
	g.s.tiles[80].v = 1
	ok(Combat.preview(g, a, 81).deal <= base, "a river hinders")

func test_combat_weaker_side_can_win() -> void:
	## A cheaper spearman beats a stronger rider in a straight fight.
	var g := field(2)
	war(g)
	var s := put(g, "spearman", 0, 80)
	var r := put(g, "rider", 1, 81)
	for k in 8:
		if s.hp <= 0 or r.hp <= 0: break
		var who: Dictionary = r if k % 2 == 0 else s
		who.mp = 2
		who.hit = 0
		Combat.strike(g, who, s.at if k % 2 == 0 else r.at, [])
	ok(r.hp <= 0 and s.hp > 0, "spears beat riders")

func test_combat_cities() -> void:
	var g := field(2)
	war(g)
	town(g, 0, 20)
	var c := town(g, 1, 82)
	var arch := put(g, "archer", 0, 80)
	c.hp = 5
	g.look(0)
	g.apply({"do": "attack", "u": arch.id, "to": 82})
	eq([c.p, c.hp], [1, 1], "archers can't take a city")
	var bare := Combat.city_strength(g, c)
	c.b = ["walls"]
	eq(Combat.city_strength(g, c), bare * 3 / 2, "walls add half")
	put(g, "warrior", 1, 82)
	ok(Combat.city_strength(g, c) > bare * 3 / 2, "a garrison adds more")
	var w := put(g, "swordsman", 0, 81)
	g.look(0)
	ok(g.apply({"do": "attack", "u": w.id, "to": 82}).ok, "assault")
	eq([c.p, w.at], [0, 82], "city taken and entered")
	eq(g.legal(), "", "state stays legal")

# --- Diplomacy
func test_diplomacy_war_and_peace() -> void:
	var g := field(2)
	town(g, 0, 20)
	town(g, 1, 140)
	ok(not g.apply({"do": "war", "p": 1}).ok, "strangers can't be fought")
	g.s.players[0].met[1] = 1
	g.s.players[1].met[0] = 1
	g.s.turn = 5
	ok(not g.apply({"do": "war", "p": 1}).ok, "early turns are calm")
	g.s.turn = 20
	ok(g.apply({"do": "war", "p": 1}).ok and g.at_war(1, 0), "war is mutual")
	ok(not g.apply({"do": "peace", "p": 1}).ok, "no instant peace")
	g.s.turn = 60
	ok(g.apply({"do": "peace", "p": 1}).ok and not g.at_war(0, 1), "a long war ends")
	ok(not g.apply({"do": "war", "p": 1}).ok, "a truce holds")

# --- AI
func test_ai_takes_the_winning_blow() -> void:
	for sk in 3:
		var g := field(2)
		town(g, 0, 20)
		var c := town(g, 1, 82)
		war(g)
		g.s.players[0].human = false
		g.s.players[0].skill = sk
		c.hp = 10
		put(g, "swordsman", 0, 80)
		AI.take_turn(g)
		eq(c.p, 0, "skill %d takes an open city" % sk)

func test_ai_retreats_and_guards() -> void:
	var g := field(2)
	var c := town(g, 0, 80)
	town(g, 1, 14)
	war(g)
	g.s.players[0].human = false
	g.s.players[0].skill = 1
	put(g, "warrior", 0, 79)
	put(g, "swordsman", 1, 82)
	AI.take_turn(g)
	ok(g.mil_at[80] >= 0 and c.p == 0, "a threatened city gets a guard")
	var g2 := field(2)
	town(g2, 0, 60)
	town(g2, 1, 14)
	war(g2)
	g2.s.players[0].human = false
	var hurt := put(g2, "warrior", 0, 80)
	hurt.hp = 15
	var foe := put(g2, "swordsman", 1, 81)
	AI.take_turn(g2)
	ok(hurt.hp > 0 and Hex.dist(hurt.at, foe.at, 15) > 1, "a badly hurt unit falls back")

func test_ai_builds_an_empire() -> void:
	var g := Game.create({"seed": 11, "kind": "continents", "human": -1, "length": "quick"})
	for k in 4 * 30: AI.take_turn(g)
	for p in g.s.players:
		ok(p.known.size() >= 3, "%s researched" % p.civ)
		ok(p.seen.count(1) > 60, "%s explored" % p.civ)
	ok(g.s.cities.size() >= 6, "cities were founded")
	ok(g.s.tiles.any(func(t): return t.k != ""), "land was improved")

func test_ai_plays_by_the_rules() -> void:
	## Skill changes plans only: same start, same purse, no hidden knowledge.
	var a := Game.create({"seed": 4, "skill": 0})
	var b := Game.create({"seed": 4, "skill": 2})
	for i in 4:
		eq(a.s.players[i].gold, b.s.players[i].gold, "gold")
		eq(a.units_of(i).size(), b.units_of(i).size(), "units")
	var g := field(2)
	town(g, 0, 20)
	g.s.players[0].human = false
	war(g)
	for i in 165: g.s.players[0].seen[i] = 0
	g.look(0)
	put(g, "warrior", 1, 140)
	var ai := AI.new()
	ai.g = g
	ai.me = 0
	ai.p = g.s.players[0]
	ai._scan()
	eq(ai.foes.size(), 0, "unseen armies stay unknown")

func test_ai_personalities_differ() -> void:
	var g := field(4)
	for i in 4: town(g, i, [18, 26, 138, 146][i])
	var wish := {}
	for i in [1, 2]:
		for q in 4: g.s.players[i].met[q] = 1
		for k in 3: put(g, "warrior", i, [40, 41, 42][k] if i == 1 else [122, 123, 124][k])
	for i in [1, 2]:
		var ai := AI.new()
		ai.g = g
		ai.me = i
		ai.p = g.s.players[i]
		ai.mind = Rules.d().minds[Rules.civ(ai.p.civ).mind]
		ai.skill = 1
		wish[i] = ai.war_wish(0)
		if i == 1: wish.army = ai.tech_value("bronze") / ai.tech_value("currency")
		else: wish.trade = ai.tech_value("bronze") / ai.tech_value("currency")
	ok(wish[1] > wish[2], "expansionists want war more than traders")
	ok(wish.army > wish.trade, "and value Bronze over Currency more")

# --- Victory
func test_victory_conquest() -> void:
	var g := field(2)
	town(g, 0, 20)
	var c := town(g, 1, 82)
	war(g)
	c.hp = 1
	var u := put(g, "swordsman", 0, 81)
	var r := g.apply({"do": "attack", "u": u.id, "to": 82})
	ok(r.events.any(func(e): return e.e == "fallen"), "last city lost, people fallen")
	eq([g.s.over, g.s.winner, g.s.how], [true, 0, "conquest"], "last one standing wins")
	ok(not g.apply({"do": "end"}).ok, "nothing after the end")

func test_victory_capitals_need_land() -> void:
	var g := field(3)
	town(g, 0, 20)
	var a := town(g, 1, 82)
	town(g, 1, 87)
	town(g, 2, 140)
	a.p = 0
	g.recount()
	var pr := Victory.progress(g, 0)
	eq(pr.caps, [1, 2], "one of two capitals")
	Victory.check(g, [])
	ok(not g.s.over, "not enough yet")

func test_victory_territory() -> void:
	var g := field(2)
	var c := town(g, 0, 80)
	town(g, 1, 14)
	for i in 165:
		if g.s.tiles[i].o < 0 and g.land_of(0) < 80: g.set_owner(i, c.id)
	ok(Victory.land_share(g, 0) >= 45, "holds the land")
	for k in 7: Victory.round_end(g, [])
	ok(not g.s.over, "seven turns is not enough")
	Victory.round_end(g, [])
	eq([g.s.winner, g.s.how], [0, "territory"], "eight is")

func test_victory_score_and_defeat() -> void:
	var g := field(2)
	town(g, 0, 20)
	town(g, 1, 140).pop = 12
	g.s.turn = 120
	Victory.round_end(g, [])
	eq([g.s.winner, g.s.how], [1, "score"], "highest score at the end")
	var g2 := field(3)
	var c := town(g2, 0, 82)
	town(g2, 1, 20)
	town(g2, 2, 140)
	war(g2)
	c.hp = 1
	g2.s.cur = 1
	var u := put(g2, "swordsman", 1, 81)
	g2.apply({"do": "attack", "u": u.id, "to": 82})
	eq([g2.s.over, g2.s.how], [true, "defeat"], "losing every city ends your game")

# --- Replay
func test_replay_seed_and_commands() -> void:
	var o := {"seed": 77, "kind": "river", "human": -1, "length": "quick"}
	var g := Game.create(o)
	g.record = true
	for k in 4 * 25: AI.take_turn(g)
	var again := Game.create(o)
	for c in g.journal: ok(again.apply(c).ok, "command accepted again")
	eq(JSON.stringify(again.s).sha256_text(), JSON.stringify(g.s).sha256_text(), "same seed and commands, same game")

# --- Saves
func _temp() -> void:
	SaveStore.root = "user://test_saves/"
	for f in ["a", "b"]: SaveStore.remove(f)

func test_save_round_trip_and_same_future() -> void:
	_temp()
	var g := Game.create({"seed": 21, "human": -1, "length": "quick"})
	for k in 4 * 14: AI.take_turn(g)
	ok(SaveStore.write("a", g, "Test"), "written")
	var r := SaveStore.read("a")
	eq(r.err, "", "opened")
	eq(JSON.stringify(r.game.s).sha256_text(), JSON.stringify(g.s).sha256_text(), "nothing lost")
	for k in 4 * 6:
		AI.take_turn(g)
		AI.take_turn(r.game)
	eq(JSON.stringify(r.game.s).sha256_text(), JSON.stringify(g.s).sha256_text(), "a loaded game plays on identically")
	eq(SaveStore.list().size(), 1, "listed")
	SaveStore.remove("a")

func test_save_damage() -> void:
	_temp()
	var g := Game.create({"seed": 3})
	SaveStore.write("a", g, "One")
	g.apply({"do": "research", "k": "mining"})
	SaveStore.write("a", g, "Two")
	var path := SaveStore.root + "a.json"
	var full := FileAccess.get_file_as_string(path)
	for bad in [full.left(full.length() / 2), "", full.replace("\\\"gold\\\":20", "\\\"gold\\\":99")]:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(bad)
		f.close()
		var r := SaveStore.read("a")
		ok(r.err == "" and r.recovered, "a damaged save falls back to the backup")
	var f := FileAccess.open(path + ".bak", FileAccess.WRITE)
	f.store_string("{")
	f.close()
	ok(SaveStore.read("a").err != "", "two damaged files give an error, not a crash")
	SaveStore.remove("a")

func test_save_validation() -> void:
	var g := Game.create({"seed": 3})
	eq(SaveStore.check(g.s), "", "a real game passes")
	for f in [func(s): s.erase("tiles"), func(s): s.tiles.pop_back(), func(s): s.units[0].at = 99999, func(s): s.units[0].k = "dragon", func(s): s.players[0].known = ["magic"], func(s): s.cur = 9, func(s): s.units[1].id = s.units[0].id]:
		var s: Dictionary = g.s.duplicate(true)
		f.call(s)
		ok(SaveStore.check(s) != "", "a broken game is refused")
