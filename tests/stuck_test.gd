extends SceneTree
## Brotados never stay wedged against a car: guards of the properties (the Economato has a row
## of parked cars in front) and night brotados chasing a player or walking to the house.
##   godot --headless -s tests/stuck_test.gd [-- --semillas=30]
const Game = preload("res://game/match.gd")
const Data = preload("res://game/data.gd")
const Map = preload("res://game/map.gd")
var failed := 0

func check(ok:bool, detail:String):
	if not ok:
		failed += 1
		push_error("FALLO: " + detail)
	else: print("ok  ", detail)

func arg(name:String, fallback:int) -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return int(a.split("=")[1])
	return fallback

func car_gap(g, p:Vector2) -> float:
	var best := 99.0
	for i in g.nav.cars.size(): best = minf(best, g.nav.car_box_distance(i, p))
	return best

func run_ticks(g, seconds:float, watch:Dictionary, stuck:Dictionary, wants:Callable):
	## Counts, per brotado, the longest stretch it wanted to move but stayed within 0.25 m.
	var dt := 1.0 / 30.0
	for f in int(seconds * 30):
		g.tick(dt)
		for key in g.enemies:
			var e:Dictionary = g.enemies[key]
			if not watch.has(key): watch[key] = [e.p, 0.0]
			var w:Array = watch[key]
			if e.p.distance_to(w[0]) > 0.25 or not wants.call(e) or car_gap(g, e.p) > e.r + 0.4:    # only stuck against a car
				w[0] = e.p
				w[1] = 0.0
			else:
				w[1] += dt
				stuck[key] = maxf(stuck.get(key, 0.0), w[1])

func _initialize():
	var seeds := arg("semillas", 30)
	var near_cars := 0
	var guard_stuck := 0
	var chase_stuck := 0
	var night_stuck := 0
	var worst := 0.0
	for seed in range(1, seeds + 1):
		var g := Game.new()
		g.join(1, 0, "Ana")
		g.reseed(seed)
		g.players[1].hp = 1e9
		g.players[1].hpmax = 1e9
		# 1. where the guards of every property start
		for e in g.enemies.values():
			if e.guard and car_gap(g, e.p) < e.r + 0.35: near_cars += 1
		# 2. wake the Economato guards, lead them across the row of cars, then leave
		var watch := {}
		var stuck := {}
		var wants := func(e): return e.get("rise", 0.0) <= 0 and e.state != 2 and e.wind <= 0 and e.stun <= 0 and e.target == null and (not e.guard or e.p.distance_to(e.home) > 1.2)
		var route := [Vector2(0.5, 21.0), Vector2(5.6, 15.5), Vector2(-5.6, 15.5), Vector2(0.5, 13.0)]
		for at in route:
			g.players[1].p = at
			run_ticks(g, 4.0, watch, stuck, wants)
		g.players[1].p = Map.PLAYER_SPAWN
		run_ticks(g, 25.0, watch, stuck, wants)
		for key in stuck:
			if not g.enemies.has(key): continue
			worst = maxf(worst, stuck[key])
			if stuck[key] > 3.0:
				if g.enemies[key].guard: guard_stuck += 1
				else: chase_stuck += 1
		# 3. a night of brotados rising behind the cars in front of the Economato, going for the house
		var n := Game.new()
		n.join(1, 0, "Leo")
		n.reseed(seed)
		n.enemies.clear()
		n.players[1].hp = 1e9
		n.players[1].hpmax = 1e9
		n.players[1].p = Map.PLAYER_SPAWN
		n.phase = Data.Phase.NIGHT
		for i in 14:
			var at := Vector2(n.rng.randf_range(-10, 10), n.rng.randf_range(18.6, 21.0))
			if n.nav.blocked_cell(at, 0.5, 1) == -1: n.new_enemy(n.rng.randi_range(0, 3), at, "base", true)
		var w2 := {}
		var s2 := {}
		run_ticks(n, 30.0, w2, s2, wants)
		for key in s2:
			if s2[key] > 3.0 and n.enemies.has(key): night_stuck += 1
			worst = maxf(worst, s2[key])
	print("guardianes pegados a un coche al aparecer: %d · guardianes atascados: %d · perseguidores atascados: %d · brotados nocturnos atascados: %d · peor atasco %.1f s" % [near_cars, guard_stuck, chase_stuck, night_stuck, worst])
	check(near_cars == 0, "Ningún guardián aparece pegado a un coche")
	check(guard_stuck == 0, "Los guardianes vuelven a su puesto rodeando los coches")
	check(chase_stuck == 0, "Quien persigue a un jugador rodea los coches en vez de empujarlos")
	check(night_stuck == 0, "Los brotados de la noche no se quedan andando contra un coche")
	print("%d fallos" % failed)
	quit(1 if failed else 0)
