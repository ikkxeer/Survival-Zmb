extends SceneTree
## The newcomers: the Acorazado (front-proof lid), the Sembradora (sprouts that grow
## into brotados unless trodden on) and the swarm of seeds (quick, one hit).
##   godot --headless -s tests/brotados_test.gd
const Game = preload("res://game/match.gd")
const Data = preload("res://game/data.gd")
const Map = preload("res://game/map.gd")
const P := Data.Phase
var failed := 0

func check(ok:bool, detail:String):
	if not ok:
		failed += 1
		push_error("FALLO: " + detail)
	else: print("ok  ", detail)

func fresh() -> Game:
	var g := Game.new()
	g.join(1, 2, "Ana")
	g.reseed(5)
	g.enemies.clear()
	g.players[1].hp = 1e6
	g.players[1].hpmax = 1e6
	return g

func spawn(g:Game, kind:int, at:Vector2, face:Vector2 = Vector2(0, -1)) -> Dictionary:
	var e:Dictionary = g.new_enemy(kind, at, "base", true)
	e.face = face
	return e

func _initialize():
	# --- Acorazado: the lid stops what comes from the front
	var g := fresh()
	var a := spawn(g, Data.ARMORED, Vector2(10, 10), Vector2(0, -1))    # looking north
	var k:int = g.enemies.find_key(a)
	var full:float = a.hp
	g.damage_enemy(k, 40.0, 1, Vector2(0, 1), 0.0, false)    # a shot travelling south hits its face
	var front:float = full - a.hp
	check(absf(front - 40.0 * Data.ARMOR_BLOCK) < 0.01, "Acorazado: de frente solo pasa el %d %% del daño" % int(Data.ARMOR_BLOCK * 100))
	check(g.events.any(func(ev): return ev[2] == "clang"), "Acorazado: el golpe en la tapa suena a «clanc»")
	a.hp = full
	g.damage_enemy(k, 40.0, 1, Vector2(1, 0), 0.0, false)    # from the side
	check(absf(full - a.hp - 40.0) < 0.01, "Acorazado: por un lado recibe el daño entero")
	a.hp = full
	g.damage_enemy(k, 40.0, 1, Vector2(0, -1), 0.0, false)   # from behind
	check(absf(full - a.hp - 40.0) < 0.01, "Acorazado: por la espalda recibe el daño entero")
	a.hp = full
	a.stun = 0.6
	g.damage_enemy(k, 40.0, 1, Vector2(0, 1), 0.0, false)
	check(absf(full - a.hp - 40.0) < 0.01, "Acorazado: aturdido baja la guardia")
	a.stun = 0.0
	a.hp = full
	g.explode(a.p + Vector2(0, -1.0), 2.6, 60.0, 1, false, 0.0)
	check(full - a.hp > 40.0, "Acorazado: una traca le hace daño aunque estalle delante (%d de 60)" % int(full - a.hp))
	# shot by the player standing in front, with the real hitscan
	a.hp = full
	var ana:Dictionary = g.players[1]
	ana.p = Vector2(10, 4)
	ana.aim = Vector2(0, 1)
	g.hitscan(1, ana.p, Vector2(0, 1), 13.0, 22.0, 0, 0.0, 0)
	check(full - a.hp < 22.0 * 0.2, "Acorazado: el disparo de quien tiene delante rebota")
	a.hp = full
	ana.p = Vector2(4, 10)
	g.hitscan(1, ana.p, Vector2(1, 0), 13.0, 22.0, 0, 0.0, 0)
	check(absf(full - a.hp - 22.0) < 0.5, "Acorazado: flanqueado, el mismo disparo entra entero")
	# it turns slowly: after half a second walking another way the lid still points behind
	var t := fresh()
	t.phase = P.NIGHT
	var slow := spawn(t, Data.ARMORED, Vector2(0, 16), Vector2(0, 1))
	t.players[1].p = Vector2(0, 30)
	for i in 15: t.tick(1.0 / 30.0)
	check(slow.face.dot(Vector2(0, -1)) < 0.9, "Acorazado: gira despacio, da tiempo a rodearlo")

	# --- Sembradora
	var s := fresh()
	s.phase = P.NIGHT
	s.players[1].p = Vector2(-20, -20)
	var sow := spawn(s, Data.SOWER, Vector2(12, 12))
	sow.sow = 0.05
	for i in 6: s.tick(1.0 / 30.0)
	check(s.sprouts.size() == 1, "Sembradora: planta un brote")
	check(s.snapshot().sp.size() == 1, "Los brotes viajan en la instantánea")
	check(s.remaining() >= 2, "La noche cuenta los brotes pendientes")
	var sp:Dictionary = s.sprouts[0]
	var before:int = s.players[1].coins
	s.players[1].p = sp.p + Vector2(0.3, 0)
	s.tick(1.0 / 30.0)
	check(s.sprouts.is_empty() and s.players[1].coins == before + 1, "Pisar un brote lo aplasta y da una ficha")
	# an untrodden sprout grows into a brotado
	s.players[1].p = Vector2(-20, -20)
	s.sprouts.append({"id":999, "p":Vector2(14, 14), "t":Data.SPROUT_GROW - 0.05, "owner":-1})
	var count := s.enemies.size()
	for i in 4: s.tick(1.0 / 30.0)
	check(s.sprouts.size() <= 1 and s.enemies.size() == count + 1 and s.enemies.values().any(func(e): return e.k == 0 and e.p.distance_to(Vector2(14, 14)) < 0.5), "Un brote sin pisar crece y sale un brotado")
	# a blast or a frying pan also does it
	s.sprouts = [{"id":1001, "p":Vector2(-18.7, -20), "t":0.0, "owner":-1}]
	s.players[1].p = Vector2(-20, -20)
	s.players[1].aim = Vector2(1, 0)
	s.players[1].melee = 0.0
	s.melee(1, s.players[1])
	check(s.sprouts.is_empty(), "Un sartenazo también aplasta el brote")
	s.sprouts = [{"id":1002, "p":Vector2(5, 20), "t":0.0, "owner":-1}]
	s.explode(Vector2(5.5, 20), 2.6, 50.0, 1, false, 0.0)
	check(s.sprouts.is_empty(), "Y una traca")
	# she keeps away from neighbours
	var shy := fresh()
	shy.phase = P.NIGHT
	var sw := spawn(shy, Data.SOWER, Vector2(15, 15))
	shy.players[1].p = Vector2(12, 15)
	var d0:float = sw.p.distance_to(shy.players[1].p)
	for i in 45: shy.tick(1.0 / 30.0)
	check(sw.p.distance_to(shy.players[1].p) > d0 + 0.5, "Sembradora: se aparta de los vecinos")
	# at most SPROUT_MAX each
	var many := fresh()
	many.phase = P.NIGHT
	many.players[1].p = Vector2(-25, -20)
	var spot := Vector2(12, 12)
	var m := spawn(many, Data.SOWER, spot)
	for i in 12:
		m.sow = 0.0
		m.p = spot + Vector2(0.1 * (i % 3), 0)
		many.tick(1.0 / 30.0)
	check(many.sprouts.size() == Data.SPROUT_MAX[0], "Sembradora: en solitario, como mucho %d brotes a la vez (%d)" % [Data.SPROUT_MAX[0], many.sprouts.size()])
	# and she keeps outside the defences
	var ring := fresh()
	ring.phase = P.NIGHT
	ring.players[1].p = Vector2(-30, -25)
	var rs := spawn(ring, Data.SOWER, Map.BASE_CENTER + Vector2(0, 6.5))
	rs.sow = 999.0
	for i in 90: ring.tick(1.0 / 30.0)
	check(rs.p.distance_to(Map.BASE_CENTER) > Data.SOWER_RING.x - 0.6, "Sembradora: no se mete dentro de las defensas (%.1f m)" % rs.p.distance_to(Map.BASE_CENTER))
	# the night does not end while sprouts are pending
	var wait := fresh()
	wait.phase = P.NIGHT
	wait.queue.clear()
	wait.assaults.clear()
	wait.players[1].p = Vector2(-25, -20)
	wait.sprouts = [{"id":5, "p":Vector2(20, 20), "t":0.0, "owner":-1}]
	wait.tick(1.0 / 30.0)
	check(wait.phase == P.NIGHT, "La noche no acaba mientras queden brotes")

	# --- the swarm
	var w := fresh()
	w.queue = [Data.SEEDLING]
	w.phase = P.NIGHT
	w.fronts = [2]
	w.spawn_timer = 0.0
	w.spawn_tick(0.1)
	var seeds := w.enemies.values().filter(func(e): return e.k == Data.SEEDLING)
	check(seeds.size() == Data.SWARM_SIZE[0], "El enjambre sale en grupo (%d semillas en solitario)" % Data.SWARM_SIZE[0])
	var w4 := Game.new()
	for i in 4: w4.join(i + 1, i, "B%d" % i)
	w4.reseed(5)
	w4.enemies.clear()
	w4.swarm(Vector2(0, 20), true)
	check(w4.enemies.size() == Data.SWARM_SIZE[3], "Con cuatro jugadores el enjambre es de %d" % Data.SWARM_SIZE[3])
	var one:Dictionary = seeds[0]
	w.damage_enemy(w.enemies.find_key(one), Data.WEAPONS[0].dmg, 1)
	check(not w.enemies.values().has(one), "Una semilla cae de un solo disparo")
	check(seeds.all(func(e): return e.speed > Data.ENEMIES[1].speed), "Las semillas corren más que un corredor")

	# --- who comes when, and the first-time presentation
	var plan := fresh()
	var appear := {}
	for wave in range(1, 9):
		plan.wave = wave
		plan.night_event = 0
		for n in 30:
			plan.start_night()
			for kind in plan.queue + plan.assaults.reduce(func(acc, x): return acc + x, []):
				if not appear.has(kind): appear[kind] = wave
	check(appear.get(Data.SEEDLING, 99) == Data.ENEMIES[Data.SEEDLING].from, "El enjambre aparece desde la noche %d" % Data.ENEMIES[Data.SEEDLING].from)
	check(appear.get(Data.ARMORED, 99) == Data.ENEMIES[Data.ARMORED].from, "El acorazado aparece desde la noche %d" % Data.ENEMIES[Data.ARMORED].from)
	check(appear.get(Data.SOWER, 99) == Data.ENEMIES[Data.SOWER].from, "La sembradora aparece desde la noche %d" % Data.ENEMIES[Data.SOWER].from)
	var intro := fresh()
	intro.queue = [Data.ARMORED, Data.ARMORED]
	intro.phase = P.NIGHT
	intro.fronts = [1]
	intro.spawn_timer = 0.0
	intro.spawn_tick(0.1)
	var intros := intro.events.filter(func(ev): return ev[2] == "intro")
	check(intros.size() == 1 and intros[0][3] == Data.ARMORED, "La primera vez se presenta una sola vez")
	# two newcomers at once: both banners are read, one after the other
	var hud = preload("res://game/ui/hud.gd").new()
	hud.announce("NUEVO: ACORAZADO", "a", Color.WHITE, 5.0)
	hud.announce("NUEVO: SEMBRADORA", "b", Color.WHITE, 5.0)
	check(hud.ann.title == "NUEVO: ACORAZADO" and hud.ann_queue.size() == 1, "Dos carteles a la vez: el segundo espera su turno")
	hud.free()
	print("%d fallos" % failed)
	quit(1 if failed else 0)
