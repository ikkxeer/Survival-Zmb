extends SceneTree
## Team coordination: map projection, signals by key and by map click, limits,
## expiry, breach warnings and cleanup.   godot --headless -s tests/coop_test.gd
const Data = preload("res://game/data.gd")
const Map = preload("res://game/map.gd")
var failed := 0

func check(ok:bool, detail:String):
	if not ok:
		failed += 1
		push_error("FALLO: " + detail)
	else: print("ok  ", detail)

func key(code:int) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	return e

func _initialize():
	Engine.set_meta("sin_guardar", true)
	call_deferred("run")

func run():
	var game = load("res://game/main.tscn").instantiate()
	root.add_child(game)
	game.start("solo", 1, "", "Prueba")
	await process_frame
	await process_frame
	var sim = game.sim
	var ui = game.ui
	game._unhandled_input(key(KEY_M))
	check(game.map_open and ui.map_panel.visible, "M abre el plano durante la partida")
	await process_frame
	await process_frame
	var site:Vector2 = Map.SITES[1].beacon
	ui.map_tween.custom_step(1.0)
	await process_frame
	var r:Rect2 = ui.bigmap.get_global_rect()
	var pixel:Vector2 = r.position + ui.map3d.project(true, Vector3(site.x, 0.0, site.y))
	var back = ui.bigmap_world(pixel)
	check(back != null and back.distance_to(site) < 0.01, "Proyección de las propiedades en el plano")
	var click := InputEventMouseButton.new()
	click.position = pixel
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	game._input(click)
	check(sim.players[1].ping != null and sim.players[1].ping.distance_to(site) < 0.01 and game.map_click, "El clic marca la propiedad y no dispara")
	click.pressed = false
	click.position = Vector2.ZERO
	game._input(click)
	check(not game.map_click, "Soltar el botón libera el disparo")
	sim.mark(1, Vector2.ZERO)
	check(sim.players[1].ping.distance_to(site) < 0.01, "Se limita la frecuencia de señales")
	sim.tick(2.0)
	sim.mark(1, Vector2(INF, 0))
	check(sim.players[1].ping.distance_to(site) < 0.01, "Una coordenada inválida no desplaza la señal")
	sim.mark(1, Vector2(90, 50))
	check(sim.players[1].ping == Map.BOUNDS.end, "La señal queda dentro del barrio")
	sim.tick(9.0)
	check(sim.players[1].ping == null, "Las señales caducan a los ocho segundos")
	# breaches
	sim.materials = 30
	var cell:int = sim.nav.cell_of(Vector2(0.5, 7.5))
	sim.players[1].p = Vector2(0.5, 9.0)
	sim.act(1, "build", [Data.S_WALL, cell])
	sim.damage_structure(cell, 10.0)
	var br:Array = sim.snapshot().br
	check(br[2 * 3] > 0 and br[2 * 3 + 1] == 0, "El daño en una defensa del sur se avisa")
	check(ui.alert_text(sim.snapshot()).contains("sur"), "El HUD nombra el acceso atacado")
	sim.damage_structure(cell, 999.0)
	check(sim.snapshot().br[7] == 1, "Una defensa destruida abre una brecha")
	check(ui.alert_text(sim.snapshot()).contains("Brecha al sur"), "La brecha sigue visible")
	sim.tick(5.0)
	check(sim.snapshot().br[7] == 1, "La brecha no caduca sola")
	sim.act(1, "build", [Data.S_WALL, cell])
	check(sim.snapshot().br[7] == 0, "Reconstruir despeja el aviso")
	var e:Dictionary = sim.new_enemy(0, Vector2(4.5, 0.0), "base", true)
	sim.damage_core(5.0, e.p)
	check(ui.alert_text(sim.snapshot()).contains("casa por el este"), "Los golpes a la casa indican el acceso")
	sim.enemies.clear()
	# fallen players can call for help where they lie
	sim.join(2, 2, "Compi")
	sim.players[1].ping_left = 0.0
	sim.hurt_player(sim.players[1], 999.0)
	game._unhandled_input(key(KEY_G))
	check(game.wheel.open, "Pulsar la tecla de señales abre la rueda")
	var up := key(KEY_G)
	up.pressed = false
	game._unhandled_input(up)
	check(sim.players[1].ping == sim.players[1].p and sim.players[1].ping_kind == 0, "Un toque corto envía «¡Aquí!»: los caídos piden rescate en su posición")
	# the wheel: each direction is a message
	var mouse:Vector2 = game.get_viewport().get_mouse_position()
	var picks := []
	for off in [Vector2(0, -60), Vector2(60, 0), Vector2(0, 60), Vector2(-60, 0), Vector2(5, 5)]:
		game.wheel = {"open":true, "t":1.0, "center":mouse - off}
		picks.append(game.wheel_choice())
	check(picks == [0, 1, 2, 3, -1], "Arriba aquí, derecha peligro, abajo munición, izquierda la pieza, en el centro nada: %s" % str(picks))
	game.wheel = {"open":true, "t":1.0, "center":mouse}
	sim.players[1].ping_left = 0.0
	var before = sim.players[1].ping
	game.finish_wheel()
	check(sim.players[1].ping_left <= 0.0 and not game.wheel.open, "Mantener y soltar en el centro no envía nada")
	sim.revive(sim.players[1], 100.0)
	var aim_at:Vector2 = sim.players[1].p + Vector2(4, 0)
	game.cursor = aim_at
	game.send_signal(1)
	check(sim.players[1].ping_kind == 1 and sim.players[1].ping.distance_to(aim_at) < 0.01, "«¡Peligro!» marca el punto del cursor")
	check(sim.snapshot().pl[1].pk == 1, "El tipo de señal llega a los demás en la instantánea")
	game._unhandled_input(key(KEY_M))
	check(not game.map_open, "El plano se cierra")
	game.stop("")
	check(not ui.map_panel.visible and game.state.is_empty(), "Salir limpia el plano y la partida")
	# dragging a fallen team-mate to the house
	var Game = load("res://game/match.gd")
	var g = Game.new()
	g.join(1, 2, "Ana")
	g.join(2, 1, "Leo")
	g.reseed(4)
	g.enemies.clear()
	var a:Dictionary = g.players[1]
	var b:Dictionary = g.players[2]
	a.p = Vector2(10, 12)
	b.p = Vector2(10, 13)
	g.hurt_player(b, 999.0)
	g.tick(0.05)
	check(Data.keyed(a.prompt, {"use":"E", "claim":"C"}).contains("C: arrastrarlo"), "Junto a un caído se ofrece arrastrarlo: " + Data.keyed(a.prompt))
	g.act(1, "claim")
	check(a.drag == 2 and b.dragger == 1, "La tecla de conquistar agarra al compañero caído")
	check(is_equal_approx(g.player_speed(a), g.BASE_SPEED * Data.ROLES[2].speed * Data.DRAG_SPEED), "Quien arrastra va más despacio")
	var bleed_before:float = b.bleed
	var dt := 1.0 / 30.0
	a.fire = true
	var shots:int = a.tally.shots
	for i in 30:
		g.drive(1, a.p + Vector2(0.0, -2.5 * dt), Vector2(0, -1), 1)
		g.drive(2, b.p + Vector2(3, 0), Vector2(0, 1), 0)
		g.tick(dt)
	check(a.tally.shots == shots, "Con las manos ocupadas no se dispara")
	check(b.p.distance_to(a.p) < 1.2 and b.p.y < 13.0, "El caído se desliza detrás de quien lo arrastra y no puede escaparse")
	check(bleed_before - b.bleed < 0.6, "Mientras lo arrastran se desangra más despacio")
	var guard := 0
	while b.st == 1 and guard < 30 * 30:
		var to:Vector2 = Map.PORCH - a.p
		var step:Vector2 = to.limit_length(g.player_speed(a) * dt)
		g.drive(1, g.nav.move(a.p, step, g.PLAYER_R, 0), to, 0)
		g.tick(dt)
		guard += 1
	check(b.st == 0 and a.drag == -1 and b.hp >= Data.DRAG_REVIVE_HP - 0.1, "Al llegar al porche se recompone solo")
	g.hurt_player(b, 999.0)
	b.p = a.p + Vector2(0.8, 0)
	g.act(1, "claim")
	g.act(1, "claim")
	check(a.drag == -1 and b.dragger == -1, "Pulsar otra vez lo suelta")
	print("%d fallos" % failed)
	quit(1 if failed else 0)
